import 'dart:convert';
import '../../core/api.dart';

/// Enregistrement d'UN brouillon : une requête à la fois, la dernière version en attente part ensuite.
/// Chaque brouillon ouvert a son propre objet : une réponse tardive ne peut pas désigner un autre brouillon,
/// et l'enregistrement se termine même si l'écran est fermé entre-temps.
class DraftSaver {
  DraftSaver(this._api, {this.id, required this.parentOutfitId, required this.allowed, required this.onChange});
  final Api _api;
  final String? parentOutfitId;

  /// Faux si le compte a changé depuis l'édition : rien n'est envoyé chez un autre utilisateur.
  final bool Function() allowed;
  final void Function(DraftSaver) onChange;

  /// Identifiant serveur ; null tant que le brouillon n'existe pas (ou plus).
  String? id;
  Object? error;
  bool saved = false;
  Map<String, dynamic>? _pending;
  Future<void>? _running;

  bool saving = false;
  Future<void> get done => _running ?? Future.value();

  Future<void> save(Map<String, dynamic> payload) {
    _pending = payload;
    return saving ? _running! : _running = _run();
  }

  Future<void> _run() async {
    saving = true;
    saved = false;
    while (_pending != null) {
      final payload = _pending!;
      _pending = null;
      try {
        if (!allowed()) throw ApiError(401, 'SESSION_LOST', 'Reconnecte-toi pour enregistrer.');
        final request = _api.saveDraft(id: id, parentOutfitId: parentOutfitId, payload: payload);
        error = null;
        id = (await request).id;
        saved = true;
      } on ApiError catch (e) {
        if (e.code == 'DRAFT_NOT_FOUND' && id != null) {
          id = null; // supprimé ailleurs : on le recrée
          _pending ??= payload;
          continue;
        }
        error = e;
      } catch (e) {
        error = e;
      }
    }
    saving = false;
    onChange(this);
  }

  /// Oublie la version en attente (la requête en vol, elle, se termine).
  void dropPending() => _pending = null;
}

/// Copie sur le téléphone de la tenue que le serveur n'a pas reçue (hors ligne, session perdue, app tuée).
/// Une par compte et par studio (CRÉER, ou mutation d'une tenue donnée) ; jamais proposée à un autre compte.
class UnsentDrafts {
  UnsentDrafts(this._store, this.owner, this.parentId);
  final TokenStore _store;
  final String owner;
  final String? parentId;
  String get _key => 'draft.unsent.$owner.${parentId ?? 'new'}';

  /// [attempt] : clé d'un envoi parti avec cette tenue et resté sans réponse.
  Future<void> keep(String? draftId, Map<String, dynamic> payload, {String? attempt}) =>
      _store.write(_key, jsonEncode({'id': draftId, 'payload': payload, 'attempt': attempt}));
  Future<void> clear() => _store.write(_key, null);
  Future<({String? id, Map<String, dynamic> payload, String? attempt})?> read() async {
    final raw = await _store.read(_key);
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return (id: j['id'] as String?, payload: (j['payload'] as Map).cast<String, dynamic>(), attempt: j['attempt'] as String?);
    } catch (_) {
      return null;
    }
  }
}

/// Clé d'envoi de chaque brouillon publié sans réponse. Elle suit le brouillon, pas l'écran : rouvert après un redémarrage,
/// ou après en avoir publié un autre, il ne peut pas être mis en ligne deux fois (B-096).
class Attempts {
  Attempts(this._store, this.owner);
  final TokenStore _store;
  final String owner;
  String _key(String draftId) => 'attempt.$owner.$draftId';
  Future<String?> of(String draftId) => _store.read(_key(draftId));
  Future<void> keep(String draftId, String attempt) => _store.write(_key(draftId), attempt);
  Future<void> forget(String draftId) => _store.write(_key(draftId), null);
}

/// Ce que le studio garde sur le téléphone pour un compte et une tenue d'origine : la clé de la publication
/// en cours, et les deux variantes privées quand il y en a.
class StudioSpace {
  StudioSpace({this.attempt, this.variants, this.active = 0, this.draftId});

  /// Brouillon serveur de ces variantes : sans lui, chaque reprise en créait un de plus.
  final String? draftId;
  final String? attempt;
  final List<Map<String, dynamic>>? variants;
  final int active;
  bool get isEmpty => attempt == null && variants == null;
}

/// Écriture en deux emplacements, numérotée et contrôlée : une coupure en pleine écriture, ou un stockage plein,
/// laisse la version précédente intacte. Un format plus récent est ignoré sans être effacé.
class StudioStore {
  StudioStore(this._store, this.owner, String? parentId) : _key = 'studio.$owner.${parentId ?? 'new'}';
  final TokenStore _store;
  final String owner, _key;
  static const version = 2;
  Future<void> _last = Future.value();

  static int _sum(String s) => s.codeUnits.fold(7, (h, c) => (h * 31 + c) & 0x7fffffff);

  Future<(int, StudioSpace)?> _slot(int i) async {
    try {
      final j = jsonDecode(await _store.read('$_key.$i') ?? '') as Map<String, dynamic>;
      final data = j['data'] as String;
      if (j['v'] != version || j['sum'] != _sum(data)) return null;
      final d = jsonDecode(data) as Map<String, dynamic>;
      final both = d['variants'] as List?;
      if (both != null && both.length != 2) return null;
      return (j['seq'] as int, StudioSpace(attempt: d['attempt'] as String?, active: d['active'] == 1 ? 1 : 0, draftId: d['draftId'] as String?,
          variants: both == null ? null : [for (final v in both) (v as Map).cast<String, dynamic>()]));
    } catch (_) {
      return null; // absent, coupé ou illisible
    }
  }

  Future<List<(int, StudioSpace)?>> _slots() async => [await _slot(0), await _slot(1)];

  Future<StudioSpace?> read() async {
    await _last;
    final [a, b] = await _slots();
    return (a == null || (b != null && b.$1 > a.$1) ? b : a)?.$2;
  }

  /// Vrai si le téléphone a bien tout écrit.
  Future<bool> write(StudioSpace s) => _next(() async {
        final [a, b] = await _slots();
        final to = a == null || (b != null && b.$1 > a.$1) ? 0 : 1; // jamais sur la plus récente
        final seq = [a?.$1 ?? 0, b?.$1 ?? 0].reduce((x, y) => x > y ? x : y) + 1;
        final data = jsonEncode({'attempt': s.attempt, 'variants': s.variants, 'active': s.active, 'draftId': s.draftId});
        return _store.write('$_key.$to', jsonEncode({'v': version, 'seq': seq, 'sum': _sum(data), 'data': data}));
      });

  /// La plus ancienne d'abord : arrêté entre les deux, il ne reste jamais une version périmée seule.
  Future<bool> clear() => _next(() async {
        final [a, b] = await _slots();
        final old = a == null || (b != null && b.$1 > a.$1) ? 0 : 1;
        return await _store.write('$_key.$old', null) & await _store.write('$_key.${1 - old}', null);
      });

  Future<bool> _next(Future<bool> Function() op) {
    final done = _last.then((_) => op());
    _last = done.then((_) {}, onError: (_) {});
    return done;
  }
}

/// Statut court affiché au-dessus du canvas. Le travail reste toujours à l'écran.
String draftErrorLabel(Object e) => switch (e) {
      ApiError(code: 'DRAFT_LIMIT') => '50 brouillons max',
      ApiError(code: 'NETWORK') => 'Hors ligne · gardé ici',
      ApiError(status: 401) => 'Reconnecte-toi · gardé ici',
      _ => 'Non enregistré · gardé ici',
    };

String draftErrorMessage(Object e) => switch (e) {
      ApiError(code: 'DRAFT_LIMIT') => '50 brouillons maximum. Supprimes-en un pour enregistrer.',
      ApiError(code: 'NETWORK') => 'Hors ligne : la copie n\'est pas enregistrée.',
      _ => '$e',
    };
