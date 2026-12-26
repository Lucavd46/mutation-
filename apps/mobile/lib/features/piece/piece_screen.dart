import 'dart:async';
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
import '../social/collections_screen.dart' show RetryMessage;
import 'piece_frame.dart';

String pieceRoute(String originId, String? through) =>
    Uri(path: '/piece/$originId', queryParameters: through == null ? null : {'through': through}).toString();

/// Ouvre la vie de la pièce héritée d'une tenue ; nul si la tenue n'en a pas.
VoidCallback? pieceTap(BuildContext context, Piece? piece, String outfitId) {
  final id = piece?.originId;
  return id == null ? null : () => context.push(pieceRoute(id, outfitId));
}

/// La vie d'une pièce : qui l'a introduite, tous ses porteurs le long d'une branche, et la reprise au bout.
class PieceScreen extends ConsumerStatefulWidget {
  const PieceScreen({super.key, required this.pieceId, this.through});
  final String pieceId;
  /// Tenue d'où l'on vient : la branche affichée passe par elle.
  final String? through;
  @override
  ConsumerState<PieceScreen> createState() => _PieceState();
}

class _PieceState extends ConsumerState<PieceScreen> {
  final _scroll = ScrollController();
  late String? _through = widget.through;
  PieceLife? _life;
  final _steps = <PieceStep>[];
  String? _cursor;
  int _reads = 0;
  bool _more = false;
  Object? _error, _moreError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final read = ++_reads;
    setState(() { _error = null; _moreError = null; _more = false; });
    final api = ref.read(apiProvider);
    try {
      PieceLife p;
      try {
        p = await api.piece(widget.pieceId, through: _through);
      } on ApiError catch (e) {
        // La tenue d'où l'on vient a été supprimée : la pièce, elle, continue peut-être ailleurs.
        if (_through == null || e.code != 'OUTFIT_NOT_FOUND') rethrow;
        _through = null;
        p = await api.piece(widget.pieceId);
      }
      if (!mounted || read != _reads) return;
      setState(() {
        _life = p;
        _steps..clear()..addAll(p.steps);
        _cursor = p.nextCursor;
      });
    } catch (e) {
      if (!mounted || read != _reads) return;
      setState(() => _error = e);
      if (_life != null) showError(context, e, bottom: 100);
    }
  }

  Future<void> _next() async {
    final cursor = _cursor;
    if (cursor == null || _more) return;
    final read = _reads;
    setState(() { _more = true; _moreError = null; });
    try {
      final p = await ref.read(apiProvider).piece(widget.pieceId, cursor: cursor);
      if (!mounted || read != _reads) return;
      setState(() { _steps.addAll(p.steps); _cursor = p.nextCursor; _more = false; });
    } catch (e) {
      if (mounted && read == _reads) setState(() { _moreError = e; _more = false; });
    }
  }

  Future<void> _chooseBranch(int index) async {
    final heir = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: MuColors.s1,
      shape: const RoundedRectangleBorder(side: BorderSide(color: MuColors.line2)),
      builder: (_) => _Heirs(
        pieceId: widget.pieceId, outfitId: _steps[index].node.id,
        shown: index + 1 < _steps.length ? _steps[index + 1].node.id : null,
      ),
    );
    if (heir == null || !mounted) return;
    _through = heir;
    await _load();
  }

  Future<void> _open(String route) async {
    await context.push(route);
    if (mounted) await _load(); // tenue supprimée ou déjà reprise entre-temps
  }

  @override
  Widget build(BuildContext context) {
    // Après une publication, le studio est remplacé par l'arbre : `push` ne rend jamais la main.
    ref.listen(feedVersionProvider, (_, _) => _load());
    final p = _life;
    return Scaffold(
      appBar: AppBar(title: Text('LA VIE D\'UNE PIÈCE', style: MuText.mono.copyWith(color: MuColors.cobaltText))),
      body: p == null
          ? Center(child: _error == null ? const CircularProgressIndicator(color: MuColors.acc) : RetryMessage(_error!, onRetry: _load))
          : CustomScrollView(
              key: const Key('piece.scroll'),
              controller: _scroll,
              slivers: [
                SliverToBoxAdapter(child: _Header(life: p, onReplay: () => context.push(_replayRoute(p)), onPoster: () => context.push(_replayRoute(p, 'poster')))),
                SliverList.builder(
                  itemCount: _steps.length + (_cursor == null ? 0 : 1),
                  itemBuilder: (_, i) {
                    if (i >= _steps.length - 5 && _cursor != null && !_more && _moreError == null) scheduleMicrotask(_next);
                    if (i == _steps.length) {
                      return Padding(
                        padding: const EdgeInsets.all(24),
                        child: _moreError == null
                            ? const Center(child: CircularProgressIndicator(color: MuColors.acc))
                            : MuButton('Suite indisponible · Réessayer', key: const Key('piece.more'), primary: false, onPressed: _next),
                      );
                    }
                    final s = _steps[i];
                    return _StepTile(
                      key: Key('piece.step.${s.node.generation}'), life: p, step: s,
                      first: i == 0, last: i == _steps.length - 1 && _cursor == null, focus: s.node.id == widget.through,
                      onOpen: s.node.locked || s.node.ghost ? null : () => _open('/lineage/${s.node.id}'),
                      onFork: s.heirs > 1 ? () => _chooseBranch(i) : null,
                    );
                  },
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
      bottomNavigationBar: p == null ? null : _RelayBar(life: p, onOpen: _open),
    );
  }

  String _replayRoute(PieceLife p, [String view = 'replay']) => Uri(path: '/piece/${p.id}/$view', queryParameters: {'through': p.endOutfitId}).toString();
}

class _Header extends ConsumerWidget {
  const _Header({required this.life, required this.onReplay, required this.onPoster});
  final PieceLife life;
  final VoidCallback onReplay, onPoster;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = life.garment;
    final intro = 'G${life.introducedIn}';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        height: (MediaQuery.sizeOf(context).height * .3).clamp(190, 300),
        child: Stack(children: [
          const Positioned.fill(child: FlatLayBackground()),
          const Positioned.fill(child: FlatLayMarks()),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(builder: (_, c) => GarmentImage(
                      url: g.imagePath == null ? null : ref.watch(apiProvider).imageUrl(g.imagePath!),
                      side: c.maxWidth, shadow: true, label: g.name,
                      fallback: Center(child: Text(g.name, textAlign: TextAlign.center, style: MuText.monoSm)),
                    )),
              ),
            ),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(header: true, child: Text(g.name.toUpperCase(), key: const Key('piece.name'), style: MuText.d2)),
          const SizedBox(height: 8),
          Text(life.introducedBy == null ? 'Introduite en $intro' : 'Introduite par @${life.introducedBy!.handle} en $intro', style: MuText.body),
          const SizedBox(height: 4),
          Text(
            [
              '${life.generations} GÉNÉRATION${life.generations > 1 ? 'S' : ''}',
              '${life.stylists} STYLISTE${life.stylists > 1 ? 'S' : ''}',
              if (life.branches > 1) '${life.branches} BRANCHES',
            ].join(' · '),
            key: const Key('piece.stats'),
            style: MuText.mono.copyWith(color: MuColors.acc),
          ),
          if (life.generations > 1) ...[
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: MuButton('Revoir sa vie', key: const Key('piece.replay'), primary: false, icon: Icons.play_arrow, onPressed: onReplay)),
              if (life.exportable) ...[
                const SizedBox(width: 8),
                Expanded(child: MuButton('Affiche', key: const Key('piece.poster'), primary: false, icon: Icons.image_outlined, onPressed: onPoster)),
              ],
            ]),
          ],
        ]),
      ),
    ]);
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({super.key, required this.life, required this.step, required this.first, required this.last, required this.focus, this.onOpen, this.onFork});
  final PieceLife life;
  final PieceStep step;
  final bool first, last, focus;
  final VoidCallback? onOpen, onFork;

  @override
  Widget build(BuildContext context) {
    final n = step.node;
    final note = first ? 'INTRODUITE ICI' : last ? 'DERNIER PORTEUR' : null;
    final gen = Text(genLabel(n.generation), style: MuText.d3.copyWith(color: focus ? MuColors.acc : MuColors.tx));
    return Stack(children: [
      // Le fil de la lignée, continu d'un porteur à l'autre.
      Positioned(left: 27, top: first ? 24 : 0, bottom: last ? null : 0, height: last ? 24 : null, width: 2, child: const ColoredBox(color: MuColors.cobalt)),
      Padding(
        padding: const EdgeInsets.fromLTRB(0, 0, 16, 16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 56,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Center(child: ColoredBox(color: MuColors.bg, child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: gen))),
            ),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(
                button: onOpen != null,
                label: 'Génération ${n.generation}, ${wearerName(n)}${note == null ? '' : ', ${note.toLowerCase()}'}${onOpen == null ? '' : '. Voir la tenue dans la lignée'}',
                excludeSemantics: true,
                onTap: onOpen,
                child: InkWell(
                  onTap: onOpen,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: BoxDecoration(border: Border.all(color: focus ? MuColors.acc : MuColors.line2, width: focus ? 2 : 1)),
                      child: AspectRatio(aspectRatio: 1.15, child: PieceFrame(pieceId: life.id, garment: life.garment, node: n)),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(children: [
                        Expanded(child: Text(wearerName(n), maxLines: 1, overflow: TextOverflow.ellipsis, style: n.author == null ? MuText.sm : MuText.h2)),
                        if (note != null) MuTag(note),
                      ]),
                    ),
                  ]),
                ),
              ),
              if (onFork != null)
                TextButton.icon(
                  key: Key('piece.fork.${n.generation}'),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48), padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
                  onPressed: onFork,
                  icon: const Icon(Icons.call_split, color: MuColors.cobaltText),
                  label: Text('${step.heirs} stylistes l\'ont gardée ici', style: MuText.body.copyWith(decoration: TextDecoration.underline)),
                ),
            ]),
          ),
        ]),
      ),
    ]);
  }
}

/// Bout de la branche : dernier porteur, et la reprise si elle est possible.
class _RelayBar extends ConsumerWidget {
  const _RelayBar({required this.life, required this.onOpen});
  final PieceLife life;
  final Future<void> Function(String route) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = life;
    final me = ref.watch(accountIdProvider);
    final mine = me != null && p.endAuthor?.id == me;
    final guest = p.relayReason == 'not_authenticated';
    final route = Uri(path: '/mutate/${p.endOutfitId}', queryParameters: {'keep': p.garment.id}).toString();
    final why = mine
        ? 'C\'est toi qui la portes en dernier. Au prochain de la garder.'
        : switch (p.relayReason) {
            'own_limit_reached' => 'Tu as déjà muté cette tenue.',
            'disabled_by_author' => 'Son auteur ne permet pas de muter cette tenue.',
            'ghost' => 'Sa dernière tenue a été supprimée : cette branche s\'arrête ici.',
            'withdrawn' => 'Sa photo a été retirée : elle ne se transmet plus.',
            'cooldown' => 'Tu viens de supprimer ta reprise. Reviens dans 10 minutes.',
            _ => 'Sa dernière tenue est réservée : elle ne peut pas être reprise.',
          };
    return DecoratedBox(
      decoration: const BoxDecoration(color: MuColors.bg, border: Border(top: BorderSide(color: MuColors.line2))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (p.endAuthor != null)
              Text('Portée en dernier par ${mine ? 'toi' : '@${p.endAuthor!.handle}'}', key: const Key('piece.end'), maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.body),
            const SizedBox(height: 8),
            if (!mine && (p.canRelay || guest))
              MuButton('Prendre le relais', key: const Key('piece.relay'), onPressed: () => onOpen(guest ? authRoute('/register', route) : route))
            else ...[
              Text(why, key: const Key('piece.reason'), style: MuText.sm),
              if (!mine && p.myMutationId != null) ...[
                const SizedBox(height: 8),
                MuButton('Voir ma tenue', key: const Key('piece.mine'), primary: false, onPressed: () => onOpen('/lineage/${p.myMutationId}')),
              ],
            ],
          ]),
        ),
      ),
    );
  }
}

/// Bifurcation : les stylistes qui ont gardé la pièce au même endroit, la branche la plus longue d'abord.
class _Heirs extends ConsumerStatefulWidget {
  const _Heirs({required this.pieceId, required this.outfitId, required this.shown});
  final String pieceId, outfitId;
  final String? shown;
  @override
  ConsumerState<_Heirs> createState() => _HeirsState();
}

class _HeirsState extends ConsumerState<_Heirs> {
  final _items = <PieceHeir>[];
  String? _cursor;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() { _loading = true; _error = null; });
    try {
      final (list, next) = await ref.read(apiProvider).heirs(widget.pieceId, widget.outfitId, cursor: _cursor);
      if (mounted) setState(() { _items.addAll(list); _cursor = next; });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          children: [
            const Text('CHOISIR UNE BRANCHE', style: MuText.d3),
            const SizedBox(height: 8),
            for (final h in _items)
              ListTile(
                key: Key('heir.${h.outfitId}'),
                contentPadding: EdgeInsets.zero,
                minTileHeight: 56,
                title: Text(h.author == null ? 'Styliste masqué' : '@${h.author!.handle}', style: MuText.h2),
                subtitle: Text(
                  '${h.reaches > h.generation ? 'Continue jusqu\'en G${h.reaches}' : 'S\'arrête en G${h.generation}'}${h.outfitId == widget.shown ? ' · branche affichée' : ''}',
                  style: MuText.sm,
                ),
                trailing: Icon(h.outfitId == widget.shown ? Icons.check : Icons.arrow_forward, color: h.outfitId == widget.shown ? MuColors.acc : MuColors.tx2),
                onTap: () => Navigator.pop(context, h.outfitId == widget.shown ? null : h.outfitId),
              ),
            if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: MuColors.acc))),
            if (_error != null) RetryMessage(_error!, onRetry: _load),
            if (!_loading && _error == null && _cursor != null) MuButton('Voir la suite', key: const Key('heirs.more'), primary: false, onPressed: _load),
          ],
        ),
      );
}
