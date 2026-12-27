import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/api.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/ui.dart';

final _currentDrop = FutureProvider.autoDispose<DailyDrop?>((ref) async {
  ref.watch(accountIdProvider); // « déjà joué » dépend du compte
  ref.watch(feedVersionProvider);
  try {
    final data = await ref.watch(apiProvider).currentDrop();
    return DailyDrop.fromJson(data);
  } on ApiError catch (e) {
    if (e.code == 'DAILY_DROP_NOT_FOUND') return null;
    rethrow;
  }
});

/// « 2026-12-23 » → « 23/12/2026 ».
String _day(String iso) => iso.split('-').reversed.join('/');

class DailyDrop {
  DailyDrop.fromJson(Map<String, dynamic> data)
    : root = Outfit.fromJson(data['rootOutfit'] as Map<String, dynamic>),
      garment = Garment.fromJson(
        data['imposedGarment'] as Map<String, dynamic>,
      ),
      date = data['date'] as String,
      title = data['title'] as String? ?? 'La pièce du jour',
      count = data['participantsCount'] as int,
      entry = data['myParticipationOutfitId'] as String?,
      entryGeneration = data['myParticipationGeneration'] as int?,
      pieceId = data['imposedPieceId'] as String?,
      generations = data['chain']?['generations'] as int? ?? 1,
      maxGeneration = data['chain']?['maxGeneration'] as int? ?? 0,
      stylists = data['chain']?['stylists'] as int? ?? 0,
      endOutfitId = data['chain']?['endOutfitId'] as String?,
      endGeneration = data['chain']?['endGeneration'] as int? ?? data['chain']?['maxGeneration'] as int? ?? 0,
      id = data['id'] as String,
      status = data['status'] as String,
      duration = DateTime.parse(
        data[data['status'] == 'scheduled' ? 'startsAt' : 'endsAt'] as String,
      ).difference(DateTime.parse(data['serverNow'] as String));

  final Outfit root;
  final Garment garment;
  final String id, date, title, status;
  final int count;
  final String? entry, pieceId, endOutfitId;
  /// Relais de la pièce imposée, participations seules : les mêmes chiffres pour tout le monde (D-053).
  final int generations, maxGeneration, stylists;
  /// Génération du dernier porteur que ce lecteur peut ouvrir : la relecture s'y arrête (B-080).
  final int endGeneration;
  final int? entryGeneration;
  final Duration duration;
  final _clock = Stopwatch()..start();

  // L'horloge du téléphone peut être décalée. Le serveur fixe le temps restant.
  Duration get remaining => duration - _clock.elapsed;
  bool get coolingDown => root.cannotMutateReason == 'cooldown';
  bool get live => status == 'live' && remaining > Duration.zero;
  String get builderRoute => routeFrom(root.id);
  /// Participer en mutant [outfitId], la racine ou un bout de chaîne.
  String routeFrom(String outfitId) => Uri(
    path: '/mutate/$outfitId',
    queryParameters: {'dailyDropId': id, 'imposedId': garment.id},
  ).toString();
}

/// Entrée du Drop dans le fil : pièce du jour, temps restant réel ou « JOUÉ ✓ ».
class DropEntryButton extends ConsumerStatefulWidget {
  const DropEntryButton({super.key, this.block = false});
  /// Grand bloc de l'accueil ; sinon, bouton discret d'une barre.
  final bool block;
  @override
  ConsumerState<DropEntryButton> createState() => _DropEntryState();
}

class _DropEntryState extends ConsumerState<DropEntryButton> {
  late final Timer _minute;

  @override
  void initState() {
    super.initState();
    _minute = Timer.periodic(const Duration(minutes: 1), (_) {
      final d = ref.read(_currentDrop).value;
      if (d != null && d.status != 'closed' && d.remaining <= Duration.zero) ref.invalidate(_currentDrop);
      setState(() {});
    });
  }

  @override
  void dispose() {
    _minute.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(_currentDrop).value;
    final left = d?.remaining ?? Duration.zero;
    final span = left.inHours > 0 ? '${left.inHours} h' : '${left.inMinutes + 1} min';
    final state = d == null
        ? null
        : d.entry != null
        ? 'joué ✓'
        : d.live
        ? span
        : d.status == 'scheduled' && left > Duration.zero
        ? 'dans $span'
        : 'terminé';
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: d == null ? 'Daily Drop' : 'Daily Drop. Pièce du jour : ${d.garment.name}. $state',
      onTap: () => context.push('/drop'),
      child: widget.block ? _block(context, d, state) : TextButton(
        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6), minimumSize: const Size(48, 48)),
        onPressed: () => context.push('/drop'),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 132),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(state == null ? 'Daily Drop' : 'Drop · $state', style: MuText.label.copyWith(color: MuColors.tx)))),
              if (d != null) Flexible(child: Text(d.garment.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.caption)),
            ],
          ),
        ),
      ),
    );
  }

  /// Bloc à l'encre : la pièce que tout le monde garde aujourd'hui.
  Widget _block(BuildContext context, DailyDrop? d, String? state) => Material(
        color: MuColors.ink, borderRadius: MuRadius.card, clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/drop'),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 132),
            child: Padding(
              padding: const EdgeInsets.all(MuSpace.lg),
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(state == null ? 'Daily Drop' : 'Drop · $state', style: MuText.label.copyWith(color: MuColors.onInk)),
                  const SizedBox(height: MuSpace.xs),
                  Text(d?.garment.name ?? 'La pièce du jour', style: MuText.d3.copyWith(color: MuColors.onInk)),
                  const SizedBox(height: MuSpace.xs),
                  Text('Tout le monde garde la même pièce.', style: MuText.sm.copyWith(color: MuColors.onInk)),
                ])),
                if (d?.garment.imagePath != null) ...[
                  const SizedBox(width: MuSpace.md),
                  SizedBox(width: 92, height: 100, child: DecoratedBox(
                    decoration: BoxDecoration(color: MuColors.support, borderRadius: MuRadius.control),
                    child: GarmentShot(garment: d!.garment, url: ref.watch(apiProvider).imageUrl(d.garment.imagePath!)),
                  )),
                ],
              ]),
            ),
          ),
        ),
      );
}

class DropScreen extends ConsumerStatefulWidget {
  const DropScreen({super.key});
  @override
  ConsumerState<DropScreen> createState() => _DropScreenState();
}

class _DropScreenState extends ConsumerState<DropScreen> {
  bool _asked = false; // actualisation demandée : l'attente se voit

  @override
  void initState() {
    super.initState();
    // Le fil garde le Drop en mémoire : à l'ouverture, la chaîne est relue sans masquer ce qui est déjà affiché.
    if (ref.read(_currentDrop).hasValue) WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) ref.invalidate(_currentDrop); });
  }

  @override
  Widget build(BuildContext context) {
    final drop = ref.watch(_currentDrop);
    void refresh() {
      setState(() => _asked = true);
      ref.invalidate(_currentDrop);
    }
    return Scaffold(
      appBar: AppBar(
        title: Text('Daily Drop', style: MuText.h2),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            icon: const Icon(MuIcons.refresh),
            onPressed: refresh,
          ),
          IconButton(
            tooltip: 'Archives des Drops',
            icon: const Icon(MuIcons.history),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              useSafeArea: true,
              backgroundColor: MuColors.s1,
              builder: (_) => const _Archives(),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: drop.when(
          skipLoadingOnRefresh: !_asked,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(MuSpace.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(e.toString(), style: MuText.body),
                  const SizedBox(height: 16),
                  MuButton('Réessayer', onPressed: refresh),
                ],
              ),
            ),
          ),
          data: (d) => d == null
              ? ListView(
                  padding: const EdgeInsets.all(MuSpace.xl),
                  children: [
                    Text(
                      'Pas de Drop en cours. Rendez-vous à 19 h, heure de Paris.',
                      style: MuText.body,
                    ),
                    _LastRecap(),
                  ],
                )
              : _Challenge(key: ObjectKey(d), drop: d, onEnd: refresh),
        ),
      ),
    );
  }
}

class _Clock extends StatefulWidget {
  const _Clock({required this.drop, required this.onEnd});
  final DailyDrop drop;
  final VoidCallback onEnd;

  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> with WidgetsBindingObserver {
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.drop.status != 'closed' &&
        widget.drop.remaining > Duration.zero) {
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (widget.drop.remaining <= Duration.zero) {
          timer.cancel();
          widget.onEnd();
        } else {
          setState(() {});
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.onEnd();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.drop;
    final left = d.remaining;
    final pending = d.status == 'scheduled' && left > Duration.zero;
    final time = [
      left.inHours,
      left.inMinutes % 60,
      left.inSeconds % 60,
    ].map((n) => n.toString().padLeft(2, '0')).join(':');
    if (!d.live && !pending) return const MuTag('Terminé');
    return Semantics(
      excludeSemantics: true,
      label:
          '${pending ? 'Début' : 'Fin'} dans ${left.inHours} heures et ${left.inMinutes % 60} minutes',
      child: Text(
        '${pending ? 'Début' : 'Fin'} dans $time',
        style: MuText.label.copyWith(color: MuColors.ink),
      ),
    );
  }
}

class _Challenge extends StatelessWidget {
  const _Challenge({super.key, required this.drop, required this.onEnd});
  final DailyDrop drop;
  final VoidCallback onEnd;
  @override
  Widget build(BuildContext context) {
    final d = drop;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, MuSpace.sm, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              MuTag(_day(d.date)),
              _Clock(drop: d, onEnd: onEnd),
            ],
          ),
          const SizedBox(height: 14),
          Semantics(
            header: true,
            child: Text(d.title, style: MuText.d2),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                flex: 5,
                child: Semantics(
                  image: true,
                  label:
                      'Tenue de départ. ${d.root.pieces.map((p) => p.garment.name).join(', ')}',
                  child: AspectRatio(
                    aspectRatio: 9 / 16,
                    child: FlatLay(
                      pieces: [
                        for (final p in d.root.pieces)
                          Piece(
                            garment: p.garment,
                            isInherited: p.garment.id == d.garment.id,
                          ),
                      ],
                      placements: d.root.placements,
                      compact: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MuTag('À garder', filled: true),
                    const SizedBox(height: 10),
                    Text(d.garment.name, style: MuText.h1),
                    const SizedBox(height: 10),
                    Text(
                      'Garde cette pièce et change le reste. Une participation par personne.',
                      style: MuText.sm,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      d.maxGeneration == 0
                          ? 'Personne n\'a encore gardé la pièce.'
                          : 'Chaîne la plus longue\u00a0:\u00a0G${d.maxGeneration}\n${d.stylists} styliste${d.stylists > 1 ? 's' : ''}',
                      key: const Key('drop.chain'),
                      style: d.maxGeneration == 0 ? MuText.sm : MuText.label.copyWith(color: MuColors.ink, height: 1.6),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (d.entry != null)
            MuButton(
              'Ma tenue',
              key: const Key('drop.mine'),
              icon: MuIcons.check,
              onPressed: () => context.push('/lineage/${d.entry}'),
            )
          else if (d.live) ...[
            if (d.maxGeneration > 0) ...[
              MuButton(
                'Prendre le relais',
                key: const Key('drop.relay'),
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  useSafeArea: true,
                  isScrollControlled: true,
                  backgroundColor: MuColors.s1,
                  shape: RoundedRectangleBorder(side: BorderSide(color: MuColors.line2)),
                  builder: (_) => _Relays(drop: d, onEnd: onEnd),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(top: 6, bottom: 14),
                child: Text('Continue la chaîne d\'un autre styliste.', style: MuText.sm, textAlign: TextAlign.center),
              ),
            ],
            MuButton(
              d.coolingDown ? 'Reviens dans 10 minutes' : 'Partir de la racine',
              key: const Key('drop.enter'),
              primary: d.maxGeneration == 0,
              // Participation supprimée à l'instant : le serveur refuserait la tenue une fois composée.
              onPressed: d.coolingDown ? null : () {
                if (d.live) {
                  context.push(d.builderRoute);
                } else {
                  onEnd();
                }
              },
            ),
            Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Ouvre ta propre branche.', style: MuText.sm, textAlign: TextAlign.center),
            ),
          ],
          if (d.live) ...[
            const SizedBox(height: 8),
            MuButton(
              'Participations',
              primary: false,
              onPressed: () => context.push('/drop/entries'),
            ),
          ],
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => context.push('/lineage/${d.root.id}'),
            child: Text('Voir la lignée', style: MuText.label),
          ),
          const _LastRecap(),
        ],
      ),
    );
  }
}

final _relaysProvider = FutureProvider.autoDispose.family<List<DropRelay>, String>((ref, id) {
  ref.watch(accountIdProvider); // jamais ses propres tenues
  return ref.read(apiProvider).dropRelays(id);
});

/// Jusqu'à trois bouts de chaîne à reprendre.
class _Relays extends ConsumerWidget {
  const _Relays({required this.drop, required this.onEnd});
  final DailyDrop drop;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final relays = ref.watch(_relaysProvider(drop.id));
    void go(String route) {
      final router = GoRouter.of(context);
      Navigator.pop(context);
      drop.live ? router.push(route) : onEnd();
    }

    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(MuSpace.lg),
        children: [
          Text('Prendre le relais', style: MuText.d3),
          const SizedBox(height: 4),
          Text('Garde « ${drop.garment.name} » et change le reste.', style: MuText.sm),
          const SizedBox(height: 12),
          ...switch (relays) {
            AsyncData(:final value) when value.isEmpty => [
              Text('Aucune chaîne à reprendre pour toi en ce moment.', key: Key('relays.empty'), style: MuText.body),
              const SizedBox(height: 12),
              if (!drop.coolingDown) MuButton('Partir de la racine', onPressed: () => go(drop.builderRoute)),
            ],
            AsyncData(:final value) => [
              for (final (i, r) in value.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _RelayCard(
                    key: Key('relay.$i'),
                    relay: r,
                    drop: drop,
                    onTap: () => go(drop.routeFrom(r.outfit.id)),
                  ),
                ),
            ],
            AsyncError(:final error) => [
              Text('$error', style: MuText.sm),
              const SizedBox(height: 12),
              MuButton('Réessayer', onPressed: () => ref.invalidate(_relaysProvider(drop.id))),
            ],
            _ => const [Padding(padding: EdgeInsets.all(MuSpace.xl), child: Center(child: CircularProgressIndicator()))],
          },
        ],
      ),
    );
  }
}

class _RelayCard extends StatelessWidget {
  const _RelayCard({super.key, required this.relay, required this.drop, required this.onTap});
  final DropRelay relay;
  final DailyDrop drop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final o = relay.outfit;
    final why = relay.reason == 'waiting'
        ? 'Attend une suite'
        : o.generation >= drop.maxGeneration
        ? 'Chaîne la plus longue'
        : 'Autre longue chaîne';
    final who = o.author == null ? 'Styliste anonyme' : '@${o.author!.handle}';
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: 'Reprendre la tenue de $who, génération ${o.generation}. $why',
      onTap: onTap,
      child: Material(
        color: MuColors.s2,
        child: InkWell(
          onTap: onTap,
          child: Row(
            children: [
              SizedBox(
                width: 84,
                height: 132,
                child: FlatLay(pieces: o.pieces, placements: o.placements, compact: true),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(genLabel(o.generation), style: MuText.d2.copyWith(color: MuColors.ink)),
                      Text(who, maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.h2),
                      const SizedBox(height: 4),
                      Text(why, style: MuText.sm),
                    ],
                  ),
                ),
              ),
              const Padding(padding: EdgeInsets.all(MuSpace.md), child: Icon(MuIcons.forward)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dernier Drop terminé, pour la carte « Hier ».
final _lastProvider = FutureProvider.autoDispose<DailyDrop?>((ref) async {
  ref.watch(accountIdProvider);
  final data = (await ref.watch(apiProvider).pastDrops(limit: 1))['data'] as List;
  return data.isEmpty ? null : DailyDrop.fromJson(data.first as Map<String, dynamic>);
});

/// Résultat collectif : jusqu'où la pièce est allée, sans classement de personnes.
class _LastRecap extends ConsumerWidget {
  const _LastRecap();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(_lastProvider).value;
    if (d == null) return const SizedBox.shrink(); // aucun Drop passé, ou archives injoignables (bouton Archives)
    // Un Drop s'ouvre à 19 h : il est d'« hier » tant qu'il s'est terminé il y a moins de 24 h.
    final when = -d.duration.inHours < 24 ? 'Hier' : 'Le ${_day(d.date)}';
    final held = d.maxGeneration > 0;
    return Padding(
      padding: const EdgeInsets.only(top: MuSpace.xl),
      child: Container(
        key: const Key('drop.recap'),
        padding: const EdgeInsets.all(MuSpace.lg),
        decoration: BoxDecoration(color: MuColors.s1, border: Border.all(color: MuColors.line2), borderRadius: MuRadius.control),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('$when · ${d.title}', style: MuText.label),
            const SizedBox(height: 8),
            Text(
              held ? 'La pièce a tenu ${d.generations} générations' : 'Personne n\'a gardé la pièce',
              key: const Key('drop.recap.title'),
              style: MuText.d3,
            ),
            if (held) ...[
              const SizedBox(height: 6),
              Text('${d.stylists} styliste${d.stylists > 1 ? 's' : ''}, chaîne la plus longue : G${d.maxGeneration}.', style: MuText.sm),
              if (d.pieceId != null && d.endGeneration > 0) ...[
                const SizedBox(height: 14),
                MuButton(
                  'Revoir la chaîne',
                  key: const Key('drop.recap.replay'),
                  primary: false,
                  icon: MuIcons.play,
                  // Arrêtée au résultat : une mutation faite après 19 h n'y entre pas.
                  onPressed: () => context.push(Uri(
                    path: '/piece/${d.pieceId}/replay',
                    queryParameters: {'through': ?d.endOutfitId, 'max': '${d.endGeneration}'},
                  ).toString()),
                ),
              ],
            ],
            if (d.entry != null) ...[
              const SizedBox(height: 8),
              MuButton(
                'Ma place${d.entryGeneration == null ? '' : ' · G${d.entryGeneration}'}',
                key: const Key('drop.recap.mine'),
                primary: false,
                onPressed: () => context.push('/lineage/${d.entry}'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

final _archives = FutureProvider.autoDispose.family((
  ref,
  String? cursor,
) async {
  final response = await ref.watch(apiProvider).pastDrops(cursor: cursor);
  return (
    items: [
      for (final d in response['data'] as List)
        (
          title: d['title'] as String? ?? 'Daily Drop',
          date: d['date'] as String,
          count: d['participantsCount'] as int,
          generations: d['recap']?['generations'] as int? ?? 1,
          rootId: d['rootOutfit']['id'] as String,
        ),
    ],
    next: response['page']['nextCursor'] as String?,
  );
});

class _Archives extends ConsumerStatefulWidget {
  const _Archives();
  @override
  ConsumerState<_Archives> createState() => _ArchivesState();
}

class _ArchivesState extends ConsumerState<_Archives> {
  final _cursors = <String?>[null];

  @override
  Widget build(BuildContext context) {
    final cursor = _cursors.last;
    final page = ref.watch(_archives(cursor));
    return SafeArea(
      child: ListView(
        key: ValueKey(cursor),
        padding: const EdgeInsets.all(MuSpace.lg),
        children: [
          Text('Archives', style: MuText.d3),
          if (cursor != null)
            TextButton(
              onPressed: () => setState(() {
                _cursors.removeLast();
              }),
              child: const Text('Plus récents'),
            ),
          ...page.when<List<Widget>>(
            loading: () => [const LinearProgressIndicator()],
            error: (e, _) => [
              Text(e.toString(), style: MuText.sm),
              MuButton(
                'Réessayer',
                onPressed: () => ref.invalidate(_archives(cursor)),
              ),
            ],
            data: (p) => [
              if (p.items.isEmpty)
                Text('Aucun Drop passé.', style: MuText.sm),
              for (final item in p.items)
                ListTile(
                  title: Text(item.title, style: MuText.h2),
                  subtitle: Text(
                    '${_day(item.date)} · ${item.count} participation${item.count > 1 ? 's' : ''}${item.generations > 1 ? ' · ${item.generations} générations' : ''}',
                    style: MuText.sm,
                  ),
                  trailing: const Icon(MuIcons.forward),
                  onTap: () {
                    final router = GoRouter.of(context);
                    Navigator.pop(context);
                    router.push('/lineage/${item.rootId}');
                  },
                ),
              if (p.next != null)
                MuButton(
                  'Plus anciens',
                  primary: false,
                  onPressed: () => setState(() => _cursors.add(p.next)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
