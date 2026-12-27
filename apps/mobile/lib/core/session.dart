import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'config.dart';
import 'models.dart';

final tokenStoreProvider = Provider<TokenStore>((ref) => TokenStore());

final apiProvider = Provider<Api>((ref) => Api(baseUrl: kDefaultApiBaseUrl, store: ref.watch(tokenStoreProvider)));

/// Relances automatiques des lectures : seulement si le serveur est injoignable, deux fois au plus.
/// Par défaut Riverpod relance dix fois, même un 404, et cache l'erreur pendant 38 s.
Duration? networkRetry(int count, Object error) =>
    error is ApiError && error.code == 'NETWORK' && count < 2 ? Duration(milliseconds: 400 * (count + 1)) : null;

/// Vrai quand le serveur a refusé la session : l'accueil l'explique et propose de se reconnecter.
class SessionExpired extends Notifier<bool> {
  @override
  bool build() => false;
  void set(bool v) => state = v;
}

final sessionExpiredProvider = NotifierProvider<SessionExpired, bool>(SessionExpired.new);

/// Date d'effacement du compte qui vient d'être supprimé : l'accueil la rappelle.
class DeletionDate extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;
  void set(DateTime? v) => state = v;
}

final deletionDateProvider = NotifierProvider<DeletionDate, DateTime?>(DeletionDate.new);

/// Session courante : null = invité ; erreur = serveur injoignable au démarrage (jetons gardés, écran « Hors ligne »).
class SessionNotifier extends AsyncNotifier<Me?> {
  Api get _api => ref.read(apiProvider);

  @override
  Future<Me?> build() async {
    final base = await _api.store.read('baseUrl');
    if (base != null && base.isNotEmpty) _api.baseUrl = base;
    await _api.loadTokens();
    _api.onSessionLost = () {
      state = const AsyncData(null);
      ref.read(sessionExpiredProvider.notifier).set(true);
    };
    return _restore();
  }

  Future<Me?> _restore() async {
    if (_api.accessToken == null) return null;
    try {
      return await _api.me();
    } on ApiError catch (e) {
      final refused = e.status >= 400 && e.status < 500 && e.status != 408 && e.status != 429;
      if (!refused) rethrow; // hors ligne ou serveur en panne : toujours connecté
      await _api.clearTokens();
      return null;
    }
  }

  /// Nouvel essai depuis l'écran « Hors ligne ».
  Future<void> retry() async {
    final next = await AsyncValue.guard(_restore);
    if (state.hasError) state = next;
  }

  void _open(Me me) {
    ref.read(sessionExpiredProvider.notifier).set(false);
    ref.read(deletionDateProvider.notifier).set(null);
    state = AsyncData(me);
  }

  Future<void> login(String email, String password, {bool cancelDeletion = false}) async {
    _open(await _api.login(email, password, cancelDeletion: cancelDeletion));
  }

  /// Les sessions sont déjà révoquées par le serveur : il reste à oublier les jetons.
  Future<void> deleteAccount(String password) async {
    final at = await _api.deleteAccount(password);
    await _api.clearTokens();
    ref.read(deletionDateProvider.notifier).set(at);
    state = const AsyncData(null);
  }

  /// Faux : le compte n'existe pas encore, il faut d'abord le code reçu par e-mail (D-061).
  Future<bool> register({required String email, required String password, required String handle, required String birthDate, required List<String> universes}) async {
    final me = await _api.register(email: email, password: password, handle: handle, birthDate: birthDate, universes: universes);
    if (me != null) _open(me);
    return me != null;
  }

  Future<void> confirmSignup(String email, String code, String password, {String? handle}) async {
    _open(await _api.confirmSignup(email, code, password, handle: handle));
  }

  Future<void> refreshMe() async {
    final id = state.value?.user.id;
    if (id == null) return;
    try {
      final me = await _api.me();
      if (state.value?.user.id == id) state = AsyncData(me); // le compte a pu changer pendant la lecture
    } catch (_) {}
  }

  Future<void> logout() async {
    await _api.logout();
    state = const AsyncData(null);
  }

  Future<void> setServer(String url) async {
    _api.baseUrl = url;
    await _api.store.write('baseUrl', _api.baseUrl);
  }
}

final sessionProvider = AsyncNotifierProvider<SessionNotifier, Me?>(SessionNotifier.new, retry: (_, _) => null);

/// Compte connecté (null = invité). Toute donnée personnelle en dépend : rien ne passe d'un compte au suivant.
final accountIdProvider = Provider<String?>((ref) => ref.watch(sessionProvider.select((s) => s.value?.user.id)));

final catalogProvider = FutureProvider<List<Garment>>((ref) => ref.read(apiProvider).catalog());

/// Incrémenté à chaque publication : le fil se recharge (B-022).
class FeedVersion extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

final feedVersionProvider = NotifierProvider<FeedVersion, int>(FeedVersion.new);

/// Dernière tenue supprimée par son auteur : chaque liste affichée la retire sans se recharger.
class DeletedOutfit extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String id) => state = id;
}

final deletedOutfitProvider = NotifierProvider<DeletedOutfit, String?>(DeletedOutfit.new);

/// Dernière personne bloquée depuis cet appareil : fil, listes et alertes déjà affichés l'oublient aussitôt, même hors ligne (B-089).
class BlockedUser extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String id) { state = null; state = id; }
}

final blockedUserProvider = NotifierProvider<BlockedUser, String?>(BlockedUser.new);

/// Nombre de notifications non lues (badge de la barre du bas).
class Unread extends Notifier<int> {
  @override
  int build() {
    if (ref.watch(accountIdProvider) != null) Future.microtask(refresh);
    return 0;
  }

  Future<void> refresh() async {
    final id = ref.read(accountIdProvider);
    if (id == null) return;
    try {
      final n = await ref.read(apiProvider).unreadCount();
      if (ref.mounted && ref.read(accountIdProvider) == id) state = n;
    } catch (_) {}
  }

  void set(int v) => state = v;
}

final unreadProvider = NotifierProvider<Unread, int>(Unread.new);
