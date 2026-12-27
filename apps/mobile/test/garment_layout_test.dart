import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/widgets/flat_lay.dart';
import 'package:mutation/widgets/garment_boxes.g.dart';
import 'package:mutation/widgets/garment_layout.dart';

/// Vrai catalogue du dépôt (mêmes champs que l'API).
List<Garment> realCatalog() {
  final cat = jsonDecode(File('../api/seed-data/catalog.json').readAsStringSync()) as Map<String, dynamic>;
  const api = {'haut': 'TOP', 'couche': 'OUTERWEAR', 'bas': 'BOTTOM', 'chaussures': 'FOOTWEAR', 'secondaire': 'ACCESSORY'};
  final family = {for (final c in cat['categories'] as List) c['id'] as String: api[c['family']]};
  return [
    for (final p in cat['pieces'] as List)
      Garment.fromJson({
        'id': p['slug'], 'name': p['name'], 'category': p['cat'], 'family': family[p['cat']], 'colors': p['colors'],
        'universes': p['universes'], 'fit': p['fit'],
        'image': {'width': 800, 'height': 800, 'variants': {'medium': '/static/garments/${p['file']}'}},
      }),
  ];
}

void main() {
  final all = realCatalog();
  Garment by(String slug) => all.firstWhere((g) => g.id == slug);
  final tee = by('tee_white_heavy');
  final jean = all.firstWhere((g) => g.name == 'Jean taille basse délavé');
  final shoes = all.firstWhere((g) => g.name == 'Baskets basses blanches');

  /// Hauteur visible sur le canvas, en fraction de sa largeur.
  double visH(Placement p) => visibleBounds(p).height * 16 / 9;
  double visW(Placement p) => visibleBounds(p).width;
  Placement placed(List<Placement> l, Garment g) => l.firstWhere((p) => p.garment.id == g.id);

  test('4-08 · chaque image du catalogue a sa boîte utile', () {
    expect([for (final g in all) if (!garmentBoxes.containsKey(g.imagePath!.split('/').last.split('.').first)) g.id], isEmpty,
        reason: 'relancer scripts/catalog/garment_boxes.py');
  });

  test('4-08 · proportions réelles dans les 3 modèles', () {
    final shorts = all.firstWhere((g) => g.name == 'Short ample kaki clair');
    final bag = all.firstWhere((g) => g.name == 'Sac à dos technique noir'), cap = all.firstWhere((g) => g.name == 'Casquette rouge délavée');
    final coat = all.firstWhere((g) => g.name == 'Manteau long en laine gris');
    for (final t in LayoutTemplate.values) {
      final l = autoLayout([tee, coat, jean, shorts, shoes, bag, cap], t);
      expect(visH(placed(l, jean)) / visH(placed(l, tee)), inInclusiveRange(1.35, 1.65), reason: '$t jean / t-shirt');
      expect(visH(placed(l, coat)), greaterThan(visH(placed(l, tee)) * 1.15), reason: '$t');
      expect(visH(placed(l, shorts)), lessThan(visH(placed(l, jean)) * 0.6), reason: '$t');
      expect(visW(placed(l, shorts)) / visW(placed(l, jean)), lessThan(1.5), reason: '$t');
      expect(visH(placed(l, jean)) / visH(placed(l, shoes)), inInclusiveRange(3, 4), reason: '$t');
      expect(visH(placed(l, bag)), greaterThan(visH(placed(l, cap)) * 1.3), reason: '$t');
    }
  });

  test('4-08 · toutes les pièces du catalogue restent dans des proportions et un cadre plausibles', () {
    for (final g in all) {
      for (final t in LayoutTemplate.values) {
        final others = [if (g.family != Family.top) tee, if (g.family != Family.bottom) jean, if (g.family != Family.footwear) shoes];
        for (final p in autoLayout([g, ...others], t)) {
          final b = visibleBounds(p);
          expect(p.scale, inInclusiveRange(0.2, 3.0), reason: '${g.id} $t');
          expect(b.left, greaterThan(-0.05), reason: '${g.id} $t');
          expect(b.right, lessThan(1.05), reason: '${g.id} $t');
          expect(b.top, greaterThan(-0.05), reason: '${g.id} $t');
          expect(b.bottom, lessThan(1.05), reason: '${g.id} $t');
        }
      }
    }
  });

  test('4-08 · photo importée : proportions connues ou non, taille plausible', () {
    for (final (w, h) in [(600, 1024), (1024, 1024), (null, null)]) {
      final mine = Garment.fromJson({
        'id': 'moi', 'name': 'Mon jean', 'category': 'jean', 'family': 'BOTTOM', 'isPrivate': true,
        'image': {'width': w, 'height': h, 'variants': {'medium': '/v1/media/abc'}},
      });
      final l = autoLayout([tee, mine, shoes]);
      expect(visH(placed(l, mine)) / visH(placed(l, tee)), inInclusiveRange(1.2, 1.65), reason: '$w x $h');
      expect(garmentBox(Garment.fromJson(mine.toJson())), garmentBox(mine), reason: 'conservé dans un brouillon');
    }
  });

  Future<Map<String, Rect>> render(WidgetTester t, List<Garment> gs, List<Placement>? placements) async {
    await t.pumpWidget(ProviderScope(child: MaterialApp(home: Center(child: SizedBox(width: 270, height: 480, child: FlatLay(
      fit: false,
      pieces: [for (final g in gs) Piece(garment: g, isInherited: false)], placements: placements,
    ))))));
    final origin = t.getTopLeft(find.byType(FlatLay));
    return {for (final w in t.widgetList<FlatLayPiece>(find.byType(FlatLayPiece))) w.piece.garment.id: t.getRect(find.byWidget(w)).shift(-origin)};
  }

  // Sans image : aucun chargement réseau, la géométrie seule est vérifiée.
  Garment bare(String id, String category, Family f) => Garment(id: id, name: id, category: category, family: f, imagePath: null);
  final outfit = [bare('t', 'tshirt', Family.top), bare('j', 'jean', Family.bottom), bare('c', 'chaussures', Family.footwear), bare('b', 'sac', Family.accessory)];

  testWidgets('4-08 · éditeur et rendu : même disposition automatique', (t) async {
    final auto = await render(t, outfit, null), edited = await render(t, outfit, autoLayout(outfit));
    expect(auto.keys, unorderedEquals(['t', 'j', 'c', 'b']));
    for (final id in auto.keys) {
      expect(auto[id], edited[id]);
    }
  });

  testWidgets('4-08 · tenue déjà publiée : le transform enregistré donne exactement le même rectangle', (t) async {
    final r = await render(t, outfit, [
      Placement(garment: outfit[0], x: .5, y: .24, scale: 1.2088888888888889),
      Placement(garment: outfit[1], x: -.2, y: 1.2, scale: 3, z: 1),
    ]);
    // Formule historique : côté = scale × 50 % de la largeur, centré en (x, y).
    void same(Rect a, Rect b) {
      for (final (u, v) in [(a.left, b.left), (a.top, b.top), (a.width, b.width), (a.height, b.height)]) {
        expect(u, closeTo(v, 1e-3));
      }
    }
    same(r['t']!, Rect.fromCenter(center: const Offset(135, 115.2), width: 163.2, height: 163.2));
    same(r['j']!, Rect.fromCenter(center: const Offset(-54, 576), width: 405, height: 405));
  });
}
