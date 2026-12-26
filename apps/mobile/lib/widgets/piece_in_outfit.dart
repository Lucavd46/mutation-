import 'package:material_ui/material_ui.dart';
import '../core/models.dart';
import 'flat_lay.dart';

/// Une tenue en 9:16 où une seule pièce ressort, les autres estompées.
class PieceInOutfit extends StatelessWidget {
  const PieceInOutfit({super.key, required this.outfit, required this.garmentId, required this.width});
  final Outfit outfit;
  final String garmentId;
  final double width;
  @override
  Widget build(BuildContext context) => SizedBox(width: width, child: AspectRatio(aspectRatio: 9 / 16, child: Semantics(
        label: 'Tenue de @${outfit.author?.handle ?? 'anonyme'}', image: true, excludeSemantics: true,
        child: FlatLay(
          pieces: [for (final p in outfit.pieces) Piece(garment: p.garment, isInherited: p.garment.id == garmentId)], placements: outfit.placements,
          compact: true, marks: false, dimmed: {for (final p in outfit.pieces) if (p.garment.id != garmentId) p.garment.id},
        ),
      )));
}
