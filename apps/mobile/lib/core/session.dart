import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'config.dart';
import 'models.dart';

final tokenStoreProvider = Provider<TokenStore>((ref) => TokenStore());

final apiProvider = Provider<Api>((ref) => Api(baseUrl: kDefaultApiBaseUrl, store: ref.watch(tokenStoreProvider)));

/// Session courante : null = invité. `restore()` relit les jetons et l'adresse du serveur au démarrage.
class SessionNotifier extends AsyncNotifier<Me?> {
  Api get _api => ref.read(apiProvider);

  @override
  Future<Me?> build() async {
    final base = await _api.store.read('baseUrl');
    if (base != null && base.isNotEmpty) _api.baseUrl = base;
    await _api.loadTokens();
    _api.onSessionLost = () => state = const AsyncData(null);
    if (_api.accessToken == null) return null;
    try {
      return await _api.me();
    } catch (_) {
      return null;
    }
  }

  Future<void> login(String email, String password) async {
    state = AsyncData(await _api.login(email, password));
  }

  Future<void> register({required String email, required String password, required String handle, required String birthDate, required List<String> universes}) async {
    state = AsyncData(await _api.register(email: email, password: password, handle: handle, birthDate: birthDate, universes: universes));
  }

  Future<void> refreshMe() async {
    try {
      state = AsyncData(await _api.me());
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

final sessionProvider = AsyncNotifierProvider<SessionNotifier, Me?>(SessionNotifier.new);

final catalogProvider = FutureProvider<List<Garment>>((ref) => ref.read(apiProvider).catalog());

/// Incrémenté à chaque publication : le fil se recharge (B-022).
class FeedVersion extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

final feedVersionProvider = NotifierProvider<FeedVersion, int>(FeedVersion.new);

/// Nombre de notifications non lues (badge de la barre du bas).
class Unread extends Notifier<int> {
  @override
  int build() {
    final me = ref.watch(sessionProvider).value;
    if (me != null) Future.microtask(refresh);
    return 0;
  }

  Future<void> refresh() async {
    if (ref.read(sessionProvider).value == null) return;
    try {
      state = await ref.read(apiProvider).unreadCount();
    } catch (_) {}
  }

  void set(int v) => state = v;
}

final unreadProvider = NotifierProvider<Unread, int>(Unread.new);
