import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/widgets/flat_lay.dart';

void main() {
  test('Une vignette ne décode jamais la photo pleine taille (P1-2, mémoire de l\'arbre)', () {
    expect(FlatLayPiece.decodeWidth(40, 2.625), 128);
    expect(FlatLayPiece.decodeWidth(90, 2.625), 256);
    expect(FlatLayPiece.decodeWidth(150, 2.625), 400);
    expect(FlatLayPiece.decodeWidth(400, 2.625), isNull); // plein format : fichier d'origine
  });

  testWidgets('L\'ombre de contact ne dessine jamais le bord de l\'image (B-064)', (t) async {
    await t.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: SizedBox(width: 200, height: 260, child: GarmentImage(url: null, asset: 'assets/welcome/hoodie_grey.webp', side: 200, shadow: true))),
    ));
    final tinted = find.byWidgetPredicate((w) => w is Image && w.color != null);
    expect(tinted, findsOneWidget); // une ombre, aucun contour ajouté à la photo
    for (final e in tinted.evaluate()) {
      final clip = find.ancestor(of: find.byWidget(e.widget), matching: find.byType(ClipRect));
      final r = t.widget<ClipRect>(clip.first).clipper!.getClip(t.getSize(clip.first));
      // Image carrée de 200, centrée dans 200 × 260 : ses quatre bords (0, 200, 30, 230) sont en dehors.
      expect(r, const Rect.fromLTRB(6, 36, 194, 224));
    }
  });
}
