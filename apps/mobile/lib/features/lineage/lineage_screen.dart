import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/api.dart';
import '../../core/models.dart';
import '../../core/next_route.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/ui.dart';
import '../piece/piece_screen.dart' show pieceTap;
import '../social/outfit_actions.dart';
import '../social/social_screens.dart';
import 'dna_studio.dart';
import 'transmission.dart';

/// Arbre complet de la lignée (depuis la racine) + chemin de la tenue sélectionnée surligné.
final lineageProvider = FutureProvider.autoDispose
    .family<(Lineage, Set<String>), String>((ref, outfitId) async {
      ref.watch(accountIdProvider); // les tenues visibles dépendent du lecteur
      final api = ref.read(apiProvider);
      final own = await api.lineage(outfitId);
      final path = {...own.ancestors.map((a) => a.id), outfitId};
      if (own.ancestors.isEmpty ||
          !own.ancestors.first.visible ||
          own.focus.generation >= 12) {
        return (own, path);
      }
      final Lineage full;
      try {
        full = await api.lineage(own.ancestors.first.id);
      } on ApiError catch (e) {
        if (e.status != 404) rethrow;
        return (own, path); // racine supprimée : on garde la branche affichable
      }
      return (mergeLineage(full, own, keepCursor: true), path);
    });

class LineageScreen extends ConsumerWidget {
  const LineageScreen({super.key, required this.outfitId});
  final String outfitId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(lineageProvider(outfitId));
    return Scaffold(
      appBar: AppBar(
        backgroundColor: MuColors.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text('Arbre', style: MuText.h2),
      ),
      body: data.when(
        loading: () => Center(
          child: CircularProgressIndicator(color: MuColors.tx2),
        ),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(MuSpace.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$e', style: MuText.sm, textAlign: TextAlign.center),
                TextButton(
                  onPressed: () => ref.invalidate(lineageProvider(outfitId)),
                  child: const Text('Lignée indisponible · Réessayer'),
                ),
              ],
            ),
          ),
        ),
        data: (d) => _TreeView(
          key: ObjectKey(d.$1),
          lineage: d.$1,
          path: d.$2,
          selected: outfitId,
        ),
      ),
    );
  }
}

class TreeLayout {
  final pos = <String, Offset>{};
  double width = 0, height = 0;
}

const _nodeW = 148.0, _nodeH = 226.0, _gapX = 20.0, _gapY = 44.0;

/// Disposition « tidy » simple : feuilles en séquence, parent centré au-dessus de ses enfants.
TreeLayout layoutTree(List<LineageNode> nodes) {
  final children = <String?, List<LineageNode>>{};
  for (final n in nodes) {
    (children[n.parentId] ??= []).add(n);
  }
  final ids = nodes.map((n) => n.id).toSet();
  final roots = nodes
      .where((n) => n.parentId == null || !ids.contains(n.parentId))
      .toList();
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
  const _TreeView({
    super.key,
    required this.lineage,
    required this.path,
    required this.selected,
  });
  final Lineage lineage;
  final Set<String> path;
  final String selected;
  @override
  ConsumerState<_TreeView> createState() => _TreeViewState();
}

class _TreeViewState extends ConsumerState<_TreeView> {
  final _tc = TransformationController();
  bool _centered = false;
  late Lineage lin = widget.lineage;
  bool _loading = false;

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  Future<void> _more() async {
    if (_loading || lin.nextCursor == null) return;
    setState(() => _loading = true);
    try {
      final page = await ref
          .read(apiProvider)
          .lineage(lin.focus.id, cursor: lin.nextCursor);
      if (!mounted) return;
      setState(() {
        lin = mergeLineage(lin, page);
        _centered = false;
      });
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nodes = lin.all;
    final lay = layoutTree(nodes);
    final s = lin.stats;
    final visible = nodes.where((n) => n.visible).toList();
    final paths = transmissions(visible);
    final followed = paths.where((p) => p.steps.any((n) => n.id == widget.selected)).firstOrNull ?? paths.firstOrNull;
    String plural(num n, String w) => '$n $w${n > 1 ? 's' : ''}';
    const pad = 32.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .24,
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(MuSpace.lg, 0, MuSpace.lg, MuSpace.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Semantics(header: true, child: Text(followed?.garment.name ?? 'Une lignée commence', style: MuText.d2))),
                      IconButton(
                        tooltip: 'Recentrer la tenue',
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        onPressed: () => setState(() => _centered = false),
                        icon: const Icon(MuIcons.center),
                      ),
                    ],
                  ),
                  if (followed != null) Text(followed.story, maxLines: 2, overflow: TextOverflow.ellipsis, style: MuText.sm),
                  const SizedBox(height: MuSpace.xs),
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: lin.code ?? 'Lignée', style: MuText.label.copyWith(color: MuColors.tx, fontWeight: FontWeight.w600)),
                      TextSpan(text: '   G0 → G${s['maxGeneration'] ?? 0}, ${plural(s['descendants'] ?? 0, 'descendant')}, ${plural(s['distinctStylists'] ?? 1, 'styliste')}, ${plural(s['branches'] ?? 1, 'branche')}'),
                    ]),
                    key: const Key('lineage.code'), style: MuText.label,
                  ),
                ],
              ),
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) {
              if (!_centered) {
                _centered = true;
                final sel = lay.pos[widget.selected] ?? Offset.zero;
                final dx = (c.maxWidth / 2 - (sel.dx + pad + _nodeW / 2));
                // Sans laisser de vide en bas pendant que le parent est coupé en haut.
                final spare = c.maxHeight - (lay.height + pad * 2);
                final dy = (c.maxHeight / 3 - (sel.dy + pad + _nodeH / 2)).clamp(math.min(0.0, spare), math.max(0.0, spare)).toDouble();
                _tc.value = Matrix4.identity()..translateByDouble(dx, dy, 0, 1);
              }
              return InteractiveViewer(
                key: const Key('lineage.viewer'),
                transformationController: _tc,
                constrained: false,
                minScale: 0.3,
                maxScale: 2.5,
                boundaryMargin: const EdgeInsets.all(double.infinity),
                child: SizedBox(
                  width: math.max(lay.width + pad * 2, c.maxWidth),
                  height: lay.height + pad * 2,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _Edges(nodes, lay, widget.path, pad),
                        ),
                      ),
                      for (final n in nodes)
                        if (lay.pos.containsKey(n.id))
                          Positioned(
                            left: lay.pos[n.id]!.dx + pad,
                            top: lay.pos[n.id]!.dy + pad,
                            width: _nodeW,
                            height: _nodeH,
                            child: n.visible
                                ? _NodeCard(
                                    node: n,
                                    onPath: widget.path.contains(n.id),
                                    selected: n.id == widget.selected,
                                  )
                                : n.ghost
                                ? DecoratedBox(
                                    decoration: BoxDecoration(color: MuColors.s2, borderRadius: MuRadius.card),
                                    child: Center(child: Text('Tenue\nsupprimée', textAlign: TextAlign.center, style: MuText.caption)),
                                  )
                                : DecoratedBox(
                                    decoration: BoxDecoration(color: MuColors.s2, borderRadius: MuRadius.card),
                                    child: Icon(
                                      MuIcons.private,
                                      semanticLabel: 'Tenue masquée',
                                    ),
                                  ),
                          ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const Divider(height: 1),
        SafeArea(
          top: false,
          child: Column(
            children: [
              if (lin.nextCursor != null)
                TextButton(
                  key: const Key('lineage.more'),
                  onPressed: _loading ? null : _more,
                  child: Text(
                    _loading
                        ? 'Chargement…'
                        : 'Charger la suite · ${nodes.length} tenues affichées',
                  ),
                ),
              DnaTools(
                nodes: visible,
                paths: paths,
                selected: widget.selected,
                code: lin.code,
              ),
            ],
          ),
        ),
      ],
    );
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
        ..color = hot ? MuColors.ink : MuColors.tx3
        ..strokeWidth = hot ? 2 : 1.4
        ..style = PaintingStyle.stroke;
      final a = Offset(p.dx + pad + _nodeW / 2, p.dy + pad + _nodeH);
      final b = Offset(me.dx + pad + _nodeW / 2, me.dy + pad);
      final midY = (a.dy + b.dy) / 2;
      final line = Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(a.dx, midY)
        ..lineTo(b.dx, midY)
        ..lineTo(b.dx, b.dy);
      if (hot) {
        c.drawPath(line, paint);
        continue;
      }
      // Tirets hors du chemin de la tenue : la différence ne tient pas à la seule couleur.
      for (final m in line.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 9) { c.drawPath(m.extractPath(d, math.min(d + 5, m.length)), paint); }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Edges old) =>
      old.nodes != nodes || old.path != path;
}

class _NodeCard extends ConsumerWidget {
  const _NodeCard({
    required this.node,
    required this.onPath,
    required this.selected,
  });
  final LineageNode node;
  final bool onPath, selected;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Semantics(
      button: true,
      label:
          'Génération ${node.generation}, ${node.ghost ? 'tenue supprimée' : '@${node.author?.handle ?? 'anonyme'}'}',
      child: InkWell(
        key: Key('node.${node.id}'),
        onTap: () => _openNode(context, ref, node, selected: selected),
        borderRadius: MuRadius.card,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              // Cobalt : la tenue choisie, et elle seule.
              decoration: BoxDecoration(borderRadius: MuRadius.card, border: selected ? Border.all(color: MuColors.acc, width: 2) : null),
              child: DecoratedBox(
                decoration: BoxDecoration(color: MuColors.support, borderRadius: MuRadius.card),
                child: Padding(padding: const EdgeInsets.all(6), child: FlatLay(placements: node.placements, pieces: node.pieces, compact: true, background: false)),
              ),
            ),
          ),
          const SizedBox(height: MuSpace.xs),
          Row(children: [
            Text(genLabel(node.generation), style: MuText.label.copyWith(color: MuColors.tx, fontWeight: FontWeight.w600)),
            const SizedBox(width: 6),
            Expanded(child: Text(
              node.ghost ? 'supprimée' : '@${node.author?.handle ?? 'anonyme'}',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.caption.copyWith(color: onPath ? MuColors.tx : MuColors.tx2),
            )),
          ]),
        ]),
      ),
    );
  }
}

Future<void> _openNode(
  BuildContext context,
  WidgetRef ref,
  LineageNode n, {
  required bool selected,
}) async {
  final api = ref.read(apiProvider);
  Outfit? o;
  try {
    o = await api.outfit(n.id);
  } catch (e) {
    if (context.mounted) showError(context, e);
    return;
  }
  if (!context.mounted) return;
  final me = ref.read(accountIdProvider);
  final loggedIn = me != null;
  final mine = loggedIn && o.author?.id == me;
  final toPiece = pieceTap(context, o.inherited, o.id);
  // La fiche se referme avant d'ouvrir la page de la pièce.
  final openPiece = toPiece == null ? null : () { Navigator.pop(context); toPiece(); };
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(MuSpace.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    genLabel(o!.generation),
                    style: MuText.d2.copyWith(color: MuColors.ink),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      key: const Key('sheet.author'),
                      onTap: o.author == null
                          ? null
                          : () {
                              Navigator.pop(ctx);
                              context.push('/user/${o!.author!.id}');
                            },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            n.ghost ? 'Tenue supprimée' : '@${o.author?.handle ?? 'anonyme'}',
                            style: MuText.h2,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (o.isDemo) const MuTag('Démo'),
                ],
              ),
              if (o.inherited != null)
                TextButton(
                  key: const Key('sheet.piece'),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48), padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
                  onPressed: openPiece,
                  child: Text(
                    'Garde : ${o.inherited!.garment.name}${o.inherited!.survivalStreak > 1 ? ' · survie ×${o.inherited!.survivalStreak}' : ''}',
                    style: MuText.label.copyWith(color: MuColors.ink),
                  ),
                ),
              const SizedBox(height: 10),
              SizedBox(height: 300, child: ClipRRect(borderRadius: MuRadius.card, child: FlatLay(placements: o.placements, pieces: o.pieces, onInheritedTap: openPiece))),
              if ((o.caption ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: MuSpace.sm),
                  child: Text(o.caption!, style: MuText.body),
                ),
              if (mine) _Reactions(outfitId: o.id),
              // Favori modifiable ici aussi : la fiche s'ouvre depuis FAVORIS.
              if (loggedIn && !n.ghost)
                StatefulBuilder(builder: (_, set) => Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: MuButton(
                    o!.saved ? 'Dans tes favoris' : 'Ajouter aux favoris',
                    key: const Key('sheet.save'), primary: false,
                    icon: o.saved ? MuIcons.saved : MuIcons.save,
                    onPressed: () async {
                      await toggleSave(context, ref, o!, () { if (ctx.mounted) set(() {}); });
                      ref.invalidate(savesProvider);
                    },
                  ),
                )),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: MuButton(
                      'Centrer',
                      primary: false,
                      onPressed: () {
                        Navigator.pop(ctx);
                        context.pushReplacement('/lineage/${o!.id}');
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: MuButton(
                      o.myMutationId != null ? 'Déjà muté' : 'Muter',
                      key: const Key('sheet.mutate'),
                      // Invité : l'inscription s'ouvre au moment de muter, puis ramène ici (D-022).
                      onPressed: (!loggedIn && !n.ghost) || o.canMutate
                          ? () {
                              Navigator.pop(ctx);
                              final route = '/mutate/${o!.id}';
                              context.push(loggedIn ? route : authRoute('/register', route));
                            }
                          : null,
                    ),
                  ),
                ],
              ),
              if (mine)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: TextButton.icon(
                    key: const Key('sheet.delete'),
                    style: TextButton.styleFrom(minimumSize: const Size(48, 48), padding: EdgeInsets.zero),
                    icon: Icon(MuIcons.delete, color: MuColors.red),
                    label: Text('Supprimer ma tenue', style: MuText.label.copyWith(color: MuColors.red)),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      if (!await confirmDeleteOutfit(context, ref, o!) || !context.mounted) return;
                      if (selected && context.canPop()) {
                        context.pop();
                      } else {
                        ref.invalidate(lineageProvider);
                      }
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

final _reactions = FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, id) {
  ref.watch(accountIdProvider);
  return ref.read(apiProvider).reactions(id);
});

/// Synthèse anonyme des réactions, montrée au créateur seulement : des totaux, jamais de pseudo.
class _Reactions extends ConsumerWidget {
  const _Reactions({required this.outfitId});
  final String outfitId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(_reactions(outfitId));
    return Padding(
      key: const Key('sheet.reactions'),
      padding: const EdgeInsets.only(top: 14),
      child: data.when(
        loading: () => const LinearProgressIndicator(),
        error: (_, _) => TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48), padding: EdgeInsets.zero),
          onPressed: () => ref.invalidate(_reactions(outfitId)),
          child: const Text('Réactions indisponibles · Réessayer'),
        ),
        data: (r) {
          final total = (r['total'] as num?)?.toInt() ?? 0;
          if (total == 0) return Text('Pas encore de réaction.', style: MuText.sm);
          final labels = {for (final (slug, label) in kReactions) slug: label};
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$total personne${total > 1 ? 's ont' : ' a'} réagi · anonyme', style: MuText.label),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final t in r['tags'] as List? ?? const [])
                    MuTag('${labels[t['slug']] ?? t['slug']} ×${t['count']}'),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
