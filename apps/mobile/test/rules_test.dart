import 'package:flutter_test/flutter_test.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/features/builder/rules.dart';
import 'package:mutation/features/lineage/lineage_screen.dart';

Garment g(String id, Family f) => Garment(id: id, name: id, category: 'x', family: f, imagePath: null);

Outfit parentOf(List<Garment> gs) => Outfit(
      id: 'p', author: null, caption: null, pieces: [for (final x in gs) Piece(garment: x, isInherited: false)],
      parentId: null, rootId: 'p', lineageCode: 'MT-TEST', generation: 0, children: 0, descendants: 0, likes: 0,
      canMutate: true, myMutationId: null, cannotMutateReason: null, isDemo: false, publishedAt: DateTime(2026),
    );

void main() {
  final tee = g('tee', Family.top), jacket = g('jacket', Family.outerwear), cargo = g('cargo', Family.bottom);
  final jean = g('jean', Family.bottom), runner = g('runner', Family.footwear), derby = g('derby', Family.footwear);
  final cap = g('cap', Family.accessory);

  group('règle D-002 côté client', () {
    test('une tenue valide : haut + bas + chaussures', () {
      expect(RuleCheck([tee, cargo, runner, cap]).ok, isTrue);
    });
    test('il manque les chaussures', () {
      final rc = RuleCheck([tee, cargo, jean]);
      expect(rc.hasShoes, isFalse);
      expect(rc.ok, isFalse);
    });
    test('les accessoires ne comptent pas comme pièces principales', () {
      expect(RuleCheck([tee, cargo, cap]).mains, 2);
      expect(RuleCheck([tee, cargo, cap]).ok, isFalse);
    });
    test('mutation : une seule pièce principale du parent survit', () {
      final parent = parentOf([jacket, cargo, runner, cap]);
      expect(RuleCheck([cargo, tee, derby], parent: parent, kept: cargo).ok, isTrue);
      final twoKept = RuleCheck([cargo, jacket, derby], parent: parent, kept: cargo);
      expect(twoKept.forbidden, containsAll(['jacket', 'runner']));
      expect(twoKept.ok, isFalse);
      // l'accessoire du parent reste libre
      expect(RuleCheck([cargo, tee, derby, cap], parent: parent, kept: cargo).ok, isTrue);
    });
  });

  group('disposition de l\'arbre', () {
    LineageNode n(String id, String? parent, int gen) => LineageNode(id: id, parentId: parent, generation: gen, author: null,
        inherited: null, survivalStreak: 0, children: 0, descendants: 0, pieces: const []);
    test('le parent est centré au-dessus de ses enfants, une génération par rangée', () {
      final lay = layoutTree([n('r', null, 0), n('a', 'r', 1), n('b', 'r', 1), n('c', 'a', 2)]);
      expect(lay.pos['r']!.dy, 0);
      expect(lay.pos['a']!.dy, lay.pos['b']!.dy);
      expect(lay.pos['c']!.dy, greaterThan(lay.pos['a']!.dy));
      expect(lay.pos['r']!.dx, (lay.pos['a']!.dx + lay.pos['b']!.dx) / 2);
      expect(lay.pos['a']!.dx, isNot(lay.pos['b']!.dx));
    });
  });
}
