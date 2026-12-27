// Parcours de l'app complète (routeur, session, accueil) avec une API en mémoire.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/app.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/features/profile/profile_screen.dart' show ProfileScreen;
import 'builder_screen_test.dart' show loadFonts;
import 'open_feed.dart';

Map<String, dynamic> _user(String h) => {'id': 'u-$h', 'handle': h, 'displayName': h, 'level': 1, 'rank': 'rookie'};
Map<String, dynamic> _g(String id, String f) => {'id': id, 'name': id, 'category': 'x', 'family': f, 'image': null};

class _Api extends Api {
  _Api() : super(baseUrl: 'http://127.0.0.1:9', store: TokenStore());
  String? account; // compte connecté côté serveur
  bool offline = false, failWrites = false, failNextPage = false;
  bool manyPages = false, noAlerts = false;
  final calls = <String>[];
  final likes = <String, int>{}, liked = <String>{};
  final outfits = <String, String>{'o1': 'enzo', 'o2': 'enzo', 'o3': 'yuki', 'o4': 'neo'}; // id → auteur
  final blocked = <String>['yuki'];
  var titles = <String, String>{'c1': 'Cargo'};
  final inCollection = <String>['o1', 'o2'];

  int count(String c) => calls.where((x) => x == c).length;
  ApiError get _net => ApiError(0, 'NETWORK', 'Serveur injoignable.');
  void _auth() { if (account == null) throw ApiError(401, 'AUTH_REQUIRED', 'Connexion requise'); }
  void _write(String c) { calls.add(c); if (failWrites) throw _net; }

  Outfit _o(String id) => Outfit.fromJson({
        'id': id, 'rootId': id, 'lineageCode': 'MT-$id', 'author': _user(outfits[id]!),
        'items': [for (final (i, f) in ['TOP', 'BOTTOM', 'FOOTWEAR'].indexed) {'id': '$i', 'garment': _g('$id-g$i', f)}],
        'counters': {'likes': likes[id] ?? 5}, 'publishedAt': '2026-12-20T10:00:00Z',
        'viewer': {'liked': liked.contains(id), 'canMutate': account != null && account != outfits[id]},
      });
  (List<Outfit>, String?) _page(Iterable<String> ids) => ([for (final id in ids) _o(id)], null);

  void login_(String h) { account = h; accessToken = 'a'; refreshToken = 'r'; }
  @override
  Future<void> loadTokens() async { if (account != null) login_(account!); }
  @override
  Future<Me> me() async { if (offline) throw _net; return Me.fromJson({'user': _user(account!)}); }
  @override
  Future<Me> login(String email, String password, {bool cancelDeletion = false}) async {
    if (deletion != null && !cancelDeletion) throw ApiError(403, 'ACCOUNT_PENDING_DELETION', 'x', scheduledFor: deletion);
    deletion = null;
    login_(email);
    return me();
  }
  DateTime? deletion;
  @override
  Future<DateTime> deleteAccount(String password) async {
    if (password != 'mot-de-passe') throw ApiError(403, 'PASSWORD_INCORRECT', 'Mot de passe incorrect.');
    account = null;
    return deletion = DateTime(2027, 1, 24);
  }
  @override
  Future<void> forgotPassword(String email) async { calls.add('forgot.$email'); if (offline) throw _net; }
  @override
  Future<void> resetPassword(String email, String code, String newPassword) async {
    calls.add('reset.$email.$code.$newPassword');
    if (code != 'AB12-CD34') throw ApiError(422, 'RESET_CODE_INVALID', 'Code faux ou expiré.');
  }
  @override
  Future<Me> register({required String email, required String password, required String handle, required String birthDate, required List<String> universes}) async { login_(handle); return me(); }
  @override
  Future<(List<Outfit>, String?)> feed({String? cursor, bool following = false, bool dailyDrop = false}) async {
    calls.add('feed${cursor ?? ''}');
    if (cursor != null && failNextPage) throw _net;
    if (manyPages) return cursor == null ? (_page(['o1', 'o2']).$1, 'p2') : _page(['o3']);
    return _page(outfits.keys);
  }
  @override
  Future<Outfit> outfit(String id) async { calls.add('outfit.$id'); return _o(id); }
  @override
  Future<void> setLike(String id, bool on) async { on ? liked.add(id) : liked.remove(id); likes[id] = (likes[id] ?? 5) + (on ? 1 : -1); }
  @override
  Future<Lineage> lineage(String id, {String? cursor}) async {
    calls.add('lineage.$id');
    if (id == 'absent') throw ApiError(404, 'OUTFIT_NOT_FOUND', 'Tenue introuvable');
    return Lineage.fromJson({
      'lineageCode': 'MT-$id', 'ancestors': [], 'descendants': {'nodes': [], 'page': {}},
      'focus': {
        'id': id, 'generation': 0, 'status': 'published', 'visibility': 'followers', 'author': _user(outfits[id]!),
        'pieces': [for (final (i, f) in ['TOP', 'BOTTOM', 'FOOTWEAR'].indexed) {'garment': _g('$id-g$i', f)}],
      },
    });
  }
  @override
  Future<Map<String, dynamic>> reactions(String id) async =>
      {'total': 3, 'tags': [{'slug': 'piece-forte', 'count': 2}, {'slug': 'audace', 'count': 1}], 'mine': []};
  @override
  Future<void> deleteOutfit(String id) async { _write('delete.$id'); outfits.remove(id); }
  @override
  Future<List<Garment>> catalog() async { if (offline) throw _net; return []; }
  @override
  Future<(List<Outfit>, String?)> myOutfits({String? cursor}) async { _auth(); return _page(outfits.keys.where((k) => outfits[k] == account)); }
  @override
  Future<(List<Outfit>, String?)> userOutfits(String userId, {String? cursor}) async => _page(outfits.keys.where((k) => 'u-${outfits[k]}' == userId));
  @override
  Future<PublicProfile> profile(String id) async => PublicProfile.fromJson({'user': _user(id.substring(2)), 'stats': {'followers': 1234, 'following': 5678}});
  @override
  Future<List<UserSummary>> followRequests() async { _auth(); return [UserSummary.fromJson(_user('demandeur'))]; }
  @override
  Future<void> answerFollowRequest(String userId, bool accept) async => _write('answer.$accept');
  @override
  Future<(List<AppNotification>, String?)> notifications({String? cursor}) async {
    calls.add('notifications${cursor ?? ''}');
    _auth();
    if (noAlerts) return (<AppNotification>[], null);
    AppNotification n(int i) => AppNotification.fromJson({'id': '$account$i', 'type': 'new_follower', 'actors': [_user('fan$i.$account')], 'createdAt': '2026-12-20T10:00:00Z', 'read': false});
    return cursor == null ? ([for (var i = 0; i < 30; i++) n(i)], 'n2') : ([for (var i = 29; i < 35; i++) n(i)], null);
  }
  @override
  Future<int> unreadCount() async => 0;
  @override
  Future<void> markRead([List<String>? ids, DateTime? upTo]) async => _write('markRead');
  @override
  Future<Map<String, dynamic>> currentDrop() async => {
        'id': 'd', 'date': '2026-12-24', 'status': 'live', 'serverNow': '2026-12-24T19:00:00Z', 'endsAt': '2026-12-25T17:30:00Z',
        'rootOutfit': {'id': 'o3', 'rootId': 'o3', 'publishedAt': '2026-12-24T18:00:00Z', 'items': []},
        'imposedGarment': _g('Cargo beige', 'BOTTOM'), 'participantsCount': 3, 'myParticipationOutfitId': account == 'neo' ? 'o4' : null,
      };
  @override
  Future<List<UserSummary>> blocks() async => [for (final b in blocked) UserSummary.fromJson(_user(b))];
  @override
  Future<void> setBlock(String userId, bool on) async { _write('block.$on'); on ? blocked.add(userId.substring(2)) : blocked.remove(userId.substring(2)); }
  @override
  Future<List<CollectionInfo>> collections() async =>
      [for (final e in titles.entries) CollectionInfo(id: e.key, title: e.value, itemsCount: inCollection.length, isPublic: false)];
  @override
  Future<(List<Outfit>, String?)> collectionOutfits(String id, {String? cursor}) async => _page(inCollection);
  @override
  Future<CollectionInfo> renameCollection(String id, String title) async { _write('rename'); titles[id] = title; return (await collections()).first; }
  @override
  Future<void> deleteCollection(String id) async { _write('deleteCollection'); titles.remove(id); }
  @override
  Future<void> removeFromCollection(String c, String o) async { _write('remove.$o'); inCollection.remove(o); }
}

const _a56 = Size(411, 891);

Future<_Api> _boot(WidgetTester t, _Api api, {Size size = _a56, double text = 1}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(ProviderScope(retry: networkRetry, overrides: [apiProvider.overrideWithValue(api)], child: const MutationApp()));
  await _settle(t);
  return api;
}

Future<void> _settle(WidgetTester t) async { for (var i = 0; i < 8; i++) { await t.pump(const Duration(milliseconds: 200)); } }
Finder _k(String k) => find.byKey(Key(k));
Future<void> _tap(WidgetTester t, String k) async {
  // Déjà touchable : ne rien faire défiler (dans le fil, cela changerait de tenue).
  if (_k(k).hitTestable().evaluate().isEmpty) await t.ensureVisible(_k(k).last);
  await t.pump();
  await t.tap(_k(k).last);
  await _settle(t);
}
Future<void> _end(WidgetTester t) async { await t.pumpWidget(const SizedBox()); await t.pump(const Duration(minutes: 2)); }
Future<void> _registerForm(WidgetTester t, String handle) async {
  await t.enterText(_k('register.email'), '$handle@test.invalid');
  await t.enterText(_k('register.handle'), handle);
  await t.enterText(_k('register.password'), 'mot-de-passe');
  await t.enterText(_k('register.birth'), '2000-01-01');
  await _tap(t, 'register.universe.skate');
  await t.scrollUntilVisible(_k('register.terms'), 120, scrollable: find.byType(Scrollable).first);
  await _tap(t, 'register.terms');
  await _tap(t, 'register.submit');
}
ProviderContainer _container(WidgetTester t) => ProviderScope.containerOf(t.element(find.byType(MutationApp)));

void main() {
  setUpAll(loadFonts);

  testWidgets('Premier jour : profil et alertes vides mènent quelque part', (t) async {
    final api = _Api()..login_('nouveau')..noAlerts = true;
    await _boot(t, api);
    await _tap(t, 'nav.2');
    await t.scrollUntilVisible(_k('profile.outfit.empty'), 200, scrollable: find.descendant(of: find.byType(ProfileScreen), matching: find.byType(Scrollable)).first);
    await _tap(t, 'profile.outfit.empty');
    expect(t.widget<IndexedStack>(find.byType(IndexedStack).first).index, 1, reason: 'CRÉER ouvert');
    await _tap(t, 'nav.3');
    await _tap(t, 'notif.feed');
    expect(t.widget<IndexedStack>(find.byType(IndexedStack).first).index, 0, reason: 'FIL ouvert');
    await _end(t);
  });

  testWidgets('Invité → MUTER → inscription → mutation de la même tenue, puis fil relu pour ce compte', (t) async {
    final api = await _boot(t, _Api());
    await _tap(t, 'welcome.explore');
    await openFeed(t);
    await _tap(t, 'feed.mutate.o1');
    await _registerForm(t, 'neo');
    expect(find.text('Garde une pièce'), findsOneWidget);
    expect(_k('keep.o1-g0'), findsOneWidget);
    expect(api.count('feed'), 2);
    _container(t).read(routerProvider).pop();
    await _settle(t);
    await openFeed(t);
    expect(_k('feed.mutate.o1'), findsOneWidget);
    await _tap(t, 'nav.3');
    expect(find.textContaining('@fan0.neo'), findsOneWidget);
    await _end(t);
  });

  testWidgets('Invité → MUTER → « J\'ai déjà un compte » → connexion → même tenue', (t) async {
    await _boot(t, _Api());
    await _tap(t, 'welcome.explore');
    await openFeed(t);
    await _tap(t, 'feed.mutate.o1');
    await _tap(t, 'register.login');
    await t.enterText(_k('login.email'), 'neo');
    await t.enterText(_k('login.password'), 'mot-de-passe');
    await _tap(t, 'login.submit');
    expect(_k('keep.o1-g0'), findsOneWidget);
    await _end(t);
  });

  testWidgets('L\'auteur qui se connecte depuis MUTER arrive sur sa lignée, pas dans une mutation refusée', (t) async {
    await _boot(t, _Api());
    await _tap(t, 'welcome.explore');
    await openFeed(t);
    await _tap(t, 'feed.mutate.o1');
    await _tap(t, 'register.login');
    await t.enterText(_k('login.email'), 'enzo');
    await t.enterText(_k('login.password'), 'mot-de-passe');
    await _tap(t, 'login.submit');
    expect(_k('lineage.code'), findsOneWidget);
    await _end(t);
  });

  testWidgets('Inscription depuis l\'accueil : arrive sur le fil', (t) async {
    await _boot(t, _Api());
    await _tap(t, 'welcome.register');
    await _registerForm(t, 'neo');
    await openFeed(t);
    expect(_k('feed.mutate.o1'), findsOneWidget);
    expect(_k('register.email'), findsNothing);
    await _end(t);
  });

  testWidgets('Session perdue : accueil avec explication, plus rien de l\'ancien compte', (t) async {
    final api = await _boot(t, _Api()..account = 'luca');
    await _tap(t, 'nav.3');
    expect(find.textContaining('.luca'), findsWidgets);
    api.account = null;
    await api.clearTokens();
    api.onSessionLost!();
    await _settle(t);
    expect(_k('welcome.expired'), findsOneWidget);
    expect(find.textContaining('.luca', skipOffstage: false), findsNothing);
    await _tap(t, 'welcome.login');
    await t.enterText(_k('login.email'), 'neo');
    await t.enterText(_k('login.password'), 'mot-de-passe');
    await _tap(t, 'login.submit');
    await _tap(t, 'nav.3');
    expect(find.textContaining('.neo'), findsWidgets);
    expect(find.textContaining('.luca', skipOffstage: false), findsNothing);
    expect(_container(t).read(sessionExpiredProvider), isFalse);
    await _end(t);
  });

  testWidgets('Démarrage sans réseau : hors ligne mais connecté, reprise automatique', (t) async {
    final api = await _boot(t, _Api()..account = 'luca'..offline = true);
    expect(_k('offline.title'), findsOneWidget);
    expect(_k('welcome.login'), findsNothing);
    await _tap(t, 'offline.retry');
    expect(_k('offline.title'), findsOneWidget);
    expect((api.accessToken, api.refreshToken), ('a', 'r'));
    api.offline = false;
    await t.pump(const Duration(seconds: 15));
    await _settle(t);
    await openFeed(t);
    expect(_k('feed.mutate.o1'), findsOneWidget);
    expect(_container(t).read(accountIdProvider), 'u-luca');
    await _end(t);
  });

  testWidgets('Mot de passe oublié : e-mail, mauvais code, bon code, connexion et écran demandé', (t) async {
    final api = await _boot(t, _Api());
    await _tap(t, 'welcome.explore');
    await openFeed(t);
    await _tap(t, 'feed.mutate.o1');
    await _tap(t, 'register.login');
    await t.enterText(_k('login.email'), 'neo@test.invalid');
    await _tap(t, 'login.forgot');
    expect(t.widget<TextField>(_k('forgot.email')).controller!.text, 'neo@test.invalid');
    await t.enterText(_k('forgot.email'), 'neo');
    await _tap(t, 'forgot.send');
    expect(_k('forgot.error'), findsOneWidget);
    expect(_k('forgot.sent'), findsNothing);
    await t.enterText(_k('forgot.email'), 'neo@test.invalid');
    await _tap(t, 'forgot.send');
    expect(_k('forgot.sent'), findsOneWidget);
    expect(api.count('forgot.neo@test.invalid'), 1);
    await t.enterText(_k('forgot.code'), 'ZZZZ-ZZZZ');
    await t.enterText(_k('forgot.password'), 'court');
    await _tap(t, 'forgot.reset');
    expect(find.textContaining('10 caractères minimum'), findsOneWidget);
    await t.enterText(_k('forgot.password'), 'nouveau-mot-de-passe');
    await _tap(t, 'forgot.reset');
    expect(find.text('Code faux ou expiré.'), findsOneWidget);
    await t.enterText(_k('forgot.code'), 'AB12-CD34');
    await _tap(t, 'forgot.reset');
    expect(api.count('reset.neo@test.invalid.AB12-CD34.nouveau-mot-de-passe'), 1);
    expect(_k('keep.o1-g0'), findsOneWidget);
    await _end(t);
  });

  testWidgets('Suppression du compte : mot de passe exigé, date rappelée, rétablissement à la connexion', (t) async {
    final api = await _boot(t, _Api()..account = 'luca');
    await _tap(t, 'nav.2');
    await _tap(t, 'profile.settings');
    await _tap(t, 'settings.delete');
    await _tap(t, 'delete.confirm');
    expect(find.textContaining('Saisis ton mot de passe'), findsOneWidget);
    await t.enterText(_k('delete.password'), 'faux');
    await _tap(t, 'delete.confirm');
    expect(find.text('Mot de passe incorrect.'), findsOneWidget);
    expect(_container(t).read(accountIdProvider), 'u-luca');
    await t.enterText(_k('delete.password'), 'mot-de-passe');
    await _tap(t, 'delete.confirm');
    expect(find.textContaining('24 janvier 2027'), findsOneWidget);
    expect((_container(t).read(accountIdProvider), api.accessToken, api.refreshToken), (null, null, null));
    await _tap(t, 'welcome.login');
    await t.enterText(_k('login.email'), 'luca');
    await t.enterText(_k('login.password'), 'mot-de-passe');
    await _tap(t, 'login.submit');
    await _tap(t, 'restore.no');
    expect(_container(t).read(accountIdProvider), isNull);
    await _tap(t, 'login.submit');
    await _tap(t, 'restore.yes');
    expect(_container(t).read(accountIdProvider), 'u-luca');
    expect(_container(t).read(deletionDateProvider), isNull);
    await _end(t);
  });

  testWidgets('Lignée absente : message en moins d\'une seconde, un seul appel', (t) async {
    final api = await _boot(t, _Api()..account = 'luca');
    _container(t).read(routerProvider).push('/lineage/absent');
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Lignée indisponible · Réessayer'), findsOneWidget);
    expect(api.count('lineage.absent'), 1);
    await _end(t);
  });

  testWidgets('Likes justes après rechargement ; annuler une mutation garde la place dans le fil', (t) async {
    final api = await _boot(t, _Api()..account = 'luca');
    String likes(String id) => t.widget<Text>(find.descendant(of: _k('feed.like.$id'), matching: find.byType(Text))).data!;
    await openFeed(t);
    await _tap(t, 'feed.like.o1');
    expect(likes('o1'), '6');
    _container(t).read(feedVersionProvider.notifier).bump();
    await _settle(t);
    expect(likes('o1'), '6');
    await t.fling(_k('feed.pager'), const Offset(0, -500), 2000);
    await _settle(t);
    final feeds = api.count('feed');
    await _tap(t, 'feed.mutate.o2');
    api.likes['o2'] = 9;
    await t.tap(find.byType(BackButton).last);
    await _settle(t);
    expect(likes('o2'), '9');
    expect(api.count('feed'), feeds);
    // Une publication recharge le fil et remonte en tête.
    _container(t).read(feedVersionProvider.notifier).bump();
    await _settle(t);
    expect(_k('feed.mutate.o1'), findsOneWidget);
    await _end(t);
  });

  testWidgets('Retour Android : revient au fil depuis chaque onglet avant de quitter', (t) async {
    await _boot(t, _Api()..account = 'luca');
    for (final tab in ['nav.1', 'nav.2', 'nav.3']) {
      await _tap(t, tab);
      expect(_k('home.title').hitTestable(), findsNothing);
      await t.binding.handlePopRoute();
      await _settle(t);
      expect(_k('home.title').hitTestable(), findsOneWidget, reason: tab);
    }
    await _end(t);
  });

  testWidgets('Page suivante du fil en échec : visible et relançable', (t) async {
    final api = await _boot(t, _Api()..account = 'luca'..manyPages = true..failNextPage = true);
    await openFeed(t);
    for (var i = 0; i < 2; i++) { await t.fling(_k('feed.pager'), const Offset(0, -500), 2000); await _settle(t); }
    expect(_k('feed.retry'), findsOneWidget);
    api.failNextPage = false;
    await _tap(t, 'feed.retry');
    expect(_k('feed.mutate.o3'), findsOneWidget);
    await _end(t);
  });

  testWidgets('Alertes : 31e accessible sans doublon ; « TOUT LIRE » en échec est annoncé', (t) async {
    final api = await _boot(t, _Api()..account = 'luca');
    await _tap(t, 'nav.3');
    api.failWrites = true;
    await _tap(t, 'notif.readAll');
    expect(find.text('Serveur injoignable.'), findsOneWidget);
    expect(_k('notif.readAll'), findsOneWidget);
    await t.scrollUntilVisible(find.textContaining('@fan34.luca'), 300, scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).last);
    expect(find.textContaining('@fan29.luca'), findsOneWidget);
    // Une relecture en arrière-plan ne fait pas perdre les pages déjà lues.
    _container(t).read(unreadProvider.notifier).set(3);
    await _settle(t);
    expect(find.textContaining('@fan34.luca'), findsOneWidget);
    await _end(t);
  });

  testWidgets('Collections : ouvrir, retirer une tenue, renommer, supprimer', (t) async {
    final api = await _boot(t, _Api()..account = 'luca');
    await _tap(t, 'nav.2');
    await _tap(t, 'profile.collections');
    await _tap(t, 'collections.item.c1');
    expect(_k('collection.outfit.o1'), findsOneWidget);
    await _tap(t, 'collection.outfit.remove.o1');
    expect(_k('collection.outfit.o1'), findsNothing);
    expect(_k('collection.outfit.o2'), findsOneWidget);
    await _tap(t, 'collection.menu');
    await _tap(t, 'collection.rename');
    await t.enterText(_k('collection.title'), 'Baggy');
    await _tap(t, 'collection.title.ok');
    expect(t.widget<Text>(_k('collection.heading')).data, 'Baggy');
    await _tap(t, 'collection.menu');
    await _tap(t, 'collection.delete');
    await _tap(t, 'collection.delete.confirm');
    expect(find.textContaining('Aucune collection'), findsOneWidget);
    expect(api.calls, containsAllInOrder(['remove.o1', 'rename', 'deleteCollection']));
    await _end(t);
  });

  testWidgets('Comptes bloqués : débloquer depuis le profil', (t) async {
    final api = await _boot(t, _Api()..account = 'luca');
    await _tap(t, 'nav.2');
    await _tap(t, 'profile.settings');
    await _tap(t, 'profile.blocked');
    await _tap(t, 'blocked.unblock.u-yuki');
    expect(api.blocked, isEmpty);
    expect(find.text('Tu n\'as bloqué personne.'), findsOneWidget);
    await _end(t);
  });

  testWidgets('Demande d\'abonnement : un échec est annoncé', (t) async {
    await _boot(t, _Api()..account = 'luca'..failWrites = true);
    await _tap(t, 'nav.2');
    await _tap(t, 'request.accept.u-demandeur');
    expect(find.text('Serveur injoignable.'), findsOneWidget);
    await _end(t);
  });

  testWidgets('Fiche d\'arbre du créateur (tenue réservée aux abonnés) : synthèse des réactions, puis suppression', (t) async {
    final api = await _boot(t, _Api()..account = 'enzo');
    await openFeed(t);
    await _tap(t, 'feed.dna.o1');
    await _tap(t, 'node.o1');
    expect(find.text('3 personnes ont réagi · anonyme'), findsOneWidget);
    expect(find.text('Pièce forte ×2'), findsOneWidget);
    await _tap(t, 'sheet.delete');
    expect(api.count('delete.o1'), 0);
    await _tap(t, 'delete.confirm');
    expect(api.count('delete.o1'), 1);
    expect(find.text('Tenue supprimée.'), findsOneWidget);
    expect(_k('lineage.code'), findsNothing);
    expect(_k('feed.mutate.o1'), findsNothing);
    expect(_k('feed.mutate.o2'), findsOneWidget);
    await _end(t);
  });

  testWidgets('Supprimer depuis le fil : seulement ma tenue, échec annoncé', (t) async {
    final api = await _boot(t, _Api()..account = 'enzo'..failWrites = true);
    await openFeed(t);
    await _tap(t, 'feed.more.o1');
    await _tap(t, 'action.delete');
    await _tap(t, 'delete.confirm');
    expect(find.text('Serveur injoignable.'), findsOneWidget);
    expect(_k('feed.mutate.o1'), findsOneWidget);
    api.failWrites = false;
    await _tap(t, 'feed.more.o1');
    await _tap(t, 'action.delete');
    await _tap(t, 'delete.confirm');
    expect(_k('feed.mutate.o1'), findsNothing);
    await _end(t);
    final other = await _boot(t, _Api()..account = 'luca');
    await openFeed(t);
    await _tap(t, 'feed.more.o1');
    expect(_k('action.delete'), findsNothing);
    expect(other.count('delete.o1'), 0);
    await _end(t);
  });

  testWidgets('Fiche d\'arbre : pseudo vers le profil ; invité vers l\'inscription', (t) async {
    await _boot(t, _Api());
    await _tap(t, 'welcome.explore');
    await openFeed(t);
    await _tap(t, 'feed.dna.o1');
    await _tap(t, 'node.o1');
    expect(_k('sheet.reactions'), findsNothing);
    expect(t.getSize(_k('sheet.author')).height, greaterThanOrEqualTo(48));
    await _tap(t, 'sheet.author');
    expect(_k('user.handle'), findsOneWidget);
    await t.tap(find.byType(BackButton).last);
    await _settle(t);
    await _tap(t, 'node.o1');
    await _tap(t, 'sheet.mutate');
    await _registerForm(t, 'neo');
    expect(_k('keep.o1-g0'), findsOneWidget);
    await _end(t);
  });

  testWidgets('Entrée du Drop : pièce du jour, temps restant, état joué', (t) async {
    await _boot(t, _Api()..account = 'luca');
    await _tap(t, 'feed.mode.0');
    expect(find.text('Drop · 22 h'), findsOneWidget);
    expect(find.descendant(of: _k('feed.drop'), matching: find.text('Cargo beige')), findsOneWidget);
    await _end(t);
    await _boot(t, _Api()..account = 'neo');
    await _tap(t, 'feed.mode.0');
    expect(find.text('Drop · joué ✓'), findsOneWidget);
    await _tap(t, 'feed.drop');
    expect(_k('drop.mine'), findsOneWidget);
    await _end(t);
  });

  for (final (size, text) in [(const Size(360, 640), 1.0), (const Size(360, 640), 1.3), (const Size(320, 568), 1.0), (const Size(412, 892), 2.0)]) {
    testWidgets('${size.width.toInt()}×${size.height.toInt()} police ×$text : accueil, fil, profil et écrans nouveaux sans débordement', (t) async {
      final api = await _boot(t, _Api(), size: size, text: text);
      await _tap(t, 'welcome.register');
      expect(_k('register.email'), findsOneWidget);
      await t.tap(find.byType(BackButton).last);
      await _settle(t);
      await _tap(t, 'welcome.login');
      await _tap(t, 'login.forgot');
      await t.enterText(_k('forgot.email'), 'enzo@test.invalid');
      await _tap(t, 'forgot.send');
      expect(t.takeException(), isNull, reason: 'mot de passe oublié');
      await t.tap(find.byType(BackButton).last);
      await _settle(t);
      await t.enterText(_k('login.email'), 'enzo');
      await t.enterText(_k('login.password'), 'mot-de-passe');
      await _tap(t, 'login.submit');
      expect(t.takeException(), isNull, reason: 'fil');
      await openFeed(t);
      expect(t.takeException(), isNull, reason: 'fil en plein écran');
      if (text == 1 && size.height >= 640) {
        final like = t.getRect(_k('feed.like.o1')), tabs = t.getRect(_k('feed.drop'));
        expect(like.top, greaterThanOrEqualTo(tabs.bottom), reason: 'cœur coupé en haut du fil');
      }
      final builderErrors = t.takeException(); // le studio est vérifié dans ses propres tests
      expect(builderErrors, isNull);
      final router = _container(t).read(routerProvider);
      await _tap(t, 'nav.2');
      expect(t.takeException(), isNull, reason: 'profil');
      for (final r in ['/collections', '/collections/c1', '/blocked', '/saves', '/account/delete']) {
        router.push(r);
        await _settle(t);
        expect(t.takeException(), isNull, reason: r);
        router.pop();
        await _settle(t);
      }
      await _tap(t, 'nav.0');
      await _tap(t, 'feed.more.o1');
      expect(t.takeException(), isNull, reason: 'actions');
      expect(api.account, 'enzo');
      await _end(t);
    });
  }
}
