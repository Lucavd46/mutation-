import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/ui.dart';

/// Arbre complet de la lignée (depuis la racine) + chemin de la tenue sélectionnée surligné.
final lineageProvider = FutureProvider.autoDispose.family<(Lineage, Set<String>), String>((ref, outfitId) async {
  final api = ref.read(apiProvider);
  final own = await api.lineage(outfitId);
  final path = {...own.ancestors.map((a) => a.id), outfitId};
  if (own.ancestors.isEmpty) return (own, path);
  final full = await api.lineage(own.ancestors.first.id);
  return (full, path);
});

class LineageScreen extends ConsumerWidget {
  const LineageScreen({super.key, required this.outfitId});
  final String outfitId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(lineageProvider(outfitId));
    return Scaffold(
      appBar: AppBar(
        backgroundColor: MuColors.bg, elevation: 0, scrolledUnderElevation: 0,
        title: Text('FASHION DNA', style: MuText.mono.copyWith(color: MuColors.cobalt)),
      ),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator(color: MuColors.cobalt)),
        error: (e, _) => Center(child: Text(e.toString(), style: MuText.sm)),
        data: (d) => _TreeView(lineage: d.$1, path: d.$2, selected: outfitId),
      ),
    );
  }
}

class TreeLayout {
  final pos = <String, Offset>{};
  double width = 0, height = 0;
}

const _nodeW = 112.0, _nodeH = 150.0, _gapX = 20.0, _gapY = 56.0;

/// Disposition « tidy » simple : feuilles en séquence, parent centré au-dessus de ses enfants.
TreeLayout layoutTree(List<LineageNode> nodes) {
  final children = <String?, List<LineageNode>>{};
  for (final n in nodes) {
    (children[n.parentId] ??= []).add(n);
  }
  final ids = nodes.map((n) => n.id).toSet();
  final roots = nodes.where((n) => n.parentId == null || !ids.contains(n.parentId)).toList();
  final l = TreeLayout();
  var nextX = 0.0;
  var maxGen = 0;
  double place(LineageNode n, int depth) {
    maxGen = math.max(maxGen, depth);
    final kids = children[n.id] ?? const [];
    double x;
    if (kids.isEmpty) {
      x = nextX;
      nextX += _nodeW + _gapX;
    } else {
      final xs = [for (final k in kids) place(k, depth + 1)];
      x = (xs.first + xs.last) / 2;
    }
    l.pos[n.id] = Offset(x, depth * (_nodeH + _gapY));
    return x;
  }

  for (final r in roots) {
    place(r, 0);
  }
  l.width = math.max(nextX - _gapX, _nodeW);
  l.height = (maxGen + 1) * (_nodeH + _gapY) - _gapY;
  return l;
}

class _TreeView extends ConsumerStatefulWidget {
  const _TreeView({required this.lineage, required this.path, required this.selected});
  final Lineage lineage;
  final Set<String> path;
  final String selected;
  @override
  ConsumerState<_TreeView> createState() => _TreeViewState();
}

class _TreeViewState extends ConsumerState<_TreeView> {
  final _tc = TransformationController();
  bool _centered = false;

  @override
  Widget build(BuildContext context) {
    final lin = widget.lineage;
    final nodes = lin.all;
    final lay = layoutTree(nodes);
    final s = lin.stats;
    final survivor = s['longestSurvivor'] as Map?;
    const pad = 32.0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(lin.code ?? 'LIGNÉE', key: const Key('lineage.code'), style: MuText.d1),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 6, children: [
            MuTag('${s['descendants'] ?? 0} descendants', color: MuColors.cobalt),
            MuTag('G0 → G${s['maxGeneration'] ?? 0}', color: MuColors.cobalt),
            MuTag('${s['distinctStylists'] ?? 1} stylistes'),
            MuTag('${s['branches'] ?? 1} branches'),
          ]),
          if (survivor != null) ...[
            const SizedBox(height: 8),
            Text('PLUS LONGUE SURVIE : ${(survivor['garment']?['name'] ?? '').toString().toUpperCase()} · ${survivor['generations']} GÉNÉRATIONS',
                style: MuText.mono.copyWith(color: MuColors.acc)),
          ],
        ]),
      ),
      const Divider(height: 1),
      Expanded(
        child: LayoutBuilder(builder: (context, c) {
          if (!_centered) {
            _centered = true;
            final sel = lay.pos[widget.selected] ?? Offset.zero;
            final dx = (c.maxWidth / 2 - (sel.dx + pad + _nodeW / 2));
            final dy = (c.maxHeight / 3 - (sel.dy + pad + _nodeH / 2));
            _tc.value = Matrix4.identity()..translateByDouble(math.min(0, dx), math.min(0, dy), 0, 1);
          }
          return InteractiveViewer(
            key: const Key('lineage.viewer'),
            transformationController: _tc,
            constrained: false,
            minScale: 0.3,
            maxScale: 2.5,
            boundaryMargin: const EdgeInsets.all(400),
            child: SizedBox(
              width: math.max(lay.width + pad * 2, c.maxWidth),
              height: lay.height + pad * 2,
              child: Stack(children: [
                Positioned.fill(child: CustomPaint(painter: _Edges(nodes, lay, widget.path, pad))),
                for (final n in nodes)
                  Positioned(
                    left: lay.pos[n.id]!.dx + pad,
                    top: lay.pos[n.id]!.dy + pad,
                    width: _nodeW,
                    height: _nodeH,
                    child: _NodeCard(node: n, onPath: widget.path.contains(n.id), selected: n.id == widget.selected),
                  ),
              ]),
            ),
          );
        }),
      ),
    ]);
  }
}

class _Edges extends CustomPainter {
  _Edges(this.nodes, this.lay, this.path, this.pad);
  final List<LineageNode> nodes;
  final TreeLayout lay;
  final Set<String> path;
  final double pad;
  @override
  void paint(Canvas c, Size s) {
    for (final n in nodes) {
      final p = n.parentId == null ? null : lay.pos[n.parentId];
      if (p == null) continue;
      final me = lay.pos[n.id]!;
      final hot = path.contains(n.id) && path.contains(n.parentId);
      final paint = Paint()
        ..color = hot ? MuColors.acc : MuColors.cobalt
        ..strokeWidth = hot ? 2.2 : 1.4
        ..style = PaintingStyle.stroke;
      final a = Offset(p.dx + pad + _nodeW / 2, p.dy + pad + _nodeH);
      final b = Offset(me.dx + pad + _nodeW / 2, me.dy + pad);
      final midY = (a.dy + b.dy) / 2;
      c.drawPath(Path()..moveTo(a.dx, a.dy)..lineTo(a.dx, midY)..lineTo(b.dx, midY)..lineTo(b.dx, b.dy), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _Edges old) => old.nodes != nodes || old.path != path;
}

class _NodeCard extends ConsumerWidget {
  const _NodeCard({required this.node, required this.onPath, required this.selected});
  final LineageNode node;
  final bool onPath, selected;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = selected ? MuColors.acc : onPath ? MuColors.acc.withValues(alpha: 0.6) : MuColors.cobalt;
    return Semantics(
      button: true,
      label: 'Génération ${node.generation}, @${node.author?.handle ?? 'anonyme'}',
      child: InkWell(
        key: Key('node.${node.id}'),
        onTap: () => _openNode(context, ref, node),
        child: Container(
          decoration: BoxDecoration(color: MuColors.s1, border: Border.all(color: color, width: selected ? 2 : 1)),
          child: Column(children: [
            Expanded(child: FlatLay(pieces: node.pieces, compact: true, marks: false)),
            Container(
              color: selected ? MuColors.acc : MuColors.s2,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(children: [
                Text(genLabel(node.generation), style: TextStyle(fontFamily: MuFonts.display, fontSize: 15, color: selected ? MuColors.onAcc : MuColors.tx)),
                const SizedBox(width: 6),
                Expanded(child: Text('@${node.author?.handle ?? 'anonyme'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.monoSm.copyWith(fontSize: 9.5, color: selected ? MuColors.onAcc : MuColors.tx2))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

Future<void> _openNode(BuildContext context, WidgetRef ref, LineageNode n) async {
  final api = ref.read(apiProvider);
  Outfit? o;
  try {
    o = await api.outfit(n.id);
  } catch (e) {
    if (context.mounted) showError(context, e);
    return;
  }
  if (!context.mounted) return;
  final loggedIn = ref.read(sessionProvider).value != null;
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: MuColors.s1,
    shape: const RoundedRectangleBorder(side: BorderSide(color: MuColors.line2)),
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(genLabel(o!.generation), style: MuText.d2.copyWith(color: MuColors.acc)),
            const SizedBox(width: 10),
            Expanded(child: Text('@${o.author?.handle ?? 'anonyme'}', style: MuText.h2)),
            if (o.isDemo) const MuTag('Démo'),
          ]),
          if (o.inherited != null) Text('Garde : ${o.inherited!.garment.name}${o.inherited!.survivalStreak > 1 ? ' · survie ×${o.inherited!.survivalStreak}' : ''}', style: MuText.mono.copyWith(color: MuColors.acc)),
          const SizedBox(height: 10),
          SizedBox(height: 260, child: FlatLay(pieces: o.pieces)),
          if ((o.caption ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(o.caption!, style: MuText.body)),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: MuButton('Centrer', primary: false, onPressed: () { Navigator.pop(ctx); context.pushReplacement('/lineage/${o!.id}'); })),
            const SizedBox(width: 10),
            Expanded(
              child: MuButton(
                o.myMutationId != null ? 'Déjà muté' : 'Mutate',
                key: const Key('sheet.mutate'),
                onPressed: loggedIn && o.canMutate ? () { Navigator.pop(ctx); context.push('/mutate/${o!.id}'); } : null,
              ),
            ),
          ]),
        ]),
      ),
    ),
  );
}
