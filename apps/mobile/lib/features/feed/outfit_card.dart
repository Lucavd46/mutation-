import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/next_route.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/ui.dart';
import '../piece/piece_frame.dart';
import '../piece/piece_screen.dart' show pieceRoute, pieceTap;
import '../social/outfit_actions.dart';
import 'generation_ribbon.dart';

/// Une tenue du fil, en plein écran. Sur une tenue mutée, le balayage horizontal suit la pièce héritée :
/// elle reste au centre, le reste change d'une génération à l'autre (D-056).
class OutfitCard extends ConsumerStatefulWidget {
  const OutfitCard({super.key, required this.outfit, this.onChanged, this.onBlocked});
  final Outfit outfit;
  final VoidCallback? onChanged, onBlocked;
  @override
  ConsumerState<OutfitCard> createState() => _OutfitCardState();
}

class _OutfitCardState extends ConsumerState<OutfitCard> {
  late bool _likedAtLoad = widget.outfit.liked; // le compteur serveur inclut déjà ce like

  PieceLife? _life;
  final _steps = <LineageNode>[];
  String? _cursor;
  int _own = 0, _at = 0; // rang de la tenue de la carte, rang affiché
  bool _more = false;
  int _reads = 0;
  Timer? _delay;

  /// « En attente de relais » : la carte met en avant la pièce qui attend.
  bool get _awaiting => widget.outfit.awaitingRelay && widget.outfit.myMutationId == null;
  Piece? get _relayPiece => _awaiting && widget.outfit.inherited?.originId != null ? widget.outfit.inherited : null;

  bool get _travelling => _life != null && _at != _own;
  LineageNode get _node => _steps[_at];
  bool get _hasPrevious => _life != null && _at > 0;
  bool get _hasNext => _life != null && _at < _steps.length - 1;

  @override
  void initState() {
    super.initState();
    // Une tenue seulement traversée en faisant défiler le fil ne coûte aucune requête.
    if (widget.outfit.inherited?.originId != null) _delay = Timer(const Duration(milliseconds: 350), _loadLife);
  }

  @override
  void didUpdateWidget(OutfitCard old) {
    super.didUpdateWidget(old);
    if (identical(old.outfit, widget.outfit)) return;
    _likedAtLoad = widget.outfit.liked; // tenue relue : son compteur part d'un nouvel état
    if (_life != null) _loadLife();
  }

  @override
  void dispose() {
    _delay?.cancel();
    super.dispose();
  }

  /// La branche de cette tenue, jusqu'à elle comprise ; la suite se charge en avançant.
  Future<void> _loadLife() async {
    final o = widget.outfit, id = o.inherited?.originId;
    if (id == null) return;
    final read = ++_reads, api = ref.read(apiProvider);
    try {
      var page = await api.piece(id, through: o.id);
      final life = page, steps = [for (final s in page.steps) s.node];
      while (page.nextCursor != null && !steps.any((n) => n.id == o.id)) {
        page = await api.piece(id, cursor: page.nextCursor);
        steps.addAll([for (final s in page.steps) s.node]);
      }
      final own = steps.indexWhere((n) => n.id == o.id);
      if (!mounted || read != _reads || own < 0) return;
      setState(() {
        _life = life;
        _steps..clear()..addAll(steps);
        _cursor = page.nextCursor;
        _own = _at = own;
        _more = false;
      });
      if (!_hasNext) unawaited(_loadMore());
    } catch (_) {} // sans la branche, la carte reste celle d'avant
  }

  Future<void> _loadMore() async {
    final cursor = _cursor;
    if (cursor == null || _more) return;
    _more = true;
    final read = _reads;
    try {
      final page = await ref.read(apiProvider).piece(_life!.id, cursor: cursor);
      if (!mounted || read != _reads) return;
      setState(() { _steps.addAll([for (final s in page.steps) s.node]); _cursor = page.nextCursor; });
    } catch (_) {
    } finally {
      if (read == _reads) _more = false;
    }
  }

  void _go(int by) {
    if (by < 0 ? !_hasPrevious : !_hasNext) return;
    setState(() => _at += by);
    if (_at >= _steps.length - 2) unawaited(_loadMore());
  }

  void _mutate(String route, {bool guest = false}) async {
    if (guest) {
      unawaited(context.push(authRoute('/register', route))); // invité : inscription au moment de muter (D-022)
      return;
    }
    await context.push(route);
    if (mounted) widget.onChanged?.call(); // retour au fil : compteurs et « MA MUT. » à jour
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.outfit;
    final still = MediaQuery.disableAnimationsOf(context);
    final generation = _travelling ? _node.generation : o.generation;
    // Place de la légende sous la tenue, comptée ligne par ligne : le reste de la hauteur va aux vêtements (D-073).
    final tight = MediaQuery.sizeOf(context).height < 700, waiting = _awaiting && !_travelling;
    final text = o.caption ?? '';
    final lines = 24.0 // pseudo
        + (text.isEmpty ? 0 : tight || text.length < 34 ? 24 : 46)
        + (waiting ? 22 : o.inheritedFrom == null ? 0 : 24)
        + (!tight && o.descendants > 0 ? 22 : 0);
    final below = 16 + MediaQuery.textScalerOf(context).scale(lines) + (waiting ? (tight ? 60 : 108) : 0) + (_steps.length > 1 || o.inherited?.originId != null ? 44 : 0);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: _steps.length < 2 ? null : (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 200) _go(v < 0 ? 1 : -1);
      },
      child: Stack(fit: StackFit.expand, children: [
        const FlatLayBackground(),
        // Voile de lecture sous la légende. Il passe derrière les vêtements : devant, il effaçait des baskets blanches.
        Align(alignment: Alignment.bottomCenter, child: SizedBox(height: below + 16, width: double.infinity, child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [MuColors.bg, MuColors.bg.withValues(alpha: 0.82), MuColors.bg.withValues(alpha: 0)], stops: const [0, .72, 1]))))),
        Padding(
          padding: EdgeInsets.fromLTRB(MuSpace.xs, tight ? 6 : 12, 52, below),
          child: Stack(fit: StackFit.expand, children: [
            AnimatedSwitcher(
              duration: still ? Duration.zero : MuMotion.base,
              // Sans cela, le contenu se réduirait à la pièce centrale et le reste passerait derrière elle.
              layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, ?current]),
              child: _travelling
                  ? PieceFrame(key: const ValueKey('frame'), pieceId: _life!.id, garment: _life!.garment, node: _node, background: false)
                  : _relayPiece != null
                  ? PieceFrame(key: const ValueKey('relay'), pieceId: _relayPiece!.originId!, garment: _relayPiece!.garment, node: o.bareNode, background: false)
                  : FlatLay(key: const ValueKey('own'), pieces: o.pieces, placements: o.placements, background: false, onInheritedTap: pieceTap(context, o.inherited, o.id)),
            ),
            // Voisines préparées hors écran : leurs images sont prêtes au moment du geste.
            if (_life != null)
              for (final i in [_at - 1, _at + 1])
                if (i >= 0 && i < _steps.length && i != _own)
                  Offstage(key: ValueKey('near.${_steps[i].id}'), child: PieceFrame(pieceId: _life!.id, garment: _life!.garment, node: _steps[i], background: false)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(MuSpace.lg, 10, MuSpace.md, MuSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Une seule ligne de repères, à fond plein : le vêtement garde la place.
            Wrap(spacing: MuSpace.xs, runSpacing: MuSpace.xs, children: [
              MuTag(genLabel(generation), key: const Key('feed.generation'), filled: true),
              if (o.lineageCode != null) MuTag(o.lineageCode!),
              if (_awaiting && !_travelling) const MuTag('En attente de relais'),
              if (o.isDemo) Semantics(label: 'Données de démonstration', excludeSemantics: true, child: const MuTag('Démo')),
            ]),
            Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: LayoutBuilder(builder: (_, bounds) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: bounds.maxHeight * (_awaiting && !_travelling ? 0.34 : 0.42)),
                  child: SingleChildScrollView(
                    // Texte agrandi seulement : sinon ce bloc retenait le balayage vertical et bloquait le fil sur un petit écran.
                    physics: MediaQuery.textScalerOf(context).scale(10) > 12 ? null : const NeverScrollableScrollPhysics(),
                    child: Semantics(liveRegion: _travelling, child: _travelling ? _wearer() : _caption(o, tight: tight)),
                  ),
                ),
                // Hors du texte qui défile : sur un petit écran, le bouton restait caché dessous.
                if (_awaiting && !_travelling) Padding(
                  padding: const EdgeInsets.only(top: MuSpace.sm),
                  child: MuButton(_relayPiece == null ? 'Lancer la chaîne' : 'Prendre le relais', key: Key('feed.relay.${o.id}'), onPressed: () => _mutate(
                    Uri(path: '/mutate/${o.id}', queryParameters: _relayPiece == null ? null : {'keep': _relayPiece!.garment.id}).toString(),
                    guest: ref.read(sessionProvider).value == null,
                  )),
                ),
                if (_steps.length > 1)
                  GenerationRibbon(
                    generations: [for (final n in _steps) n.generation], at: _at, own: _own,
                    onPrevious: _hasPrevious ? () => _go(-1) : null, onNext: _hasNext ? () => _go(1) : null,
                  ),
              ]))),
              const SizedBox(width: 74),
            ])),
          ]),
        ),
        // Sur toute la hauteur, et non sous les repères : sur un petit écran, le cœur était coupé en deux.
        Align(alignment: Alignment.bottomRight, child: Padding(
          padding: const EdgeInsets.fromLTRB(0, MuSpace.xs, MuSpace.md, MuSpace.md),
          child: SingleChildScrollView(reverse: true, child: _travelling ? _travelRail() : _rail(o)),
        )),
      ]),
    );
  }

  /// [tight] : petit écran, une ligne de légende, ni second lien (il reste dans la recherche) ni compteurs (ils sont dans l'arbre).
  Widget _caption(Outfit o, {bool tight = false}) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        InkWell(
          key: Key('feed.author.${o.id}'),
          onTap: o.author == null ? null : () => context.push('/user/${o.author!.id}'),
          child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: Align(alignment: Alignment.bottomLeft, widthFactor: 1, child: Text('@${o.author?.handle ?? 'styliste anonyme'}', style: MuText.h2, maxLines: 1, overflow: TextOverflow.ellipsis))),
        ),
        if ((o.caption ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(o.caption!, style: MuText.body, maxLines: tight ? 1 : 2, overflow: TextOverflow.ellipsis)),
        if (o.inheritedFrom != null && !_awaiting) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Garde ${o.inherited?.garment.name.toLowerCase() ?? ''} de @${o.inheritedFrom!.handle}', maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.sm.copyWith(color: MuColors.ink))),
        if (_awaiting) Padding(
          padding: const EdgeInsets.only(top: MuSpace.xs),
          child: Text(_relayPiece == null ? 'Personne ne l\'a encore mutée.' : 'Cette pièce a tenu ${_relayPiece!.survivalStreak + 1} générations.', key: const Key('feed.awaiting'), style: MuText.sm),
        ),
        if (_awaiting && !tight) InkWell(
          key: const Key('feed.awaiting.more'),
          onTap: () => context.push('/relays'),
          child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: Align(alignment: Alignment.centerLeft, widthFactor: 1,
            child: Text('Trouver une autre pièce à reprendre', style: MuText.sm.copyWith(color: MuColors.tx, decoration: TextDecoration.underline)))),
        ),
        if (o.descendants > 0 && !tight) Padding(padding: const EdgeInsets.only(top: MuSpace.xs), child: Text('${o.children} mutation${o.children > 1 ? 's' : ''}, ${o.descendants} descendant${o.descendants > 1 ? 's' : ''}', style: MuText.sm)),
      ]);

  /// Autre porteur de la pièce : qui, et ce qu'il en a fait.
  Widget _wearer() {
    final n = _node, name = _life!.garment.name.toLowerCase();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      InkWell(
        key: const Key('feed.wearer'),
        onTap: n.author == null ? null : () => context.push('/user/${n.author!.id}'),
        child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: Align(alignment: Alignment.bottomLeft, widthFactor: 1, child: Text(wearerName(n), style: MuText.h2, maxLines: 1, overflow: TextOverflow.ellipsis))),
      ),
      Padding(padding: const EdgeInsets.only(top: 2, bottom: MuSpace.xs), child: Text('${_at == 0 ? 'A introduit' : 'A gardé'} $name', maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.sm.copyWith(color: MuColors.ink))),
    ]);
  }

  Widget _rail(Outfit o) {
    final gap = SizedBox(height: MediaQuery.sizeOf(context).height < 700 ? 2.0 : 8.0); // petit écran : le cœur n'est plus coupé
    final guest = ref.watch(sessionProvider).value == null;
    void rebuild() { if (mounted) setState(() {}); }
    final likes = o.likes + (o.liked ? 1 : 0) - (_likedAtLoad ? 1 : 0);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      RailButton(key: Key('feed.like.${o.id}'), label: '$likes', semantic: 'J\'aime, $likes', icon: o.liked ? MuIcons.liked : MuIcons.like, active: o.liked, toggle: true, onTap: () => toggleLike(context, ref, o, rebuild)),
      gap,
      RailButton(key: Key('feed.save.${o.id}'), label: 'Favori', semantic: 'Ajouter à mes favoris', icon: o.saved ? MuIcons.saved : MuIcons.save, active: o.saved, toggle: true, onTap: () => toggleSave(context, ref, o, rebuild)),
      gap,
      RailButton(key: Key('feed.dna.${o.id}'), label: 'ADN', semantic: 'ADN : voir la lignée', icon: MuIcons.tree, onTap: () => context.push('/lineage/${o.id}')),
      gap,
      RailButton(key: Key('feed.more.${o.id}'), label: 'Plus', semantic: 'Plus d\'actions : collection, réagir, signaler, bloquer', icon: MuIcons.more, onTap: () => showOutfitActions(context, ref, o, onBlocked: widget.onBlocked)),
      if (!_awaiting) const SizedBox(height: 12),
      if (!_awaiting) _MutateButton(
        key: Key('feed.mutate.${o.id}'),
        label: o.myMutationId != null ? 'Ma mut.' : 'Muter',
        semantic: o.myMutationId != null ? 'Voir ma mutation' : 'Muter cette tenue',
        active: guest || o.canMutate || o.myMutationId != null,
        onTap: () {
          if (o.myMutationId != null) {
            context.push('/lineage/${o.myMutationId}');
          } else if (guest || o.canMutate) {
            _mutate('/mutate/${o.id}', guest: guest);
          } else {
            showError(context, 'Cette tenue ne peut pas être mutée.');
          }
        },
      ),
    ]);
  }

  /// Sur une autre génération, « j'aime » et « garder » viseraient la mauvaise tenue : ils laissent la place.
  Widget _travelRail() {
    final life = _life!, n = _node;
    final guest = life.relayReason == 'not_authenticated';
    final canRelay = n.id == life.endOutfitId && (life.canRelay || guest);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      RailButton(key: const Key('feed.travel.back'), label: 'Revenir', semantic: 'Revenir à la tenue du fil', icon: MuIcons.undo, onTap: () => setState(() => _at = _own)),
      const SizedBox(height: 8),
      RailButton(key: const Key('feed.travel.piece'), label: 'Pièce', semantic: 'Voir la vie de la pièce', icon: MuIcons.garment, onTap: () => context.push(pieceRoute(life.id, n.id))),
      if (!n.locked && !n.ghost) ...[
        const SizedBox(height: 8),
        RailButton(key: const Key('feed.travel.open'), label: 'Tenue', semantic: 'Voir cette tenue dans la lignée', icon: MuIcons.tree, onTap: () => context.push('/lineage/${n.id}')),
      ],
      if (canRelay) ...[
        const SizedBox(height: 12),
        _MutateButton(
          key: const Key('feed.travel.relay'), label: 'Relais', semantic: 'Prendre le relais de cette pièce', active: true,
          onTap: () => _mutate(Uri(path: '/mutate/${n.id}', queryParameters: {'keep': life.garment.id}).toString(), guest: guest),
        ),
      ],
    ]);
  }
}

class _MutateButton extends StatelessWidget {
  const _MutateButton({super.key, required this.label, required this.semantic, required this.active, required this.onTap});
  final String label, semantic;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true, label: semantic, excludeSemantics: true, onTap: onTap,
        child: InkWell(
          onTap: onTap,
          borderRadius: MuRadius.card,
          child: Container(
            width: 64, height: 60,
            decoration: BoxDecoration(color: active ? MuColors.acc : MuColors.s3, borderRadius: MuRadius.card),
            alignment: Alignment.center,
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, textAlign: TextAlign.center, style: MuText.label.copyWith(fontSize: 14, height: 1.1, fontWeight: FontWeight.w600, color: active ? MuColors.onAcc : MuColors.tx3))),
          ),
        ),
      );
}
