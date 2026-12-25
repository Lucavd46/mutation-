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
    final hidden = node.ghost ? 'TENUE SUPPRIMÉE' : node.locked ? 'TENUE MASQUÉE' : null;
    final rest = hidden != null
        ? const <Garment>[]
        : [for (final p in node.pieces) if (p.originId != pieceId && p.garment.id != garment.id) p.garment];
    return Stack(alignment: Alignment.center, children: [
      if (background) ...const [Positioned.fill(child: FlatLayBackground()), Positioned.fill(child: FlatLayMarks())],
      Positioned.fill(
        child: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 320),
          child: Column(key: ValueKey(node.id), children: [
            for (final row in [0, 1]) ...[
              if (row == 1) const Spacer(flex: 5),
              Expanded(
                flex: 3,
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  for (final (i, g) in rest.indexed)
                    if (i % 2 == row) Flexible(child: Padding(padding: const EdgeInsets.all(8), child: AspectRatio(aspectRatio: 1, child: render(g)))),
                ]),
              ),
            ],
          ]),
        ),
      ),
      FractionallySizedBox(heightFactor: .46, child: AspectRatio(aspectRatio: 1, child: render(garment, kept: true))),
      if (hidden != null)
        Positioned(
          left: 20, bottom: 18,
          child: Row(children: [
            Icon(node.ghost ? Icons.remove_circle_outline : Icons.lock_outline, size: 16, color: MuColors.tx),
            const SizedBox(width: 6),
            Text(hidden, style: MuText.mono.copyWith(color: MuColors.tx)),
          ]),
        ),
    ]);
  }
}

String wearerName(LineageNode n) => n.ghost ? 'Tenue supprimée' : n.author == null ? 'Styliste masqué' : '@${n.author!.handle}';
