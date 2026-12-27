import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/widgets/flat_lay.dart';
import 'package:mutation/widgets/garment_layout.dart';

void main() {
  for (final (size, frame) in [
    (const Size(270, 480), const Rect.fromLTWH(0, 0, 270, 480)),
    (const Size(200, 160), const Rect.fromLTWH(55, 0, 90, 160)),
    (const Size(180, 400), const Rect.fromLTWH(0, 40, 180, 320)),
  ]) {
    testWidgets('B-034 · placements du studio conservés dans $size', (tester) async {
      final g = Garment(id: 'a', name: 'Paire', family: Family.footwear, category: 'SNEAKERS', imagePath: null);
      await tester.pumpWidget(ProviderScope(child: MaterialApp(home: Center(
        child: SizedBox.fromSize(size: size, child: FlatLay(
          fit: false,
          pieces: [Piece(garment: g, isInherited: false)],
          placements: [Placement(garment: g, x: .25, y: .875, scale: .4)],
        )),
      ))));
      final origin = tester.getTopLeft(find.byType(FlatLay));
      final piece = tester.getRect(find.byType(FlatLayPiece)).shift(-origin);
      expect(piece.center.dx, closeTo(frame.left + frame.width * .25, .001));
      expect(piece.center.dy, closeTo(frame.top + frame.height * .875, .001));
      expect(piece.width, closeTo(frame.width * .2, .001));
      expect(frame.contains(piece.bottomRight), isTrue);
    });
  }

  // D-073 : agrandir l'affichage ne touche ni aux proportions entre pièces, ni aux placements, ni à ce qui est visible.
  group('D-073 · agrandissement jusqu\'aux contours visibles', () {
    Garment g(String id, Family f) => Garment(id: id, name: id, family: f, category: 'x', imagePath: null);
    final outfit = [
      Placement(garment: g('t', Family.top), x: .5, y: .3, scale: .9),
      Placement(garment: g('j', Family.bottom), x: .48, y: .55, scale: .9, rotation: 12, z: 1),
      Placement(garment: g('c', Family.footwear), x: .5, y: .8, scale: .4, z: 2),
    ];

    test('un seul zoom, borné, jamais plus petit que le cadre du studio', () {
      for (final room in const [Size(270, 480), Size(400, 700), Size(130, 160), Size(148, 226), Size(328, 300)]) {
        final before = FlatLay.frameFor(outfit, room, fit: false), after = FlatLay.frameFor(outfit, room);
        final zoom = after.width / before.width;
        expect(after.height / before.height, closeTo(zoom, 1e-9), reason: 'aucune déformation');
        expect(zoom, inInclusiveRange(1 - 1e-9, FlatLay.maxZoom + 1e-9));
        // Même rapport de taille et même écart relatif entre deux pièces, avant et après.
        Rect at(Rect f, int i) => FlatLay.rectFor(outfit[i], f.size);
        expect(at(after, 0).width / at(after, 2).width, closeTo(at(before, 0).width / at(before, 2).width, 1e-9));
        expect((at(after, 1).center - at(after, 0).center) / zoom, offsetMoreOrLessEquals(at(before, 1).center - at(before, 0).center, epsilon: 1e-6));
      }
    });

    test('la tenue entière reste dans la place disponible', () {
      for (final room in const [Size(270, 480), Size(400, 700), Size(130, 160), Size(328, 300)]) {
        final f = FlatLay.frameFor(outfit, room);
        for (final p in outfit) {
          final v = visibleBounds(p).intersect(const Rect.fromLTWH(0, 0, 1, 1));
          final r = Rect.fromLTRB(f.left + v.left * f.width, f.top + v.top * f.height, f.left + v.right * f.width, f.top + v.bottom * f.height);
          expect((Offset.zero & room).inflate(0.01).expandToInclude(r), (Offset.zero & room).inflate(0.01), reason: '${p.garment.id} dans $room : $r');
        }
      }
    });

    test('un export garde le cadre 9:16 du studio', () => expect(const FlatLay(pieces: [], fullResolution: true).fit, isFalse));
  });
}
