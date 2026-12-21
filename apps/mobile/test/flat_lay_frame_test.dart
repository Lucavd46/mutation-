import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/widgets/flat_lay.dart';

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
}
