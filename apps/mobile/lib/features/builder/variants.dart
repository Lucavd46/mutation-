import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/ui.dart';
import 'canvas_state.dart';

/// Une des deux variantes privées d'un même brouillon. Chacune a son canvas, donc ses propres annulations.
class Variant {
  Variant(this.canvas, this.caption, this.kept);
  factory Variant.of(Map<String, dynamic> payload, Garment? fallback) {
    final d = CanvasModel.parsePayload(payload);
    return Variant(CanvasModel()..load(d.items, template: d.template, customized: d.customized), d.caption,
        d.items.where((p) => p.garment.id == d.keptGarmentId).firstOrNull?.garment ?? fallback);
  }
  final CanvasModel canvas;
  String caption;
  Garment? kept;
  Variant copy() => Variant.of(payload, kept);
  Map<String, dynamic> get payload => canvas.toPayload(caption: caption, keptGarmentId: kept?.id);

  /// Reprise comme création indépendante : ni pièce héritée, ni lien avec la tenue d'origine. L'import de quelqu'un
  /// d'autre, reçu par héritage, ne peut pas en faire partie.
  Map<String, dynamic> get asRoot {
    final free = CanvasModel()..load(canvas.items, template: canvas.template, customized: canvas.customized);
    if (kept != null && kept!.isPrivate) free.remove(kept!.id);
    return free.toPayload(caption: caption);
  }
}

const variantNames = ['A', 'B'];

/// Ce qui distingue [b] de [a], en clair : pièces, disposition, ordre, légende.
List<String> variantDifferences(Variant a, Variant b) {
  final out = <String>[];
  for (final f in Family.values) {
    List<String> only(Variant v, Variant other) => [for (final g in v.canvas.garments) if (g.family == f && !other.canvas.contains(g.id)) g.name];
    final before = only(a, b), after = only(b, a);
    if (before.isEmpty && after.isEmpty) continue;
    final label = switch (f) { Family.top => 'Haut', Family.outerwear => 'Couche', Family.bottom => 'Bas', Family.footwear => 'Chaussures', _ => 'Accessoire' };
    out.add('$label : ${before.isEmpty ? 'rien' : before.join(', ')} → ${after.isEmpty ? 'rien' : after.join(', ')}');
  }
  final common = [for (final p in a.canvas.items) if (b.canvas.contains(p.garment.id)) (p, b.canvas.items.firstWhere((q) => q.garment.id == p.garment.id))];
  final moved = [for (final (p, q) in common) if ((p.x - q.x).abs() > 1e-6 || (p.y - q.y).abs() > 1e-6 || (p.scale - q.scale).abs() > 1e-6 || p.rotation != q.rotation) p.garment.name];
  if (moved.isNotEmpty) out.add('Place, taille ou angle : ${moved.join(', ')}');
  List<String> order(Variant v) => [for (final p in v.canvas.byZ) if (a.canvas.contains(p.garment.id) && b.canvas.contains(p.garment.id)) p.garment.id];
  if (order(a).join() != order(b).join()) out.add('Ordre des calques');
  if (a.kept?.id != b.kept?.id) out.add('Pièce gardée : ${a.kept?.name ?? 'aucune'} → ${b.kept?.name ?? 'aucune'}');
  if (a.caption != b.caption) out.add('Légende');
  return out;
}

/// A et B côte à côte. Rend la variante à garder à l'écran, ou null.
Future<int?> compareVariants(BuildContext context, List<Variant> both, int active) => showModalBottomSheet<int>(
      context: context, useSafeArea: true, isScrollControlled: true, backgroundColor: MuColors.s1, shape: const RoundedRectangleBorder(),
      builder: (context) {
        final diff = variantDifferences(both[0], both[1]);
        return SafeArea(child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).height * 0.5),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final (i, v) in both.indexed) ...[
                  if (i == 1) const SizedBox(width: 12),
                  Expanded(child: Column(key: Key('compare.${variantNames[i].toLowerCase()}'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('VARIANTE ${variantNames[i]}${i == active ? ' · À L\'ÉCRAN' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.mono.copyWith(color: MuColors.tx)),
                    const SizedBox(height: 6),
                    AspectRatio(aspectRatio: 9 / 16, child: FlatLay(
                      pieces: [for (final g in v.canvas.garments) Piece(garment: g, isInherited: g.id == v.kept?.id)], placements: v.canvas.items, compact: true, marks: false)),
                    const SizedBox(height: 8),
                    MuButton('Garder ${variantNames[i]}', key: Key('compare.keep.$i'), primary: false, onPressed: () => Navigator.pop(context, i)),
                  ])),
                ],
              ]),
            )),
            const SizedBox(height: 12),
            Text(diff.isEmpty ? 'A et B sont identiques pour l\'instant.' : 'CE QUI CHANGE DE A À B', style: MuText.mono.copyWith(color: MuColors.acc)),
            for (final d in diff) Padding(padding: const EdgeInsets.only(top: 6), child: Text(d, style: MuText.sm.copyWith(color: MuColors.tx))),
          ]),
        ));
      },
    );
