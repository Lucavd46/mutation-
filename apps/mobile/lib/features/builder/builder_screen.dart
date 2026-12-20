import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/ui.dart';
import 'rules.dart';

/// Fit Builder (sprint 1 : sélection de pièces + flat lay automatique). Avec [parentId] : écran MUTATION —
/// on garde exactement 1 pièce principale du parent, puis on compose le reste.
class BuilderScreen extends ConsumerStatefulWidget {
  const BuilderScreen({super.key, this.parentId});
  final String? parentId;
  @override
  ConsumerState<BuilderScreen> createState() => _BuilderState();
}

class _BuilderState extends ConsumerState<BuilderScreen> {
  Outfit? _parent;
  Garment? _kept;
  final _selected = <Garment>[];
  Family _tab = Family.top;
  final _caption = TextEditingController();
  bool _busy = false;
  Object? _loadError;

  bool get _isMutation => widget.parentId != null;

  @override
  void initState() {
    super.initState();
    if (_isMutation) _loadParent();
  }

  Future<void> _loadParent() async {
    try {
      final p = await ref.read(apiProvider).outfit(widget.parentId!);
      setState(() => _parent = p);
    } catch (e) {
      setState(() => _loadError = e);
    }
  }

  void _keep(Garment g) => setState(() {
        if (_kept != null) _selected.removeWhere((x) => x.id == _kept!.id);
        _kept = g;
        _selected.insert(0, g);
        _tab = g.family == Family.top || g.family == Family.outerwear ? Family.bottom : Family.top;
      });

  void _toggle(Garment g, RuleCheck rc) {
    if (g.id == _kept?.id) return;
    if (rc.forbidden.contains(g.id)) {
      showError(context, 'Une seule pièce du parent peut survivre : celle-ci est déjà dans la tenue d\'origine.');
      return;
    }
    setState(() => _selected.any((x) => x.id == g.id) ? _selected.removeWhere((x) => x.id == g.id) : _selected.add(g));
  }

  Future<void> _publish() async {
    setState(() => _busy = true);
    try {
      final api = ref.read(apiProvider);
      final Outfit o = _isMutation
          ? await api.mutate(parentId: widget.parentId!, pieces: _selected, inheritedGarmentId: _kept!.id, caption: _caption.text.trim())
          : await api.publish(pieces: _selected, caption: _caption.text.trim());
      await ref.read(sessionProvider.notifier).refreshMe();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_isMutation ? 'Mutation publiée · ${genLabel(o.generation)} de ${o.lineageCode}' : 'Tenue publiée · lignée ${o.lineageCode}')));
      if (_isMutation) {
        // Une seule transition : l'écran de mutation est remplacé par l'arbre (deux transitions
        // simultanées pop + push déclenchaient une assertion Hero, vue au test de bout en bout).
        context.pushReplacement('/lineage/${o.id}');
      } else {
        setState(() { _selected.clear(); _caption.clear(); });
        context.push('/lineage/${o.id}');
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final rc = RuleCheck(_selected, parent: _parent, kept: _kept);
    final body = _isMutation && _parent == null
        ? Center(child: _loadError != null ? Text(_loadError.toString(), style: MuText.sm) : const CircularProgressIndicator(color: MuColors.acc))
        : _isMutation && _kept == null
            ? _KeepStep(parent: _parent!, onKeep: _keep)
            : _compose(catalog, rc);
    return Scaffold(
      appBar: _isMutation
          ? AppBar(
              backgroundColor: MuColors.bg, elevation: 0, scrolledUnderElevation: 0,
              title: Text(_kept == null ? 'MUTATION · 1/2 GARDER' : 'MUTATION · 2/2 COMPOSER', style: MuText.mono.copyWith(color: MuColors.acc)),
            )
          : null,
      body: SafeArea(top: !_isMutation, child: body),
    );
  }

  Widget _compose(AsyncValue<List<Garment>> catalog, RuleCheck rc) {
    final pieces = [for (final g in _selected) Piece(garment: g, isInherited: g.id == _kept?.id)];
    return Column(children: [
      SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.34,
        child: Stack(children: [
          Positioned.fill(child: FlatLay(pieces: pieces)),
          if (_selected.isEmpty)
            const Center(child: Text('CHOISIS TES PIÈCES ↓', style: MuText.mono)),
          Positioned(left: 12, top: 10, child: Text(_isMutation ? '${genLabel((_parent?.generation ?? 0) + 1)} · ${_parent?.lineageCode ?? ''}' : 'NOUVELLE RACINE · G0', style: MuText.mono.copyWith(color: _isMutation ? MuColors.acc : MuColors.tx))),
        ]),
      ),
      _RulesBar(rc: rc),
      _FamilyTabs(value: _tab, onChanged: (f) => setState(() => _tab = f), counts: {for (final f in Family.values) f: _selected.where((g) => g.family == f).length}),
      Expanded(
        child: catalog.when(
          loading: () => const Center(child: CircularProgressIndicator(color: MuColors.acc)),
          error: (e, _) => Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(e.toString(), style: MuText.sm, textAlign: TextAlign.center))),
          data: (all) {
            final list = all.where((g) => g.family == _tab).toList();
            return GridView.builder(
              key: const Key('builder.grid'),
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.78),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final g = list[i];
                return _GarmentTile(
                  key: Key('garment.${g.id}'), garment: g,
                  selected: _selected.any((x) => x.id == g.id), kept: g.id == _kept?.id, forbidden: rc.forbidden.contains(g.id),
                  onTap: () => _toggle(g, rc),
                );
              },
            );
          },
        ),
      ),
      Container(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: MuColors.line))),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Row(children: [
          Expanded(
            child: TextField(
              key: const Key('builder.caption'), controller: _caption, maxLength: 200, style: MuText.body,
              decoration: const InputDecoration(labelText: 'LÉGENDE', counterText: '', isDense: true),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 150,
            child: MuButton(_isMutation ? 'Muter' : 'Publier', key: const Key('builder.publish'), loading: _busy, onPressed: rc.ok ? _publish : null),
          ),
        ]),
      ),
    ]);
  }
}

class _KeepStep extends StatelessWidget {
  const _KeepStep({required this.parent, required this.onKeep});
  final Outfit parent;
  final void Function(Garment) onKeep;
  @override
  Widget build(BuildContext context) {
    final mains = parent.pieces.where((p) => p.garment.isPrincipal).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      Text('GARDE UNE PIÈCE', style: MuText.d1),
      const SizedBox(height: 6),
      Text('De la tenue de @${parent.author?.handle ?? 'anonyme'} (${genLabel(parent.generation)}, ${parent.lineageCode}). Elle survivra dans ta mutation ; tout le reste change.', style: MuText.sm),
      const SizedBox(height: 16),
      SizedBox(height: 300, child: FlatLay(pieces: parent.pieces)),
      const SizedBox(height: 16),
      for (final p in mains)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            key: Key('keep.${p.garment.id}'),
            onTap: () => onKeep(p.garment),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: MuColors.s1, border: Border.all(color: MuColors.line2)),
              child: Row(children: [
                SizedBox(width: 56, height: 56, child: _Thumb(garment: p.garment)),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.garment.name, style: MuText.h2),
                  Text(familyLabel(p.garment.family) + (p.survivalStreak > 0 ? ' · SURVIE ×${p.survivalStreak}' : ''), style: MuText.monoSm),
                ])),
                Text('GARDER →', style: MuText.mono.copyWith(color: MuColors.acc)),
              ]),
            ),
          ),
        ),
    ]);
  }
}

class _RulesBar extends StatelessWidget {
  const _RulesBar({required this.rc});
  final RuleCheck rc;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: MuColors.s1,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Wrap(spacing: 12, runSpacing: 4, children: [
          for (final (label, ok) in rc.lines)
            Text('${ok ? '✓' : '·'} ${label.toUpperCase()}', style: MuText.monoSm.copyWith(color: ok ? MuColors.acc : MuColors.tx3)),
        ]),
      );
}

class _FamilyTabs extends StatelessWidget {
  const _FamilyTabs({required this.value, required this.onChanged, required this.counts});
  final Family value;
  final ValueChanged<Family> onChanged;
  final Map<Family, int> counts;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 44,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
          for (final f in Family.values)
            InkWell(
              key: Key('tab.${f.name}'),
              onTap: () => onChanged(f),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: f == value ? MuColors.acc : Colors.transparent, width: 2))),
                child: Text('${familyLabel(f)}${counts[f]! > 0 ? ' ${counts[f]}' : ''}', style: MuText.mono.copyWith(color: f == value ? MuColors.tx : MuColors.tx3)),
              ),
            ),
        ]),
      );
}

class _Thumb extends ConsumerWidget {
  const _Thumb({required this.garment});
  final Garment garment;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
        color: MuColors.floor,
        padding: const EdgeInsets.all(4),
        child: garment.imagePath == null
            ? const SizedBox.shrink()
            : Image.network(ref.watch(apiProvider).imageUrl(garment.imagePath!), fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink()),
      );
}

class _GarmentTile extends StatelessWidget {
  const _GarmentTile({super.key, required this.garment, required this.selected, required this.kept, required this.forbidden, required this.onTap});
  final Garment garment;
  final bool selected, kept, forbidden;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true, selected: selected, label: garment.name,
        child: InkWell(
          onTap: onTap,
          child: Opacity(
            opacity: forbidden ? 0.35 : 1,
            child: Container(
              decoration: BoxDecoration(color: MuColors.s1, border: Border.all(color: selected ? MuColors.acc : MuColors.line, width: selected ? 2 : 1)),
              child: Column(children: [
                Expanded(child: Stack(children: [
                  Positioned.fill(child: _Thumb(garment: garment)),
                  if (kept) const Positioned(left: 0, top: 0, child: MuTag('HÉRITÉE', color: MuColors.acc, filled: true)),
                  if (selected && !kept) const Positioned(right: 4, top: 4, child: Icon(Icons.check_box, color: MuColors.acc, size: 18)),
                  if (forbidden) const Positioned(left: 0, top: 0, child: MuTag('PARENT', color: MuColors.tx3)),
                ])),
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
                  child: Text(garment.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: MuText.monoSm.copyWith(color: MuColors.tx2, fontSize: 10.5)),
                ),
              ]),
            ),
          ),
        ),
      );
}
