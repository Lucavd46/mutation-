import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/ui.dart';

final myOutfitsProvider = FutureProvider.autoDispose<List<Outfit>>((ref) => ref.read(apiProvider).myOutfits());
final myProfileProvider = FutureProvider.autoDispose<PublicProfile?>((ref) async {
  final me = ref.watch(sessionProvider).value;
  return me == null ? null : ref.read(apiProvider).profile(me.user.id);
});
final followRequestsProvider = FutureProvider.autoDispose<List<UserSummary>>((ref) => ref.read(apiProvider).followRequests());

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider).value;
    final outfits = ref.watch(myOutfitsProvider);
    final pr = ref.watch(myProfileProvider).value;
    if (me == null) return const SizedBox.shrink();
    return RefreshIndicator(
      color: MuColors.acc,
      onRefresh: () async {
        await ref.read(sessionProvider.notifier).refreshMe();
        ref.invalidate(myOutfitsProvider);
        ref.invalidate(myProfileProvider);
        ref.invalidate(followRequestsProvider);
      },
      child: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                MuTag('NIV. ${me.user.level} · ${me.user.rank}', color: MuColors.acc),
                const Spacer(),
                TextButton(key: const Key('profile.logout'), onPressed: () async { await ref.read(sessionProvider.notifier).logout(); if (context.mounted) context.go('/welcome'); }, child: const Text('DÉCONNEXION', style: MuText.monoSm)),
              ]),
              const SizedBox(height: 8),
              Text('@${me.user.handle}'.toUpperCase(), key: const Key('profile.handle'), style: MuText.d1),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final u in me.universes) MuTag(u)]),
              const SizedBox(height: 16),
              Row(children: [
                _Stat('${me.outfits}', 'TENUES'),
                _Stat('${me.mutations}', 'MUTATIONS'),
                _Stat('${pr?.followers ?? 0}', 'ABONNÉ·ES', key: const Key('profile.followers')),
                _Stat('${pr?.following ?? 0}', 'ABONNEMENTS'),
              ]),
              if (pr != null && pr.dna.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('ADN · ${[for (final (n, p) in pr.dna.take(3)) '${n.toUpperCase()} $p %'].join(' · ')}', style: MuText.mono.copyWith(color: MuColors.acc)),
              ],
              const SizedBox(height: 16),
              Row(children: [
                Expanded(child: MuButton('DRESSING', key: const Key('profile.wardrobe'), primary: false, icon: Icons.checkroom_outlined, onPressed: () => context.push('/wardrobe'))),
                const SizedBox(width: 8),
                Expanded(child: MuButton('FAVORIS', key: const Key('profile.saves'), primary: false, icon: Icons.bookmark_border, onPressed: () => context.push('/saves'))),
              ]),
              const SizedBox(height: 8),
              MuButton('Progression', key: const Key('profile.progress'), primary: false,
                icon: Icons.trending_up, onPressed: () => context.push('/progress')),
              const SizedBox(height: 8),
              Semantics(
                toggled: pr?.isPrivate ?? false,
                child: SwitchListTile(
                  key: const Key('profile.private'),
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: MuColors.acc,
                  title: const Text('Compte privé', style: MuText.body),
                  subtitle: const Text('Tes tenues sont réservées aux abonné·es que tu acceptes.', style: MuText.sm),
                  value: pr?.isPrivate ?? false,
                  onChanged: pr == null ? null : (v) async {
                    try { await ref.read(apiProvider).updateProfile(isPrivate: v); } catch (e) { if (context.mounted) showError(context, e.toString()); }
                    ref.invalidate(myProfileProvider);
                  },
                ),
              ),
              ...switch (ref.watch(followRequestsProvider)) {
                AsyncData(:final value) when value.isNotEmpty => [
                    const SizedBox(height: 8),
                    Text('DEMANDES D\'ABONNEMENT · ${value.length}', style: MuText.mono),
                    for (final u in value)
                      Row(children: [
                        Expanded(child: Text('@${u.handle}', style: MuText.body)),
                        IconButton(key: Key('request.accept.${u.id}'), tooltip: 'Accepter', iconSize: 28, constraints: const BoxConstraints(minWidth: 52, minHeight: 52), icon: const Icon(Icons.check, color: MuColors.acc), onPressed: () async { await ref.read(apiProvider).answerFollowRequest(u.id, true); ref.invalidate(followRequestsProvider); ref.invalidate(myProfileProvider); }),
                        IconButton(key: Key('request.decline.${u.id}'), tooltip: 'Refuser', iconSize: 28, constraints: const BoxConstraints(minWidth: 52, minHeight: 52), icon: const Icon(Icons.close), onPressed: () async { await ref.read(apiProvider).answerFollowRequest(u.id, false); ref.invalidate(followRequestsProvider); }),
                      ]),
                  ],
                _ => const <Widget>[],
              },
            ]),
          ),
        ),
        const SliverToBoxAdapter(child: Divider(height: 24)),
        outfits.when(
          loading: () => const SliverToBoxAdapter(child: Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(color: MuColors.acc)))),
          error: (e, _) => SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(16), child: Text(e.toString(), style: MuText.sm))),
          data: (list) => list.isEmpty
              ? const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(24), child: Text('Pas encore de tenue. Publie ta première racine ou mute une tenue du fil.', style: MuText.sm, textAlign: TextAlign.center)))
              : SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                  sliver: SliverGrid.builder(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 9 / 14),
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final o = list[i];
                      return InkWell(
                        key: Key('profile.outfit.${o.id}'),
                        onTap: () => context.push('/lineage/${o.id}'),
                        child: Container(
                          decoration: BoxDecoration(border: Border.all(color: MuColors.line)),
                          child: Stack(children: [
                            Positioned.fill(top: 32, bottom: 30, child: FlatLay(pieces: o.pieces, placements: o.placements, compact: true, marks: false)),
                            Positioned(left: 8, top: 6, child: Text(genLabel(o.generation), style: MuText.d3.copyWith(color: o.generation > 0 ? MuColors.acc : MuColors.tx))),
                            Positioned(left: 8, bottom: 6, child: MuTag(o.lineageCode ?? '', color: MuColors.cobalt)),
                          ]),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, {super.key});
  final String value, label;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(value, style: MuText.d2), Text(label, style: MuText.monoSm)]),
      );
}
