import 'package:flutter_test/flutter_test.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/features/builder/garment_search.dart';
import 'garment_layout_test.dart' show realCatalog;

void main() {
  final all = realCatalog();
  final index = [for (final g in all) GarmentIndex(g)];
  List<Garment> search(String q) => [for (final i in index) if (i.matches(searchTerms(q))) i.garment];

  test('4-09 · requête → nombre minimal de pièces', () {
    for (final (q, min) in [
      ('vestes', 12), ('sneakers', 8), ('baskets', 8), ('veste noire', 2), ('noir jean', 4), ('Jeans noirs', 4), ('streetwear', 53),
      ('jeans', 24), ('noir', 52), ('t-shirt', 20), ('tee shirt blanc', 2), ('T SHIRTS', 20), ('pantalon large', 2), ('chaussures', 26),
      ('bottines', 3), ('slip on', 4), ('slipon', 4), ('cotele caramel', 1), ('sac à dos', 1), ('sweat', 7), ('japon', 6), ('casq', 9), ('bleu marine', 5),
    ]) {
      expect(search(q).length, greaterThanOrEqualTo(min), reason: q);
    }
  });

  test('4-09 · tous les mots comptent, sans faux positif au milieu d\'un mot', () {
    expect(search('noir jean').map((g) => g.id).toSet(), search('jean noir').map((g) => g.id).toSet());
    expect(search('noir jean').every((g) => g.category == 'jean' || g.name.contains('jean')), isTrue);
    expect(search('sneakers').every((g) => g.family == Family.footwear), isTrue);
    expect(search('ete'), isEmpty); // « été » trouvait des mots collés
    expect(search('introuvable'), isEmpty);
    expect(search('').length, all.length);
  });

  test('4-09 · chaque couleur déclarée appartient à une teinte de filtre', () {
    expect({for (final g in all) if (garmentShades(g).isEmpty) ...g.colors}.difference({'irisé'}), isEmpty);
    expect(garmentShades(Garment(id: 'a', name: 'a', category: 'hoodie', family: Family.top, imagePath: null, colors: const ['navy'])), {'bleu'});
  });
}
