import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/ui.dart';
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
  String? _cursor;
  bool _loading = false, _done = false, _following = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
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
    } catch (e) {
      if (gen == _generation && mounted) setState(() => _error = e);
    } finally {
      if (gen == _generation && mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(feedVersionProvider, (_, _) => _load(reset: true));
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
                    onTap: () { if (_following != (i == 1)) { setState(() => _following = i == 1); _load(reset: true); } },
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _following == (i == 1) ? MuColors.acc : MuColors.line, width: 2))),
                      child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: MuText.mono.copyWith(color: _following == (i == 1) ? MuColors.tx : MuColors.tx3))),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: TextButton(
                key: const Key('feed.drop'),
                onPressed: () => context.push('/drop'),
                child: FittedBox(fit: BoxFit.scaleDown,
                  child: Text('DAILY DROP', style: MuText.mono.copyWith(color: MuColors.acc))),
              ),
            ),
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
                  MuButton('Réessayer', expand: false, primary: false, onPressed: () => _load(reset: true)),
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
        itemCount: _items.length,
        onPageChanged: (i) { if (i >= _items.length - 3) _load(); },
        itemBuilder: (_, i) => OutfitCard(outfit: _items[i], onChanged: () => _load(reset: true)),
      ),
    );
  }
}

class OutfitCard extends ConsumerStatefulWidget {
  const OutfitCard({super.key, required this.outfit, this.onChanged});
  final Outfit outfit;
  final VoidCallback? onChanged;
  @override
  ConsumerState<OutfitCard> createState() => _OutfitCardState();
}

class _OutfitCardState extends ConsumerState<OutfitCard> {
  late final bool _likedAtLoad = widget.outfit.liked; // le compteur serveur inclut déjà ce like

  @override
  Widget build(BuildContext context) {
    final o = widget.outfit;
    final onChanged = widget.onChanged;
    void rebuild() { if (mounted) setState(() {}); }
    final me = ref.watch(sessionProvider).value;
    return ColoredBox(
      color: MuColors.floor,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(genLabel(o.generation), style: MuText.d2.copyWith(color: o.generation > 0 ? MuColors.acc : MuColors.tx)),
            if (o.lineageCode != null) MuTag(o.lineageCode!, color: MuColors.cobalt),
            if (o.isDemo) const MuTag('Données de démonstration'),
          ]),
          const SizedBox(height: 6),
          Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: LayoutBuilder(builder: (_, bounds) {
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: FlatLay(pieces: o.pieces, placements: o.placements)),
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: bounds.maxHeight * 0.42),
                  child: SingleChildScrollView(child:
                    Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      InkWell(
                        key: Key('feed.author.${o.id}'),
                        onTap: o.author == null ? null : () => context.push('/user/${o.author!.id}'),
                        child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: Align(alignment: Alignment.centerLeft, widthFactor: 1, child: Text('@${o.author?.handle ?? 'styliste anonyme'}', style: MuText.h2, maxLines: 1, overflow: TextOverflow.ellipsis))),
                      ),
                      if (o.inheritedFrom != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text('mute @${o.inheritedFrom!.handle} · garde ${o.inherited?.garment.name.toLowerCase() ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: MuText.mono.copyWith(color: MuColors.acc)),
                        ),
                      if ((o.caption ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(o.caption!, style: MuText.body, maxLines: 2, overflow: TextOverflow.ellipsis)),
                      const SizedBox(height: 6),
                      Text('${o.children} MUTATION${o.children > 1 ? 'S' : ''} · ${o.descendants} DESCENDANT${o.descendants > 1 ? 'S' : ''}', style: MuText.monoSm),
                    ]),
                  ),
                ),
              ]);
            })),
            const SizedBox(width: 10),
            SingleChildScrollView(reverse: true, child:
              Column(mainAxisSize: MainAxisSize.min, children: [
                RailButton(key: Key('feed.like.${o.id}'), label: '${o.likes + (o.liked ? 1 : 0) - (_likedAtLoad ? 1 : 0)}', semantic: o.liked ? 'Je n\'aime plus' : 'J\'aime', icon: o.liked ? Icons.favorite : Icons.favorite_border, active: o.liked, onTap: () => toggleLike(context, ref, o, rebuild)),
                const SizedBox(height: 8),
                RailButton(key: Key('feed.save.${o.id}'), label: o.saved ? 'GARDÉE' : 'GARDER', semantic: o.saved ? 'Retirer des favoris' : 'Ajouter aux favoris', icon: o.saved ? Icons.bookmark : Icons.bookmark_border, active: o.saved, onTap: () => toggleSave(context, ref, o, rebuild)),
                const SizedBox(height: 8),
                RailButton(key: Key('feed.dna.${o.id}'), label: 'ADN', icon: Icons.account_tree_outlined, color: MuColors.cobalt, onTap: () => context.push('/lineage/${o.id}')),
                const SizedBox(height: 8),
                RailButton(key: Key('feed.more.${o.id}'), label: 'PLUS', semantic: 'Plus d\'actions : collection, réagir, signaler, bloquer', icon: Icons.more_horiz, onTap: () => showOutfitActions(context, ref, o, onBlocked: onChanged)),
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
                      context.push('/register'); // invité : inscription au moment de muter (D-022)
                      return;
                    }
                    if (!o.canMutate) {
                      showError(context, 'Cette tenue ne peut pas être mutée.');
                      return;
                    }
                    await context.push('/mutate/${o.id}');
                    onChanged?.call(); // retour au fil : compteurs et « MA MUT. » à jour
                  },
                ),
              ]),
            ),
          ])),
        ]),
      ),
    );
  }
}


class _MutateButton extends StatelessWidget {
  const _MutateButton({super.key, required this.enabled, required this.done, required this.onTap});
  final bool enabled, done;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true, label: done ? 'Voir ma mutation' : 'Muter cette tenue',
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: 64, height: 64,
            color: enabled || done ? MuColors.acc : MuColors.s3,
            alignment: Alignment.center,
            child: Text(done ? 'MA\nMUT.' : 'MUTER', textAlign: TextAlign.center, style: TextStyle(fontFamily: MuFonts.display, fontSize: 14, height: 1, letterSpacing: 0.8, color: enabled || done ? MuColors.onAcc : MuColors.tx3)),
          ),
        ),
      );
}
