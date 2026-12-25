import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../core/theme.dart';
import '../../widgets/ui.dart';

/// `G0 — G1 — G2 ● — G3` : où l'on est dans la vie de la pièce. Les flèches doublent le balayage.
class GenerationRibbon extends StatelessWidget {
  const GenerationRibbon({super.key, required this.generations, required this.at, required this.own, this.onPrevious, this.onNext});
  final List<int> generations;
  /// Rang affiché, et rang de la tenue d'où l'on part (marqué d'un point).
  final int at, own;
  final VoidCallback? onPrevious, onNext;

  Widget _arrow(String key, String label, IconData icon, VoidCallback? onTap) => IconButton(
        key: Key(key), tooltip: label, onPressed: onTap,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48), padding: EdgeInsets.zero, visualDensity: VisualDensity.compact,
        icon: Icon(icon, size: 22, color: onTap == null ? MuColors.line2 : MuColors.tx),
      );

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 48,
        child: Row(children: [
          _arrow('ribbon.previous', 'Génération précédente de cette pièce', Icons.chevron_left, onPrevious),
          Expanded(
            child: Semantics(
              label: 'Génération ${generations[at]}, étape ${at + 1} sur ${generations.length} de cette pièce',
              excludeSemantics: true,
              child: LayoutBuilder(builder: (context, c) {
                final count = math.min(generations.length, math.max(1, c.maxWidth ~/ MediaQuery.textScalerOf(context).scale(46)));
                final from = (at - count ~/ 2).clamp(0, generations.length - count);
                return Row(children: [
                  for (var i = from; i < from + count; i++) ...[
                    if (i > from) const Expanded(child: Divider(color: MuColors.cobalt, thickness: 2)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Text('${genLabel(generations[i])}${i == own ? ' ●' : ''}', maxLines: 1, softWrap: false, style: MuText.mono.copyWith(letterSpacing: 0, color: i == at ? MuColors.acc : MuColors.tx2, fontWeight: i == at ? FontWeight.w700 : null)),
                    ),
                  ],
                ]);
              }),
            ),
          ),
          _arrow('ribbon.next', 'Génération suivante de cette pièce', Icons.chevron_right, onNext),
        ]),
      );
}
