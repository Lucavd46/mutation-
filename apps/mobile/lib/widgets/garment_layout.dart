import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;
import '../core/models.dart';
import 'garment_boxes.g.dart';

/// Tailles réelles et disposition automatique, communes au Fit Builder et au rendu (`FlatLay`).
/// Le repère ne change pas : x, y = centre de l'IMAGE, scale 1 = image large de 50 % du canvas 9:16.

/// Modèles de disposition du canvas 9:16.
enum LayoutTemplate { flatLay, column, stacked }

const _ar = 16 / 9; // hauteur / largeur du canvas

/// Encombrement réel à plat, en cm (largeur maximale, hauteur).
Size garmentCm(Garment g) => switch (g.category) {
      'tshirt' => const Size(88, 70),
      'maillot' => const Size(88, 74),
      'hoodie' => const Size(88, 72),
      'pull' => const Size(88, 68),
      'veste' => const Size(88, 72),
      'manteau' => const Size(92, 98),
      'jean' || 'cargo' => const Size(74, 104),
      'baggy' => const Size(80, 104),
      'jogging' => const Size(74, 102),
      'short' => const Size(60, 50),
      'chaussures' => const Size(34, 30),
      'casquette' => const Size(28, 28),
      'bonnet' => const Size(26, 26),
      'lunettes' => const Size(18, 18), // un peu agrandies : 14 cm seraient illisibles en vignette
      'sac' => const Size(44, 44),
      'bijoux' => const Size(24, 24),
      'accessoire' => const Size(32, 32),
      _ => switch (g.family) {
          Family.top => const Size(88, 70),
          Family.outerwear => const Size(90, 85),
          Family.bottom => const Size(76, 104),
          Family.footwear => const Size(34, 30),
          Family.accessory => const Size(28, 28),
        },
    };

(int, int, int, int)? _measured(Garment g) {
  final path = g.imagePath;
  if (path == null || !path.contains('/static/garments/')) return null;
  return garmentBoxes[path.split('/').last.split('.').first];
}

/// Partie visible de l'image, en fraction du carré affiché. Image inconnue (import, nouvelle pièce) :
/// la photo entière si ses dimensions sont connues, sinon une boîte centrée aux proportions du vêtement.
Rect garmentBox(Garment g) {
  final m = _measured(g);
  if (m != null) return Rect.fromLTWH(m.$1 / 1000, m.$2 / 1000, m.$3 / 1000, m.$4 / 1000);
  final known = (g.imagePath ?? '').contains('/static/garments/') ? null : g.imageAspect;
  final cm = garmentCm(g);
  final a = known ?? cm.width / cm.height;
  final side = known == null ? 0.86 : 1.0;
  return Rect.fromCenter(center: const Offset(0.5, 0.5), width: side * math.min(1, a), height: side * math.min(1, 1 / a));
}

/// Côté de l'image (fraction de la largeur du canvas) pour que la pièce ait sa taille réelle à [k] par cm.
double _side(Garment g, double k) {
  final box = garmentBox(g), cm = garmentCm(g);
  // Une photo importée garde son fond : sa largeur dit peu de chose de celle du vêtement.
  final maxW = cm.width * (_measured(g) == null ? 1.25 : 1);
  return k * math.min(cm.height / box.height, maxW / box.width);
}

/// Rectangle englobant de la partie visible d'une pièce posée (rotation comprise), en fraction du canvas.
Rect visibleBounds(Placement p) {
  final side = p.scale * 0.5;
  final box = garmentBox(p.garment);
  final a = p.rotation * math.pi / 180, cos = math.cos(a), sin = math.sin(a);
  final dx = (box.center.dx - 0.5) * side, dy = (box.center.dy - 0.5) * side;
  final w = box.width * side, h = box.height * side;
  return Rect.fromCenter(
    center: Offset(p.x + dx * cos - dy * sin, p.y + (dx * sin + dy * cos) / _ar),
    width: w * cos.abs() + h * sin.abs(),
    height: (w * sin.abs() + h * cos.abs()) / _ar,
  );
}

/// Disposition automatique : toutes les pièces d'une tenue partagent la même échelle (cm → canvas).
List<Placement> autoLayout(List<Garment> garments, [LayoutTemplate t = LayoutTemplate.flatLay]) {
  final tops = garments.where((g) => g.family == Family.top || g.family == Family.outerwear).toList()
    ..sort((a, b) => a.family.index.compareTo(b.family.index));
  final bottoms = garments.where((g) => g.family == Family.bottom).toList();
  final shoes = garments.where((g) => g.family == Family.footwear).toList();
  final acc = garments.where((g) => g.family == Family.accessory).toList();
  final out = <String, Placement>{};
  var z = 0;

  double visW(Garment g, double k) => garmentBox(g).width * _side(g, k);
  double visH(Garment g, double k) => garmentBox(g).height * _side(g, k); // en fraction de la LARGEUR
  /// Pose la partie VISIBLE de la pièce au centre (cx, cy), quelles que soient les marges de l'image.
  void put(Garment g, double cx, double cy, double k) {
    final side = _side(g, k), c = garmentBox(g).center;
    out[g.id] = Placement(garment: g, x: cx - (c.dx - 0.5) * side, y: cy - (c.dy - 0.5) * side / _ar, scale: side / 0.5, z: z++);
  }

  double inside(double x, double w) => w > 0.96 ? 0.5 : x.clamp(w / 2 + 0.02, 0.98 - w / 2).toDouble();
  double spread(int i, int n, double from, double to) => n == 1 ? 0.5 : from + (to - from) * i / (n - 1);

  switch (t) {
    case LayoutTemplate.flatLay:
      const k = 0.0085, tuck = 10 * k; // le haut recouvre 10 cm de la taille du bas
      // Trois rangées empilées ; une rangée vide garde sa place pour que la tenue ne saute pas.
      double rowH(List<Garment> row, double cm) => row.isEmpty ? cm * k : row.map((g) => visH(g, k)).reduce(math.max);
      final h = [rowH(tops, 70), rowH(bottoms, 104), rowH(shoes, 30)];
      final tucked = tops.isNotEmpty && bottoms.isNotEmpty ? tuck : 0.0;
      final sum = h[0] + h[1] + h[2] - tucked;
      final gap = math.min(0.03, 0.95 * _ar - sum); // négatif : les rangées se chevauchent
      var y = (_ar - sum - gap) / 2;
      for (final (r, row) in [tops, bottoms, shoes].indexed) {
        for (final (i, g) in row.indexed) {
          final (a, b) = const [(0.34, 0.66), (0.3, 0.7), (0.3, 0.7)][r];
          put(g, inside(spread(i, row.length, a, b), visW(g, k)), (y + h[r] / 2) / _ar + (r == 0 ? i * 0.02 : 0), k);
          out[g.id]!.z = const [100, 0, 200][r] + i; // bas, puis hauts, puis chaussures
        }
        y += h[r] + (r == 0 ? -tucked : gap);
      }
      // Accessoires de part et d'autre du bas, là où le canvas est libre.
      for (final (i, g) in acc.indexed) {
        put(g, inside(i.isEven ? 1 : 0, visW(g, k)), 0.54 + (i ~/ 2) * 0.2, k);
        out[g.id]!.z = 300 + i;
      }
    case LayoutTemplate.column:
      final mains = [...tops, ...bottoms, ...shoes];
      final n = mains.length;
      const gap = 0.02;
      final cm = mains.fold(0.0, (s, g) => s + visH(g, 1));
      final k = n == 0 ? 0.008 : math.min(0.008, (0.94 * _ar - gap * (n - 1)) / cm);
      var y = (_ar - cm * k - gap * math.max(0, n - 1)) / 2;
      for (final g in mains) {
        put(g, inside(0.38, visW(g, k)), (y + visH(g, k) / 2) / _ar, k);
        y += visH(g, k) + gap;
      }
      for (final (i, g) in acc.indexed) {
        put(g, inside(0.86, visW(g, math.max(k, 0.006))), 0.14 + i * 0.2, math.max(k, 0.006));
      }
    case LayoutTemplate.stacked:
      // Superposé : pièces principales qui se chevauchent sur l'axe central, accessoires en éventail.
      const k = 0.0092;
      for (final (i, g) in shoes.indexed) {
        put(g, 0.46 + 0.16 * i, 0.89, k);
      }
      for (final (i, g) in bottoms.indexed) {
        put(g, 0.5 + 0.06 * i, 0.57, k);
      }
      for (final (i, g) in tops.indexed) {
        put(g, inside(0.46 + 0.08 * i, visW(g, k)), 0.29 + 0.03 * i, k);
      }
      for (final (i, g) in acc.indexed) {
        put(g, inside(0.14 + 0.24 * (i % 4), visW(g, 0.008)), 0.1, 0.008);
      }
  }
  for (final (i, p) in (out.values.toList()..sort((a, b) => a.z.compareTo(b.z))).indexed) {
    p.z = i;
  }
  // Ordre d'origine conservé (la liste suit la sélection), z déjà attribué par calque.
  return [for (final g in garments) out[g.id]!];
}
