import 'package:flutter_test/flutter_test.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/features/builder/canvas_state.dart';

Garment g(String id, Family f) => Garment(id: id, name: id, category: 'x', family: f, imagePath: null);

void main() {
  final tee = g('tee', Family.top), cargo = g('cargo', Family.bottom), runner = g('runner', Family.footwear), cap = g('cap', Family.accessory);

  CanvasModel three() => CanvasModel()
    ..add(tee)
    ..add(cargo)
    ..add(runner);

  group('disposition automatique', () {
    test('flat lay : haut en haut, bas au milieu, chaussures en bas, calques distincts', () {
      final l = autoLayout([runner, tee, cargo], LayoutTemplate.flatLay);
      final by = {for (final p in l) p.garment.id: p};
      expect(by['tee']!.y, lessThan(by['cargo']!.y));
      expect(by['cargo']!.y, lessThan(by['runner']!.y));
      expect({for (final p in l) p.z}.length, 3);
      expect(l.map((p) => p.garment.id), ['runner', 'tee', 'cargo'], reason: 'ordre de sélection conservé');
    });
    test('les 3 modèles placent toutes les pièces dans le cadre', () {
      for (final t in LayoutTemplate.values) {
        for (final p in autoLayout([tee, cargo, runner, cap], t)) {
          expect(p.x, inInclusiveRange(0, 1), reason: '$t ${p.garment.id}');
          expect(p.y, inInclusiveRange(0, 1), reason: '$t ${p.garment.id}');
        }
      }
    });
  });

  group('annuler / rétablir', () {
    test('ajouts, annulation, rétablissement', () {
      final m = three();
      expect(m.garments.length, 3);
      expect(m.undo(), isTrue);
      expect(m.garments.map((x) => x.id), ['tee', 'cargo']);
      expect(m.redo(), isTrue);
      expect(m.garments.length, 3);
      expect(m.redo(), isFalse);
    });
    test('une nouvelle action vide la pile « rétablir »', () {
      final m = three()..undo();
      expect(m.canRedo, isTrue);
      m.checkpoint();
      m.moveBy('tee', 0.1, 0);
      expect(m.canRedo, isFalse);
    });
    test('annuler restaure le transform exact', () {
      final m = three();
      final x0 = m.items.first.x;
      m.checkpoint();
      m.moveBy('tee', 0.2, 0.1);
      m.undo();
      expect(m.items.first.x, x0);
    });
    test('historique borné', () {
      final m = three();
      for (var i = 0; i < CanvasModel.maxHistory + 20; i++) {
        m.checkpoint();
        m.moveBy('tee', 0.001, 0);
      }
      var n = 0;
      while (m.undo()) {
        n++;
      }
      expect(n, CanvasModel.maxHistory);
    });
  });

  group('verrouillage', () {
    test('une pièce verrouillée ne bouge, ne tourne, ne grandit ni ne change de calque', () {
      final m = three()..toggleLock('cargo');
      final c = m.items[1];
      final before = (c.x, c.y, c.scale, c.rotation, c.z);
      expect(m.moveBy('cargo', 0.1, 0.1), isFalse);
      expect(m.scaleBy('cargo', 2), isFalse);
      expect(m.rotateBy('cargo', 15), isFalse);
      expect(m.shiftLayer('cargo', 1), isFalse);
      expect((c.x, c.y, c.scale, c.rotation, c.z), before);
      m.toggleLock('cargo');
      expect(m.moveBy('cargo', 0.1, 0), isTrue);
    });
    test('« Recadrer » conserve les verrous', () {
      final m = three()..toggleLock('tee');
      m.applyTemplate(LayoutTemplate.column);
      expect(m.items.first.locked, isTrue);
      expect(m.customized, isFalse);
    });
  });

  group('bornes des transforms', () {
    test('taille, position, rotation', () {
      final m = three();
      m.setScale('tee', 99);
      expect(m.items.first.scale, CanvasBounds.maxScale);
      m.setScale('tee', 0);
      expect(m.items.first.scale, CanvasBounds.minScale);
      m.moveBy('tee', 10, -10);
      expect(m.items.first.x, closeTo(CanvasBounds.maxPos, 1e-9));
      expect(m.items.first.y, closeTo(CanvasBounds.minPos, 1e-9));
      m.setRotation('tee', 200);
      expect(m.items.first.rotation, -160);
      m.setRotation('tee', -205);
      expect(m.items.first.rotation, 155);
      m.rotateBy('tee', 15);
      expect(m.items.first.rotation, 165, reason: 'les boutons vont au multiple de 15° suivant (B-069)');
    });
    test('calques : avant / arrière jusqu\'aux extrémités', () {
      final m = three();
      expect(m.shiftLayer('cargo', -1), isFalse, reason: 'déjà au fond');
      expect(m.shiftLayer('cargo', 1), isTrue);
      expect(m.byZ.map((p) => p.garment.id), ['tee', 'cargo', 'runner']);
      expect(m.shiftLayer('runner', 1), isFalse);
    });
    test('après personnalisation, une nouvelle pièce ne déplace pas les autres', () {
      final m = three();
      m.moveBy('tee', 0.1, 0);
      final x = m.items.first.x;
      m.add(cap);
      expect(m.items.first.x, x);
      expect(m.items.last.z, greaterThan(m.items.take(3).map((p) => p.z).reduce((a, b) => a > b ? a : b)));
    });
  });

  group('brouillon', () {
    test('sérialisation aller-retour', () {
      final m = three()..add(cap);
      m.moveBy('cap', 0.05, 0.02);
      m.rotateBy('tee', 30);
      m.toggleLock('cargo');
      final payload = m.toPayload(caption: 'nuit', keptGarmentId: 'cargo');
      final back = CanvasModel.parsePayload(payload);
      expect(back.caption, 'nuit');
      expect(back.keptGarmentId, 'cargo');
      expect(back.template, LayoutTemplate.flatLay);
      expect(back.customized, isTrue);
      expect(back.items.length, 4);
      for (final (i, p) in back.items.indexed) {
        final o = m.items[i];
        expect(p.garment.id, o.garment.id);
        expect(p.garment.family, o.garment.family);
        expect(p.x, closeTo(o.x, 1e-9));
        expect(p.y, closeTo(o.y, 1e-9));
        expect(p.scale, closeTo(o.scale, 1e-9));
        expect(p.rotation, closeTo(o.rotation, 1e-9));
        expect(p.z, o.z);
        expect(p.locked, o.locked);
      }
    });
    test('load() remplace le contenu et vide l\'historique', () {
      final m = three();
      final other = CanvasModel()..add(cap);
      m.load(other.items);
      expect(m.garments.map((x) => x.id), ['cap']);
      expect(m.canUndo, isFalse);
    });
    test('payload vide ou ancien : valeurs par défaut', () {
      final p = CanvasModel.parsePayload({});
      expect(p.items, isEmpty);
      expect(p.template, LayoutTemplate.flatLay);
    });
  });
}
