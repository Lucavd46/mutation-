// Gestes du studio (B-069) : la page défile sur les écrans moins hauts, la pièce doit pourtant suivre le doigt.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/core/theme.dart';
import 'package:mutation/features/builder/builder_screen.dart';
import 'package:mutation/features/builder/canvas_state.dart';
import 'package:mutation/widgets/garment_layout.dart' show visibleBounds;
import 'builder_screen_test.dart' show FakeApi, loadFonts;

Finder k(String s) => find.byKey(Key(s));
bool enabled(WidgetTester t, String key) => t.widget<IconButton>(find.descendant(of: k(key), matching: find.byType(IconButton))).onPressed != null;

class _Api extends FakeApi {
  @override
  Future<List<Garment>> catalog() async => [...await super.catalog(), m('jogger', 'pants', Family.bottom, 'pants_cargo_black')];
}

Future<void> pump(WidgetTester t, Size dp) async {
  t.view.devicePixelRatio = 2.625;
  t.view.physicalSize = dp * 2.625;
  t.view.padding = const FakeViewPadding(top: 30 * 2.625);
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [apiProvider.overrideWithValue(_Api())],
    child: MaterialApp(theme: buildTheme(), home: const Scaffold(body: BuilderScreen(), bottomNavigationBar: SizedBox(height: 108))),
  ));
  await t.pumpAndSettle();
  // Sur le petit écran, les vignettes sont sous la ligne de flottaison : on défile comme une vraie personne.
  for (final (tab, id) in const [('top', 'tee'), ('bottom', 'cargo'), ('footwear', 'runner')]) {
    for (final key in ['tab.$tab', 'garment.$id']) {
      await t.ensureVisible(k(key));
      await t.pumpAndSettle();
      await t.tap(k(key));
      await t.pumpAndSettle();
    }
  }
  t.state<ScrollableState>(find.ancestor(of: k('builder.undo'), matching: find.byType(Scrollable)).first).position.jumpTo(0);
  await t.pumpAndSettle();
}

Future<void> move(WidgetTester t, TestGesture g, Offset d) async {
  for (var i = 0; i < 20; i++) {
    await g.moveBy(d / 20);
    await t.pump(const Duration(milliseconds: 16));
  }
}

Garment m(String id, String cat, Family f, String file) => Garment(id: id, name: id, category: cat, family: f, imagePath: '/static/garments/$file.webp');

void main() {
  setUpAll(loadFonts);

  for (final dp in const [Size(360, 640), Size(360, 780), Size(384, 832), Size(411.4, 891.4)]) {
    testWidgets('${dp.width}×${dp.height} : une pièce suit le doigt, verticalement et finement', (t) async {
      await pump(t, dp);
      final page = t.state<ScrollableState>(find.ancestor(of: k('builder.undo'), matching: find.byType(Scrollable)).first).position;
      for (final d in const [Offset(0, 40), Offset(0, -40), Offset(15, 0), Offset(-15, 0)]) {
        final from = t.getCenter(k('canvas.tee'));
        final g = await t.startGesture(from);
        await move(t, g, d);
        await g.up();
        await t.pumpAndSettle();
        expect((t.getCenter(k('canvas.tee')) - from - d).distance, lessThan(1), reason: '$d');
        expect(page.pixels, 0);
      }
      await t.pump(const Duration(seconds: 6));
    });
  }

  testWidgets('Hors des pièces, la page défile encore', (t) async {
    await pump(t, const Size(360, 640));
    final page = t.state<ScrollableState>(find.ancestor(of: k('builder.undo'), matching: find.byType(Scrollable)).first).position;
    expect(page.maxScrollExtent, greaterThan(0));
    await t.dragFrom(t.getCenter(k('builder.undo')), const Offset(0, -60));
    await t.pumpAndSettle();
    expect(page.pixels, greaterThan(0));
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Aller au bord et revenir : la pièce retrouve sa place sous le doigt', (t) async {
    await pump(t, const Size(411.4, 891.4));
    final from = t.getCenter(k('canvas.tee'));
    final g = await t.startGesture(from);
    await move(t, g, const Offset(240, 0));
    await move(t, g, const Offset(-240, 0));
    await g.up();
    await t.pumpAndSettle();
    expect((t.getCenter(k('canvas.tee')) - from).distance, lessThan(1));
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Glisser, pincer, glisser sans lever la main : une seule annulation', (t) async {
    await pump(t, const Size(411.4, 891.4));
    final c = t.getCenter(k('canvas.tee')), before = t.getSize(k('canvas.tee'));
    final a = await t.startGesture(c + const Offset(-10, 0), pointer: 1);
    await move(t, a, const Offset(-30, 0));
    final b = await t.startGesture(c + const Offset(10, 0), pointer: 2);
    await move(t, b, const Offset(40, 0));
    await b.up();
    await move(t, a, const Offset(20, 0));
    await a.up();
    await t.pumpAndSettle();
    expect(t.getSize(k('canvas.tee')).width, greaterThan(before.width));
    await t.tap(k('builder.undo'));
    await t.pumpAndSettle();
    expect((t.getCenter(k('canvas.tee')) - c).distance, lessThan(1));
    expect(t.getSize(k('canvas.tee')).width, closeTo(before.width, .1));
    var picks = 0;
    while (enabled(t, 'builder.undo')) {
      await t.tap(k('builder.undo'));
      await t.pumpAndSettle();
      picks++;
    }
    expect(picks, 3);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Petite pièce : le second doigt peut se poser à côté', (t) async {
    await pump(t, const Size(411.4, 891.4));
    final before = t.getSize(k('canvas.runner'));
    final c = t.getCenter(k('canvas.runner'));
    final a = await t.startGesture(c, pointer: 1);
    final b = await t.startGesture(c + const Offset(0, -70), pointer: 2);
    await move(t, b, const Offset(0, -50));
    await a.up();
    await b.up();
    await t.pumpAndSettle();
    expect(t.getSize(k('canvas.runner')).height, greaterThan(before.height * 1.3));
    await t.pump(const Duration(seconds: 6));
  });

  group('Remplacer', () {
    final tee = m('tee', 'tshirt', Family.top, 'tee_white_heavy'), jean = m('jean', 'jean', Family.bottom, 'jeans_baggy_raw');
    final shoes = m('shoes', 'chaussures', Family.footwear, 'runner_silver_v2'), jean2 = m('jean2', 'jean', Family.bottom, 'jeans_carpenter');
    List<String> layers(CanvasModel c) => [for (final p in c.byZ) p.garment.id];

    test('sur place : centre, rotation et calque gardés, une seule annulation', () {
      final c = CanvasModel()..add(tee)..add(jean)..add(shoes);
      c..scaleBy('jean', 1.15)..rotateBy('jean', 15)..moveBy('jean', .1, 0);
      final old = c.items[1], at = visibleBounds(old).center;
      expect(layers(c), ['jean', 'tee', 'shoes']);
      c.replace('jean', jean2);
      final now = c.items[1];
      expect(layers(c), ['jean2', 'tee', 'shoes']);
      expect(now.rotation, 15);
      expect((visibleBounds(now).center - at).distance, lessThan(1e-9));
      expect(c.selectedId, 'jean2');
      c.undo();
      expect(layers(c), ['jean', 'tee', 'shoes']);
    });
    test('un bas ajouté après une retouche reste sous le haut', () {
      final c = CanvasModel()..add(tee)..add(shoes)..moveBy('shoes', .05, 0)..add(jean);
      expect(layers(c), ['jean', 'tee', 'shoes']);
    });
    test('les boutons redressent une pièce penchée', () {
      final c = CanvasModel()..add(tee)..setRotation('tee', 2.3)..rotateBy('tee', -15);
      expect(c.items.single.rotation, 0);
      c..setRotation('tee', -20)..rotateBy('tee', 15);
      expect(c.items.single.rotation, -15);
    });
  });

  testWidgets('Pièce sélectionnée : sa famille s\'ouvre, une touche la remplace', (t) async {
    await pump(t, const Size(411.4, 891.4));
    await t.tap(k('canvas.cargo'));
    await t.pumpAndSettle();
    await t.tap(k('builder.tab.catalog'));
    await t.pumpAndSettle();
    await t.ensureVisible(k('garment.jogger'));
    await t.pumpAndSettle();
    await t.tap(k('garment.jogger'));
    await t.pumpAndSettle();
    expect(k('canvas.cargo'), findsNothing);
    expect(k('canvas.jogger'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
  });
}
