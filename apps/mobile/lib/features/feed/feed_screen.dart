import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/next_route.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/ui.dart';
import '../drop/drop_screen.dart';
import '../piece/piece_screen.dart' show pieceTap;
import '../social/outfit_actions.dart';

/// Fil vertical plein écran (une tenue par page). Rail : J'AIME, GARDER, ADN, PLUS, MUTER.
/// Modes POUR TOI, ABONNEMENTS et participations du Daily Drop.
/// Rechargé après chaque publication (B-022).
class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key, this.dailyDrop = false});
  final bool dailyDrop;
  @override
  ConsumerState<FeedScreen> createState() => _FeedState();
}

class _FeedState extends ConsumerState<FeedScreen> {
  final _items = <Outfit>[];
  final _pager = PageController();
  String? _cursor;
  bool _loading = false, _done = false, _following = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  int _generation = 0; // un rafraîchissement remplace un chargement en cours (sa réponse est ignorée)

  Future<void> _load({bool reset = false}) async {
    if (!reset && (_loading || _done)) return;
    final gen = reset ? ++_generation : _generation;
    setState(() { _loading = true; _error = null; });
    try {
      final (list, next) = await ref.read(apiProvider).feed(
        cursor: reset ? null : _cursor, following: _following, dailyDrop: widget.dailyDrop,
      );
      if (gen != _generation || !mounted) return;
      setState(() {
        if (reset) _items.clear();
        _items.addAll(list);
        _cursor = next;
        _done = next == null;
      });
      // Nouvelle liste : retour en tête (une publication y apparaît), pas à une autre tenue de même rang.
      if (reset && _pager.hasClients) _pager.jumpToPage(0);
    } catch (e) {
      if (gen != _generation || !mounted) return;
      setState(() => _error = e);
      if (reset && _items.isNotEmpty) showError(context, e);
    } finally {
      if (gen == _generation && mounted) setState(() => _loading = false);
    }
  }

  /// Retour de l'écran de mutation : seule cette tenue est relue, la position dans le fil ne bouge pas.
  Future<void> _refreshOne(String id) async {
    try {
      final fresh = await ref.read(apiProvider).outfit(id);
      final i = _items.indexWhere((o) => o.id == id);
      if (mounted && i >= 0) setState(() => _items[i] = fresh);
    } catch (_) {} // la carte garde ses derniers compteurs
  }

  void _removeWhere(bool Function(Outfit) test) {
    setState(() => _items.removeWhere(test));
    if (_items.length < 3) _load(); // sans suite, le fil affiche son état vide
  }

  void _setMode(bool following) {
    if (_following == following) return;
    setState(() { _following = following; _items.clear(); });
    _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(feedVersionProvider, (_, _) => _load(reset: true));
    ref.listen(deletedOutfitProvider, (_, id) => _removeWhere((o) => o.id == id));
    if (widget.dailyDrop) return _body();
    final loggedIn = ref.watch(sessionProvider).value != null;
    return Column(children: [
        SizedBox(
          height: 48,
          child: Row(children: [
            for (final (i, label) in ['POUR TOI', if (loggedIn) 'ABONNEMENTS'].indexed)
              Expanded(
                child: Semantics(
                  button: true, selected: _following == (i == 1),
                  child: InkWell(
                    key: Key('feed.mode.$i'),
                    onTap: () => _setMode(i == 1),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _following == (i == 1) ? MuColors.acc : MuColors.line, width: 2))),
                      child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: MuText.mono.copyWith(color: _following == (i == 1) ? MuColors.tx : MuColors.tx3))),
                    ),
                  ),
                ),
              ),
            const Expanded(child: DropEntryButton(key: Key('feed.drop'))),
          ]),
        ),
      Expanded(child: _body()),
    ]);
  }

  Widget _body() {
    if (_items.isEmpty) {
      return Center(
        child: _loading
            ? const CircularProgressIndicator(color: MuColors.acc)
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error?.toString() ?? (widget.dailyDrop ? 'Aucune participation visible pour le moment.' :
                    _following ? 'Abonne-toi à des stylistes pour remplir ce fil.' : 'Aucune tenue pour l\'instant.'), textAlign: TextAlign.center, style: MuText.sm),
                  const SizedBox(height: 16),
                  if (_error == null && _following)
                    MuButton('Découvrir des stylistes', key: const Key('feed.discover'), expand: false, primary: false, onPressed: () => _setMode(false))
                  else
                    MuButton('Réessayer', key: const Key('feed.reload'), expand: false, primary: false, onPressed: () => _load(reset: true)),
                ]),
              ),
      );
    }
    return RefreshIndicator(
      color: MuColors.acc,
      onRefresh: () => _load(reset: true),
      child: PageView.builder(
        key: const Key('feed.pager'),
        scrollDirection: Axis.vertical,
        controller: _pager,
        // Dernière page tant que la suite n'est pas chargée : un échec y reste visible.
        itemCount: _items.length + (_done ? 0 : 1),
        onPageChanged: (i) { if (i >= _items.length - 3) _load(); },
        itemBuilder: (_, i) => i == _items.length
            ? _tail()
            : OutfitCard(
                key: ValueKey(_items[i].id), outfit: _items[i],
                onChanged: () => _refreshOne(_items[i].id),
                onBlocked: () { final author = _items[i].author?.id; _removeWhere((o) => o.author?.id == author); },
              ),
      ),
    );
  }

  Widget _tail() => ColoredBox(
        color: MuColors.floor,
        child: Center(
          child: _error == null
              ? const CircularProgressIndicator(color: MuColors.acc)
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('Suite du fil indisponible. $_error', textAlign: TextAlign.center, style: MuText.sm),
                    const SizedBox(height: 16),
                    MuButton('Réessayer', key: const Key('feed.retry'), expand: false, primary: false, onPressed: _load),
                  ]),
                ),
        ),
      );
}

class OutfitCard extends ConsumerStatefulWidget {
  const OutfitCard({super.key, required this.outfit, this.onChanged, this.onBlocked});
  final Outfit outfit;
  final VoidCallback? onChanged, onBlocked;
  @override
  ConsumerState<OutfitCard> createState() => _OutfitCardState();
}

class _OutfitCardState extends ConsumerState<OutfitCard> {
  late bool _likedAtLoad = widget.outfit.liked; // le compteur serveur inclut déjà ce like

  @override
  void didUpdateWidget(OutfitCard old) {
    super.didUpdateWidget(old);
    // Tenue relue : son compteur part d'un nouvel état.
    if (!identical(old.outfit, widget.outfit)) _likedAtLoad = widget.outfit.liked;
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.outfit;
    final onChanged = widget.onChanged;
    void rebuild() { if (mounted) setState(() {}); }
    final railGap = MediaQuery.sizeOf(context).height < 700 ? 2.0 : 8.0; // petit écran : le cœur n'est plus coupé
    final me = ref.watch(sessionProvider).value;
    return Stack(fit: StackFit.expand, children: [
      const FlatLayBackground(),
      const FlatLayMarks(),
      Padding(padding: const EdgeInsets.fromLTRB(8, 12, 72, 104), child: FlatLay(pieces: o.pieces, placements: o.placements, marks: false, background: false, onInheritedTap: pieceTap(context, o.inherited, o.id))),
      const Align(alignment: Alignment.bottomCenter, child: IgnorePointer(child: SizedBox(height: 200, width: double.infinity, child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0xEB080808), Color(0xB3080808), Color(0x00080808)], stops: [0, .55, 1])))))),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(genLabel(o.generation), style: MuText.d1.copyWith(color: o.generation > 0 ? MuColors.acc : MuColors.tx)),
            // Fond plein : un haut clair passe derrière ces repères.
            if (o.lineageCode != null) Container(color: MuColors.bg, padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), child: Text(o.lineageCode!, style: MuText.mono.copyWith(color: MuColors.tx))),
            if (o.isDemo) Semantics(label: 'Données de démonstration', excludeSemantics: true, child: const ColoredBox(color: MuColors.bg, child: MuTag('Démo'))),
          ]),
          Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: LayoutBuilder(builder: (_, bounds) => ConstrainedBox(
              constraints: BoxConstraints(maxHeight: bounds.maxHeight * 0.42),
              child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                InkWell(
                  key: Key('feed.author.${o.id}'),
                  onTap: o.author == null ? null : () => context.push('/user/${o.author!.id}'),
                  child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: Align(alignment: Alignment.bottomLeft, widthFactor: 1, child: Text('@${o.author?.handle ?? 'styliste anonyme'}', style: MuText.h2, maxLines: 1, overflow: TextOverflow.ellipsis))),
                ),
                if ((o.caption ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(o.caption!, style: MuText.body, maxLines: 2, overflow: TextOverflow.ellipsis)),
                if (o.inheritedFrom != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Garde ${o.inherited?.garment.name.toLowerCase() ?? ''} de @${o.inheritedFrom!.handle}', maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.sm.copyWith(color: MuColors.acc))),
                if (o.descendants > 0) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${o.children} mutation${o.children > 1 ? 's' : ''}, ${o.descendants} descendant${o.descendants > 1 ? 's' : ''}', style: MuText.sm)),
              ])),
            ))),
            const SizedBox(width: 74),
          ])),
        ]),
      ),
      // Sur toute la hauteur, et non sous les repères : sur un petit écran, le cœur était coupé en deux.
      Align(alignment: Alignment.bottomRight, child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 4, 12, 12),
        child: SingleChildScrollView(reverse: true, child:
              Column(mainAxisSize: MainAxisSize.min, children: [
                RailButton(key: Key('feed.like.${o.id}'), label: '${o.likes + (o.liked ? 1 : 0) - (_likedAtLoad ? 1 : 0)}', semantic: 'J\'aime, ${o.likes + (o.liked ? 1 : 0) - (_likedAtLoad ? 1 : 0)}', icon: o.liked ? Icons.favorite : Icons.favorite_border, active: o.liked, toggle: true, onTap: () => toggleLike(context, ref, o, rebuild)),
                SizedBox(height: railGap),
                RailButton(key: Key('feed.save.${o.id}'), label: o.saved ? 'GARDÉE' : 'GARDER', semantic: 'Garder dans mes favoris', icon: o.saved ? Icons.bookmark : Icons.bookmark_border, active: o.saved, toggle: true, onTap: () => toggleSave(context, ref, o, rebuild)),
                SizedBox(height: railGap),
                RailButton(key: Key('feed.dna.${o.id}'), label: 'ADN', semantic: 'ADN : voir la lignée', icon: Icons.account_tree_outlined, onTap: () => context.push('/lineage/${o.id}')),
                SizedBox(height: railGap),
                RailButton(key: Key('feed.more.${o.id}'), label: 'PLUS', semantic: 'Plus d\'actions : collection, réagir, signaler, bloquer', icon: Icons.more_horiz, onTap: () => showOutfitActions(context, ref, o, onBlocked: widget.onBlocked)),
                const SizedBox(height: 12),
                _MutateButton(
                  key: Key('feed.mutate.${o.id}'),
                  enabled: me == null || o.canMutate,
                  done: o.myMutationId != null,
                  onTap: () async {
                    if (o.myMutationId != null) {
                      context.push('/lineage/${o.myMutationId}');
                      return;
                    }
                    if (me == null) {
                      context.push(authRoute('/register', '/mutate/${o.id}')); // invité : inscription au moment de muter (D-022)
                      return;
                    }
                    if (!o.canMutate) {
                      showError(context, 'Cette tenue ne peut pas être mutée.');
                      return;
                    }
                    await context.push('/mutate/${o.id}');
                    if (mounted) onChanged?.call(); // retour au fil : compteurs et « MA MUT. » à jour
                  },
                ),
              ]),
        ),
      )),
    ]);
  }
}


class _MutateButton extends StatelessWidget {
  const _MutateButton({super.key, required this.enabled, required this.done, required this.onTap});
  final bool enabled, done;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true, label: done ? 'Voir ma mutation' : 'Muter cette tenue', excludeSemantics: true, onTap: onTap,
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: 64, height: 64,
            color: enabled || done ? MuColors.acc : MuColors.s3,
            alignment: Alignment.center,
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(done ? 'MA\nMUT.' : 'MUTER', textAlign: TextAlign.center, style: TextStyle(fontFamily: MuFonts.display, fontSize: 14, height: 1, letterSpacing: 0.8, color: enabled || done ? MuColors.onAcc : MuColors.tx3))),
          ),
        ),
      );
}
