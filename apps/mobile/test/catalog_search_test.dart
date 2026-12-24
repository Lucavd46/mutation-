import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/core/theme.dart';
import 'package:mutation/features/builder/builder_screen.dart';
import 'builder_screen_test.dart' show FakeApi, loadFonts;

class _SearchApi extends FakeApi {
  _SearchApi(this.colors);
  final bool colors;
  int catalogCalls = 0, wardrobeCalls = 0;
  late final tee = Garment(id: 'tee', name: 'Été cassé', category: 'tshirt', family: Family.top, imagePath: null,
      colors: colors ? ['blanc'] : [], universes: colors ? ['skate'] : []);
  late final pants = Garment(id: 'pants', name: 'Ample noir', category: 'cargo', family: Family.bottom, imagePath: null,
      colors: colors ? ['noir délavé'] : [], universes: colors ? ['opium'] : []);

  @override
  Future<List<Garment>> catalog() async {
    catalogCalls++;
    return [
      tee,
      for (var i = 0; i < 198; i++)
        Garment(id: 'g$i', name: 'Haut $i', category: 'pull', family: Family.top, imagePath: null),
      pants,
    ];
  }

  @override
  Future<List<Garment>> wardrobe() async {
    wardrobeCalls++;
    return [Garment(id: 'mine', name: 'Écharpe de fête', category: 'accessoire', family: Family.accessory, imagePath: null)..isPrivate = true];
  }

  @override
  Future<Outfit> outfit(String id) async => Outfit(
    id: id, author: null, caption: null, pieces: [
      Piece(garment: tee, isInherited: false),
      Piece(garment: pants, isInherited: false),
    ], parentId: null, rootId: id, lineageCode: 'TEST', generation: 0,
    children: 0, descendants: 0, likes: 0, canMutate: true, myMutationId: null,
    cannotMutateReason: null, isDemo: false, publishedAt: DateTime(2026),
  );
}

Finder _find(String id) => find.byKey(Key(id));

Future<void> _tap(WidgetTester t, String id) async {
  await t.tap(_find(id));
  await t.pumpAndSettle();
}

Future<void> _type(WidgetTester t, String value) async {
  await t.enterText(_find('search.query'), value);
  await t.pumpAndSettle();
}

Future<_SearchApi> _open(WidgetTester t, {bool mutation = false, bool colors = false}) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.625;
  addTearDown(t.view.reset);
  final api = _SearchApi(colors);
  await t.pumpWidget(ProviderScope(
    overrides: [apiProvider.overrideWithValue(api)],
    child: MaterialApp(
      theme: buildTheme(),
      home: mutation
          ? const BuilderScreen(parentId: 'original', dailyDropId: 'today', imposedId: 'tee')
          : const Scaffold(
              body: BuilderScreen(),
              bottomNavigationBar: SizedBox(height: 72),
            ),
    ),
  ));
  await t.pumpAndSettle();
  await _tap(t, 'builder.search');
  return api;
}

void main() {
  setUpAll(loadFonts);

  testWidgets('Recherche locale sur 200 pièces, accents, catégories et effacement', (t) async {
    final api = await _open(t);
    t.view.viewInsets = const FakeViewPadding(bottom: 1200);
    await _type(t, 'ete CASSE');
    expect(_find('search.garment.tee'), findsOneWidget);
    expect(_find('search.garment.g0'), findsNothing);
    await _type(t, 'T-shirt');
    expect(_find('search.garment.tee'), findsOneWidget);
    await _type(t, 'introuvable');
    expect(find.text('Aucune pièce trouvée'), findsOneWidget);
    await _tap(t, 'search.clear');
    expect(_find('search.garment.g0'), findsOneWidget);
    await _type(t, 'CARGO');
    expect(_find('search.garment.pants'), findsOneWidget);
    await _tap(t, 'search.garment.pants');
    t.view.resetViewInsets();
    await t.pumpAndSettle();
    expect(_find('search.query'), findsNothing);
    expect(_find('canvas.pants'), findsOneWidget);
    expect(_find('garment.tee'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    expect(api.catalogCalls, 1);
    expect(api.wardrobeCalls, 0);
    expect(t.takeException(), isNull);
  });

  testWidgets('4-09 · filtres couleur et univers, au pouce et combinés à la recherche', (t) async {
    await _open(t, colors: true);
    for (final id in ['search.filter.color', 'search.filter.universe']) {
      expect(t.getSize(_find(id)).height, greaterThanOrEqualTo(48));
      expect(t.getCenter(_find(id)).dy, greaterThan(2340 / 2.625 / 2), reason: 'dans la moitié basse');
    }
    await _tap(t, 'search.filter.color');
    expect(_find('search.color.rouge'), findsNothing, reason: 'aucune pièce rouge');
    await _tap(t, 'search.color.noir');
    expect(_find('search.garment.pants'), findsOneWidget);
    expect(_find('search.garment.tee'), findsNothing);
    expect(find.text('COULEUR : NOIR'), findsOneWidget);
    await _type(t, 'cargo noir');
    expect(_find('search.garment.pants'), findsOneWidget);
    await _tap(t, 'search.color.noir');
    await _tap(t, 'search.clear');
    await _tap(t, 'search.filter.universe');
    await _tap(t, 'search.universe.skate');
    expect(_find('search.garment.tee'), findsOneWidget);
    expect(_find('search.garment.pants'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Le dressing garde sa propre recherche', (t) async {
    final api = await _open(t);
    await _type(t, 'fete');
    expect(_find('search.garment.mine'), findsNothing);
    await _tap(t, 'search.close');
    await t.dragUntilVisible(_find('tab.wardrobe'), _find('tab.top'), const Offset(-150, 0));
    await t.pumpAndSettle();
    await _tap(t, 'tab.wardrobe');
    await _tap(t, 'builder.search');
    await _type(t, 'fete');
    expect(_find('search.garment.mine'), findsOneWidget);
    await _type(t, 'cargo');
    expect(_find('search.garment.pants'), findsNothing);
    await _tap(t, 'search.clear');
    await _tap(t, 'search.garment.mine');
    expect(_find('canvas.mine'), findsOneWidget);
    expect(api.wardrobeCalls, 1);
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('Le Daily Drop verrouille les pièces du parent dans la recherche', (t) async {
    await _open(t, mutation: true);
    for (final (term, id) in [('ete', 'tee'), ('cargo', 'pants')]) {
      await _type(t, term);
      final tile = t.widget<ListTile>(_find('search.garment.$id'));
      expect(tile.enabled, isFalse);
      expect(tile.onTap, isNull);
    }
    await _tap(t, 'search.close');
    expect(_find('canvas.tee'), findsOneWidget);
    expect(_find('canvas.pants'), findsNothing);
  });
}
