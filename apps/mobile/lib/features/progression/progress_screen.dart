import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/ui.dart';

final _progress = FutureProvider.autoDispose((ref) async {
  ref.watch(accountIdProvider);
  final data = await ref.watch(apiProvider).progress();
  return (
    level: data['level'] as int,
    rank: data['rank'] as String,
    xp: data['xp'] as int,
    next: data['xpForNextLevel'] as int,
    today: data['xpToday'] as int,
    cap: data['xpDailyCap'] as int,
    bonus: data['returnBonusRemaining'] as int,
    missions: [
      for (final m in data['missions'] as List)
        (
          label: m['label'] as String,
          progress: m['progress'] as int,
          target: m['target'] as int,
          reward: m['xpReward'] as int,
          status: m['status'] as String,
          expires: DateTime.parse(m['expiresAt'] as String).toLocal(),
        ),
    ],
    badges: [
      for (final b in data['badges'] as List)
        (
          label: b['label'] as String,
          description: b['description'] as String?,
          earned: DateTime.parse(b['earnedAt'] as String).toLocal(),
        ),
    ],
  );
});

String _date(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(_progress);
    return Scaffold(
      appBar: AppBar(
        title: const Text('PROGRESSION', style: MuText.mono),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: () => ref.invalidate(_progress),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: progress.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(e.toString(), style: MuText.body),
                  const SizedBox(height: 16),
                  MuButton(
                    'Réessayer',
                    onPressed: () => ref.invalidate(_progress),
                  ),
                ],
              ),
            ),
          ),
          data: (p) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: MuColors.s1,
                  border: Border.all(color: MuColors.line2),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MuTag(
                      'Niveau ${p.level}',
                      color: MuColors.acc,
                      filled: true,
                    ),
                    const SizedBox(height: 10),
                    Text(p.rank.toUpperCase(), style: MuText.d1),
                    const SizedBox(height: 16),
                    Text(
                      '${p.xp} XP',
                      style: MuText.d3.copyWith(color: MuColors.acc),
                    ),
                    if (p.level < 50 && p.next > p.xp) ...[
                      _Meter(p.xp, p.next, 'XP cumulée'),
                      Text(
                        'Encore ${p.next - p.xp} XP pour le niveau ${p.level + 1}',
                        style: MuText.sm,
                      ),
                    ] else
                      const Text('Niveau maximum atteint', style: MuText.sm),
                    const Divider(height: 30),
                    Text(
                      'Aujourd’hui · ${p.today} / ${p.cap} XP',
                      style: MuText.body,
                    ),
                    if (p.bonus > 0)
                      Text(
                        'Bonus de retour · XP doublée sur les ${p.bonus} prochains points.',
                        style: MuText.sm,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Semantics(
                header: true,
                child: const Text('MISSIONS', style: MuText.d3),
              ),
              const SizedBox(height: 12),
              if (p.missions.isEmpty)
                const Text('Aucune mission en cours.', style: MuText.sm),
              for (final m in p.missions) ...[
                Text(m.label, style: MuText.h2),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    Text('${m.progress} / ${m.target}', style: MuText.mono),
                    Text(
                      '+${m.reward} XP',
                      style: MuText.mono.copyWith(
                        color: m.status == 'expired'
                            ? MuColors.tx2
                            : MuColors.acc,
                      ),
                    ),
                    Text(switch (m.status) {
                      'completed' => 'TERMINÉE',
                      'expired' => 'EXPIRÉE',
                      _ =>
                        'AVANT LE ${_date(m.expires)} À ${m.expires.hour} H ${m.expires.minute.toString().padLeft(2, '0')}',
                    }, style: MuText.mono),
                  ],
                ),
                _Meter(m.progress, m.target, m.label),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 10),
              Semantics(
                header: true,
                child: Text('BADGES · ${p.badges.length}', style: MuText.d3),
              ),
              const SizedBox(height: 12),
              if (p.badges.isEmpty)
                const Text(
                  'Tes premiers badges apparaîtront ici.',
                  style: MuText.sm,
                ),
              for (final badge in p.badges)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.workspace_premium_outlined,
                    color: MuColors.acc,
                    size: 32,
                  ),
                  title: Text(badge.label, style: MuText.h2),
                  subtitle: Text(
                    [
                      if (badge.description != null) badge.description!,
                      'Obtenu le ${_date(badge.earned)}/${badge.earned.year}',
                    ].join(' · '),
                    style: MuText.sm,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter(this.value, this.target, this.label);
  final int value, target;
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: LinearProgressIndicator(
      value: target <= 0 ? 0 : (value / target).clamp(0.0, 1.0).toDouble(),
      minHeight: 6,
      backgroundColor: MuColors.s3,
      color: MuColors.acc,
      semanticsLabel: '$label, $value sur $target',
    ),
  );
}
