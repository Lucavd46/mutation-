import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'models.dart';

/// Erreur RFC 9457 traduite pour l'interface (champ `code` stable, cf. ARCHITECTURE.md §7).
class ApiError implements Exception {
  ApiError(this.status, this.code, this.message);
  final int status;
  final String code, message;
  @override
  String toString() => message;

  static String humanize(String code, String fallback) => switch (code) {
        'EMAIL_TAKEN' => 'Cet e-mail est déjà utilisé.',
        'HANDLE_TAKEN' => 'Ce pseudo est déjà pris.',
        'AGE_BELOW_MINIMUM' => 'MUTATION est ouvert à partir de 15 ans.',
        'INVALID_CREDENTIALS' => 'E-mail ou mot de passe incorrect.',
        'OUTFIT_COMPOSITION_INVALID' => 'Composition invalide : 3 à 6 pièces principales, avec un haut, un bas et des chaussures.',
        'MUTATION_ALREADY_EXISTS' => 'Tu as déjà muté cette tenue.',
        'MUTATION_TOO_MANY_INHERITED' => 'Une seule pièce principale du parent peut survivre.',
        'MUTATION_INHERITED_NOT_PRINCIPAL' => 'La pièce gardée doit être une pièce principale.',
        'MUTATION_INHERITED_MISSING' => 'Garde exactement une pièce de la tenue d\'origine.',
        'MUTATION_NOT_ALLOWED' => 'Cette tenue ne peut pas être mutée.',
        'VALIDATION_FAILED' => 'Certains champs sont invalides.',
        'NETWORK' => 'Serveur injoignable. Vérifie l\'adresse du serveur.',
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

  Future<void> write(String k, String? v) async {
    if (v == null) {
      _mem.remove(k);
    } else {
      _mem[k] = v;
    }
    try {
      final s = _s;
      if (s == null) return;
      v == null ? await s.delete(key: k) : await s.write(key: k, value: v);
    } catch (_) {}
  }
}

class Api {
  Api({required String baseUrl, required this.store}) : _dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 8), receiveTimeout: const Duration(seconds: 15))) {
    this.baseUrl = baseUrl;
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (o, h) async {
        final t = accessToken;
        if (t != null && o.headers['authorization'] == null) o.headers['authorization'] = 'Bearer $t';
        h.next(o);
      },
      onError: (e, h) async {
        // 401 sur jeton expiré : une seule tentative de rotation, puis on rejoue la requête.
        final isAuthCall = e.requestOptions.path.contains('/auth/');
        if (e.response?.statusCode == 401 && !isAuthCall && e.requestOptions.extra['retried'] != true && await _refresh()) {
          final o = e.requestOptions..extra['retried'] = true..headers['authorization'] = 'Bearer $accessToken';
          try {
            return h.resolve(await _dio.fetch(o));
          } on DioException catch (e2) {
            return h.next(e2);
          }
        }
        h.next(e);
      },
    ));
  }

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

  /// Les images sont servies en chemins relatifs à l'origine de l'API.
  String imageUrl(String path) => path.startsWith('http') ? path : '$_base$path';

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
    if (rt == null) return false;
    try {
      final r = await _dio.post('/auth/refresh', data: {'refreshToken': rt}, options: Options(headers: {'authorization': null}));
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
        throw ApiError(e.response!.statusCode ?? 0, code, ApiError.humanize(code, (data['title'] ?? 'Erreur') as String));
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

  Future<Me> register({required String email, required String password, required String handle, required String birthDate, required List<String> universes}) =>
      _wrap(() async {
        final r = await _dio.post('/auth/register', data: {
          'email': email, 'password': password, 'handle': handle, 'birthDate': birthDate,
          'acceptedTermsVersion': '2026-12', 'locale': 'fr', 'universes': universes,
        });
        await _saveTokens(r.data['tokens'] as Map<String, dynamic>);
        return Me.fromJson(r.data['me'] as Map<String, dynamic>);
      });

  Future<Me> login(String email, String password) => _wrap(() async {
        final r = await _dio.post('/auth/login', data: {'email': email, 'password': password});
        await _saveTokens(r.data['tokens'] as Map<String, dynamic>);
        return Me.fromJson(r.data['me'] as Map<String, dynamic>);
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

  Future<Me> me() => _wrap(() async => Me.fromJson((await _dio.get('/me')).data as Map<String, dynamic>));

  Future<List<Garment>> catalog() => _wrap(() async {
        final r = await _dio.get('/catalog/garments', queryParameters: {'limit': 200});
        return [for (final g in r.data['data'] as List) Garment.fromJson(g as Map<String, dynamic>)];
      });

  Future<(List<Outfit>, String?)> feed({String? cursor}) => _wrap(() async {
        final r = await _dio.get('/feed', queryParameters: {'limit': 20, 'cursor': ?cursor});
        final list = [for (final f in r.data['data'] as List) Outfit.fromJson(f['outfit'] as Map<String, dynamic>)];
        return (list, r.data['page']['nextCursor'] as String?);
      });

  Future<Outfit> outfit(String id) => _wrap(() async => Outfit.fromJson((await _dio.get('/outfits/$id')).data as Map<String, dynamic>));

  Future<List<Outfit>> myOutfits() => _wrap(() async {
        final r = await _dio.get('/me/outfits', queryParameters: {'limit': 50});
        return [for (final o in r.data['data'] as List) Outfit.fromJson(o as Map<String, dynamic>)];
      });

  List<Map<String, dynamic>> _items(List<Garment> pieces) => [
        for (final (i, g) in pieces.indexed)
          {'garmentId': g.id, 'transform': {'x': 0.5, 'y': 0.5, 'scale': 1, 'rotation': 0, 'z': i}},
      ];

  Future<Outfit> publish({required List<Garment> pieces, String? caption}) => _wrap(() async {
        final r = await _dio.post('/outfits', data: {'items': _items(pieces), if (caption != null && caption.isNotEmpty) 'caption': caption});
        return Outfit.fromJson(r.data as Map<String, dynamic>);
      });

  Future<Outfit> mutate({required String parentId, required List<Garment> pieces, required String inheritedGarmentId, String? caption}) => _wrap(() async {
        final r = await _dio.post('/outfits/$parentId/mutations', data: {
          'items': _items(pieces), 'inheritedGarmentId': inheritedGarmentId,
          if (caption != null && caption.isNotEmpty) 'caption': caption,
        });
        return Outfit.fromJson(r.data as Map<String, dynamic>);
      });

  Future<Lineage> lineage(String outfitId) => _wrap(() async {
        final r = await _dio.get('/outfits/$outfitId/lineage', queryParameters: {'depth': 12, 'limit': 300});
        return Lineage.fromJson(r.data as Map<String, dynamic>);
      });
}
