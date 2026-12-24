import 'package:material_ui/material_ui.dart';
import '../core/theme.dart';

/// Bouton plein (accent) ou filaire, angles vifs, cible ≥ 48 px.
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
          if (icon != null) ...[Icon(icon, size: 18, color: fg), const SizedBox(width: 8)],
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label.toUpperCase(), maxLines: 1, style: TextStyle(fontFamily: MuFonts.display, fontSize: 18, letterSpacing: 1.2, color: fg)))),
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
        shape: primary ? const RoundedRectangleBorder() : const RoundedRectangleBorder(side: BorderSide(color: MuColors.line2)),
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

/// Étiquette technique « Specimen » : mono, capitales, filet.
class MuTag extends StatelessWidget {
  const MuTag(this.text, {super.key, this.color = MuColors.tx2, this.filled = false});
  final String text;
  final Color color;
  final bool filled;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(color: filled ? color : null, border: Border.all(color: color)),
        child: Text(text.toUpperCase(), style: MuText.monoSm.copyWith(color: filled ? MuColors.onAcc : color)),
      );
}

/// Croix de repérage (Specimen) aux coins d'une zone.
class RegistrationMarks extends StatelessWidget {
  const RegistrationMarks({super.key, this.color = const Color(0x66F5F5F0)});
  final Color color;
  @override
  Widget build(BuildContext context) => IgnorePointer(child: CustomPaint(painter: _MarksPainter(color), size: Size.infinite));
}

class _MarksPainter extends CustomPainter {
  _MarksPainter(this.color);
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = color..strokeWidth = 1;
    const m = 10.0, l = 6.0;
    for (final o in [Offset(m, m), Offset(s.width - m, m), Offset(m, s.height - m), Offset(s.width - m, s.height - m)]) {
      c.drawLine(o.translate(-l, 0), o.translate(l, 0), p);
      c.drawLine(o.translate(0, -l), o.translate(0, l), p);
    }
  }

  @override
  bool shouldRepaint(covariant _MarksPainter old) => old.color != color;
}

/// [bottom] : marge sous le message, pour ne pas couvrir une barre d'action fixe (B-032).
void showError(BuildContext context, Object e, {double? bottom}) => showNote(context, e.toString(), bottom: bottom, seconds: 4);

void showNote(BuildContext context, String text, {double? bottom, int seconds = 3}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text, style: MuText.body),
      duration: Duration(seconds: seconds),
      margin: bottom == null ? null : EdgeInsets.fromLTRB(15, 5, 15, bottom),
    ));
}

String genLabel(int g) => 'G$g';
