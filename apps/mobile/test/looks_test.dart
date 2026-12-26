// Lot 04 : « Proposer trois looks ». Calcul local, explicable et reproductible, puis l'écran.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mutation/app.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/features/builder/looks.dart';
import 'package:mutation/features/builder/rules.dart';
import 'package:mutation/widgets/flat_lay.dart';
import 'builder_screen_test.dart' show loadFonts;
import 'first_try_test.dart' show FirstTryApi, boot, end, k, settle, tap;

Garment p(String id, Family f, [List<String> colors = const [], List<String> universes = const [], String? fit, String category = 'x']) =>
    Garment(id: id, name: id, category: category, family: f, imagePath: null, colors: colors, universes: universes, fit: fit);

/// Catalogue réduit mais varié : 4 familles, teintes et univers déclarés.
final catalog = [
  for (final (i, c) in ['noir', 'gris', 'blanc', 'bleu', 'rouge', 'beige'].indexed) ...[
    p('haut-$c', Family.top, [c], [i.isEven ? 'streetwear' : 'archive'], i.isEven ? 'ample' : 'ajustée', i.isEven ? 'hoodie' : 'tshirt'),
    p('bas-$c', Family.bottom, [c], [i.isEven ? 'streetwear' : 'workwear'], i.isEven ? 'baggy' : 'droite', i.isEven ? 'baggy' : 'jean'),
    p('chaussures-$c', Family.footwear, [c], [i.isEven ? 'workwear' : 'archive']),
    p('couche-$c', Family.outerwear, [c], ['streetwear', 'archive']),
  ],
];
Outfit parentOf(List<Garment> g) => Outfit.fromJson({
      'id': 'o', 'rootId': 'o', 'publishedAt': '2026-12-20T10:00:00Z', 'items': [for (final x in g) {'garment': x.toJson()}],
    });
Set<String> ids(Look l) => {for (final g in l.pieces) g.id};
String print3(LooksResult r) => [for (final l in r.looks) '${l.title}|${l.reason}|${(ids(l).toList()..sort()).join(',')}'].join('\n');

void main() {
  setUpAll(loadFonts);

  final jean = p('jean', Family.bottom, ['bleu'], ['streetwear'], 'baggy', 'baggy');
  final tee = p('tee', Family.top, ['noir'], ['archive']);
  final shoes = p('shoes', Family.footwear, ['blanc'], ['archive']);
  final parent = parentOf([tee, jean, shoes]);

  test('Cent graines : même graine, même résultat ; toujours valide ; trois looks distincts et expliqués', () {
    final outcomes = <String>{};
    for (var seed = 0; seed < 100; seed++) {
      final r = proposeLooks(catalog: [...catalog, tee, shoes], current: [jean], kept: jean, parent: parent, seed: seed);
      expect(print3(r), print3(proposeLooks(catalog: [...catalog, tee, shoes].reversed.toList(), current: [jean], kept: jean, parent: parent, seed: seed)),
          reason: 'l\'ordre du catalogue change avec les usages : il ne doit rien changer');
      expect(r.looks, hasLength(3), reason: 'graine $seed');
      expect({for (final l in r.looks) l.title}, hasLength(3));
      for (final l in r.looks) {
        expect(RuleCheck(l.pieces, parent: parent, kept: jean).ok, isTrue, reason: 'graine $seed, ${l.title}');
        expect(ids(l), contains('jean'));
        expect(ids(l).intersection({'tee', 'shoes'}), isEmpty, reason: 'jamais une autre pièce du parent');
        expect(l.reason, isNotEmpty);
      }
      for (final a in r.looks) {
        for (final b in r.looks) {
          if (!identical(a, b)) expect(ids(a).difference(ids(b)).length, greaterThanOrEqualTo(2), reason: 'graine $seed');
        }
      }
      outcomes.add(print3(r));
    }
    expect(outcomes.length, greaterThan(5), reason: 'la graine change vraiment les idées');
  });

  test('La raison annoncée est vraie : teintes et univers', () {
    final r = proposeLooks(catalog: catalog, current: [jean], kept: jean, parent: parent, seed: 3);
    Look of(String t) => r.looks.firstWhere((l) => l.title == t);
    for (final g in of('Ton sur ton').pieces) { expect(closeShades['bleu'], contains(mainShade(g)), reason: g.id); }
    expect(of('Contraste').pieces.any((g) => contrastShades['bleu']!.contains(mainShade(g))), isTrue);
    final universe = of('Autre univers').pieces.where((g) => g.id != 'jean').map((g) => g.universes.toSet()).reduce((a, b) => a.intersection(b));
    expect(universe.difference(jean.universes.toSet()), isNotEmpty);
  });

  test('Verrous et accessoires respectés ; la couche n\'est relancée que s\'il y en a une', () {
    final locked = catalog.firstWhere((g) => g.id == 'haut-rouge'), cap = p('cap', Family.accessory);
    final r = proposeLooks(catalog: catalog, current: [jean, locked, cap, catalog.firstWhere((g) => g.id == 'couche-gris')], locked: {'haut-rouge'}, kept: jean, parent: parent, seed: 1);
    expect(r.looks, isNotEmpty);
    for (final l in r.looks) {
      expect(ids(l), containsAll(['jean', 'haut-rouge', 'cap']));
      expect(l.pieces.where((g) => g.family == Family.outerwear), hasLength(1));
    }
    final without = proposeLooks(catalog: catalog, current: [jean], kept: jean, parent: parent, seed: 1);
    expect(without.looks.every((l) => l.pieces.every((g) => g.family != Family.outerwear)), isTrue);
  });

  test('Relancer une seule famille : le reste ne bouge pas ; sans autre choix, rien', () {
    final r = proposeLooks(catalog: catalog, current: [jean], kept: jean, parent: parent, seed: 1);
    for (final l in r.looks) {
      final next = reroll(l, Family.top, catalog: catalog, kept: jean, parent: parent, seed: 1);
      if (next == null) continue;
      expect(next.title, l.title);
      expect(ids(next).difference(ids(l)), hasLength(1));
      expect(next.pieces.where((g) => g.family != Family.top).map((g) => g.id), l.pieces.where((g) => g.family != Family.top).map((g) => g.id));
      expect(RuleCheck(next.pieces, parent: parent, kept: jean).ok, isTrue);
    }
    final tiny = [p('h', Family.top), p('c', Family.footwear)];
    final only = proposeLooks(catalog: tiny, current: [jean], kept: jean, parent: parent, seed: 1);
    expect(only.looks, hasLength(1), reason: 'une seule tenue possible, une seule proposée');
    expect(reroll(only.looks.single, Family.top, catalog: tiny, kept: jean, parent: parent, seed: 1), isNull);
  });

  test('Sans couleur ni univers : des coupes, jamais une raison inventée ; deux possibles, deux montrés', () {
    final plain = [for (final i in [1, 2]) ...[p('h$i', Family.top), p('b$i', Family.bottom), p('c$i', Family.footwear)]];
    final r = proposeLooks(catalog: plain, current: const [], seed: 9);
    expect(r.looks, hasLength(2));
    for (final l in r.looks) { expect(l.title, isNot(anyOf('Ton sur ton', 'Contraste', 'Autre univers'))); }
  });

  test('Impossible : dit quel verrou retirer, ou ce qui manque', () {
    String? why(List<Garment> current, Set<String> locked, [List<Garment>? from]) {
      final r = proposeLooks(catalog: from ?? catalog, current: current, locked: locked, kept: jean, parent: parent, seed: 1);
      expect(r.looks, isEmpty);
      return r.obstacle;
    }
    expect(why([jean, tee], {'tee'}), allOf(contains('Déverrouille'), contains('tee')));
    final many = [jean, for (final c in ['noir', 'gris', 'blanc', 'bleu', 'rouge']) catalog.firstWhere((g) => g.id == 'haut-$c')];
    expect(why(many, {for (final g in many) g.id}), contains('Déverrouille'));
    expect(why([jean], {}, [for (final g in catalog) if (g.family != Family.footwear) g]), contains('chaussures'));
  });

  testWidgets('Studio : une touche essaie le look, une seule annulation rend la tenue d\'avant', (t) async {
    await boot(t, me: 'neo', setup: (a) => a.looks = true);
    ProviderScope.containerOf(t.element(find.byType(MutationApp))).read(routerProvider).push('/mutate/o1?keep=jean');
    await settle(t);
    Set<String> on() => {for (final x in t.widget<FlatLay>(find.byType(FlatLay).last).placements!) x.garment.id};
    expect(on(), {'jean'});
    await tap(t, 'builder.looks');
    expect(k('look.0'), findsOneWidget);
    await tap(t, 'look.0.try');
    expect(on().length, greaterThanOrEqualTo(3));
    expect(on(), contains('jean'));
    expect(on(), isNot(contains('tee')));
    await t.tap(k('builder.undo'));
    await settle(t);
    expect(on(), {'jean'});
    await end(t);
  });

  testWidgets('Premier essai : « Voir trois idées » mène aux looks, publiable sans composer', (t) async {
    final FirstTryApi api = await boot(t, me: 'neo', setup: (a) => a.looks = true);
    await tap(t, 'feed.guide');
    await tap(t, 'keep.jean');
    await tap(t, 'try.ideas');
    await tap(t, 'look.0.reroll.top');
    await tap(t, 'look.0.try');
    await tap(t, 'builder.preview');
    await tap(t, 'compare.publish');
    expect(api.sent.single.$2, 'jean');
    await end(t);
  });
}
