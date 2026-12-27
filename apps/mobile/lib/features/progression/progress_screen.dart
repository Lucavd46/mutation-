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
        title: Text('Progression', style: MuText.h2),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: () => ref.invalidate(_progress),
            icon: const Icon(MuIcons.refresh),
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
            padding: const EdgeInsets.fromLTRB(20, MuSpace.md, 20, MuSpace.xxl),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: MuColors.s1,
                  border: Border.all(color: MuColors.line), borderRadius: MuRadius.card,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MuTag(
                      'Niveau ${p.level}',
                      filled: true,
                    ),
                    const SizedBox(height: 10),
                    Text(p.rank.isEmpty ? '' : p.rank[0].toUpperCase() + p.rank.substring(1), style: MuText.d1),
                    const SizedBox(height: 16),
                    Text(
                      '${p.xp} XP',
                      style: MuText.h1,
                    ),
                    if (p.level < 50 && p.next > p.xp) ...[
                      _Meter(p.xp, p.next, 'XP cumulée'),
                      Text(
                        'Encore ${p.next - p.xp} XP pour le niveau ${p.level + 1}',
                        style: MuText.sm,
                      ),
                    ] else
                      Text('Niveau maximum atteint', style: MuText.sm),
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
                child: Text('Missions', style: MuText.d3),
              ),
              const SizedBox(height: 12),
              if (p.missions.isEmpty)
                Text('Aucune mission en cours.', style: MuText.sm),
              for (final m in p.missions) ...[
                Text(m.label, style: MuText.h2),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    Text('${m.progress} / ${m.target}', style: MuText.label),
                    Text(
                      '+${m.reward} XP',
                      style: MuText.label.copyWith(
                        color: m.status == 'expired'
                            ? MuColors.tx2
                            : MuColors.ink,
                      ),
                    ),
                    Text(switch (m.status) {
                      'completed' => 'Terminée',
                      'expired' => 'Expirée',
                      _ =>
                        'Avant le ${_date(m.expires)} à ${m.expires.hour} h ${m.expires.minute.toString().padLeft(2, '0')}',
                    }, style: MuText.label),
                  ],
                ),
                _Meter(m.progress, m.target, m.label),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 10),
              Semantics(
                header: true,
                child: Text('Badges · ${p.badges.length}', style: MuText.d3),
              ),
              const SizedBox(height: 12),
              if (p.badges.isEmpty)
                Text(
                  'Tes premiers badges apparaîtront ici.',
                  style: MuText.sm,
                ),
              for (final badge in p.badges)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    MuIcons.badge,
                    color: MuColors.tx2,
                    size: 28,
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
    child: ClipRRect(borderRadius: MuRadius.pill, child: LinearProgressIndicator(
      value: target <= 0 ? 0 : (value / target).clamp(0.0, 1.0).toDouble(),
      minHeight: 4,
      backgroundColor: MuColors.s3,
      color: MuColors.ink,
      semanticsLabel: '$label, $value sur $target',
    )),
  );
}
