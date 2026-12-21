import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../core/api.dart';
import '../core/models.dart';
import '../core/session.dart';
import '../core/theme.dart';

/// Composition « flat lay » à l'échelle réelle approximative (prototype E, tour 3) :
/// haut en haut, bas sous l'ourlet, paire de chaussures en bas, accessoires en colonne.
/// Les hauteurs relatives suivent les tailles à plat : un pantalon ≈ 3,5 × une basket.
///
/// Avec [placements] (canvas édité dans le Fit Builder), les transforms enregistrés sont appliqués
/// (repère normalisé : x, y = centre ; scale 1 = 50 % de la largeur ; rotation en degrés ; ordre z).
/// Sans [placements], la disposition automatique historique est utilisée.
class FlatLay extends ConsumerWidget {
  const FlatLay({super.key, required this.pieces, this.placements, this.highlightInherited = true, this.compact = false, this.marks = true});
  final List<Piece> pieces;
  final List<Placement>? placements;
  final bool highlightInherited, compact, marks;

  /// Rectangle (avant rotation) d'une pièce posée sur un canvas de taille [s].
  static Rect rectFor(Placement p, Size s) {
    final size = p.scale * 0.5 * s.width;
    return Rect.fromCenter(center: Offset(p.x * s.width, p.y * s.height), width: size, height: size);
  }

  static const _h = {Family.top: 0.34, Family.outerwear: 0.38, Family.bottom: 0.44, Family.footwear: 0.14, Family.accessory: 0.12};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final api = ref.watch(apiProvider);
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth, h = c.maxHeight;
      final pl = placements;
      if (pl != null && pl.isNotEmpty) {
        // Même repère 9:16 que dans le studio, y compris dans une vignette carrée.
        final bounds = Size(w, h);
        final fitted = applyBoxFit(BoxFit.contain, const Size(9, 16), bounds);
        final frame = Alignment.center.inscribe(fitted.destination, Offset.zero & bounds);
        final byId = {for (final p in pieces) p.garment.id: p};
        return Stack(clipBehavior: Clip.hardEdge, children: [
          const Positioned.fill(child: FlatLayBackground()),
          if (marks) const Positioned.fill(child: _Marks()),
          Positioned.fromRect(
            rect: frame,
            child: ClipRect(child: Stack(children: [
              for (final t in [...pl]..sort((a, b) => a.z.compareTo(b.z)))
                Positioned.fromRect(
                  rect: rectFor(t, frame.size),
                  child: Transform.rotate(
                    angle: t.rotation * 3.141592653589793 / 180,
                    child: Builder(builder: (_) {
                      final p = byId[t.garment.id] ?? Piece(garment: t.garment, isInherited: false);
                      return FlatLayPiece(piece: p, url: p.garment.imagePath == null ? null : api.imageUrl(p.garment.imagePath!), highlight: highlightInherited && p.isInherited, compact: compact);
                    }),
                  ),
                ),
            ])),
          ),
        ]);
      }
      final tops = pieces.where((p) => p.garment.family == Family.top || p.garment.family == Family.outerwear).toList()
        ..sort((a, b) => a.garment.family.index.compareTo(b.garment.family.index));
      final bottoms = pieces.where((p) => p.garment.family == Family.bottom).toList();
      final shoes = pieces.where((p) => p.garment.family == Family.footwear).toList();
      final acc = pieces.where((p) => p.garment.family == Family.accessory).toList();
      final placed = <Widget>[];

      void put(Piece p, double cx, double cy, double rh, {double maxW = 0.62}) {
        final size = (h * rh).clamp(0.0, w * maxW).toDouble();
        placed.add(Positioned(
          left: w * cx - size / 2,
          top: h * cy - size / 2,
          width: size,
          height: size,
          child: FlatLayPiece(piece: p, url: p.garment.imagePath == null ? null : api.imageUrl(p.garment.imagePath!), highlight: highlightInherited && p.isInherited, compact: compact),
        ));
      }

      // Hauts : un seul centré, deux légèrement décalés (couche derrière).
      for (final (i, p) in tops.indexed) {
        final n = tops.length;
        final cx = n == 1 ? 0.5 : 0.36 + 0.28 * i / (n - 1);
        put(p, cx, 0.24 + i * 0.02, _h[p.garment.family]!, maxW: n == 1 ? 0.7 : 0.55);
      }
      for (final (i, p) in bottoms.indexed) {
        final n = bottoms.length;
        put(p, n == 1 ? 0.5 : 0.38 + 0.24 * i / (n - 1), 0.58, _h[Family.bottom]!, maxW: 0.6);
      }
      for (final (i, p) in shoes.indexed) {
        final n = shoes.length;
        put(p, n == 1 ? 0.5 : 0.32 + 0.36 * i / (n - 1), 0.88, _h[Family.footwear]!, maxW: 0.4);
      }
      for (final (i, p) in acc.indexed) {
        put(p, i.isEven ? 0.86 : 0.14, 0.1 + (i ~/ 2) * 0.16, _h[Family.accessory]!, maxW: 0.24);
      }
      return Stack(children: [
        const Positioned.fill(child: FlatLayBackground()),
        if (marks) const Positioned.fill(child: _Marks()),
        ...placed,
      ]);
    });
  }
}

/// Sol photo du flat lay (dégradé radial).
class FlatLayBackground extends StatelessWidget {
  const FlatLayBackground({super.key});
  @override
  Widget build(BuildContext context) => const DecoratedBox(
      decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(0, -0.2), radius: 1.1, colors: [Color(0xFF262624), MuColors.floor, Color(0xFF121211)], stops: [0, 0.55, 1])));
}

/// Repères d'angle du flat lay.
class FlatLayMarks extends StatelessWidget {
  const FlatLayMarks({super.key});
  @override
  Widget build(BuildContext context) => const _Marks();
}

class _Marks extends StatelessWidget {
  const _Marks();
  @override
  Widget build(BuildContext context) => IgnorePointer(child: CustomPaint(painter: _P()));
}

class _P extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = const Color(0x40F5F5F0)..strokeWidth = 1;
    const m = 12.0, l = 5.0;
    for (final o in [const Offset(m, m), Offset(s.width - m, m), Offset(m, s.height - m), Offset(s.width - m, s.height - m)]) {
      c.drawLine(o.translate(-l, 0), o.translate(l, 0), p);
      c.drawLine(o.translate(0, -l), o.translate(0, l), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Image d'une pièce (avec cadre « HÉRITÉE » si [highlight]).
class FlatLayPiece extends StatelessWidget {
  const FlatLayPiece({super.key, required this.piece, required this.url, required this.highlight, required this.compact});
  final Piece piece;
  final String? url;
  final bool highlight, compact;

  @override
  Widget build(BuildContext context) {
    final img = url == null
        ? const SizedBox.shrink()
        : Image.network(
            url!,
            headers: Api.imageHeaders(url!),
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            semanticLabel: piece.garment.name,
            errorBuilder: (_, _, _) => Center(child: Text(piece.garment.name, textAlign: TextAlign.center, style: MuText.monoSm)),
          );
    if (!highlight) return img;
    return Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: MuColors.acc, width: 1.2)))),
      Positioned.fill(child: Padding(padding: const EdgeInsets.all(4), child: img)),
      if (!compact)
        Positioned(
          left: -1, top: -1,
          child: Container(
            color: MuColors.acc,
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            child: Text(piece.survivalStreak > 1 ? 'HÉRITÉE · SURVIE ×${piece.survivalStreak}' : 'HÉRITÉE', style: MuText.monoSm.copyWith(color: MuColors.onAcc, fontSize: 10)),
          ),
        ),
    ]);
  }
}
