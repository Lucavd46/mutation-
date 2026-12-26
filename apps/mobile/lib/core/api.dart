import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'models.dart';

/// Erreur RFC 9457 traduite pour l'interface (champ `code` stable, cf. ARCHITECTURE.md §7).
class ApiError implements Exception {
  ApiError(this.status, this.code, this.message, {this.scheduledFor, this.garments = const []});
  final int status;
  final String code, message;
  /// Date d'effacement d'un compte en cours de suppression (`ACCOUNT_PENDING_DELETION`).
  final DateTime? scheduledFor;
  /// Pièces refusées (`GARMENT_NOT_FOUND`) : supprimées du dressing ou retirées depuis.
  final List<String> garments;
  @override
  String toString() => message;

  static String humanize(String code, String fallback) => switch (code) {
        'EMAIL_TAKEN' => 'Cet e-mail est déjà utilisé.',
        'HANDLE_TAKEN' => 'Ce pseudo est déjà pris.',
        'AGE_BELOW_MINIMUM' => 'MUTATION est ouvert à partir de 15 ans.',
        'INVALID_CREDENTIALS' => 'E-mail ou mot de passe incorrect.',
        'PASSWORD_INCORRECT' => 'Mot de passe incorrect.',
        'SIGNUP_CODE_INVALID' => 'Code faux ou expiré. Vérifie-le, ou demande-en un nouveau.',
        'SIGNUP_REPLACED' => 'Une autre inscription a été faite avec cette adresse. Reviens au formulaire et valide-le de nouveau.',
        'RESET_CODE_INVALID' => 'Code faux ou expiré. Vérifie-le, ou demande-en un nouveau.',
        'ACCOUNT_PENDING_DELETION' => 'La suppression de ce compte est déjà demandée.',
        'LINEAGE_NOT_FOUND' => 'Aucune lignée ouverte avec ce code.',
        'OUTFIT_COMPOSITION_INVALID' => 'Composition invalide : 3 à 6 pièces principales, avec un haut, un bas et des chaussures.',
        'MUTATION_ALREADY_EXISTS' => 'Tu as déjà muté cette tenue.',
        'MUTATION_TOO_MANY_INHERITED' => 'Une seule pièce principale du parent peut survivre.',
        'MUTATION_INHERITED_NOT_PRINCIPAL' => 'La pièce gardée doit être une pièce principale.',
        'MUTATION_INHERITED_MISSING' => 'Garde exactement une pièce de la tenue d\'origine.',
        'MUTATION_NOT_ALLOWED' => 'Cette tenue ne peut pas être mutée.',
        'DAILY_DROP_CLOSED' => 'Le Drop est terminé. Ta participation n’a pas été publiée.',
        'DAILY_DROP_ALREADY_ENTERED' => 'Tu as déjà participé à ce Drop.',
        'DAILY_DROP_GARMENT_REQUIRED' => 'Garde la pièce imposée pour participer au Drop.',
        'TOKEN_EXPIRED' => 'Session expirée. Reconnecte-toi.',
        'COLLECTION_TITLE_TAKEN' => 'Tu as déjà une collection avec ce nom.',
        'VALIDATION_FAILED' => 'Certains champs sont invalides.',
        'NETWORK' => 'Serveur injoignable. Vérifie ta connexion, puis réessaie.',
        _ => fallback,
      };
}

/// Stockage des jetons (Keystore Android). Repli en mémoire si le stockage sécurisé est indisponible.
class TokenStore {
  TokenStore([FlutterSecureStorage? s]) : _s = Platform.isLinux ? null : (s ?? const FlutterSecureStorage());
  /// null sur Linux (cible de test seulement) : libsecret plante sans trousseau de clés.
  final FlutterSecureStorage? _s;
  final Map<String, String> _mem = {};
  Future<String?> read(String k) async {
    try {
      return await _s?.read(key: k) ?? _mem[k];
    } catch (_) {
      return _mem[k];
    }
  }

  /// Faux si le téléphone n'a pas pu écrire (stockage plein) : la valeur ne tient alors que jusqu'à la fermeture.
  Future<bool> write(String k, String? v) async {
    if (v == null) {
      _mem.remove(k);
    } else {
      _mem[k] = v;
    }
    try {
      final s = _s;
      if (s == null) return true;
      v == null ? await s.delete(key: k) : await s.write(key: k, value: v);
      return true;
    } catch (_) {
      return false;
    }
  }
}

class Api {
  Api({required String baseUrl, required this.store}) : _dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 8), receiveTimeout: const Duration(seconds: 15))) {
    this.baseUrl = baseUrl;
    current = this;
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (o, h) async {
        final t = accessToken;
        // Les routes /auth/ s'identifient par leur corps : un ancien jeton n'y a rien à faire.
        if (t != null && !_isAuth(o) && o.headers['authorization'] == null) o.headers['authorization'] = 'Bearer $t';
        h.next(o);
      },
      onError: (e, h) async {
        // 401 sur jeton expiré (routes publiques comprises) : une seule rotation, puis on rejoue la requête une fois.
        final o = e.requestOptions;
        final sent = o.headers['authorization'];
        if (e.response?.statusCode != 401 || _isAuth(o) || sent == null || o.extra['retried'] == true) return h.next(e);
        if (accessToken == null) return h.next(e); // déconnecté pendant la requête
        // Un autre 401 a pu déjà renouveler le jeton pendant cette requête : inutile de le tourner encore.
        final renewed = accessToken != null && sent != 'Bearer $accessToken';
        if (!renewed && !await _refresh()) {
          // Jetons encore là = renouvellement impossible faute de réseau : ce n'est pas une déconnexion.
          return h.next(accessToken == null ? e : DioException.connectionError(requestOptions: o, reason: 'Renouvellement de session impossible'));
        }
        o.extra['retried'] = true;
        o.headers['authorization'] = 'Bearer $accessToken';
        try {
          return h.resolve(await _dio.fetch(o));
        } on DioException catch (e2) {
          return h.next(e2);
        }
      },
    ));
  }

  static bool _isAuth(RequestOptions o) => o.path.startsWith('/auth/');

  final Dio _dio;
  final TokenStore store;
  late String _base;
  String? accessToken;
  String? refreshToken;

  String get baseUrl => _base;
  set baseUrl(String v) {
    _base = v.trim().replaceAll(RegExp(r'/+$'), '');
    _dio.options.baseUrl = '$_base/v1';
  }

  /// Instance active (pour les en-têtes des images protégées du dressing).
  static Api? current;

  /// Appelé après chaque publication / mutation réussie (B-022 : le fil se recharge).
  void Function()? onPublished;

  /// Les images sont servies en chemins relatifs à l'origine de l'API.
  String imageUrl(String path) => path.startsWith('http') ? path : '$_base$path';

  /// Photos importées (`/v1/media/...`) : servies seulement au propriétaire ou si publiées → jeton requis.
  static Map<String, String>? imageHeaders(String url) {
    final t = current?.accessToken;
    return url.contains('/v1/media/') && t != null ? {'authorization': 'Bearer $t'} : null;
  }

  Future<void> loadTokens() async {
    accessToken = await store.read('access');
    refreshToken = await store.read('refresh');
  }

  Future<void> _saveTokens(Map<String, dynamic> t) async {
    accessToken = t['accessToken'] as String;
    refreshToken = t['refreshToken'] as String;
    await store.write('access', accessToken);
    await store.write('refresh', refreshToken);
  }

  Future<void> clearTokens() async {
    accessToken = null;
    refreshToken = null;
    await store.write('access', null);
    await store.write('refresh', null);
  }

  /// Appelé quand le serveur refuse définitivement la session (l'interface repasse en invité).
  void Function()? onSessionLost;
  Future<bool>? _refreshing;

  /// Un seul rafraîchissement à la fois : des 401 simultanés partagent le même appel (sinon le second
  /// présenterait un jeton déjà tourné et le serveur révoquerait toute la session).
  Future<bool> _refresh() => _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);

  Future<bool> _doRefresh() async {
    final rt = refreshToken;
    if (rt == null) {
      await clearTokens(); // jeton expiré sans moyen de le renouveler
      onSessionLost?.call();
      return false;
    }
    try {
      final r = await _dio.post('/auth/refresh', data: {'refreshToken': rt});
      await _saveTokens(r.data as Map<String, dynamic>);
      return true;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 401 || status == 403) {
        await clearTokens(); // refus du serveur : session terminée
        onSessionLost?.call();
      }
      return false; // erreur réseau : on garde les jetons pour réessayer plus tard
    }
  }

  Future<T> _wrap<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on DioException catch (e) {
      final data = e.response?.data;
      if (data is Map && data['code'] is String) {
        final code = data['code'] as String;
        throw ApiError(e.response!.statusCode ?? 0, code, ApiError.humanize(code, (data['title'] ?? 'Erreur') as String),
            scheduledFor: DateTime.tryParse('${data['scheduledFor']}'),
            garments: [if (code == 'GARMENT_NOT_FOUND') for (final e in data['errors'] as List? ?? const []) '${e['code']}']);
      }
      throw ApiError(0, 'NETWORK', ApiError.humanize('NETWORK', 'Erreur réseau'));
    }
  }

  Future<bool> health() async {
    try {
      final r = await _dio.get('/health');
      return r.data['status'] == 'ok';
    } catch (_) {
      return false;
    }
  }

  /// null : le serveur attend le code envoyé par e-mail (D-061), à donner à `confirmSignup`.
  Future<Me?> register({required String email, required String password, required String handle, required String birthDate, required List<String> universes}) =>
      _wrap(() async {
        final r = await _dio.post('/auth/register', data: {
          'email': email, 'password': password, 'handle': handle, 'birthDate': birthDate,
          'acceptedTermsVersion': '2026-12', 'locale': 'fr', 'universes': universes,
        });
        return r.statusCode == 202 ? null : _open(r.data as Map<String, dynamic>);
      });

  /// Le mot de passe prouve que l'inscription confirmée est bien celle de cet appareil. `handle` : si le premier a été pris entre-temps.
  Future<Me> confirmSignup(String email, String code, String password, {String? handle}) => _wrap(() async =>
      _open((await _dio.post('/auth/register/confirm', data: {'email': email, 'code': code, 'password': password, 'handle': ?handle})).data as Map<String, dynamic>));

  /// Même réponse qu'une inscription attende ou non.
  Future<void> resendSignupCode(String email) => _wrap(() async => _dio.post('/auth/register/resend', data: {'email': email}));

  Future<Me> _open(Map<String, dynamic> session) async {
    await _saveTokens(session['tokens'] as Map<String, dynamic>);
    return Me.fromJson(session['me'] as Map<String, dynamic>);
  }

  Future<Me> login(String email, String password, {bool cancelDeletion = false}) => _wrap(() async {
        final r = await _dio.post('/auth/login', data: {'email': email, 'password': password, if (cancelDeletion) 'cancelDeletion': true});
        return _open(r.data as Map<String, dynamic>);
      });

  Future<void> logout() async {
    final rt = refreshToken;
    if (rt != null) {
      try {
        await _dio.post('/auth/logout', data: {'refreshToken': rt});
      } catch (_) {}
    }
    await clearTokens();
  }

  /// Même réponse que l'adresse soit connue ou non.
  Future<void> forgotPassword(String email) => _wrap(() async => _dio.post('/auth/password/forgot', data: {'email': email}));
  Future<void> resetPassword(String email, String code, String newPassword) =>
      _wrap(() async => _dio.post('/auth/password/reset', data: {'email': email, 'code': code, 'newPassword': newPassword}));

  /// Demande la suppression du compte ; renvoie la date d'effacement.
  Future<DateTime> deleteAccount(String password) =>
      _wrap(() async => DateTime.parse((await _dio.delete('/me', data: {'password': password})).data['scheduledFor'] as String));

  Future<Me> me() => _wrap(() async => Me.fromJson((await _dio.get('/me')).data as Map<String, dynamic>));

  Future<List<Garment>> catalog() => _wrap(() async {
        final r = await _dio.get('/catalog/garments', queryParameters: {'limit': 200});
        return [for (final g in r.data['data'] as List) Garment.fromJson(g as Map<String, dynamic>)];
      });

  Future<Map<String, dynamic>> currentDrop() => _wrap(() async =>
      (await _dio.get('/daily-drops/current')).data as Map<String, dynamic>);

  Future<Map<String, dynamic>> pastDrops({String? cursor, int? limit}) => _wrap(() async =>
      (await _dio.get('/daily-drops', queryParameters: {'cursor': ?cursor, 'limit': ?limit})).data as Map<String, dynamic>);

  Future<Map<String, dynamic>> progress() => _wrap(() async =>
      (await _dio.get('/me/progress')).data as Map<String, dynamic>);

  Future<(List<Outfit>, String?)> feed({String? cursor, bool following = false, bool dailyDrop = false}) => _wrap(() async {
        final r = await _dio.get('/feed', queryParameters: {
          'limit': 20, 'cursor': ?cursor,
          if (dailyDrop) 'mode': 'daily_drop' else if (following) 'mode': 'following',
        });
        final list = [for (final f in r.data['data'] as List) Outfit.fromJson(f['outfit'] as Map<String, dynamic>)..awaitingRelay = f['reason'] == 'awaiting_relay'];
        return (list, r.data['page']['nextCursor'] as String?);
      });

  Future<RelayPage> relays(Family family, {String? cursor}) => _wrap(() async {
        final r = (await _dio.get('/relays', queryParameters: {'family': familyCode(family), 'limit': 12, 'cursor': ?cursor})).data as Map;
        return (
          cards: [for (final c in r['data'] as List) (outfit: Outfit.fromJson(c['outfit'] as Map<String, dynamic>), garmentId: c['garmentId'] as String)],
          nextCursor: r['page']['nextCursor'] as String?,
          alternatives: [for (final f in r['alternatives'] as List) familyOf(f as String)],
        );
      });

  Future<Outfit> outfit(String id) => _wrap(() async => Outfit.fromJson((await _dio.get('/outfits/$id')).data as Map<String, dynamic>));

  /// L'auteur retire sa tenue ; dans l'arbre, elle devient un nœud fantôme.
  Future<void> deleteOutfit(String id) => _wrap(() async => _dio.delete('/outfits/$id'));

  static (List<Outfit>, String?) _page(Map j) =>
      ([for (final o in j['data'] as List) Outfit.fromJson(o as Map<String, dynamic>)], j['page']?['nextCursor'] as String?);

  Future<(List<Outfit>, String?)> _outfits(String path, String? cursor) =>
      _wrap(() async => _page((await _dio.get(path, queryParameters: {'limit': 30, 'cursor': ?cursor})).data as Map));

  Future<(List<Outfit>, String?)> myOutfits({String? cursor}) => _outfits('/me/outfits', cursor);

  List<Map<String, dynamic>> _items(List<Placement> items) => [for (final p in items) p.toItemJson()];

  /// `template` signale une tenue composée librement (rendu avec les transformations enregistrées).
  static const _canvas = {'schemaVersion': 1, 'aspectRatio': '9:16', 'background': {'kind': 'solid', 'color': '#1F1F1D'}, 'template': 'free'};

  /// Même clé au renvoi : le serveur rend la tenue déjà créée au lieu d'en publier une seconde.
  Options? _once(String? key) => key == null ? null : Options(headers: {'Idempotency-Key': key});

  Future<Outfit> publish({required List<Placement> items, String? caption, Map<String, dynamic>? canvas, String? idempotencyKey}) => _wrap(() async {
        final r = await _dio.post('/outfits', data: {'items': _items(items), 'canvas': canvas ?? _canvas, if (caption != null && caption.isNotEmpty) 'caption': caption}, options: _once(idempotencyKey));
        onPublished?.call();
        return Outfit.fromJson(r.data as Map<String, dynamic>);
      });

  Future<Outfit> mutate({required String parentId, required List<Placement> items, required String inheritedGarmentId, String? caption, Map<String, dynamic>? canvas, String? dailyDropId, String? idempotencyKey}) => _wrap(() async {
        final r = await _dio.post('/outfits/$parentId/mutations', data: {
          'dailyDropId': ?dailyDropId,
          'items': _items(items), 'inheritedGarmentId': inheritedGarmentId, 'canvas': canvas ?? _canvas,
          if (caption != null && caption.isNotEmpty) 'caption': caption,
        }, options: _once(idempotencyKey));
        onPublished?.call();
        return Outfit.fromJson(r.data as Map<String, dynamic>);
      });

  // --- Brouillons serveur (/me/drafts) ---
  Future<List<Draft>> drafts() => _wrap(() async {
        final r = await _dio.get('/me/drafts');
        return [for (final d in r.data['data'] as List) Draft.fromJson(d as Map<String, dynamic>)];
      });

  /// Crée (id null) ou remplace un brouillon. Renvoie le brouillon enregistré.
  Future<Draft> saveDraft({String? id, String? parentOutfitId, required Map<String, dynamic> payload}) => _wrap(() async {
        final body = {'parentOutfitId': parentOutfitId, 'payload': payload};
        final r = id == null ? await _dio.post('/me/drafts', data: body) : await _dio.put('/me/drafts/$id', data: body);
        return Draft.fromJson(r.data as Map<String, dynamic>);
      });

  Future<void> deleteDraft(String id) => _wrap(() async => _dio.delete('/me/drafts/$id'));

  Future<Lineage> lineage(String outfitId, {String? cursor}) => _wrap(() async {
        final r = await _dio.get('/outfits/$outfitId/lineage', queryParameters: {
          'depth': 12, 'limit': 30, 'cursor': ?cursor,
        });
        return Lineage.fromJson(r.data as Map<String, dynamic>);
      });

  // --- La vie d'une pièce (sprint 4) ---
  Future<PieceLife> piece(String id, {String? through, String? cursor, int limit = 30}) => _wrap(() async =>
      PieceLife.fromJson((await _dio.get('/pieces/$id', queryParameters: {'limit': limit, 'through': ?through, 'cursor': ?cursor})).data as Map<String, dynamic>));

  /// Ceux qui ont gardé la pièce juste après [outfitId].
  Future<(List<PieceHeir>, String?)> heirs(String id, String outfitId, {String? cursor}) => _wrap(() async {
        final r = await _dio.get('/pieces/$id/heirs/$outfitId', queryParameters: {'cursor': ?cursor});
        return ([
          for (final h in r.data['data'] as List)
            (outfitId: h['outfitId'] as String, generation: h['generation'] as int, reaches: h['reachesGeneration'] as int,
                author: h['author'] == null ? null : UserSummary.fromJson(h['author'] as Map<String, dynamic>)),
        ], r.data['page']['nextCursor'] as String?);
      });

  /// Tenue à ouvrir pour un code de lignée (`MT-7K2Q`, avec ou sans préfixe).
  Future<String> openCode(String code) => _wrap(() async => (await _dio.get('/lineages/${Uri.encodeComponent(code)}')).data['outfitId'] as String);

  /// Nul s'il n'y a pas encore assez de lignées pour jouer.
  Future<AncestorQuestion?> ancestorQuestion({List<String> exclude = const []}) async {
    try {
      return await _wrap(() async {
        final j = (await _dio.get('/ancestor-quiz', queryParameters: {if (exclude.isNotEmpty) 'exclude': exclude.join(',')})).data as Map<String, dynamic>;
        return (
          outfit: LineageNode.fromJson(j['outfit'] as Map<String, dynamic>),
          options: [for (final o in j['options'] as List) LineageNode.fromJson(o as Map<String, dynamic>)],
          isDemo: j['isDemo'] == true,
        );
      });
    } on ApiError catch (e) {
      if (e.code == 'QUIZ_UNAVAILABLE') return null;
      rethrow;
    }
  }

  Future<AncestorAnswer> answerAncestor(String outfitId, String rootId) => _wrap(() async {
        final j = (await _dio.post('/ancestor-quiz/answers', data: {'outfitId': outfitId, 'rootOutfitId': rootId})).data as Map<String, dynamic>;
        return (correct: j['correct'] == true, rootId: j['rootOutfitId'] as String, code: j['lineageCode'] as String?);
      });

  /// Bouts de chaîne à reprendre dans le Drop en cours (trois au plus).
  Future<List<DropRelay>> dropRelays(String dropId) => _wrap(() async {
        final r = await _dio.get('/daily-drops/$dropId/relays');
        return [for (final x in r.data['data'] as List) (outfit: Outfit.fromJson(x['outfit'] as Map<String, dynamic>), reason: x['reason'] as String)];
      });

  Future<Map<String, dynamic>> settings() => _wrap(() async => (await _dio.get('/me/settings')).data as Map<String, dynamic>);
  Future<void> updateSettings(Map<String, dynamic> patch) => _wrap(() async => _dio.patch('/me/settings', data: patch));

  // --- Social (sprint 3) ---
  Future<void> setLike(String outfitId, bool on) => _wrap(() async => on ? _dio.put('/outfits/$outfitId/like') : _dio.delete('/outfits/$outfitId/like'));
  Future<void> setSave(String outfitId, bool on) => _wrap(() async => on ? _dio.put('/outfits/$outfitId/save') : _dio.delete('/outfits/$outfitId/save'));
  Future<(List<Outfit>, String?)> saves({String? cursor}) => _outfits('/me/saves', cursor);

  /// Réactions prédéfinies (critique en 1 à 3 tags) — pas de texte libre.
  Future<Map<String, dynamic>> react(String outfitId, List<String> tags) =>
      _wrap(() async => ((await _dio.put('/outfits/$outfitId/critiques', data: {'tags': tags})).data as Map).cast<String, dynamic>());
  Future<Map<String, dynamic>> reactions(String outfitId) =>
      _wrap(() async => ((await _dio.get('/outfits/$outfitId/critiques')).data as Map).cast<String, dynamic>());

  /// Renvoie `accepted` ou `pending` (compte privé).
  Future<String> follow(String userId) => _wrap(() async => (await _dio.put('/users/$userId/follow')).data['status'] as String);
  Future<void> unfollow(String userId) => _wrap(() async => _dio.delete('/users/$userId/follow'));
  Future<void> setBlock(String userId, bool on) => _wrap(() async => on ? _dio.put('/users/$userId/block') : _dio.delete('/users/$userId/block'));
  Future<List<UserSummary>> blocks() => _wrap(() async {
        final r = await _dio.get('/me/blocks');
        return [for (final u in r.data['data'] as List) UserSummary.fromJson(u as Map<String, dynamic>)];
      });
  Future<void> report({required String targetType, required String targetId, required String reason}) =>
      _wrap(() async => _dio.post('/reports', data: {'targetType': targetType, 'targetId': targetId, 'reason': reason}));

  Future<PublicProfile> profile(String userId) => _wrap(() async => PublicProfile.fromJson((await _dio.get('/users/$userId')).data as Map<String, dynamic>));
  Future<(List<Outfit>, String?)> userOutfits(String userId, {String? cursor}) => _outfits('/users/$userId/outfits', cursor);
  Future<PublicProfile> updateProfile({String? displayName, String? bio, bool? isPrivate}) => _wrap(() async {
        final r = await _dio.patch('/me/profile', data: {'displayName': ?displayName, 'bio': ?bio, 'isPrivate': ?isPrivate});
        return PublicProfile.fromJson(r.data as Map<String, dynamic>);
      });
  Future<List<UserSummary>> followRequests() => _wrap(() async {
        final r = await _dio.get('/me/follow-requests');
        return [for (final x in r.data['data'] as List) UserSummary.fromJson(x['user'] as Map<String, dynamic>)];
      });
  Future<void> answerFollowRequest(String userId, bool accept) => _wrap(() async => _dio.post('/me/follow-requests/$userId/${accept ? 'accept' : 'decline'}'));

  Future<(List<AppNotification>, String?)> notifications({String? cursor}) => _wrap(() async {
        final r = await _dio.get('/notifications', queryParameters: {'limit': 30, 'cursor': ?cursor});
        return ([for (final n in r.data['data'] as List) AppNotification.fromJson(n as Map<String, dynamic>)], r.data['page']['nextCursor'] as String?);
      });
  Future<int> unreadCount() => _wrap(() async => (await _dio.get('/notifications/unread-count')).data['count'] as int);
  /// [upTo] : une alerte complétée après cette date reste non lue.
  Future<void> markRead([List<String>? ids, DateTime? upTo]) => _wrap(() async => _dio.post('/notifications/read', data: {'ids': ?ids, 'upTo': ?upTo?.toUtc().toIso8601String()}));
  Future<List<PieceChange>> changes() => _wrap(() async => [for (final c in (await _dio.get('/notifications/changes')).data['data'] as List) PieceChange.fromJson(c as Map<String, dynamic>)]);
  Future<void> markSeen(List<String> outfitIds) => _wrap(() async => _dio.post('/notifications/seen', data: {'outfitIds': outfitIds}));

  Future<List<CollectionInfo>> collections() => _wrap(() async {
        final r = await _dio.get('/me/collections');
        return [for (final c in r.data['data'] as List) CollectionInfo.fromJson(c as Map<String, dynamic>)];
      });
  Future<CollectionInfo> createCollection(String title) =>
      _wrap(() async => CollectionInfo.fromJson((await _dio.post('/me/collections', data: {'title': title})).data as Map<String, dynamic>));
  Future<CollectionInfo> renameCollection(String id, String title) =>
      _wrap(() async => CollectionInfo.fromJson((await _dio.patch('/me/collections/$id', data: {'title': title})).data as Map<String, dynamic>));
  Future<void> deleteCollection(String id) => _wrap(() async => _dio.delete('/me/collections/$id'));
  Future<(List<Outfit>, String?)> collectionOutfits(String id, {String? cursor}) => _wrap(() async =>
      _page((await _dio.get('/collections/$id', queryParameters: {'limit': 30, 'cursor': ?cursor})).data['outfits'] as Map));
  Future<void> removeFromCollection(String collectionId, String outfitId) => _wrap(() async => _dio.delete('/me/collections/$collectionId/outfits/$outfitId'));
  Future<void> addToCollection(String collectionId, String outfitId) => _wrap(() async => _dio.put('/me/collections/$collectionId/outfits/$outfitId'));

  // --- Dressing privé ---
  Future<List<Garment>> wardrobe() => _wrap(() async {
        final r = await _dio.get('/me/wardrobe');
        return [for (final g in r.data['data'] as List) Garment.fromJson(g as Map<String, dynamic>)];
      });

  /// Import d'une photo (JPEG/PNG/WebP déjà recadrée sur le téléphone) → pièce privée du dressing.
  Future<Garment> importGarment({required List<int> bytes, required String mimeType, required String name, required String category, List<String> colors = const []}) => _wrap(() async {
        final t = await _dio.post('/uploads', data: {'kind': 'garment_cutout', 'mimeType': mimeType, 'bytes': bytes.length});
        final url = (t.data['url'] as String).replaceFirst(RegExp(r'^/v1'), '');
        await _dio.put(url, data: Stream.fromIterable([bytes]), options: Options(headers: {'content-type': mimeType, 'content-length': bytes.length}));
        final g = await _dio.post('/me/wardrobe', data: {'uploadId': t.data['upload']['id'], 'name': name, 'category': category, 'colors': colors, 'acceptedContentLicense': true});
        return Garment.fromJson(g.data as Map<String, dynamic>);
      });
  Future<void> removeFromWardrobe(String garmentId) => _wrap(() async => _dio.delete('/me/wardrobe/$garmentId'));
}
