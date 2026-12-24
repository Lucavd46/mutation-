import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../core/api.dart';
import '../core/models.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'garment_layout.dart';

/// Composition « flat lay » à l'échelle réelle (prototype E, tour 3) : haut en haut, bas sous l'ourlet,
/// paire de chaussures en bas, accessoires sur les côtés (`garment_layout.dart`).
///
/// Avec [placements] (canvas édité dans le Fit Builder), les transforms enregistrés sont appliqués
/// (repère normalisé : x, y = centre ; scale 1 = 50 % de la largeur ; rotation en degrés ; ordre z).
/// Sans [placements], la disposition automatique du Fit Builder est utilisée, dans le même cadre 9:16.
class FlatLay extends ConsumerWidget {
  const FlatLay({super.key, required this.pieces, this.placements, this.highlightInherited = true, this.compact = false, this.marks = true, this.fullResolution = false});
  final List<Piece> pieces;
  final List<Placement>? placements;
  final bool highlightInherited, compact, marks;

  /// À mettre quand le rendu est exporté en PNG plus grand que son affichage (studio, poster).
  final bool fullResolution;

  /// Rectangle (avant rotation) d'une pièce posée sur un canvas de taille [s].
  static Rect rectFor(Placement p, Size s) {
    final size = p.scale * 0.5 * s.width;
    return Rect.fromCenter(center: Offset(p.x * s.width, p.y * s.height), width: size, height: size);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final api = ref.watch(apiProvider);
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth, h = c.maxHeight;
      final own = placements;
      // Tenue composée librement : transforms enregistrés, tels quels. Sinon : même disposition automatique
      // (et mêmes tailles réelles) que le Fit Builder.
      final pl = own != null && own.isNotEmpty ? own : autoLayout([for (final p in pieces) p.garment]);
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
                    return FlatLayPiece(piece: p, url: p.garment.imagePath == null ? null : api.imageUrl(p.garment.imagePath!), highlight: highlightInherited && p.isInherited, compact: compact, fullResolution: fullResolution);
                  }),
                ),
              ),
          ])),
        ),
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
  const FlatLayPiece({super.key, required this.piece, required this.url, required this.highlight, required this.compact, this.fullResolution = false});
  final Piece piece;
  final String? url;
  final bool highlight, compact, fullResolution;

  /// Largeur de décodage : celle de l'affichage, par paliers (les fichiers font 800 px ; un arbre en
  /// décodait des dizaines en pleine taille, ≈ 2,4 Mo chacune).
  static int? decodeWidth(double side, double dpr) {
    final px = side * dpr;
    for (final w in const [128, 256, 400, 600]) {
      if (px <= w) return w;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final side = c.maxWidth;
        final inner = url == null
            ? const SizedBox.shrink()
            : Image.network(
                url!,
                headers: Api.imageHeaders(url!),
                fit: BoxFit.contain,
                cacheWidth: fullResolution ? null : decodeWidth(side, MediaQuery.devicePixelRatioOf(context)),
                filterQuality: FilterQuality.medium,
                semanticLabel: piece.garment.name,
                errorBuilder: (_, _, _) => Center(child: Text(piece.garment.name, textAlign: TextAlign.center, style: MuText.monoSm)),
              );
        if (!highlight) return inner;
        // Le cadre épouse la partie visible du vêtement, pas le carré transparent de l'image.
        final box = garmentBox(piece.garment);
        final margin = compact ? 2.0 : 6.0;
        final r = Rect.fromLTWH(box.left * side, box.top * side, box.width * side, box.height * side).inflate(margin);
        return Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(child: inner),
          Positioned.fromRect(
            rect: r,
            child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: MuColors.acc, width: 1.4)))),
          ),
          if (!compact)
            Positioned(
              left: r.left, top: r.top,
              child: Container(
                color: MuColors.acc,
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                child: Text(piece.survivalStreak > 1 ? 'HÉRITÉE · SURVIE ×${piece.survivalStreak}' : 'HÉRITÉE', style: MuText.monoSm.copyWith(color: MuColors.onAcc, fontSize: 11)),
              ),
            ),
        ]);
      });
}
