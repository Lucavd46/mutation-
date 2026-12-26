// Lot 02 : premier essai guidé depuis le fil, dans l'application complète (routeur, session) avec une API en mémoire.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/app.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/core/session.dart';
import 'builder_screen_test.dart' show loadFonts;

Map<String, dynamic> _user(String h) => {'id': 'u-$h', 'handle': h, 'displayName': h, 'level': 1, 'rank': 'rookie'};
Map<String, dynamic> _g(String id, String f, {bool import = false, bool withdrawn = false}) =>
    {'id': id, 'name': id, 'category': 'x', 'family': f, 'image': null, 'isPrivate': import, 'isWithdrawn': withdrawn};

class FirstTryApi extends Api {
  FirstTryApi() : super(baseUrl: 'http://127.0.0.1:9', store: TokenStore());
  String? account;
  int mutations = 0;
  String visibility = 'public';
  bool jeanWithdrawn = false, closed = false, looks = false;
  String? mine, imposed;
  ApiError? refuse;
  final sent = <(String, String, String?)>[];
  List<Placement> lastItems = const [];
  final parent = <Map<String, dynamic>>[
    {'garment': _g('tee', 'TOP'), 'transform': {'x': .5, 'y': .2, 'scale': 1.2, 'rotation': 0, 'z': 1}},
    {'garment': _g('jean', 'BOTTOM'), 'transform': {'x': .42, 'y': .55, 'scale': 1.1, 'rotation': 15, 'z': 0}},
    {'garment': _g('runner', 'FOOTWEAR'), 'transform': {'x': .5, 'y': .88, 'scale': .6, 'rotation': 0, 'z': 2}},
    {'garment': _g('cap', 'ACCESSORY'), 'transform': {'x': .85, 'y': .5, 'scale': .4, 'rotation': 0, 'z': 3}},
  ];

  Map<String, dynamic> _json(String id, {int gen = 0}) => {
        'id': id, 'rootId': 'o1', 'lineageCode': 'MT-AAAA', 'author': _user(gen == 0 ? 'enzo' : account ?? 'x'), 'generation': gen, 'visibility': visibility,
        'canvas': {'template': 'flatLay'},
        'items': [for (final (i, p) in parent.indexed) {'id': '$i', ...p, if (p['garment']['id'] == 'jean' && jeanWithdrawn) 'garment': _g('jean', 'BOTTOM', import: true, withdrawn: true)}],
        'counters': {}, 'publishedAt': '2026-12-20T10:00:00Z', 'mutationsEnabled': !closed,
        'viewer': {'canMutate': account != null && mine == null && !closed, 'myMutationId': mine,
          'cannotMutateReason': account == null ? 'not_authenticated' : mine != null ? 'own_limit_reached' : closed ? 'disabled_by_author' : null},
      };
  void login_(String h) { account = h; accessToken = 'a'; refreshToken = 'r'; }
  @override
  Future<void> loadTokens() async { if (account != null) login_(account!); }
  @override
  Future<Me> me() async => Me.fromJson({'user': _user(account!), 'stats': {'mutations': mutations}});
  @override
  Future<Me> login(String email, String password, {bool cancelDeletion = false}) async { login_(email); return me(); }
  @override
  Future<(List<Outfit>, String?)> feed({String? cursor, bool following = false, bool dailyDrop = false}) async => ([Outfit.fromJson(_json('o1'))], null);
  @override
  Future<Outfit> outfit(String id) async { reads++; if (gone) throw ApiError(404, 'OUTFIT_NOT_FOUND', 'Tenue introuvable'); return Outfit.fromJson(_json(id)); }
  int reads = 0;
  bool gone = false, exploreFails = false;
  final explored = <String>[];
  @override
  Future<RelayPage> relays(Family family, {String? cursor}) async {
    if (exploreFails) throw ApiError(0, 'NETWORK', 'Serveur injoignable.');
    explored.add('${family.name} ${cursor ?? ''}');
    final g = parent.map((p) => p['garment'] as Map).where((g) => familyOf(g['family'] as String) == family).firstOrNull;
    return (cards: [if (g != null) (outfit: Outfit.fromJson(_json('o1')), garmentId: g['id'] as String)], nextCursor: null, alternatives: [if (g == null) Family.bottom]);
  }
  @override
  Future<Map<String, dynamic>> currentDrop() async => imposed == null ? throw ApiError(404, 'x', 'x')
      : {'id': 'drop', 'status': 'live', 'rootOutfit': _json('o1'), 'imposedGarment': _g(imposed!, 'FOOTWEAR')};
  @override
  Future<List<Garment>> catalog() async => looks ? [
    for (final c in ['noir', 'blanc', 'bleu', 'gris']) for (final (f, n) in [('TOP', 'haut'), ('BOTTOM', 'bas'), ('FOOTWEAR', 'pied')])
      Garment.fromJson({..._g('$n-$c', f), 'colors': [c], 'universes': [c == 'noir' || c == 'bleu' ? 'opium' : 'skate']}),
    Garment.fromJson(_g('tee', 'TOP')),
  ] : [for (final (id, f) in [('hood', 'TOP'), ('cargo', 'BOTTOM'), ('boots', 'FOOTWEAR'), ('tee', 'TOP'), ('sweat', 'TOP')]) Garment.fromJson(_g(id, f))];
  @override
  Future<List<Draft>> drafts() async => [];
  @override
  Future<Draft> saveDraft({String? id, String? parentOutfitId, required Map<String, dynamic> payload}) async => Draft(id: id ?? 'd', parentOutfitId: parentOutfitId, payload: payload, updatedAt: DateTime(2026));
  @override
  Future<void> deleteDraft(String id) async {}
  @override
  Future<int> unreadCount() async => 0;
  @override
  Future<(List<AppNotification>, String?)> notifications({String? cursor}) async => (<AppNotification>[], null);
  @override
  Future<Map<String, dynamic>> progress() async => {};
  @override
  Future<Outfit> mutate({required String parentId, required List<Placement> items, required String inheritedGarmentId, String? caption, Map<String, dynamic>? canvas, String? dailyDropId, String? idempotencyKey}) async {
    sent.add((parentId, inheritedGarmentId, idempotencyKey));
    lastItems = items;
    if (refuse != null) throw refuse!;
    mutations = 1;
    mine = 'enfant';
    return Outfit.fromJson(_json('enfant', gen: 1));
  }
  @override
  Future<Lineage> lineage(String id, {String? cursor}) async {
    Map<String, dynamic> n(String id, int gen, String? p) => {'id': id, 'parentId': p, 'generation': gen, 'status': 'published', 'author': _user('x'), 'pieces': parent};
    return Lineage.fromJson({'lineageCode': 'MT-AAAA', 'ancestors': id == 'o1' ? [] : [n('o1', 0, null)], 'focus': n(id, id == 'o1' ? 0 : 1, id == 'o1' ? null : 'o1'),
      'descendants': {'nodes': id == 'o1' && mine != null ? [n(mine!, 1, 'o1')] : [], 'page': {}}});
  }
}

Finder k(String s) => find.byKey(Key(s));
Future<void> settle(WidgetTester t) async { for (var i = 0; i < 8; i++) { await t.pump(const Duration(milliseconds: 200)); } }
Future<void> tap(WidgetTester t, String key) async {
  if (k(key).hitTestable().evaluate().isEmpty) await t.ensureVisible(k(key).last);
  await t.pump();
  await t.tap(k(key).last);
  await settle(t);
}
Future<void> end(WidgetTester t) async { await t.pumpWidget(const SizedBox()); await t.pump(const Duration(minutes: 2)); }

Future<FirstTryApi> boot(WidgetTester t, {String? me, void Function(FirstTryApi)? setup, Size size = const Size(360, 640), double text = 1}) async {
  t.view.physicalSize = size; t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset); addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  final api = FirstTryApi();
  if (me != null) api.login_(me);
  setup?.call(api);
  await t.pumpWidget(ProviderScope(retry: networkRetry, overrides: [apiProvider.overrideWithValue(api)], child: const MutationApp()));
  await settle(t);
  if (me == null) await tap(t, 'welcome.explore');
  return api;
}

Future<void> compose(WidgetTester t) async {
  await tap(t, 'garment.hood');
  await tap(t, 'tab.footwear');
  await tap(t, 'garment.boots');
}

void main() {
  setUpAll(loadFonts);

  for (final (size, text) in [(const Size(360, 616), 1.0), (const Size(360, 640), 1.3), (const Size(411, 891), 1.0)]) {
    testWidgets('Invité → aide → pièce → connexion → même pièce → avant/après → publié une fois → arbre · ${size.width}×${size.height} ×$text', (t) async {
      final api = await boot(t, size: size, text: text);
      expect(find.textContaining('Garde une pièce. Change le reste.', findRichText: true), findsOneWidget);
      await tap(t, 'feed.guide');
      await tap(t, 'keep.jean');
      expect(find.textContaining('un haut', findRichText: true), findsWidgets);
      expect(find.textContaining('des chaussures', findRichText: true), findsWidgets);
      await tap(t, 'try.compose');
      expect(api.sent, isEmpty);
      await tap(t, 'register.login');
      await t.enterText(k('login.email'), 'neo');
      await t.enterText(k('login.password'), 'mot-de-passe');
      await tap(t, 'login.submit');
      expect(find.text('MUTATION · 2/2 COMPOSER'), findsOneWidget);
      expect(k('canvas.jean'), findsOneWidget);
      await compose(t);
      await tap(t, 'builder.preview');
      expect(k('compare.before'), findsOneWidget);
      expect(k('compare.after'), findsOneWidget);
      expect(api.sent, isEmpty, reason: 'rien n\'est publié avant l\'accord');
      await tap(t, 'compare.publish');
      expect([for (final s in api.sent) (s.$1, s.$2)], [('o1', 'jean')]);
      expect(k('node.enfant'), findsOneWidget);
      expect(k('node.o1'), findsOneWidget, reason: 'la tenue d\'origine reste à portée');
      _container(t).read(routerProvider).pop();
      await settle(t);
      expect(k('feed.guide'), findsNothing, reason: 'l\'aide s\'efface après la première mutation');
      await end(t);
    });
  }

  testWidgets('Choix dans la vraie disposition : toucher la pièce sur la tenue ; accessoire et photo retirée expliqués', (t) async {
    await boot(t, me: 'neo', setup: (a) => a.jeanWithdrawn = true);
    await tap(t, 'feed.guide');
    expect(k('keepzone.tee'), findsOneWidget);
    expect(k('keepzone.cap'), findsNothing);
    expect(k('keepzone.jean'), findsNothing);
    expect(find.textContaining('ne se transmet pas'), findsOneWidget);
    expect(find.textContaining('Photo retirée'), findsOneWidget);
    expect(k('keep.jean'), findsNothing);
    await tap(t, 'keepzone.tee');
    expect(find.textContaining('un bas', findRichText: true), findsWidgets);
    await end(t);
  });

  testWidgets('Photo importée d\'une tenue réservée aux abonnés : protégée, avec la raison', (t) async {
    await boot(t, me: 'neo', setup: (a) { a.visibility = 'followers'; a.parent[1]['garment'] = _g('jean', 'BOTTOM', import: true); });
    await tap(t, 'feed.guide');
    expect(k('keep.jean'), findsNothing);
    expect(find.textContaining('Photo protégée'), findsOneWidget);
    await end(t);
  });

  testWidgets('Tenue du Drop : la pièce imposée est la seule possible, dite avant la connexion', (t) async {
    await boot(t, setup: (a) => a.imposed = 'runner');
    await tap(t, 'feed.guide');
    expect(k('keep.jean'), findsNothing);
    expect(find.textContaining('Le Drop du jour impose'), findsWidgets);
    await tap(t, 'keep.runner');
    expect(find.textContaining('tout le monde garde runner', findRichText: true), findsOneWidget);
    await end(t);
  });

  testWidgets('La pièce gardée reste où elle était sur la tenue d\'origine', (t) async {
    await boot(t, me: 'neo');
    await tap(t, 'feed.guide');
    await tap(t, 'keep.jean');
    await tap(t, 'try.compose');
    await compose(t);
    final api = _container(t).read(apiProvider) as FirstTryApi;
    await tap(t, 'builder.preview');
    await tap(t, 'compare.publish');
    final jean = api.lastItems.firstWhere((p) => p.garment.id == 'jean');
    expect((jean.x, jean.y, jean.scale, jean.rotation), (.42, .55, 1.1, 15));
    await end(t);
  });

  testWidgets('Pièce devenue indisponible pendant la connexion : expliqué, choix refait', (t) async {
    final api = await boot(t);
    await tap(t, 'feed.guide');
    await tap(t, 'keep.jean');
    await tap(t, 'try.compose');
    await tap(t, 'register.login');
    api.jeanWithdrawn = true;
    await t.enterText(k('login.email'), 'neo');
    await t.enterText(k('login.password'), 'mot-de-passe');
    await tap(t, 'login.submit');
    expect(find.text('MUTATION · 1/2 GARDER'), findsOneWidget);
    expect(find.textContaining('ne peut plus être gardée'), findsOneWidget);
    await end(t);
  });

  testWidgets('Déjà publiée depuis un autre appareil : ouvrir la version existante', (t) async {
    final api = await boot(t, me: 'neo');
    await tap(t, 'feed.guide');
    await tap(t, 'keep.jean');
    await tap(t, 'try.compose');
    await compose(t);
    api..refuse = ApiError(409, 'MUTATION_ALREADY_EXISTS', 'x')..mine = 'enfant';
    await tap(t, 'builder.preview');
    await tap(t, 'compare.publish');
    await tap(t, 'mutation.exists.yes');
    expect(k('node.enfant'), findsOneWidget);
    await end(t);
  });

  testWidgets('Lien vers une tenue déjà mutée : la version existante est proposée tout de suite', (t) async {
    await boot(t, me: 'neo', setup: (a) => a.mine = 'enfant');
    _container(t).read(routerProvider).push('/mutate/o1');
    await settle(t);
    await tap(t, 'parent.mine');
    expect(k('node.enfant'), findsOneWidget);
    await end(t);
  });

  testWidgets('Tenue fermée entre-temps : le brouillon reste, une autre source est proposée, la filiation ne change pas', (t) async {
    final api = await boot(t, me: 'neo');
    await tap(t, 'feed.guide');
    await tap(t, 'keep.jean');
    await tap(t, 'try.compose');
    await compose(t);
    api..refuse = ApiError(403, 'MUTATION_NOT_ALLOWED', 'x')..closed = true;
    await tap(t, 'builder.preview');
    await tap(t, 'compare.publish');
    expect(k('parent.closed.yes'), findsOneWidget);
    await tap(t, 'parent.closed.no');
    expect(k('canvas.hood'), findsOneWidget, reason: 'la composition n\'est pas perdue');
    await tap(t, 'builder.preview');
    await tap(t, 'compare.publish');
    await tap(t, 'parent.closed.yes');
    expect(k('feed.pager'), findsOneWidget);
    expect({for (final s in api.sent) s.$1}, {'o1'});
    await end(t);
  });

  testWidgets('L\'aide se ferme et ne revient pas ; absente pour qui a déjà muté', (t) async {
    await boot(t, me: 'neo');
    await tap(t, 'feed.guide.close');
    expect(k('feed.guide'), findsNothing);
    await end(t);
    await boot(t, me: 'neo', setup: (a) => a.mutations = 2);
    expect(k('feed.guide'), findsNothing);
    await end(t);
  });
}

ProviderContainer _container(WidgetTester t) => ProviderScope.containerOf(t.element(find.byType(MutationApp)));
