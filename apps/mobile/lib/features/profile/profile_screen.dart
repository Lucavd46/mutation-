import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/ui.dart';
import '../social/paged_outfits.dart';

final myOutfitsProvider = AsyncNotifierProvider.autoDispose<PagedOutfits, OutfitPages>(
    () => PagedOutfits((api, cursor) => api.myOutfits(cursor: cursor)));
final myProfileProvider = FutureProvider.autoDispose<PublicProfile?>((ref) async {
  final id = ref.watch(accountIdProvider);
  return id == null ? null : ref.read(apiProvider).profile(id);
});
final followRequestsProvider = FutureProvider.autoDispose<List<UserSummary>>((ref) async =>
    ref.watch(accountIdProvider) == null ? const [] : ref.read(apiProvider).followRequests());

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _answer(BuildContext context, WidgetRef ref, UserSummary u, bool accept) async {
    try {
      await ref.read(apiProvider).answerFollowRequest(u.id, accept);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
    if (!context.mounted) return;
    ref.invalidate(followRequestsProvider);
    if (accept) ref.invalidate(myProfileProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider).value;
    final outfits = ref.watch(myOutfitsProvider);
    if (me == null) return const SizedBox.shrink();
    final big = MediaQuery.textScalerOf(context).scale(10) > 14;
    final loaded = ref.watch(myProfileProvider).value;
    final pr = loaded?.user.id == me.user.id ? loaded : null;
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
              SizedBox(width: double.infinity, child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
                MuTag('NIV. ${me.user.level} · ${me.user.rank}', color: MuColors.acc),
                TextButton(key: const Key('profile.logout'), onPressed: () async { await ref.read(sessionProvider.notifier).logout(); if (context.mounted) context.go('/welcome'); }, child: const Text('DÉCONNEXION', style: MuText.monoSm)),
              ])),
              const SizedBox(height: 8),
              Text('@${me.user.handle}'.toUpperCase(), key: const Key('profile.handle'), style: MuText.d1),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final u in me.universes) MuTag(u)]),
              const SizedBox(height: 16),
              Wrap(spacing: 18, runSpacing: 8, children: [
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
              // Deux colonnes, ou l'un sous l'autre si la police est grande.
              Flex(direction: big ? Axis.vertical : Axis.horizontal, spacing: 8, children: [
                Flexible(flex: big ? 0 : 1, child: MuButton('DRESSING', key: const Key('profile.wardrobe'), primary: false, icon: Icons.checkroom_outlined, onPressed: () => context.push('/wardrobe'))),
                Flexible(flex: big ? 0 : 1, child: MuButton('FAVORIS', key: const Key('profile.saves'), primary: false, icon: Icons.bookmark_border, onPressed: () => context.push('/saves'))),
              ]),
              const SizedBox(height: 8),
              MuButton('Collections', key: const Key('profile.collections'), primary: false,
                icon: Icons.collections_bookmark_outlined, onPressed: () => context.push('/collections')),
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
              TextButton(
                key: const Key('profile.blocked'),
                style: TextButton.styleFrom(minimumSize: const Size(48, 48), padding: EdgeInsets.zero),
                onPressed: () => context.push('/blocked'),
                child: Text('COMPTES BLOQUÉS →', style: MuText.mono.copyWith(color: MuColors.tx)),
              ),
              ...switch (ref.watch(followRequestsProvider)) {
                AsyncData(:final value) when value.isNotEmpty => [
                    const SizedBox(height: 8),
                    Text('DEMANDES D\'ABONNEMENT · ${value.length}', style: MuText.mono),
                    for (final u in value)
                      Row(children: [
                        Expanded(child: Text('@${u.handle}', style: MuText.body)),
                        IconButton(key: Key('request.accept.${u.id}'), tooltip: 'Accepter', iconSize: 28, constraints: const BoxConstraints(minWidth: 52, minHeight: 52), icon: const Icon(Icons.check, color: MuColors.acc), onPressed: () => _answer(context, ref, u, true)),
                        IconButton(key: Key('request.decline.${u.id}'), tooltip: 'Refuser', iconSize: 28, constraints: const BoxConstraints(minWidth: 52, minHeight: 52), icon: const Icon(Icons.close), onPressed: () => _answer(context, ref, u, false)),
                      ]),
                  ],
                _ => const <Widget>[],
              },
            ]),
          ),
        ),
        const SliverToBoxAdapter(child: Divider(height: 24)),
        OutfitGrid(
          pages: outfits, keyPrefix: 'profile.outfit',
          empty: 'Pas encore de tenue. Publie ta première racine ou mute une tenue du fil.',
          onMore: () => ref.read(myOutfitsProvider.notifier).more(),
          onRetry: () => ref.invalidate(myOutfitsProvider),
        ),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, {super.key});
  final String value, label;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(value, style: MuText.d2), Text(label, style: MuText.monoSm)]);
}
