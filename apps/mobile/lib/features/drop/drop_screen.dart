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
      id = data['id'] as String,
      status = data['status'] as String,
      duration = DateTime.parse(
        data[data['status'] == 'scheduled' ? 'startsAt' : 'endsAt'] as String,
      ).difference(DateTime.parse(data['serverNow'] as String));

  final Outfit root;
  final Garment garment;
  final String id, date, title, status;
  final int count;
  final String? entry;
  final Duration duration;
  final _clock = Stopwatch()..start();

  // L'horloge du téléphone peut être décalée. Le serveur fixe le temps restant.
  Duration get remaining => duration - _clock.elapsed;
  bool get coolingDown => root.cannotMutateReason == 'cooldown';
  bool get live => status == 'live' && remaining > Duration.zero;
  String get builderRoute => Uri(
    path: '/mutate/${root.id}',
    queryParameters: {'dailyDropId': id, 'imposedId': garment.id},
  ).toString();
}

/// Entrée du Drop dans le fil : pièce du jour, temps restant réel ou « JOUÉ ✓ ».
class DropEntryButton extends ConsumerStatefulWidget {
  const DropEntryButton({super.key});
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
    final span = left.inHours > 0 ? '${left.inHours} H' : '${left.inMinutes + 1} MIN';
    final state = d == null
        ? null
        : d.entry != null
        ? 'JOUÉ ✓'
        : d.live
        ? span
        : d.status == 'scheduled' && left > Duration.zero
        ? 'DANS $span'
        : 'TERMINÉ';
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: d == null ? 'Daily Drop' : 'Daily Drop. Pièce du jour : ${d.garment.name}. $state',
      onTap: () => context.push('/drop'),
      child: TextButton(
        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6), minimumSize: const Size(48, 48)),
        onPressed: () => context.push('/drop'),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(state == null ? 'DAILY DROP' : 'DROP · $state', style: MuText.mono.copyWith(color: MuColors.acc)),
              ),
            ),
            if (d != null)
              Flexible(child: Text(d.garment.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.monoSm.copyWith(color: MuColors.tx))),
          ],
        ),
      ),
    );
  }
}

class DropScreen extends ConsumerWidget {
  const DropScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drop = ref.watch(_currentDrop);
    void refresh() => ref.invalidate(_currentDrop);
    return Scaffold(
      appBar: AppBar(
        title: const Text('DAILY DROP', style: MuText.mono),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            icon: const Icon(Icons.refresh),
            onPressed: refresh,
          ),
          IconButton(
            tooltip: 'Archives des Drops',
            icon: const Icon(Icons.history),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              useSafeArea: true,
              backgroundColor: MuColors.s1,
              shape: const RoundedRectangleBorder(),
              builder: (_) => const _Archives(),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: drop.when(
          skipLoadingOnRefresh: false,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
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
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Pas de Drop en cours. Rendez-vous à 19 h, heure de Paris.',
                      style: MuText.body,
                    ),
                  ),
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
        '${pending ? 'DÉBUT' : 'FIN'} DANS $time',
        style: MuText.mono.copyWith(color: MuColors.acc),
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
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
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
            child: Text(d.title.toUpperCase(), style: MuText.d2),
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
                    const MuTag('À garder', color: MuColors.acc, filled: true),
                    const SizedBox(height: 10),
                    Text(d.garment.name, style: MuText.h1),
                    const SizedBox(height: 10),
                    const Text(
                      'Garde cette pièce et change le reste. Une participation par personne.',
                      style: MuText.sm,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '${d.count} PARTICIPATION${d.count > 1 ? 'S' : ''}',
                      style: MuText.mono,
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
              icon: Icons.check,
              onPressed: () => context.push('/lineage/${d.entry}'),
            )
          else if (d.live)
            MuButton(
              d.coolingDown ? 'Reviens dans 10 minutes' : 'Participer',
              key: const Key('drop.enter'),
              // Participation supprimée à l'instant : le serveur refuserait la tenue une fois composée.
              onPressed: d.coolingDown ? null : () {
                if (d.live) {
                  context.push(d.builderRoute);
                } else {
                  onEnd();
                }
              },
            ),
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
            child: const Text('VOIR LA LIGNÉE', style: MuText.mono),
          ),
        ],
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
        padding: const EdgeInsets.all(16),
        children: [
          const Text('ARCHIVES', style: MuText.d3),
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
                const Text('Aucun Drop passé.', style: MuText.sm),
              for (final item in p.items)
                ListTile(
                  title: Text(item.title, style: MuText.h2),
                  subtitle: Text(
                    '${_day(item.date)} · ${item.count} participation${item.count > 1 ? 's' : ''}',
                    style: MuText.sm,
                  ),
                  trailing: const Icon(Icons.arrow_forward),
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
