// Sprint 4 (D-049) : la vie d'une pièce, ses nouvelles, le Drop en relais. API en mémoire, vrais écrans.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/widgets/ui.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/core/theme.dart';
import 'package:mutation/features/builder/builder_screen.dart';
import 'package:mutation/features/drop/drop_screen.dart';
import 'package:mutation/features/feed/outfit_card.dart';
import 'package:mutation/features/piece/piece_frame.dart';
import 'package:mutation/features/piece/piece_replay.dart';
import 'package:mutation/features/piece/piece_screen.dart';
import 'package:mutation/features/social/social_screens.dart';
import 'package:mutation/widgets/flat_lay.dart';
import 'builder_screen_test.dart' show loadFonts;

Map<String, dynamic> _g(String id, String family, [String? name]) => {'id': id, 'name': name ?? id, 'category': 'x', 'family': family};
Map<String, dynamic> _user(String h) => {'id': 'u-$h', 'handle': h};
final _jean = _g('jean', 'BOTTOM', 'Jean baggy brut');

Map<String, dynamic> _step(int gen, {String status = 'published', int heirs = 1, String? id}) => {
      'id': id ?? 'o$gen', 'parentId': gen == 0 ? null : 'o${gen - 1}', 'generation': gen, 'status': status, 'heirsCount': heirs,
      'author': status == 'published' ? _user('s$gen') : null,
      'pieces': status != 'published' ? [] : [
        {'garment': _jean, 'isInherited': gen > 0, 'originItemId': 'piece'},
        {'garment': _g('top$gen', 'TOP'), 'originItemId': 't$gen'},
        {'garment': _g('shoes$gen', 'FOOTWEAR'), 'originItemId': 's$gen'},
      ],
    };

Map<String, dynamic> _outfit(String id, int gen, String author, {bool mutable = true, List<Map<String, dynamic>>? items}) => {
      'id': id, 'rootId': 'o0', 'generation': gen, 'author': _user(author), 'publishedAt': '2026-12-24T10:00:00Z',
      'items': items ?? [
        {'garment': _g('top', 'TOP'), 'originItemId': 't'},
        {'garment': _jean, 'isInherited': gen > 0, 'survivalStreak': gen, 'originItemId': 'piece'},
        {'garment': _g('shoes', 'FOOTWEAR'), 'originItemId': 's'},
      ],
      'inherited': gen > 0 ? {'fromAuthor': _user('s${gen - 1}')} : null,
      'viewer': {'canMutate': mutable},
    };

class _Session extends SessionNotifier {
  _Session(this.handle);
  final String? handle;
  @override
  Future<Me?> build() async => handle == null ? null : Me.fromJson({'user': _user(handle!)});
}

class _Api extends Api {
  _Api() : super(baseUrl: 'http://127.0.0.1:9', store: TokenStore());
  final calls = <String>[];
  List<Map<String, dynamic>> steps = [_step(0), _step(1, heirs: 3), _step(2, status: 'locked'), _step(3, status: 'ghost'), _step(4)];
  Map<String, dynamic> end = {'canRelay': true, 'reason': null, 'myMutationId': null};
  int pageSize = 30;
  bool gone = false; // la tenue `through` ne porte plus la pièce
  Object? error;

  @override
  Future<PieceLife> piece(String id, {String? through, String? cursor, int limit = 30}) async {
    calls.add('piece through=$through cursor=$cursor');
    if (error != null) throw error!;
    if (gone && through != null) throw ApiError(404, 'OUTFIT_NOT_FOUND', 'Tenue introuvable');
    final from = int.parse(cursor ?? '0');
    final to = (from + pageSize).clamp(0, steps.length);
    final last = steps.last;
    return PieceLife.fromJson({
      'id': id, 'garment': _jean, 'rootId': 'o0',
      'introducedBy': {'outfitId': 'o0', 'generation': 0, 'author': steps.first['author']},
      'stats': {'generations': steps.length, 'stylists': 7, 'wearers': 9, 'branches': 3},
      'steps': {'nodes': steps.sublist(from, to), 'page': {'hasMore': to < steps.length, 'nextCursor': to < steps.length ? '$to' : null}},
      'end': {'outfitId': last['id'], 'garmentId': 'jean', 'originItemId': id, 'generation': last['generation'], 'author': last['author'], ...end},
    });
  }

  @override
  Future<(List<PieceHeir>, String?)> heirs(String id, String outfitId, {String? cursor}) async {
    calls.add('heirs $outfitId $cursor');
    return cursor == null
        ? ([
            (outfitId: 'o2', author: null, generation: 2, reaches: 4),
            (outfitId: 'x', author: UserSummary.fromJson(_user('nadia')), generation: 2, reaches: 2),
          ], 'p2')
        : ([(outfitId: 'y', author: UserSummary.fromJson(_user('omar')), generation: 2, reaches: 2)], null);
  }

  // --- Drop
  int maxGeneration = 4;
  int? visibleEnd; // dernier porteur que ce lecteur peut ouvrir
  String? entry;
  List<DropRelay> dropRelayList = [
    (outfit: Outfit.fromJson(_outfit('o4', 4, 's4')), reason: 'longest'),
    (outfit: Outfit.fromJson(_outfit('w', 1, 'mina')), reason: 'waiting'),
    (outfit: Outfit.fromJson(_outfit('o3', 3, 's3')), reason: 'longest'),
  ];
  Map<String, dynamic>? past;
  Map<String, dynamic> _drop(String id, String status, String now, int max, String? entry) => {
        'id': id, 'date': '2026-12-24', 'title': 'Jean baggy brut', 'status': status, 'serverNow': now, 'endsAt': '2026-12-25T18:00:00Z',
        'rootOutfit': _outfit('o0', 0, 'daily.drop'), 'imposedGarment': _jean, 'imposedPieceId': 'piece', 'participantsCount': 12,
        'myParticipationOutfitId': entry, 'myParticipationGeneration': entry == null ? null : 2,
        'chain': {'generations': max + 1, 'maxGeneration': max, 'stylists': 12, 'endOutfitId': 'o${visibleEnd ?? max}', 'endGeneration': visibleEnd ?? max},
      };
  @override
  Future<Map<String, dynamic>> currentDrop() async => _drop('drop', 'live', '2026-12-25T10:00:00Z', maxGeneration, entry);
  @override
  Future<Map<String, dynamic>> pastDrops({String? cursor, int? limit}) async => {'data': [?past], 'page': {'nextCursor': null}};
  @override
  Future<List<DropRelay>> dropRelays(String dropId) async => dropRelayList;

  @override
  Future<Outfit> outfit(String id) async => Outfit.fromJson(_outfit(id, 4, 's4'));
  @override
  Future<List<Garment>> catalog() async => [Garment.fromJson(_g('top2', 'TOP')), Garment.fromJson(_g('shoes2', 'FOOTWEAR'))];
  @override
  Future<List<Garment>> wardrobe() async => [];
  @override
  Future<List<Draft>> drafts() async => [];

  List<AppNotification> news = [];
  @override
  Future<(List<AppNotification>, String?)> notifications({String? cursor}) async => (news, null);
  @override
  Future<int> unreadCount() async => 1;
  @override
  Future<void> markRead([List<String>? ids, DateTime? upTo]) async {}
}

AppNotification _news({bool record = true, String? handle = 'nadia', int count = 1, String type = 'piece_survival'}) => AppNotification.fromJson({
      'id': 'n', 'type': type, 'read': false, 'groupCount': count, 'createdAt': '2026-12-24T10:00:00Z',
      'actors': [if (handle != null) _user(handle)],
      'data': {'originItemId': 'piece', 'generation': 4, 'record': record, 'garmentName': 'Jean baggy brut', 'lineageOutfitId': 'o4'},
    });

late GoRouter _router;

Future<void> _pump(WidgetTester t, _Api api, String route, {String? me = 'luca', Size size = const Size(411, 891), double text = 1}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  Widget stub(GoRouterState s) => Scaffold(appBar: AppBar(), body: Text('ICI ${s.uri}'));
  _router = GoRouter(initialLocation: route, routes: [
    GoRoute(path: '/piece/:id', builder: (_, s) => PieceScreen(pieceId: s.pathParameters['id']!, through: s.uri.queryParameters['through'])),
    GoRoute(path: '/piece/:id/replay', builder: (_, s) => PieceReplayScreen(
        pieceId: s.pathParameters['id']!, through: s.uri.queryParameters['through'], maxGeneration: int.tryParse(s.uri.queryParameters['max'] ?? ''))),
    GoRoute(path: '/drop', builder: (_, _) => const DropScreen()),
    GoRoute(path: '/alertes', builder: (_, _) => const Scaffold(body: NotificationsScreen())),
    GoRoute(path: '/fil', builder: (_, _) => Scaffold(body: OutfitCard(outfit: Outfit.fromJson(_outfit('o4', 4, 's4'))))),
    GoRoute(path: '/builder', builder: (_, _) => const BuilderScreen(parentId: 'o4', keepId: 'jean')),
    for (final p in ['/mutate/:id', '/lineage/:id', '/register', '/user/:id']) GoRoute(path: p, builder: (_, s) => stub(s)),
  ]);
  await t.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [apiProvider.overrideWithValue(api), sessionProvider.overrideWith(() => _Session(me))],
    child: MaterialApp.router(theme: buildTheme(), routerConfig: _router),
  ));
  await t.pumpAndSettle();
}

Finder _k(String key) => find.byKey(Key(key));
Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_k(key));
  await t.pumpAndSettle();
  await t.tap(_k(key));
  await t.pumpAndSettle();
}

Future<void> _down(WidgetTester t, String key) =>
    t.scrollUntilVisible(_k(key), 200, scrollable: find.descendant(of: _k('piece.scroll'), matching: find.byType(Scrollable)).first);

void main() {
  testWidgets('Vie d\'une pièce : le haut au-dessus de la pièce, les chaussures en dessous, quel que soit l\'ordre reçu', (t) async {
    final json = _step(1);
    json['pieces'] = [
      {'garment': _g('shoes', 'FOOTWEAR'), 'originItemId': 's'},
      {'garment': _g('pants', 'BOTTOM'), 'originItemId': 'p'},
      {'garment': _g('coat', 'OUTERWEAR'), 'originItemId': 'c'},
      {'garment': _g('polo', 'TOP'), 'isInherited': true, 'originItemId': 'piece'},
      {'garment': _g('cap', 'ACCESSORY'), 'originItemId': 'a'},
    ];
    await t.pumpWidget(ProviderScope(
      overrides: [apiProvider.overrideWithValue(_Api())],
      child: MaterialApp(home: Center(child: SizedBox(width: 360, height: 640, child: PieceFrame(
        pieceId: 'piece', garment: Garment.fromJson(_g('polo', 'TOP')), node: LineageNode.fromJson(json))))),
    ));
    double y(String id) => t.getCenter(find.byWidgetPredicate((w) => w is FlatLayPiece && w.piece.garment.id == id)).dy;
    expect(y('coat'), lessThan(y('polo')));
    expect(y('cap'), lessThan(y('polo')));
    expect(y('pants'), greaterThan(y('polo')));
    expect(y('shoes'), greaterThan(y('polo')));
  });

  setUpAll(loadFonts);

  testWidgets('Page Pièce : origine, porteurs dans l’ordre, places masquées sans pseudo, relais avec la pièce déjà gardée', (t) async {
    final api = _Api();
    await _pump(t, api, '/piece/piece?through=o1');
    expect(api.calls, ['piece through=o1 cursor=null']);
    expect(find.text('Introduite par @s0 en G0'), findsOneWidget);
    expect(find.text('5 générations · 7 stylistes · 3 branches'), findsOneWidget);
    await _down(t, 'piece.step.2');
    expect(find.descendant(of: _k('piece.step.2'), matching: find.text('Tenue masquée')), findsOneWidget);
    await _down(t, 'piece.step.3');
    expect(find.descendant(of: _k('piece.step.3'), matching: find.text('Tenue supprimée')), findsWidgets);
    await _down(t, 'piece.step.4');
    expect(find.text('Dernier porteur'), findsOneWidget);
    expect(find.text('Portée en dernier par @s4'), findsOneWidget);
    await _tap(t, 'piece.relay');
    expect(find.text('ICI /mutate/o4?keep=jean'), findsOneWidget);
    // Au retour, la page est relue : la reprise a pu allonger la branche.
    _router.pop();
    await t.pumpAndSettle();
    expect(api.calls, hasLength(2));
  });

  testWidgets('Publication faite ailleurs : la page Pièce et le Drop ouverts se relisent', (t) async {
    final api = _Api();
    await _pump(t, api, '/piece/piece');
    ProviderScope.containerOf(t.element(find.byType(PieceScreen))).read(feedVersionProvider.notifier).bump();
    await t.pumpAndSettle();
    expect(api.calls, hasLength(2));
  });

  testWidgets('Bifurcation : la branche choisie remplace celle affichée', (t) async {
    final api = _Api();
    await _pump(t, api, '/piece/piece');
    await _down(t, 'piece.fork.1');
    await _tap(t, 'piece.fork.1');
    expect(find.descendant(of: _k('heir.o2'), matching: find.text('Styliste masqué')), findsOneWidget);
    expect(find.text('Continue jusqu\'en G4 · branche affichée'), findsOneWidget);
    await _tap(t, 'heirs.more');
    expect(api.calls.last, 'heirs o1 p2');
    expect(find.text('@omar'), findsOneWidget);
    await _tap(t, 'heir.x');
    expect(api.calls.last, 'piece through=x cursor=null');
  });

  testWidgets('Tenue d’origine supprimée : la page retombe sur la branche principale ; pièce introuvable : réessayer', (t) async {
    final api = _Api()..gone = true;
    await _pump(t, api, '/piece/piece?through=parti');
    expect(api.calls, ['piece through=parti cursor=null', 'piece through=null cursor=null']);
    expect(_k('piece.name'), findsOneWidget);
    await _pump(t, _Api()..error = ApiError(404, 'PIECE_NOT_FOUND', 'Pièce introuvable'), '/piece/autre');
    expect(find.textContaining('Pièce introuvable'), findsOneWidget);
    expect(_k('piece.relay'), findsNothing);
  });

  testWidgets('Le bouton de relais n’existe que si la reprise est possible', (t) async {
    await _pump(t, _Api()..end = {'canRelay': true, 'reason': null, 'myMutationId': null}, '/piece/piece', me: 's4');
    expect(_k('piece.relay'), findsNothing);
    expect(find.textContaining('C\'est toi'), findsOneWidget);
    await _pump(t, _Api()..end = {'canRelay': false, 'reason': 'own_limit_reached', 'myMutationId': 'mienne'}, '/piece/piece');
    expect(_k('piece.relay'), findsNothing);
    await _tap(t, 'piece.mine');
    expect(find.text('ICI /lineage/mienne'), findsOneWidget);
    for (final (reason, text) in [('private', 'réservée'), ('ghost', 'supprimée'), ('disabled_by_author', 'ne permet pas'), ('cooldown', '10 minutes')]) {
      await _pump(t, _Api()..end = {'canRelay': false, 'reason': reason, 'myMutationId': null}, '/piece/piece');
      expect(_k('piece.relay'), findsNothing);
      expect(find.descendant(of: find.byType(Scaffold), matching: find.textContaining(text)), findsOneWidget, reason: reason);
    }
  });

  testWidgets('Invité : l’inscription garde l’intention de prendre le relais', (t) async {
    await _pump(t, _Api()..end = {'canRelay': false, 'reason': 'not_authenticated', 'myMutationId': null}, '/piece/piece', me: null);
    await _tap(t, 'piece.relay');
    final uri = _router.routerDelegate.currentConfiguration.last.matchedLocation;
    expect(uri, '/register');
    expect(find.textContaining(Uri.encodeQueryComponent('/mutate/o4?keep=jean')), findsOneWidget);
  });

  testWidgets('25 générations : la suite se charge en défilant, jusqu’au dernier porteur', (t) async {
    final api = _Api()..steps = [for (var i = 0; i < 25; i++) _step(i)]..pageSize = 10;
    await _pump(t, api, '/piece/piece');
    await t.scrollUntilVisible(_k('piece.step.24'), 400, maxScrolls: 100, scrollable: find.descendant(of: _k('piece.scroll'), matching: find.byType(Scrollable)).first);
    expect(api.calls.where((c) => c.contains('cursor=null')), hasLength(1));
    expect(api.calls.where((c) => !c.contains('cursor=null')), ['piece through=null cursor=10', 'piece through=null cursor=20']);
    expect(find.text('Dernier porteur'), findsOneWidget);
  });

  testWidgets('Replay : la pièce ne bouge pas, tous les porteurs passent ; arrêt au résultat d’un Drop', (t) async {
    final api = _Api()..pageSize = 2;
    await _pump(t, api, '/piece/piece/replay?through=o4');
    expect(find.text('G0 → G4 · 5 générations'), findsOneWidget);
    Rect hero() => t.getRect(find.byWidgetPredicate((w) => w is FlatLayPiece && w.highlight));
    final before = hero();
    await _tap(t, 'dna.play');
    await t.pump(const Duration(milliseconds: 1550));
    expect(find.text('G1  /  @s1'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1550));
    expect(find.text('G2  /  Styliste masqué'), findsOneWidget);
    expect(find.text('Tenue masquée'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 400));
    expect(hero(), before);
    await t.pump(const Duration(milliseconds: 3000));
    await t.pumpAndSettle();
    expect(find.text('G4  /  @s4'), findsOneWidget);
    await _pump(t, _Api(), '/piece/piece/replay?through=o4&max=1');
    expect(find.text('G0 → G1 · 2 générations'), findsOneWidget);
    await _pump(t, _Api()..steps = [_step(0)], '/piece/piece/replay');
    expect(_k('dna.play'), findsNothing); // rien à rejouer
  });

  test('Alerte de pièce : record, branche plus courte, compte masqué', () {
    expect(notificationText(_news()), 'Ta pièce « Jean baggy brut » est passée en G4, portée par @nadia');
    expect(notificationText(_news(record: false)), 'Ta pièce « Jean baggy brut » repart en G4, portée par @nadia');
    expect(notificationText(_news(handle: null)), 'Ta pièce « Jean baggy brut » est passée en G4, portée par un compte privé');
  });

  testWidgets('Alerte de pièce : ouvre sa vie, au bon porteur', (t) async {
    final api = _Api()..news = [_news(count: 4)];
    await _pump(t, api, '/alertes');
    expect(find.textContaining('4 stylistes · voir sa vie'), findsOneWidget);
    await _tap(t, 'notif.piece_survival.0');
    expect(api.calls.last, 'piece through=o4 cursor=null');
  });

  testWidgets('Fil : toucher la pièce héritée ouvre sa vie', (t) async {
    final api = _Api();
    final semantics = t.ensureSemantics();
    await _pump(t, api, '/fil');
    expect(find.bySemanticsLabel(RegExp('Voir la vie de la pièce héritée, Jean baggy brut')), findsOneWidget);
    await t.tap(_k('flat.inherited'));
    await t.pumpAndSettle();
    expect(api.calls.last, 'piece through=o4 cursor=null');
    semantics.dispose();
  });

  testWidgets('Studio ouvert par un relais : la pièce est déjà gardée, on peut encore en changer', (t) async {
    await _pump(t, _Api(), '/builder');
    expect(find.text('Garde une pièce'), findsNothing);
    expect(_k('builder.grid'), findsOneWidget);
    expect(_k('canvas.jean'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Garde une pièce'), findsOneWidget);
  });

  testWidgets('Drop : deux départs, trois relais, participation envoyée au Drop', (t) async {
    await _pump(t, _Api(), '/drop');
    expect(find.text('Chaîne la plus longue\u00a0:\u00a0G4\n12 stylistes'), findsOneWidget);
    expect(_k('drop.enter'), findsOneWidget);
    await _tap(t, 'drop.relay');
    expect(find.text('Chaîne la plus longue'), findsOneWidget);
    expect(find.text('Attend une suite'), findsOneWidget);
    expect(find.text('Autre longue chaîne'), findsOneWidget);
    await _tap(t, 'relay.1');
    expect(find.text('ICI /mutate/w?dailyDropId=drop&imposedId=jean'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Drop sans chaîne ou sans relais possible : jamais de bouton sans suite', (t) async {
    await _pump(t, _Api()..maxGeneration = 0, '/drop');
    expect(_k('drop.relay'), findsNothing);
    expect(_k('drop.enter'), findsOneWidget);
    expect(_k('drop.recap'), findsNothing);
    await _pump(t, _Api()..dropRelayList = [], '/drop');
    await _tap(t, 'drop.relay');
    expect(_k('relays.empty'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Partir de la racine').last);
    await t.pumpAndSettle();
    expect(find.text('ICI /mutate/o0?dailyDropId=drop&imposedId=jean'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Carte « Hier » : générations tenues, chaîne rejouée jusqu’au résultat, ma place', (t) async {
    final api = _Api();
    api.past = api._drop('hier', 'closed', '2026-12-26T10:00:00Z', 5, 'moi');
    await _pump(t, api, '/drop');
    expect(find.text('Hier · Jean baggy brut'), findsOneWidget);
    expect(find.text('La pièce a tenu 6 générations'), findsOneWidget);
    await _tap(t, 'drop.recap.replay');
    expect(_router.routerDelegate.currentConfiguration.last.matchedLocation, '/piece/piece/replay');
    expect(api.calls.last, 'piece through=o5 cursor=null');
    _router.pop();
    await t.pumpAndSettle();
    await _tap(t, 'drop.recap.mine');
    expect(find.text('ICI /lineage/moi'), findsOneWidget);
    // Plus ancien que la veille : la date, pas « Hier ».
    final old = _Api();
    old.past = old._drop('vieux', 'closed', '2026-12-28T10:00:00Z', 0, null);
    await _pump(t, old, '/drop');
    expect(find.text('Le 24/12/2026 · Jean baggy brut'), findsOneWidget);
    expect(find.text('Personne n\'a gardé la pièce'), findsOneWidget);
    expect(_k('drop.recap.replay'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Carte « Hier » : le bilan reste collectif, la relecture s’arrête au dernier porteur consultable (B-080)', (t) async {
    final api = _Api()..visibleEnd = 2;
    api.past = api._drop('hier', 'closed', '2026-12-26T10:00:00Z', 5, null);
    await _pump(t, api, '/drop');
    expect(find.text('La pièce a tenu 6 générations'), findsOneWidget);
    await _tap(t, 'drop.recap.replay');
    expect(api.calls.last, 'piece through=o2 cursor=null');
    expect(find.textContaining('G5'), findsNothing);
    _router.pop();
    await t.pumpAndSettle();
    final hidden = _Api()..visibleEnd = 0;
    hidden.past = hidden._drop('hier', 'closed', '2026-12-26T10:00:00Z', 5, null);
    await _pump(t, hidden, '/drop');
    expect(_k('drop.recap.replay'), findsNothing); // rien à revoir
    await t.pumpWidget(const SizedBox.shrink());
  });

  for (final route in ['/piece/piece', '/piece/piece/replay', '/drop', '/alertes', '/fil']) {
    testWidgets('Petit écran et police doublée : $route sans débordement, cibles de 48 dp', (t) async {
      final semantics = t.ensureSemantics();
      final api = _Api()..news = [_news(count: 4)];
      api.past = api._drop('hier', 'closed', '2026-12-26T10:00:00Z', 5, 'moi');
      await _pump(t, api, route, size: const Size(320, 600), text: 2);
      expect(t.takeException(), isNull);
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('Fil : le balayage horizontal suit la pièce, les flèches aussi, et rien ne vise la mauvaise tenue', (t) async {
    final api = _Api()..steps = [for (var i = 0; i < 7; i++) _step(i, status: i == 2 ? 'locked' : 'published')]..pageSize = 5;
    await _pump(t, api, '/fil');
    expect(_k('ribbon.next'), findsNothing, reason: 'rien n’est demandé avant 350 ms');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(api.calls, ['piece through=o4 cursor=null', 'piece through=null cursor=5']);
    String gen() => t.widget<MuTag>(_k('feed.generation')).text;
    await t.fling(find.byType(OutfitCard), const Offset(300, 0), 1200);
    await t.pumpAndSettle();
    expect(gen(), 'G3');
    expect(find.text('@s3'), findsOneWidget);
    expect(_k('feed.like.o4'), findsNothing);
    expect(_k('feed.mutate.o4'), findsNothing);
    await _tap(t, 'ribbon.previous');
    expect((gen(), find.text('Styliste masqué').evaluate().length), ('G2', 1));
    expect(_k('feed.travel.open'), findsNothing);
    await _tap(t, 'ribbon.previous');
    await _tap(t, 'ribbon.previous');
    expect(gen(), 'G0');
    expect(find.text('A introduit jean baggy brut'), findsOneWidget);
    await t.fling(find.byType(OutfitCard), const Offset(300, 0), 1200);
    await t.pumpAndSettle();
    expect(gen(), 'G0');
    await _tap(t, 'feed.travel.back');
    expect(gen(), 'G4');
    expect(_k('feed.like.o4'), findsOneWidget);
    for (var i = 0; i < 2; i++) { await t.fling(find.byType(OutfitCard), const Offset(-300, 0), 1200); await t.pumpAndSettle(); }
    expect(gen(), 'G6');
    await _tap(t, 'feed.travel.relay');
    expect(find.text('ICI /mutate/o6?keep=jean'), findsOneWidget);
  });

  testWidgets('Fil : une tenue seulement traversée ne demande rien ; branche indisponible, carte intacte', (t) async {
    final api = _Api();
    await _pump(t, api, '/fil');
    await _pump(t, api, '/drop');
    await t.pump(const Duration(seconds: 1));
    expect(api.calls.where((c) => c.startsWith('piece')), isEmpty);
    await _pump(t, _Api()..error = ApiError(0, 'NETWORK', 'x'), '/fil');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(_k('ribbon.next'), findsNothing);
    expect(_k('feed.mutate.o4'), findsOneWidget);
  });

  for (final (size, text) in [(const Size(320, 568), 1.0), (const Size(360, 640), 1.3), (const Size(412, 892), 2.0)]) {
    testWidgets('Fil sur la pièce, ${size.width.toInt()}×${size.height.toInt()} police ×$text : sans débordement', (t) async {
      await _pump(t, _Api()..steps = [for (var i = 0; i < 30; i++) _step(i)], '/fil', size: size, text: text);
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      for (var i = 0; i < 6; i++) { await t.tap(_k('ribbon.next')); await t.pumpAndSettle(); }
      expect(t.takeException(), isNull);
      expect(t.widget<MuTag>(_k('feed.generation')).text, 'G10');
    });
  }
}
