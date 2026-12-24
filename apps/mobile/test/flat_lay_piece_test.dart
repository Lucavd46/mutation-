import 'package:flutter_test/flutter_test.dart';
import 'package:mutation/widgets/flat_lay.dart';

void main() {
  test('Une vignette ne décode jamais la photo pleine taille (P1-2, mémoire de l\'arbre)', () {
    expect(FlatLayPiece.decodeWidth(40, 2.625), 128);
    expect(FlatLayPiece.decodeWidth(90, 2.625), 256);
    expect(FlatLayPiece.decodeWidth(150, 2.625), 400);
    expect(FlatLayPiece.decodeWidth(400, 2.625), isNull); // plein format : fichier d'origine
  });
}
