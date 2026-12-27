// Sprint 5 : fil (attente de relais, jeu, code de lignée), affiche d'une pièce, « Devine l'ancêtre ». API en mémoire.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/core/theme.dart';
import 'package:mutation/features/feed/feed_screen.dart';
import 'package:mutation/features/guess/guess_screen.dart';
import 'package:mutation/features/piece/piece_poster.dart';
import 'builder_screen_test.dart' show loadFonts;
import 'open_feed.dart';

Map<String, dynamic> _g(String id, String family, [String? name]) => {'id': id, 'name': name ?? id, 'category': 'x', 'family': family};
Map<String, dynamic> _user(String h) => {'id': 'u-$h', 'handle': h};
Map<String, dynamic> _node(String id, int gen, {String visibility = 'public', String status = 'published'}) => {
      'id': id, 'parentId': null, 'generation': gen, 'status': status, 'visibility': visibility, 'heirsCount': 1, 'author': _user('s-$id'),
      'pieces': [
        {'garment': _g('jean', 'BOTTOM', 'Jean baggy brut'), 'isInherited': gen > 0, 'originItemId': 'piece'},
        {'garment': _g('top-$id', 'TOP')}, {'garment': _g('shoes-$id', 'FOOTWEAR')},
      ],
    };
Outfit _outfit(String id, {int gen = 0, bool awaiting = false}) => Outfit.fromJson({
      'id': id, 'rootId': 'r', 'generation': gen, 'author': _user('s-$id'), 'publishedAt': '2026-12-24T10:00:00Z', 'lineageCode': 'MT-7K2Q',
      'items': [
        {'garment': _g('top', 'TOP')},
        {'garment': _g('jean', 'BOTTOM', 'Jean baggy brut'), 'isInherited': gen > 0, 'survivalStreak': gen, 'originItemId': 'piece'},
        {'garment': _g('shoes', 'FOOTWEAR')},
      ],
      'viewer': {'canMutate': true},
    })..awaitingRelay = awaiting;

class _Session extends SessionNotifier {
  _Session(this.handle);
  final String? handle;
  @override
  Future<Me?> build() async => handle == null ? null : Me.fromJson({'user': _user(handle!)});
}

class _Api extends Api {
  _Api() : super(baseUrl: 'http://127.0.0.1:9', store: TokenStore());
  final calls = <String>[];
  List<Outfit> items = [for (var i = 0; i < 12; i++) _outfit('o$i')];
  int questions = 1;
  bool exportable = true, failAnswer = false;
  List<Map<String, dynamic>> steps = [for (var i = 0; i < 12; i++) _node('n$i', i, visibility: i == 5 ? 'followers' : 'public', status: i == 6 ? 'ghost' : 'published')];

  @override
  Future<(List<Outfit>, String?)> feed({String? cursor, bool following = false, bool dailyDrop = false}) async =>
      cursor == null ? (items, 'p2') : ([_outfit('o3'), _outfit('fin')], null);
  @override
  Future<Map<String, dynamic>> currentDrop() async => throw ApiError(404, 'x', 'x');
  @override
  Future<PieceLife> piece(String id, {String? through, String? cursor, int limit = 30}) async => PieceLife.fromJson({
        'id': id, 'garment': _g('jean', 'BOTTOM', 'Jean baggy brut'), 'lineageCode': 'MT-7K2Q', 'exportable': exportable,
        'introducedBy': {'generation': 0, 'author': null}, 'stats': {'generations': 12, 'stylists': 9, 'branches': 1},
        'steps': {'nodes': steps, 'page': {}}, 'end': {'outfitId': steps.last['id'], 'author': null, 'canRelay': true},
      });
  @override
  Future<String> openCode(String code) async {
    calls.add('code $code');
    if (code.toUpperCase() != 'MT-7K2Q') throw ApiError(404, 'LINEAGE_NOT_FOUND', 'Aucune lignée ouverte avec ce code.');
    return 'racine';
  }
  @override
  Future<AncestorQuestion?> ancestorQuestion({List<String> exclude = const []}) async {
    calls.add('question ${exclude.join(',')}');
    if (exclude.length >= questions) return null;
    return (outfit: LineageNode.fromJson(_node('q${exclude.length}', 4)), options: [for (final r in ['a', 'b', 'c', 'd']) LineageNode.fromJson(_node(r, 0))], isDemo: true);
  }
  @override
  Future<AncestorAnswer> answerAncestor(String outfitId, String rootId) async {
    calls.add('answer $outfitId $rootId');
    if (failAnswer) throw ApiError(0, 'NETWORK', 'Serveur injoignable.');
    return (correct: rootId == 'c', rootId: 'c', code: 'MT-7K2Q');
  }
  @override
  Future<Lineage> lineage(String id, {String? cursor}) async => Lineage.fromJson({
        'lineageCode': 'MT-7K2Q', 'focus': _node(id, 4), 'ancestors': [for (var i = 0; i < 4; i++) _node('p$i', i)], 'descendants': {'nodes': [], 'page': {}},
      });
  @override
  Future<Outfit> outfit(String id) async => _outfit(id, gen: 4);
}

Future<void> _pump(WidgetTester t, _Api api, String route, {String? me = 'luca', Size size = const Size(411, 891), double text = 1}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  final router = GoRouter(initialLocation: route, routes: [
    GoRoute(path: '/', builder: (_, _) => const Scaffold(body: SafeArea(child: FeedScreen()))),
    GoRoute(path: '/guess', builder: (_, s) => GuessScreen(first: s.extra as AncestorQuestion?)),
    GoRoute(path: '/piece/:id/poster', builder: (_, s) => PiecePosterScreen(pieceId: s.pathParameters['id']!)),
    for (final p in ['/mutate/:id', '/lineage/:id', '/register', '/user/:id', '/drop', '/piece/:id']) GoRoute(path: p, builder: (_, s) => Scaffold(appBar: AppBar(), body: Text('ICI ${s.uri}'))),
  ]);
  await t.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [apiProvider.overrideWithValue(api), sessionProvider.overrideWith(() => _Session(me))],
    child: MaterialApp.router(theme: buildTheme(), routerConfig: router),
  ));
  await _settle(t);
  if (route == '/' && find.byKey(const Key('feed.mode.0')).evaluate().isNotEmpty) await openFeed(t);
}

Future<void> _settle(WidgetTester t) async { for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 200)); } }
Finder _k(String key) => find.byKey(Key(key));
Future<void> _tap(WidgetTester t, String key) async {
  if (_k(key).hitTestable().evaluate().isEmpty) await t.ensureVisible(_k(key));
  await _settle(t);
  await t.tap(_k(key));
  await _settle(t);
}
Future<void> _down(WidgetTester t) async { await t.fling(_k('feed.pager'), const Offset(0, -500), 2000); await _settle(t); }

void main() {
  setUpAll(loadFonts);

  testWidgets('En attente de relais : la pièce mise en avant, un seul bouton pour la reprendre, le constat reste neutre', (t) async {
    await _pump(t, _Api()..items = [_outfit('chaine', gen: 4, awaiting: true), _outfit('neuve', awaiting: true), _outfit('normale')], '/');
    expect(find.text('En attente de relais'), findsOneWidget);
    expect(find.text('Cette pièce a tenu 5 générations.'), findsOneWidget);
    expect(_k('feed.mutate.chaine'), findsNothing);
    await _tap(t, 'feed.relay.chaine');
    expect(find.text('ICI /mutate/chaine?keep=jean'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await _settle(t);
    await _down(t);
    expect(find.text('Personne ne l\'a encore mutée.'), findsOneWidget);
    await _tap(t, 'feed.relay.neuve');
    expect(find.text('ICI /mutate/neuve'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await _settle(t);
    await _down(t);
    expect(_k('feed.mutate.normale'), findsOneWidget);
    expect(find.text('En attente de relais'), findsNothing);
  });

  testWidgets('Le jeu apparaît une fois, en neuvième carte ; une tenue déjà montrée ne revient pas', (t) async {
    final api = _Api();
    await _pump(t, api, '/');
    expect(api.calls, ['question ']);
    for (var i = 0; i < 8; i++) { await _down(t); }
    expect(_k('feed.quiz'), findsOneWidget);
    expect(find.text('Cette tenue est une G4. Laquelle de ces quatre tenues est son origine ?'), findsOneWidget);
    await _down(t);
    expect(_k('feed.mutate.o8'), findsOneWidget);
    for (var i = 0; i < 4; i++) { await _down(t); }
    expect(_k('feed.mutate.fin'), findsOneWidget, reason: 'o3, déjà vue, est sautée');
    expect(api.calls, ['question ']);
  });

  testWidgets('Code de lignée : erreur sur place, puis l’arbre s’ouvre', (t) async {
    final api = _Api();
    await _pump(t, api, '/');
    await _tap(t, 'feed.code');
    await t.enterText(_k('code.field'), 'ab');
    await _tap(t, 'code.open');
    expect(api.calls.where((c) => c.startsWith('code')), isEmpty);
    await t.enterText(_k('code.field'), 'zzzz');
    await _tap(t, 'code.open');
    expect(find.text('Aucune lignée ouverte avec ce code.'), findsOneWidget);
    await t.enterText(_k('code.field'), 'mt-7k2q');
    await _tap(t, 'code.open');
    expect(api.calls.last, 'code MT-7k2q');
    expect(find.text('ICI /lineage/racine'), findsOneWidget);
  });

  testWidgets('Devine l’ancêtre : mauvaise réponse expliquée, chemin, mutation, question suivante puis fin', (t) async {
    final api = _Api()..questions = 2;
    await _pump(t, api, '/guess');
    expect(find.text('Laquelle est son origine ?'), findsOneWidget);
    expect(find.text('Démo'), findsOneWidget);
    expect(_k('guess.mutate'), findsNothing);
    await _tap(t, 'guess.option.0');
    expect(find.text('Non, c\'était la C.'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Origine'), 150, scrollable: find.byType(Scrollable).first);
    await _tap(t, 'guess.option.1');
    expect(api.calls.where((c) => c.startsWith('answer')), ['answer q0 a'], reason: 'une seule réponse par question');
    await t.drag(find.byType(ListView).first, const Offset(0, 900));
    await _settle(t);
    expect(_k('guess.path'), findsOneWidget);
    await _tap(t, 'guess.mutate');
    expect(find.text('ICI /mutate/q0'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await _settle(t);
    await _tap(t, 'guess.next');
    expect(api.calls.last, 'question q0');
    await _tap(t, 'guess.option.2');
    expect(find.text('Oui, c\'est la C.'), findsOneWidget);
    await _tap(t, 'guess.next');
    expect(find.textContaining('Tu as vu toutes les lignées'), findsOneWidget);
  });

  testWidgets('Devine l’ancêtre : réponse non envoyée, on peut rejouer ; pas assez de lignées, dit clairement', (t) async {
    final api = _Api()..failAnswer = true;
    await _pump(t, api, '/guess', me: null);
    await _tap(t, 'guess.option.2');
    expect(find.text('Serveur injoignable.'), findsOneWidget);
    expect(find.text('Laquelle est son origine ?'), findsOneWidget);
    api.failAnswer = false;
    await t.pump(const Duration(seconds: 5));
    await _tap(t, 'guess.option.2');
    await _tap(t, 'guess.mutate');
    expect(find.textContaining('ICI /register?next='), findsOneWidget);
    await _pump(t, _Api()..questions = 0, '/guess');
    expect(find.textContaining('Pas encore assez de lignées'), findsOneWidget);
  });

  test('Affiche : huit porteurs au plus, premier et dernier compris, jamais une tenue non publique ou supprimée', () {
    final nodes = [for (final s in _Api().steps) LineageNode.fromJson(s)];
    final shown = posterWearers(nodes);
    expect(shown, hasLength(8));
    expect((shown.first.id, shown.last.id), ('n0', 'n11'));
    expect(shown.map((n) => n.id), isNot(anyElement(isIn(['n5', 'n6']))));
    expect({for (final n in shown) n.id}, hasLength(8));
    expect(posterWearers(nodes.take(3).toList()).map((n) => n.id), ['n0', 'n1', 'n2']);
  });

  testWidgets('Affiche : sans aucun pseudo, enregistrée en PNG 1080 × 1920 ; refusée pour une pièce de dressing', (t) async {
    final saved = <MethodCall>[];
    const channel = MethodChannel('app.mutation/png');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (c) async { saved.add(c); return true; });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    await _pump(t, _Api(), '/piece/piece/poster');
    expect(find.text('9 stylistes · MT-7K2Q'), findsOneWidget);
    expect(find.textContaining('@'), findsNothing);
    expect(find.textContaining('s-n'), findsNothing);
    await t.runAsync(() async { await t.tap(_k('dna.save')); await Future<void>.delayed(const Duration(milliseconds: 100)); });
    // Encodage réel de l'image : sa durée dépend de la machine.
    for (var i = 0; i < 200 && saved.isEmpty; i++) {
      await t.pump();
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    }
    await t.pump();
    expect(saved.single.arguments['filename'], 'mutation-MT-7K2Q.png');
    final header = ByteData.sublistView(saved.single.arguments['bytes'] as Uint8List, 16, 24);
    expect((header.getUint32(0), header.getUint32(4)), (1080, 1920));
    await _pump(t, _Api()..exportable = false, '/piece/piece/poster');
    expect(_k('dna.save'), findsNothing);
    expect(find.textContaining('dressing privé'), findsOneWidget);
  });

  for (final (size, text) in [(const Size(320, 568), 1.0), (const Size(360, 640), 1.3), (const Size(412, 892), 2.0)]) {
    testWidgets('Nouveaux écrans ${size.width.toInt()}×${size.height.toInt()} police ×$text : sans débordement', (t) async {
      final api = _Api()..items = [_outfit('chaine', gen: 4, awaiting: true), for (var i = 0; i < 12; i++) _outfit('o$i')];
      await _pump(t, api, '/', size: size, text: text);
      expect(t.takeException(), isNull, reason: 'attente de relais');
      expect(_k('feed.relay.chaine').hitTestable(), findsOneWidget, reason: 'bouton visible sans faire défiler le texte');
      await _tap(t, 'feed.code');
      expect(t.takeException(), isNull, reason: 'code');
      await t.tapAt(const Offset(4, 4));
      await _settle(t);
      for (var i = 0; i < 8; i++) { await _down(t); }
      expect(_k('feed.quiz.play').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull, reason: 'carte de jeu');
      await _pump(t, api, '/guess', size: size, text: text);
      await _tap(t, 'guess.option.0');
      expect(t.takeException(), isNull, reason: 'jeu');
      await _pump(t, api, '/piece/piece/poster', size: size, text: text);
      expect(t.takeException(), isNull, reason: 'affiche');
    });
  }
}
