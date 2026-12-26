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
  const ProfileScreen({super.key, this.onCreate});
  /// Ouvre l'onglet CRÉER, proposé quand le profil est vide.
  final VoidCallback? onCreate;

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

  static const _accesses = [
    ('profile.wardrobe', 'DRESSING', Icons.checkroom_outlined, '/wardrobe'),
    ('profile.saves', 'FAVORIS', Icons.bookmark_border, '/saves'),
    ('profile.collections', 'COLLECTIONS', Icons.collections_bookmark_outlined, '/collections'),
    ('profile.progress', 'PROGRÈS', Icons.trending_up, '/progress'),
  ];

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('TE DÉCONNECTER ?', style: MuText.d3),
        content: const Text('Tes tenues, tes brouillons et ta progression restent sur ton compte.', style: MuText.body),
        actions: [
          MuButton('Rester', primary: false, expand: false, onPressed: () => Navigator.pop(d, false)),
          MuButton('Déconnexion', key: const Key('logout.confirm'), expand: false, onPressed: () => Navigator.pop(d, true)),
        ],
        actionsOverflowButtonSpacing: 8,
      ),
    );
    if (ok != true) return;
    await ref.read(sessionProvider.notifier).logout();
    if (context.mounted) context.go('/welcome');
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
              Row(children: [
                Flexible(child: MuTag('NIV. ${me.user.level} · ${me.user.rank}', color: MuColors.acc)),
                const Spacer(),
                IconButton(
                  key: const Key('profile.settings'), tooltip: 'Réglages', constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: const Icon(Icons.settings_outlined, color: MuColors.tx),
                  onPressed: () => showModalBottomSheet<void>(
                    context: context, isScrollControlled: true, useSafeArea: true, backgroundColor: MuColors.s1, shape: const RoundedRectangleBorder(),
                    builder: (_) => _Settings(onBlocked: () => context.push('/blocked'), onDelete: () => context.push('/account/delete'), onLogout: () => _logout(context, ref)),
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('@${me.user.handle}'.toUpperCase(), key: const Key('profile.handle'), style: MuText.d1)),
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
              ] else if (pr != null && pr.outfits < 3) ...[
                const SizedBox(height: 12),
                Text('ADN DE STYLE · ${pr.outfits} CRÉATION${pr.outfits > 1 ? 'S' : ''} SUR 3', key: const Key('profile.dnaSoon'), style: MuText.mono),
              ],
              const SizedBox(height: 16),
              // Quatre accès sur une rangée (2 × 2 si la police est grande) : les tenues remontent d'autant.
              for (final row in big ? [[0, 1], [2, 3]] : [[0, 1, 2, 3]])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(spacing: 8, children: [for (final i in row) Expanded(child: _Access(_accesses[i]))]),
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
          empty: 'Pas encore de tenue. Compose ta première tenue ou mute celle de quelqu\'un.',
          action: onCreate == null ? null : ('Créer ma tenue', onCreate!),
          onMore: () => ref.read(myOutfitsProvider.notifier).more(),
          onRetry: () => ref.invalidate(myOutfitsProvider),
        ),
      ]),
    );
  }
}

/// Vrai si les alertes de pièce sont reçues.
final _pieceAlertsProvider = FutureProvider.autoDispose<bool>((ref) async {
  ref.watch(accountIdProvider);
  return (await ref.read(apiProvider).settings())['notifications']['pieceSurvival'] == true;
});

/// Réglages du compte : confidentialité, alertes, comptes bloqués, déconnexion.
class _Settings extends ConsumerWidget {
  const _Settings({required this.onBlocked, required this.onLogout, required this.onDelete});
  final VoidCallback onBlocked, onLogout, onDelete;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pr = ref.watch(myProfileProvider).value;
    final alerts = ref.watch(_pieceAlertsProvider);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('RÉGLAGES', style: MuText.d3),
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
          Semantics(
            toggled: alerts.value ?? false,
            child: SwitchListTile(
              key: const Key('settings.pieceSurvival'),
              contentPadding: EdgeInsets.zero,
              activeThumbColor: MuColors.acc,
              title: const Text('Nouvelles de tes pièces', style: MuText.body),
              subtitle: Text(alerts.hasError ? 'Réglage indisponible pour le moment.' : 'Une alerte quand une pièce que tu as introduite passe à un autre styliste.', style: MuText.sm),
              value: alerts.value ?? false,
              onChanged: alerts.value == null ? null : (v) async {
                try { await ref.read(apiProvider).updateSettings({'notifications': {'pieceSurvival': v}}); } catch (e) { if (context.mounted) showError(context, e.toString()); }
                ref.invalidate(_pieceAlertsProvider);
              },
            ),
          ),
          TextButton(
            key: const Key('profile.blocked'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48), padding: EdgeInsets.zero),
            onPressed: () { Navigator.pop(context); onBlocked(); },
            child: Text('COMPTES BLOQUÉS →', style: MuText.mono.copyWith(color: MuColors.tx)),
          ),
          TextButton(
            key: const Key('profile.logout'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48), padding: EdgeInsets.zero),
            onPressed: () { Navigator.pop(context); onLogout(); },
            child: Text('DÉCONNEXION', style: MuText.mono.copyWith(color: MuColors.tx)),
          ),
          TextButton(
            key: const Key('settings.delete'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48), padding: EdgeInsets.zero),
            onPressed: () { Navigator.pop(context); onDelete(); },
            child: Text('SUPPRIMER MON COMPTE →', style: MuText.mono.copyWith(color: MuColors.red)),
          ),
        ]),
      ),
    );
  }
}

class _Access extends StatelessWidget {
  const _Access(this.a);
  final (String, String, IconData, String) a;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true, label: a.$2.toLowerCase(), excludeSemantics: true, onTap: () => context.push(a.$4),
        child: InkWell(
          key: Key(a.$1),
          onTap: () => context.push(a.$4),
          child: Container(
            constraints: const BoxConstraints(minHeight: 68),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            decoration: BoxDecoration(color: MuColors.s1, border: Border.all(color: MuColors.line2)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(a.$3, size: 24, color: MuColors.tx),
              const SizedBox(height: 6),
              FittedBox(fit: BoxFit.scaleDown, child: Text(a.$2, style: MuText.monoSm.copyWith(color: MuColors.tx))),
            ]),
          ),
        ),
      );
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, {super.key});
  final String value, label;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(value, style: MuText.d2), Text(label, style: MuText.monoSm)]);
}
