import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';

/// Une tenue vue depuis la pièce : la pièce ne bouge jamais, le reste change autour d'elle.
class PieceFrame extends ConsumerWidget {
  const PieceFrame({super.key, required this.pieceId, required this.garment, required this.node, this.background = true});
  final String pieceId;
  final Garment garment;
  final LineageNode node;
  final bool background;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final api = ref.watch(apiProvider);
    Widget render(Garment g, {bool kept = false}) => FlatLayPiece(
          piece: Piece(garment: g, isInherited: kept),
          url: g.imagePath == null ? null : api.imageUrl(g.imagePath!),
          highlight: kept, compact: true,
        );
    // Porteur masqué ou supprimé : la pièce garde sa place, sans rien montrer du reste.
    final hidden = node.ghost ? 'Tenue supprimée' : node.locked ? 'Tenue masquée' : null;
    final rest = hidden != null
        ? const <Garment>[]
        : [for (final p in node.pieces) if (p.originId != pieceId && p.garment.id != garment.id) p.garment];
    // Comme sur un corps : ce qui se porte en haut au-dessus de la pièce, bas et chaussures en dessous.
    final rows = [
      [for (final g in rest) if (g.family != Family.bottom && g.family != Family.footwear) g],
      [for (final f in const [Family.bottom, Family.footwear]) for (final g in rest) if (g.family == f) g],
    ];
    return Stack(alignment: Alignment.center, children: [
      if (background) const Positioned.fill(child: FlatLayBackground()),
      Positioned.fill(
        child: AnimatedSwitcher(
          duration: MuMotion.of(context, MuMotion.slow),
          child: Column(key: ValueKey(node.id), children: [
            for (final (row, garments) in rows.indexed) ...[
              if (row == 1) const Spacer(flex: 5),
              Expanded(
                flex: 3,
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  for (final g in garments)
                    Flexible(child: Padding(padding: const EdgeInsets.all(MuSpace.xs), child: AspectRatio(aspectRatio: 1, child: render(g)))),
                ]),
              ),
            ],
          ]),
        ),
      ),
      FractionallySizedBox(heightFactor: .5, child: AspectRatio(aspectRatio: 1, child: render(garment, kept: true))),
      if (hidden != null)
        Positioned(
          left: 20, bottom: 18,
          child: Row(children: [
            Icon(node.ghost ? MuIcons.removeCircle : MuIcons.private, size: 16, color: MuColors.onSupport),
            const SizedBox(width: 6),
            Text(hidden, style: MuText.label.copyWith(color: MuColors.tx)),
          ]),
        ),
    ]);
  }
}

String wearerName(LineageNode n) => n.ghost ? 'Tenue supprimée' : n.author == null ? 'Styliste masqué' : '@${n.author!.handle}';
