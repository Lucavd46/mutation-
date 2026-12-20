import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/ui.dart';

/// Fil vertical plein écran (une tenue par page), rail d'actions réduit (D-022) : ADN + MUTATE.
class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});
  @override
  ConsumerState<FeedScreen> createState() => _FeedState();
}

class _FeedState extends ConsumerState<FeedScreen> {
  final _items = <Outfit>[];
  String? _cursor;
  bool _loading = false, _done = false;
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
      final (list, next) = await ref.read(apiProvider).feed(cursor: reset ? null : _cursor);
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
    if (_items.isEmpty) {
      return Center(
        child: _loading
            ? const CircularProgressIndicator(color: MuColors.acc)
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error?.toString() ?? 'Aucune tenue pour l\'instant.', textAlign: TextAlign.center, style: MuText.sm),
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

class OutfitCard extends ConsumerWidget {
  const OutfitCard({super.key, required this.outfit, this.onChanged});
  final Outfit outfit;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = outfit;
    final me = ref.watch(sessionProvider).value;
    return Stack(children: [
      Positioned.fill(child: FlatLay(pieces: o.pieces)),
      // Bandeau haut : génération + code de lignée (Specimen).
      Positioned(
        left: 16, right: 16, top: 12,
        child: Row(children: [
          Text(genLabel(o.generation), style: MuText.d2.copyWith(color: o.generation > 0 ? MuColors.acc : MuColors.tx)),
          const SizedBox(width: 10),
          if (o.lineageCode != null) MuTag(o.lineageCode!, color: MuColors.cobalt),
          const Spacer(),
          if (o.isDemo) const MuTag('Données de démonstration'),
        ]),
      ),
      Positioned(
        left: 0, right: 0, bottom: 0,
        child: DecoratedBox(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0xDB080808), Color(0x00080808)])),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 40, 16, 16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text('@${o.author?.handle ?? 'styliste anonyme'}', style: MuText.h2),
                  if (o.inheritedFrom != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text('mute @${o.inheritedFrom!.handle} · garde ${o.inherited?.garment.name.toLowerCase() ?? ''}', style: MuText.mono.copyWith(color: MuColors.acc)),
                    ),
                  if ((o.caption ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(o.caption!, style: MuText.body, maxLines: 2, overflow: TextOverflow.ellipsis)),
                  const SizedBox(height: 6),
                  Text('${o.children} MUTATION${o.children > 1 ? 'S' : ''} · ${o.descendants} DESCENDANT${o.descendants > 1 ? 'S' : ''}', style: MuText.monoSm),
                ]),
              ),
              const SizedBox(width: 12),
              Column(mainAxisSize: MainAxisSize.min, children: [
                _RailButton(key: Key('feed.dna.${o.id}'), label: 'ADN', icon: Icons.account_tree_outlined, color: MuColors.cobalt, onTap: () => context.push('/lineage/${o.id}')),
                const SizedBox(height: 14),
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
            ]),
          ),
        ),
      ),
    ]);
  }
}

class _RailButton extends StatelessWidget {
  const _RailButton({super.key, required this.label, required this.icon, required this.color, required this.onTap});
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true, label: label,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 64,
            child: Column(children: [
              Container(width: 48, height: 48, decoration: BoxDecoration(border: Border.all(color: color), color: const Color(0x99080808)), child: Icon(icon, color: color)),
              const SizedBox(height: 4),
              Text(label, style: MuText.monoSm.copyWith(color: MuColors.tx)),
            ]),
          ),
        ),
      );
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
            child: Text(done ? 'MA\nMUT.' : 'MUTATE', textAlign: TextAlign.center, style: TextStyle(fontFamily: MuFonts.display, fontSize: 14, height: 1, letterSpacing: 0.8, color: enabled || done ? MuColors.onAcc : MuColors.tx3)),
          ),
        ),
      );
}
