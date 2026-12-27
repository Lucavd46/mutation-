// Vraie 3D interactive : maillage chargé à la demande, rien ne bouge seul, mouvement réduit respecté.
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/core/theme.dart';
import 'package:mutation/widgets/mesh3d.dart';

Future<Mesh3DState> _show(WidgetTester t, Model3D m, {bool still = false}) async {
  await t.pumpWidget(MaterialApp(theme: buildTheme(), home: MediaQuery(
    data: MediaQueryData(size: const Size(800, 600), disableAnimations: still),
    child: Center(child: SizedBox(width: 320, child: RepaintBoundary(key: const Key('scene'), child: Mesh3D(m, label: 'Objet', buttons: true)))),
  )));
  return t.state<Mesh3DState>(find.byType(Mesh3D));
}

/// Avant l'affichage, et hors de l'horloge simulée : décoder une image y resterait bloqué.
Future<void> _load(WidgetTester t, Model3D m) => t.runAsync(() => Mesh.load(m));

void main() {
  for (final m in Model3D.values) {
    testWidgets('${m.name} : l\'image fixe d\'abord, le maillage au premier geste', (t) async {
      await _load(t, m);
      final s = await _show(t, m);
      expect(s.live, isFalse);
      expect(find.byType(Image), findsOneWidget);
      await t.pumpAndSettle();
      expect(t.binding.hasScheduledFrame, isFalse, reason: 'aucun mouvement permanent');
      await t.tap(find.byKey(const Key('mesh.right')));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pumpAndSettle();
      expect(s.live, isTrue);
      expect(s.view.$1, closeTo(m.yaw + 45, 1e-6));
      await t.drag(find.byType(Mesh3D), const Offset(-80, 0));
      await t.pumpAndSettle();
      expect(s.view.$1, lessThan(m.yaw + 45), reason: 'le doigt tourne l\'objet');
      expect(t.takeException(), isNull);

      // Planche de contrôle visuel : MESH_SHOTS=<dossier> flutter test test/mesh3d_test.dart
      final dir = Platform.environment['MESH_SHOTS'];
      if (dir == null) return;
      for (var i = 0; i < 8; i++) {
        s.turn(i == 0 ? m.yaw - s.view.$1 : 45);
        await t.pumpAndSettle();
        await t.runAsync(() async {
          final img = await (t.renderObject(find.byKey(const Key('scene'))) as RenderRepaintBoundary).toImage(pixelRatio: 2);
          final png = await img.toByteData(format: ui.ImageByteFormat.png);
          File('$dir/${m.file}-$i.png')..createSync(recursive: true)..writeAsBytesSync(png!.buffer.asUint8List());
        });
      }
    });
  }

  testWidgets('Mouvement réduit : un pas immédiat, sans animation', (t) async {
    await _load(t, Model3D.monogram);
    final s = await _show(t, Model3D.monogram, still: true);
    await t.tap(find.byKey(const Key('mesh.left')));
    await t.pump();
    expect(s.view.$1, Model3D.monogram.yaw - 45);
  });

  testWidgets('Lecteur d\'écran : nommé, réglable, boutons de 48 dp', (t) async {
    final handle = t.ensureSemantics();
    await _load(t, Model3D.sneaker);
    final s = await _show(t, Model3D.sneaker, still: true);
    final node = t.getSemantics(find.bySemanticsLabel('Objet'));
    t.binding.performSemanticsAction(ui.SemanticsActionEvent(type: ui.SemanticsAction.increase, viewId: t.view.viewId, nodeId: node.id));
    await t.pump();
    expect(s.view.$1, Model3D.sneaker.yaw + 30);
    for (final k in ['mesh.left', 'mesh.right']) { expect(t.getSize(find.byKey(Key(k))).height, greaterThanOrEqualTo(48)); }
    handle.dispose();
  });
}
