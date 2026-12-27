import 'package:material_ui/material_ui.dart';
import '../core/theme.dart';
import 'brand_paths.g.dart';

/// Bouton principal (cobalt, un seul par écran) ou secondaire (neutre, filet), cible ≥ 48 px.
class MuButton extends StatelessWidget {
  const MuButton(this.label, {super.key, this.onPressed, this.primary = true, this.loading = false, this.icon, this.expand = true});
  final String label;
  final VoidCallback? onPressed;
  final bool primary, loading, expand;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final bg = primary ? (enabled ? MuColors.acc : MuColors.s3) : Colors.transparent;
    final fg = primary ? (enabled ? MuColors.onAcc : MuColors.tx3) : (enabled ? MuColors.tx : MuColors.tx3);
    final child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
        else ...[
          if (icon != null) ...[Icon(icon, size: 20, color: fg), const SizedBox(width: 8)],
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: MuText.h2.copyWith(fontSize: 16, color: fg)))),
        ],
      ],
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: loading ? '$label, en cours' : label,
      excludeSemantics: true,
      onTap: enabled ? onPressed : null,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(borderRadius: MuRadius.control, side: primary ? BorderSide.none : BorderSide(color: enabled ? MuColors.field : MuColors.line2)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: child),
          ),
        ),
      ),
    );
  }
}

/// Étiquette courte, neutre. [filled] : encre pleine, pour l'état à remarquer (pièce héritée, pièce imposée).
class MuTag extends StatelessWidget {
  const MuTag(this.text, {super.key, this.filled = false, this.icon});
  final String text;
  final bool filled;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final fg = filled ? MuColors.onInk : MuColors.tx2;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: MuSpace.sm, vertical: 3),
      decoration: BoxDecoration(color: filled ? MuColors.ink : MuColors.s1, border: filled ? null : Border.all(color: MuColors.line2), borderRadius: MuRadius.tag),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) Padding(padding: const EdgeInsets.only(right: MuSpace.xs), child: Icon(icon, size: 13, color: fg)),
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.caption.copyWith(color: fg))),
      ]),
    );
  }
}

/// Puce de choix (filtre, catégorie, univers) : pleine à l'encre quand elle est choisie, cible de 48 px.
class MuChip extends StatelessWidget {
  const MuChip(this.label, {super.key, required this.selected, required this.onTap, this.icon, this.semantic});
  final String label;
  final String? semantic;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final fg = selected ? MuColors.onInk : MuColors.tx;
    return Semantics(
      button: true, selected: selected, label: semantic ?? label, excludeSemantics: true, onTap: onTap,
      child: InkWell(
        onTap: onTap, borderRadius: MuRadius.pill,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: MuSpace.target, minWidth: MuSpace.target),
          child: Center(widthFactor: 1, heightFactor: 1, child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(color: selected ? MuColors.ink : MuColors.s1, border: Border.all(color: selected ? MuColors.ink : MuColors.line2), borderRadius: MuRadius.pill),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) Padding(padding: const EdgeInsets.only(right: 6), child: Icon(icon, size: 16, color: fg)),
              Text(label, style: MuText.label.copyWith(color: fg)),
            ]),
          )),
        ),
      ),
    );
  }
}

/// Poignée des feuilles du bas.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});
  @override
  Widget build(BuildContext context) => Center(child: Container(width: 36, height: 4, margin: const EdgeInsets.symmetric(vertical: MuSpace.sm), decoration: BoxDecoration(color: MuColors.line2, borderRadius: MuRadius.pill)));
}

/// Logo : symbole M en deux bandes croisées, ou mot-symbole. Une seule encre, net dès 24 px.
class MuMark extends StatelessWidget {
  const MuMark({super.key, this.height = 24, this.color, this.word = false});
  final double height;
  final Color? color;
  final bool word;
  @override
  Widget build(BuildContext context) {
    final s = word ? wordSize : markSize;
    return Semantics(label: 'MUTATION', image: true, child: CustomPaint(size: Size(height * s.width / s.height, height), painter: _MarkPainter(word, color ?? MuColors.ink)));
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.word, this.color);
  final bool word;
  final Color color;
  static final _mark = markPath(), _word = wordPath();
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.height / (word ? wordSize : markSize).height);
    final ink = Paint()..color = color..isAntiAlias = true;
    c.drawPath(_mark, ink);
    if (word) c.drawPath(_word, ink);
  }

  @override
  bool shouldRepaint(covariant _MarkPainter old) => old.color != color || old.word != word;
}

/// [bottom] : marge sous le message, pour ne pas couvrir une barre d'action fixe (B-032).
void showError(BuildContext context, Object e, {double? bottom}) => showNote(context, e.toString(), bottom: bottom, seconds: 4);

void showNote(BuildContext context, String text, {double? bottom, int seconds = 3}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text),
      duration: Duration(seconds: seconds),
      margin: bottom == null ? null : EdgeInsets.fromLTRB(15, 5, 15, bottom),
    ));
}

String genLabel(int g) => 'G$g';
