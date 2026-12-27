import 'dart:math' as math;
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
///
/// Avec [fit], la tenue entière est agrandie d'un seul tenant jusqu'à ses contours visibles (D-073) : les
/// proportions entre pièces et la composition enregistrée ne changent pas, seul l'affichage se rapproche.
class FlatLay extends ConsumerWidget {
  const FlatLay({super.key, required this.pieces, this.placements, this.highlightInherited = true, this.compact = false, this.background = true, this.fullResolution = false, bool? fit, this.onInheritedTap, this.dimmed = const {}}) : fit = fit ?? !fullResolution;
  final List<Piece> pieces;

  /// Pièces estompées (par identifiant de vêtement) : non concernées par le choix en cours.
  final Set<String> dimmed;

  /// Touche sur la pièce héritée : ouvre sa vie.
  final VoidCallback? onInheritedTap;
  final List<Placement>? placements;
  final bool highlightInherited, compact, background;

  /// Agrandir jusqu'aux contours visibles. Jamais pour un export : l'image garde le cadre 9:16 du studio.
  final bool fit;

  /// À mettre quand le rendu est exporté en PNG plus grand que son affichage (studio, poster).
  final bool fullResolution;

  /// Rectangle (avant rotation) d'une pièce posée sur un canvas de taille [s].
  static Rect rectFor(Placement p, Size s) {
    final size = p.scale * 0.5 * s.width;
    return Rect.fromCenter(center: Offset(p.x * s.width, p.y * s.height), width: size, height: size);
  }

  /// Agrandissement maximal : une tenue de deux petites pièces ne remplit pas l'écran.
  static const maxZoom = 1.35;

  /// Cadre 9:16 où dessiner la composition dans [bounds] : le cadre du studio, rapproché jusqu'à ce que la partie
  /// visible (coupée au bord du canvas, comme dans le studio) touche les marges. Jamais plus petit qu'avant.
  static Rect frameFor(List<Placement> items, Size bounds, {bool fit = true, double margin = 0.03}) {
    final base = applyBoxFit(BoxFit.contain, const Size(9, 16), bounds).destination;
    final frame = Alignment.center.inscribe(base, Offset.zero & bounds);
    if (!fit || items.isEmpty) return frame;
    final all = items.map(visibleBounds).reduce((a, b) => a.expandToInclude(b)).intersect(const Rect.fromLTWH(0, 0, 1, 1));
    if (all.width <= 0 || all.height <= 0) return frame;
    final pad = bounds.shortestSide * margin;
    final zoom = math.min((bounds.width - 2 * pad) / (all.width * base.width), (bounds.height - 2 * pad) / (all.height * base.height)).clamp(1.0, maxZoom);
    final size = base * zoom;
    double place(double extent, double visible, double centre, double room) {
      // Centré sur la partie visible, sans la faire sortir.
      final start = extent * (centre - visible / 2), end = extent * (centre + visible / 2);
      final wanted = room / 2 - extent * centre;
      return end - start > room ? (room - extent) / 2 : wanted;
    }
    return Offset(place(size.width, all.width, all.center.dx, bounds.width), place(size.height, all.height, all.center.dy, bounds.height)) & size;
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
      final bounds = Size(w, h);
      final frame = frameFor(pl, bounds, fit: fit);
      final byId = {for (final p in pieces) p.garment.id: p};
      return Stack(clipBehavior: Clip.hardEdge, children: [
        if (background) const Positioned.fill(child: FlatLayBackground()),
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

/// Fond neutre du flat lay : pierre en clair, gris moyen en sombre.
class FlatLayBackground extends StatelessWidget {
  const FlatLayBackground({super.key});
  @override
  Widget build(BuildContext context) => ColoredBox(color: MuColors.support);
}

/// Image d'une pièce. En vignette, un filet fin entoure la pièce héritée ; en grand, son étiquette suffit.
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
        final inner = piece.garment.isWithdrawn ? Center(child: FittedBox(fit: BoxFit.scaleDown, child: MuTag('Pièce retirée'))) : GarmentImage(
          url: url, side: side, cacheWidth: width, shadow: !compact,
          label: piece.garment.name,
          fallback: Center(child: Text(piece.garment.name, textAlign: TextAlign.center, style: MuText.caption)),
        );
        if (!highlight || !compact) return inner;
        // Le cadre épouse la partie visible du vêtement, pas le carré transparent de l'image.
        final r = frameOf(piece.garment, side, 2);
        return Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(child: inner),
          Positioned.fromRect(
            rect: r,
            child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: MuColors.onSupport.withValues(alpha: 0.7)), borderRadius: MuRadius.tag))),
          ),
        ]);
      });

  static Rect frameOf(Garment g, double side, double margin) {
    final box = garmentBox(g);
    return Rect.fromLTWH(box.left * side, box.top * side, box.width * side, box.height * side).inflate(margin);
  }
}

/// « Héritée », en bas à gauche de la pièce : le haut recouvre la ceinture.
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
              decoration: BoxDecoration(color: MuColors.s1, borderRadius: MuRadius.tag, border: Border.all(color: MuColors.line2)),
              constraints: BoxConstraints(maxWidth: (room - r.left).clamp(60, double.infinity)),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(piece.survivalStreak > 1 ? 'Héritée · survie ×${piece.survivalStreak}' : 'Héritée', textScaler: TextScaler.noScaling, style: MuText.caption.copyWith(color: MuColors.tx))),
            )),
          ),
        ]);
      });
}

/// Vêtement détouré, posé par une ombre de contact légère. C'est une photo 2D : aucun contour, aucun faux relief.
class GarmentImage extends StatelessWidget {
  const GarmentImage({super.key, required this.url, this.asset, required this.side, this.cacheWidth, this.shadow = false, this.label, this.fallback = const SizedBox.shrink()});
  final String? url, asset;
  final double side;
  final int? cacheWidth;
  final bool shadow;
  final String? label;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    if (url == null && asset == null) return const SizedBox.shrink();
    final source = asset != null ? AssetImage(asset!) as ImageProvider : NetworkImage(url!, headers: Api.imageHeaders(url!));
    final image = ResizeImage.resizeIfNeeded(cacheWidth, null, source);
    final photo = Image(image: image, fit: BoxFit.contain, filterQuality: FilterQuality.medium, semanticLabel: label, excludeFromSemantics: label == null, errorBuilder: (_, _, _) => fallback);
    // Photo importée : fond opaque, l'ombre serait celle de son rectangle.
    if (!shadow || asset == null && !url!.contains('/static/garments/')) return photo;
    final d = (side * 0.012).clamp(1.0, 4.0).toDouble();
    return Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
      ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: d, sigmaY: d),
        child: Transform.translate(
          offset: Offset(0, d * 1.4),
          child: ClipRect(clipper: const _InsideImage(), child: Image(image: image, fit: BoxFit.contain, color: MuColors.shadow, colorBlendMode: BlendMode.srcIn, excludeFromSemantics: true, errorBuilder: (_, _, _) => const SizedBox.shrink())),
        ),
      ),
      photo,
    ]);
  }
}

/// Un vêtement seul, cadré sur sa partie visible : les marges vides de la photo ne le rapetissent plus.
/// Chaussures et accessoires gardent un peu d'air, pour ne pas paraître plus gros qu'une veste.
class GarmentShot extends StatelessWidget {
  const GarmentShot({super.key, required this.garment, required this.url, this.asset, this.shadow = false, this.label, this.padding = 0.07, this.fallback = const SizedBox.shrink()});
  final Garment garment;
  final String? url, asset;
  final bool shadow;
  final String? label;
  /// Marge autour du vêtement, en part du petit côté.
  final double padding;
  final Widget fallback;

  static double sizeOf(Garment g) => switch (g.family) { Family.footwear => 0.86, Family.accessory => 0.78, _ => 1 };

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final box = garmentBox(garment), room = Size(c.maxWidth, c.maxHeight), k = sizeOf(garment) * (1 - 2 * padding);
        final side = math.min(room.width * k / box.width, room.height * k / box.height);
        return Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned(
            left: room.width / 2 - box.center.dx * side, top: room.height / 2 - box.center.dy * side, width: side, height: side,
            child: GarmentImage(url: url, asset: asset, side: side, cacheWidth: FlatLayPiece.decodeWidth(side, MediaQuery.devicePixelRatioOf(context)), shadow: shadow, label: label, fallback: fallback),
          ),
        ]);
      });
}

/// Coupe le bord transparent de la copie teintée : certains rendus graphiques y tracent un trait d'un pixel,
/// donc un rectangle autour du vêtement (B-064). Les photos du catalogue gardent au moins 4 % de marge vide
/// (vérifié par `scripts/catalog/test_catalog.py`), la coupe ne touche jamais le vêtement.
class _InsideImage extends CustomClipper<Rect> {
  const _InsideImage();
  @override
  Rect getClip(Size size) => Rect.fromCenter(center: size.center(Offset.zero), width: size.shortestSide * 0.94, height: size.shortestSide * 0.94);
  @override
  bool shouldReclip(covariant CustomClipper<Rect> oldClipper) => false;
}
