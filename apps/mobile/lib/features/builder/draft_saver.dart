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

/// Statut court affiché au-dessus du canvas. Le travail reste toujours à l'écran.
String draftErrorLabel(Object e) => switch (e) {
      ApiError(code: 'DRAFT_LIMIT') => '50 BROUILLONS MAX',
      ApiError(code: 'NETWORK') => 'HORS LIGNE · GARDÉ ICI',
      ApiError(status: 401) => 'RECONNECTE-TOI · GARDÉ ICI',
      _ => 'NON ENREGISTRÉ · GARDÉ ICI',
    };

String draftErrorMessage(Object e) => switch (e) {
      ApiError(code: 'DRAFT_LIMIT') => '50 brouillons maximum. Supprimes-en un pour enregistrer.',
      ApiError(code: 'NETWORK') => 'Hors ligne : la copie n\'est pas enregistrée.',
      _ => '$e',
    };
