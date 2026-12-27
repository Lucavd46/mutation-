import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/ui.dart';
import 'looks.dart';

/// Les looks proposés, sans rien publier : une touche pose le look sur le canvas. Rend le look choisi, ou null.
Future<Look?> showLooks(BuildContext context, {
  required LooksResult Function(int seed) propose, required Look? Function(Look look, Family family, int seed) again, Garment? kept,
}) => showModalBottomSheet<Look>(
      context: context, useSafeArea: true, isScrollControlled: true, backgroundColor: MuColors.s1,
      builder: (_) => _LooksSheet(propose: propose, again: again, kept: kept),
    );

class _LooksSheet extends StatefulWidget {
  const _LooksSheet({required this.propose, required this.again, this.kept});
  final LooksResult Function(int seed) propose;
  final Look? Function(Look look, Family family, int seed) again;
  final Garment? kept;
  @override
  State<_LooksSheet> createState() => _LooksSheetState();
}

class _LooksSheetState extends State<_LooksSheet> {
  int _seed = 1;
  late LooksResult _result = widget.propose(_seed);
  late List<Look> _looks = [..._result.looks];

  static const _other = {Family.top: 'Autre haut', Family.outerwear: 'Autre couche', Family.bottom: 'Autre bas', Family.footwear: 'Autres chaussures'};

  @override
  Widget build(BuildContext context) => SafeArea(child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(MuSpace.lg, MuSpace.sm, MuSpace.xs, 0),
            child: Row(children: [
              Expanded(child: Text(switch (_looks.length) { 0 => 'Aucun look possible', 1 => 'Un look', 2 => 'Deux looks', _ => 'Trois looks' }, style: MuText.d3)),
              IconButton(key: const Key('looks.close'), tooltip: 'Fermer', constraints: const BoxConstraints(minWidth: 48, minHeight: 48), icon: const Icon(MuIcons.close), onPressed: () => Navigator.pop(context)),
            ]),
          ),
          if (_looks.isEmpty)
            Padding(padding: const EdgeInsets.fromLTRB(MuSpace.lg, 0, MuSpace.lg, MuSpace.xl), child: Text(_result.obstacle ?? 'Compose toi-même.', key: const Key('looks.obstacle'), style: MuText.body))
          else
            Flexible(child: ListView(
              padding: const EdgeInsets.fromLTRB(MuSpace.lg, MuSpace.xs, MuSpace.lg, MuSpace.lg),
              children: [
                for (final (i, look) in _looks.indexed) _card(i, look),
                MuButton('D\'autres idées', key: const Key('looks.more'), primary: false, onPressed: () => setState(() {
                  _result = widget.propose(++_seed);
                  _looks = [..._result.looks];
                })),
              ],
            )),
        ]),
      ));

  Widget _card(int i, Look look) => Container(
        key: Key('look.$i'),
        margin: const EdgeInsets.only(bottom: MuSpace.md),
        decoration: BoxDecoration(color: MuColors.bg, border: Border.all(color: MuColors.line2), borderRadius: MuRadius.control),
        padding: const EdgeInsets.all(10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 118, child: AspectRatio(aspectRatio: 9 / 16, child: Semantics(
            label: 'Look ${look.title} : ${look.pieces.map((g) => g.name).join(', ')}', excludeSemantics: true,
            child: GestureDetector(
              onTap: () => Navigator.pop(context, look),
              child: FlatLay(pieces: [for (final g in look.pieces) Piece(garment: g, isInherited: g.id == widget.kept?.id)], compact: true),
            ),
          ))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(look.title, style: MuText.h2.copyWith(color: MuColors.ink)),
            const SizedBox(height: 4),
            Text(look.reason, key: Key('look.$i.reason'), style: MuText.sm.copyWith(color: MuColors.tx)),
            const SizedBox(height: 6),
            for (final f in look.rerollable)
              InkWell(
                key: Key('look.$i.reroll.${f.name}'),
                onTap: () {
                  final next = widget.again(look, f, _seed);
                  if (next == null) return showNote(context, 'Pas d\'autre pièce pour cette direction.');
                  setState(() => _looks[i] = next);
                },
                child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: Row(children: [
                  Icon(MuIcons.refresh, size: 18, color: MuColors.tx2),
                  const SizedBox(width: 6),
                  Flexible(child: Text(_other[f]!, maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.sm)),
                ])),
              ),
            const SizedBox(height: 4),
            MuButton('Essayer', key: Key('look.$i.try'), onPressed: () => Navigator.pop(context, look)),
          ])),
        ]),
      );
}
