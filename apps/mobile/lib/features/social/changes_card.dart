import 'dart:async';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../widgets/piece_in_outfit.dart';
import '../../widgets/ui.dart';
import '../piece/piece_screen.dart' show pieceRoute;

const _numbers = ['', 'un', 'deux', 'trois', 'quatre', 'cinq', 'six', 'sept', 'huit', 'neuf', 'dix'];

String changeText(PieceChange c) {
  final n = c.styles;
  return 'Ta pièce « ${c.name} » a été reprise ${n == 1 ? 'par @${c.branches.first.steps.first.handle}' : 'dans ${n < _numbers.length ? _numbers[n] : n} styles'}.';
}

/// « Depuis ta dernière visite » : une carte par pièce, en tête des alertes. Le point de lecture suit ce qui passe à l'écran.
class ChangesSection extends StatelessWidget {
  const ChangesSection({super.key, required this.changes, required this.newer, required this.reading, required this.onRead, required this.onNewer, required this.onSeen, required this.onOpen});
  final List<PieceChange> changes, newer;
  final Set<String> reading;
  final ValueChanged<String> onRead;
  final ValueChanged<PieceChange> onNewer;
  final ValueChanged<Iterable<String>> onSeen;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(MuSpace.lg, MuSpace.sm, MuSpace.lg, MuSpace.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Depuis ta dernière visite', style: MuText.label.copyWith(color: MuColors.ink)),
          for (final c in changes) _Card(
            key: ValueKey(c), change: c, newer: newer.where((x) => x.originId == c.originId).firstOrNull, open: reading.contains(c.originId),
            onRead: onRead, onNewer: onNewer, onSeen: onSeen, onOpen: onOpen,
          ),
        ]),
      );
}

class _Card extends StatefulWidget {
  const _Card({super.key, required this.change, required this.newer, required this.open, required this.onRead, required this.onNewer, required this.onSeen, required this.onOpen});
  final PieceChange change;
  final PieceChange? newer;
  final bool open;
  final ValueChanged<String> onRead;
  final ValueChanged<PieceChange> onNewer;
  final ValueChanged<Iterable<String>> onSeen;
  final ValueChanged<String> onOpen;
  @override
  State<_Card> createState() => _CardState();
}

class _CardState extends State<_Card> with AutomaticKeepAliveClientMixin {
  static const _dwell = Duration(milliseconds: 600);
  late final _steps = {for (final b in widget.change.branches) for (final s in b.steps) s.outfitId: GlobalKey()};
  final _seen = <String>{};
  ScrollPosition? _scroll;
  Timer? _timer;

  @override
  bool get wantKeepAlive => widget.open;

  @override
  void initState() {
    super.initState();
    _watch();
  }
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scroll?.removeListener(_watch);
    _scroll = Scrollable.maybeOf(context)?.position?..addListener(_watch);
    _watch(); // onglet retrouvé
  }
  @override
  void didUpdateWidget(_Card old) {
    super.didUpdateWidget(old);
    if (widget.open != old.open) { updateKeepAlive(); _watch(); }
  }
  @override
  void dispose() {
    _timer?.cancel();
    _scroll?.removeListener(_watch);
    super.dispose();
  }

  /// Une étape est vue quand sa ligne entière est restée à l'écran, liste immobile.
  void _watch() {
    _timer?.cancel();
    if (widget.open && _seen.length < _steps.length) _timer = Timer(_dwell, _look);
  }

  void _look() {
    if (!mounted || !Visibility.of(context) || ModalRoute.of(context)?.isCurrent == false) return;
    final now = [for (final e in _steps.entries) if (!_seen.contains(e.key) && _onScreen(e.value)) e.key];
    if (now.isEmpty) return;
    _seen.addAll(now);
    widget.onSeen(now);
  }

  bool _onScreen(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    final view = box == null ? null : RenderAbstractViewport.maybeOf(box);
    if (box is! RenderBox || view is! RenderBox || !box.hasSize) return false;
    final port = view as RenderBox;
    final top = box.localToGlobal(Offset.zero, ancestor: port).dy;
    return top >= -1 && top + box.size.height <= port.size.height + 1;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = widget.change, id = c.originId, more = c.branches.length - 1;
    return Container(
      margin: const EdgeInsets.only(top: MuSpace.sm), padding: const EdgeInsets.all(MuSpace.md),
      decoration: BoxDecoration(color: MuColors.s1, border: Border.all(color: MuColors.line2), borderRadius: MuRadius.control),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(changeText(c), style: MuText.h2),
        const SizedBox(height: 10),
        if (!widget.open) ...[
          _pair(c.branches.first),
          if (more > 0) Padding(padding: const EdgeInsets.only(top: MuSpace.sm), child: Text('+ $more autre${more > 1 ? 's' : ''} branche${more > 1 ? 's' : ''}', style: MuText.caption)),
          const SizedBox(height: 12),
          MuButton('Voir ce qui a changé', key: Key('changes.$id.open'), onPressed: () => widget.onRead(id)),
        ] else ...[
          for (final (i, b) in c.branches.indexed) ...[
            if (i > 0) const Padding(padding: EdgeInsets.symmetric(vertical: MuSpace.md), child: Divider(height: 1)),
            if (more > 0) Padding(padding: const EdgeInsets.only(bottom: MuSpace.sm), child: Text('Branche ${i + 1} sur ${c.branches.length} · jusqu\'en ${genLabel(b.latest.generation)}', style: MuText.label)),
            _pair(b),
            const SizedBox(height: 8),
            for (final s in b.steps)
              InkWell(
                key: Key('changes.step.${s.outfitId}'),
                onTap: () { widget.onSeen([s.outfitId]); widget.onOpen(pieceRoute(id, s.outfitId)); },
                child: ConstrainedBox(
                  key: _steps[s.outfitId], constraints: const BoxConstraints(minHeight: 48),
                  child: Row(children: [
                    Text(genLabel(s.generation), style: MuText.label.copyWith(color: MuColors.ink)),
                    const SizedBox(width: 12),
                    Expanded(child: Text('Gardée par @${s.handle}', style: MuText.body)),
                    Icon(MuIcons.forward, size: 18, color: MuColors.tx2),
                  ]),
                ),
              ),
            if (b.stopped) Text('La tenue suivante a gardé une autre pièce : cette branche s\'arrête ici.', style: MuText.sm),
          ],
          if (widget.newer != null) Padding(
            padding: const EdgeInsets.only(top: MuSpace.md),
            child: MuButton('Afficher la suite', key: Key('changes.$id.more'), primary: false, onPressed: () => widget.onNewer(widget.newer!)),
          ),
        ],
      ]),
    );
  }

  Widget _pair(ChangeBranch b) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (b.before != null) ...[
          Expanded(child: _side('Avant', b.before!)),
          Padding(padding: EdgeInsets.symmetric(horizontal: MuSpace.sm, vertical: 60), child: Icon(MuIcons.forward, color: MuColors.ink)),
        ],
        Expanded(child: _side('Maintenant', b.latest)),
        if (b.before == null) const Expanded(child: SizedBox()),
      ]);

  Widget _side(String label, Outfit o) {
    final piece = o.pieces.where((p) => p.originId == widget.change.originId).firstOrNull;
    return Column(children: [
      PieceInOutfit(outfit: o, garmentId: piece?.garment.id ?? '', width: 92),
      const SizedBox(height: 6),
      FittedBox(fit: BoxFit.scaleDown, child: Text('$label · ${genLabel(o.generation)}', style: MuText.caption)),
      Text('@${o.author?.handle ?? 'anonyme'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.sm),
    ]);
  }
}
