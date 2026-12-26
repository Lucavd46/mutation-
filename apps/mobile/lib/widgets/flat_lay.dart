import 'dart:ui' show ImageFilter;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../core/api.dart';
import '../core/models.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'garment_layout.dart';
import 'ui.dart';

/// Composition « flat lay » à l'échelle réelle (prototype E, tour 3) : haut en haut, bas sous l'ourlet,
/// paire de chaussures en bas, accessoires sur les côtés (`garment_layout.dart`).
///
/// Avec [placements] (canvas édité dans le Fit Builder), les transforms enregistrés sont appliqués
/// (repère normalisé : x, y = centre ; scale 1 = 50 % de la largeur ; rotation en degrés ; ordre z).
/// Sans [placements], la disposition automatique du Fit Builder est utilisée, dans le même cadre 9:16.
class FlatLay extends ConsumerWidget {
  const FlatLay({super.key, required this.pieces, this.placements, this.highlightInherited = true, this.compact = false, this.marks = true, this.background = true, this.fullResolution = false, this.onInheritedTap, this.dimmed = const {}});
  final List<Piece> pieces;

  /// Pièces estompées (par identifiant de vêtement) : non concernées par le choix en cours.
  final Set<String> dimmed;

  /// Touche sur la pièce héritée : ouvre sa vie.
  final VoidCallback? onInheritedTap;
  final List<Placement>? placements;
  final bool highlightInherited, compact, marks, background;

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
        if (background) const Positioned.fill(child: FlatLayBackground()),
        if (marks) const Positioned.fill(child: _Marks()),
        Positioned.fromRect(
          rect: frame,
          child: ClipRect(child: Stack(children: [
            // L'étiquette et la zone tactile passent après toutes les pièces : une veste posée au-dessus ne les coupe pas.
            for (final (t, tag) in [
              for (final t in [...pl]..sort((a, b) => a.z.compareTo(b.z))) (t, false),
              if (highlightInherited && !compact)
                for (final t in pl) if (byId[t.garment.id]?.isInherited ?? false) (t, true),
            ])
              Positioned.fromRect(
                rect: rectFor(t, frame.size),
                child: Transform.rotate(
                  angle: t.rotation * 3.141592653589793 / 180,
                  child: Builder(builder: (_) {
                    final p = byId[t.garment.id] ?? Piece(garment: t.garment, isInherited: false);
                    if (tag) return _InheritedTag(piece: p, onTap: onInheritedTap, room: frame.width - rectFor(t, frame.size).left);
                    final view = FlatLayPiece(piece: p, url: p.garment.imagePath == null ? null : api.imageUrl(p.garment.imagePath!), highlight: highlightInherited && p.isInherited, compact: compact, fullResolution: fullResolution);
                    return dimmed.contains(p.garment.id) ? Opacity(opacity: 0.22, child: view) : view;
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
      decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(0, -0.1), radius: 1.2, colors: [Color(0xFF55544F), Color(0xFF363633), Color(0xFF1A1A19)], stops: [0, 0.5, 1])));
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
        final width = fullResolution ? null : decodeWidth(side, MediaQuery.devicePixelRatioOf(context));
        // Pièce retirée : une étiquette à la place de la photo.
        final inner = piece.garment.isWithdrawn ? const Center(child: FittedBox(fit: BoxFit.scaleDown, child: MuTag('Pièce retirée'))) : GarmentImage(
          url: url, side: side, cacheWidth: width, shadow: !compact, rim: highlight ? MuColors.acc : GarmentImage.softRim,
          label: piece.garment.name,
          fallback: Center(child: Text(piece.garment.name, textAlign: TextAlign.center, style: MuText.monoSm)),
        );
        if (!highlight) return inner;
        // Le cadre épouse la partie visible du vêtement, pas le carré transparent de l'image.
        final r = frameOf(piece.garment, side, compact ? 2 : 6);
        return Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(child: inner),
          Positioned.fromRect(
            rect: r,
            child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: MuColors.acc, width: 1.4)))),
          ),
        ]);
      });

  static Rect frameOf(Garment g, double side, double margin) {
    final box = garmentBox(g);
    return Rect.fromLTWH(box.left * side, box.top * side, box.width * side, box.height * side).inflate(margin);
  }
}

/// « HÉRITÉE », en bas du cadre de la pièce : le haut recouvre la ceinture.
class _InheritedTag extends StatelessWidget {
  const _InheritedTag({required this.piece, required this.room, this.onTap});
  final Piece piece;
  final VoidCallback? onTap;
  /// Largeur libre entre le bord gauche de la pièce et celui du cadre, qui coupe ce qui dépasse.
  final double room;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        final r = FlatLayPiece.frameOf(piece.garment, c.maxWidth, 6);
        return Stack(clipBehavior: Clip.none, children: [
          if (onTap != null)
            Positioned.fromRect(
              rect: r,
              child: Semantics(
                button: true, label: 'Voir la vie de la pièce héritée, ${piece.garment.name}',
                child: GestureDetector(key: const Key('flat.inherited'), behavior: HitTestBehavior.opaque, onTap: onTap),
              ),
            ),
          Positioned(
            left: r.left, bottom: c.maxWidth - r.bottom,
            child: IgnorePointer(child: Container(
              color: MuColors.acc,
              constraints: BoxConstraints(maxWidth: (room - r.left).clamp(60, double.infinity)),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text('${piece.survivalStreak > 1 ? 'HÉRITÉE · SURVIE ×${piece.survivalStreak}' : 'HÉRITÉE'}${onTap == null ? '' : ' →'}', textScaler: TextScaler.noScaling, style: MuText.monoSm.copyWith(color: MuColors.onAcc, fontSize: 11))),
            )),
          ),
        ]);
      });
}

/// Vêtement détouré avec un fin contour clair (et une ombre) : une pièce noire reste lisible sur le sol
/// sombre. Le contour est la même image, teintée et décalée dans 4 directions : aucun téléchargement en plus.
class GarmentImage extends StatelessWidget {
  const GarmentImage({super.key, required this.url, this.asset, required this.side, this.cacheWidth, this.shadow = false, this.rim = softRim, this.label, this.fallback = const SizedBox.shrink()});
  static const softRim = Color(0x8CF5F5F0);
  final String? url, asset;
  final double side;
  final int? cacheWidth;
  final bool shadow;
  final Color rim;
  final String? label;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    if (url == null && asset == null) return const SizedBox.shrink();
    final source = asset != null ? AssetImage(asset!) as ImageProvider : NetworkImage(url!, headers: Api.imageHeaders(url!));
    final image = ResizeImage.resizeIfNeeded(cacheWidth, null, source);
    final photo = Image(image: image, fit: BoxFit.contain, filterQuality: FilterQuality.medium, semanticLabel: label, excludeFromSemantics: label == null, errorBuilder: (_, _, _) => fallback);
    // Photo importée : fond opaque, un contour dessinerait son rectangle.
    if (asset == null && !url!.contains('/static/garments/')) return photo;
    final o = (side * 0.004).clamp(0.6, 1.2).toDouble();
    Widget tint(Color c, double dx, double dy) => Positioned.fill(
          child: Transform.translate(
            offset: Offset(dx, dy),
            child: ClipRect(clipper: const _InsideImage(), child: Image(image: image, fit: BoxFit.contain, color: c, colorBlendMode: BlendMode.srcIn, excludeFromSemantics: true, errorBuilder: (_, _, _) => const SizedBox.shrink())),
          ),
        );
    return Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
      if (shadow) ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 5, sigmaY: 5), child: Stack(clipBehavior: Clip.none, children: [tint(const Color(0x99000000), 4, 8)])),
      tint(rim, -o, 0), tint(rim, o, 0), tint(rim, 0, -o), tint(rim, 0, o),
      photo,
    ]);
  }
}

/// Coupe le bord transparent des copies teintées : certains rendus graphiques y tracent un trait d'un pixel,
/// donc un rectangle autour du vêtement (B-064). Les photos du catalogue gardent au moins 4 % de marge vide
/// (vérifié par `scripts/catalog/test_catalog.py`), la coupe ne touche jamais le vêtement.
class _InsideImage extends CustomClipper<Rect> {
  const _InsideImage();
  @override
  Rect getClip(Size size) => Rect.fromCenter(center: size.center(Offset.zero), width: size.shortestSide * 0.94, height: size.shortestSide * 0.94);
  @override
  bool shouldReclip(covariant CustomClipper<Rect> oldClipper) => false;
}
