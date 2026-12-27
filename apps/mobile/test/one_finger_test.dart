// Lot 03 : finir une mutation sans aucun glisser, au doigt seul, sur les petits écrans (B-057).
import 'dart:ui' show Tristate;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/app.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/widgets/flat_lay.dart';
import 'package:mutation/widgets/garment_layout.dart';
import 'builder_screen_test.dart' show loadFonts;
import 'first_try_test.dart' show boot, compose, end, k, settle, tap;

const commands = ['left', 'up', 'down', 'right', 'smaller', 'bigger', 'rotL', 'rotR', 'center', 'back', 'front', 'lock', 'remove', 'expand', 'close'];

Future<void> open(WidgetTester t, Size size, {double text = 1}) async {
  await boot(t, me: 'neo', size: size, text: text);
  ProviderScope.containerOf(t.element(find.byType(MutationApp))).read(routerProvider).push('/mutate/o1?keep=jean');
  await settle(t);
  await compose(t);
}

/// Pièce posée à l'écran, telle que la dessine la tenue du studio.
Placement at(WidgetTester t, String id) => (t.widget<FlatLay>(find.byType(FlatLay).last).placements!).firstWhere((p) => p.garment.id == id).copy();
Future<void> select(WidgetTester t, String id) async {
  t.getSemantics(k('canvas.$id'));
  t.widget<Semantics>(k('canvas.$id')).properties.onTap!();
  await settle(t);
}

void main() {
  setUpAll(loadFonts);

  for (final (size, text) in [(const Size(360, 616), 1.0), (const Size(360, 640), 1.0), (const Size(360, 616), 1.3), (const Size(411, 891), 1.0)]) {
    testWidgets('${size.width}×${size.height} ×$text : toutes les commandes sous la pièce visible, 48 dp, sans rien faire défiler', (t) async {
      final handle = t.ensureSemantics();
      await open(t, size, text: text);
      await select(t, 'hood');
      final canvas = t.getRect(find.byType(FlatLay).last);
      expect(canvas.top, greaterThanOrEqualTo(0));
      final piece = t.getRect(k('canvas.hood'));
      final panel = t.getRect(k('builder.toolbar'));
      expect(piece.center.dy, lessThan(panel.top), reason: 'la pièce reste au-dessus du panneau');
      expect(canvas.bottom, lessThanOrEqualTo(panel.top + 1));
      for (final c in ['builder.undo', 'builder.redo', 'builder.reframe', for (final c in commands) 'tool.$c']) {
        final r = t.getRect(k(c));
        expect(r.width, greaterThanOrEqualTo(47.9), reason: c);
        expect(r.height, greaterThanOrEqualTo(47.9), reason: c);
        expect(k(c).hitTestable(), findsOneWidget, reason: '$c se touche sans défiler');
        expect(r.right, lessThanOrEqualTo(size.width + .1), reason: c);
      }
      expect(find.textContaining('hood', findRichText: true), findsWidgets);
      final node = t.getSemantics(k('canvas.hood'));
      expect(node.flagsCollection.isSelected, Tristate.isTrue, reason: 'l\'état ne tient pas qu\'à la couleur');
      handle.dispose();
      await end(t);
    });
  }

  testWidgets('Une touche = un pas ; dix annulations de suite reviennent au départ, dix rétablissements au résultat', (t) async {
    await open(t, const Size(360, 616));
    await select(t, 'hood');
    final start = at(t, 'hood');
    final did = <Placement>[];
    for (final c in ['left', 'left', 'up', 'down', 'down', 'right', 'bigger', 'rotR', 'smaller', 'rotL']) {
      await t.tap(k('tool.$c'));
      await t.pump();
      did.add(at(t, 'hood'));
    }
    expect(did[0].x, closeTo(start.x - .03, 1e-9));
    expect(did[1].x, closeTo(start.x - .06, 1e-9));
    final done = at(t, 'hood');
    for (var i = 0; i < 10; i++) { await t.tap(k('builder.undo')); await t.pump(); }
    var p = at(t, 'hood');
    expect((p.x, p.y, p.scale, p.rotation), (start.x, start.y, start.scale, start.rotation));
    for (var i = 0; i < 10; i++) { await t.tap(k('builder.redo')); await t.pump(); }
    p = at(t, 'hood');
    expect((p.x, p.y, p.scale, p.rotation), (done.x, done.y, done.scale, done.rotation));
    await end(t);
  });

  testWidgets('Appui long : répète, s\'arrête au relâchement, une seule annulation', (t) async {
    await open(t, const Size(360, 640));
    await select(t, 'hood');
    final start = at(t, 'hood');
    final g = await t.startGesture(t.getCenter(k('tool.down')));
    for (var i = 0; i < 12; i++) { await t.pump(const Duration(milliseconds: 100)); }
    final held = at(t, 'hood');
    expect(held.y, greaterThan(start.y + .09), reason: 'plusieurs pas');
    await g.up();
    for (var i = 0; i < 10; i++) { await t.pump(const Duration(milliseconds: 100)); }
    expect(at(t, 'hood').y, held.y, reason: 'plus rien après le relâchement');
    await t.tap(k('builder.undo'));
    await t.pump();
    expect(at(t, 'hood').y, start.y);
    // Doigt sorti du bouton, puis geste interrompu : même arrêt.
    final out = await t.startGesture(t.getCenter(k('tool.down')));
    await t.pump(const Duration(milliseconds: 700));
    await out.moveBy(const Offset(0, 200));
    await t.pump();
    final stop = at(t, 'hood').y;
    await t.pump(const Duration(milliseconds: 600));
    expect(at(t, 'hood').y, stop);
    await out.cancel();
    await end(t);
  });

  testWidgets('Recentrer ne change que la place ; changer de pièce sélectionnée ne déplace rien', (t) async {
    await open(t, const Size(360, 640));
    await select(t, 'hood');
    for (final c in ['left', 'left', 'left', 'rotR']) { await t.tap(k('tool.$c')); await t.pump(); }
    final before = at(t, 'hood');
    await t.tap(k('tool.center'));
    await t.pump();
    final p = at(t, 'hood');
    expect(visibleBounds(p).center.dx, closeTo(.5, 1e-6));
    expect((p.y, p.scale, p.rotation), (before.y, before.scale, before.rotation));
    await select(t, 'boots');
    expect(find.textContaining('boots', findRichText: true), findsWidgets);
    final q = at(t, 'hood');
    expect((q.x, q.y), (p.x, p.y));
    await t.tap(k('tool.right'));
    await t.pump();
    expect(at(t, 'hood').x, p.x);
    await end(t);
  });

  testWidgets('Mutation finie sans glisser : publiée avec les mêmes places qu\'à l\'écran et dans la comparaison', (t) async {
    final api = await boot(t, me: 'neo', size: const Size(360, 616));
    ProviderScope.containerOf(t.element(find.byType(MutationApp))).read(routerProvider).push('/mutate/o1?keep=jean');
    await settle(t);
    await compose(t);
    await select(t, 'hood');
    for (final c in ['left', 'down', 'smaller', 'rotL']) { await t.tap(k('tool.$c')); await t.pump(); }
    await t.tap(k('tool.close'));
    await settle(t);
    final mine = at(t, 'hood');
    await tap(t, 'builder.compare');
    final shown = at(t, 'hood');
    await tap(t, 'compare.publish');
    final sent = api.lastItems.firstWhere((p) => p.garment.id == 'hood');
    for (final p in [shown, sent]) { expect((p.x, p.y, p.scale, p.rotation), (mine.x, mine.y, mine.scale, mine.rotation)); }
    await end(t);
  });

  testWidgets('Clavier ouvert : la sortie et l\'action restent touchables', (t) async {
    await open(t, const Size(360, 616));
    await select(t, 'hood');
    await t.tap(k('builder.caption'));
    t.view.viewInsets = const FakeViewPadding(bottom: 260);
    await settle(t);
    expect(k('builder.publish').hitTestable(), findsOneWidget);
    expect(find.byType(BackButton).hitTestable(), findsOneWidget);
    await end(t);
  });
}
