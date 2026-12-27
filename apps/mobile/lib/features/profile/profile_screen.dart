import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/ui.dart';
import '../social/paged_outfits.dart';
import '../social/social_screens.dart' show ProfileOpening, countLine;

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
    ('profile.wardrobe', 'Dressing', MuIcons.garment, '/wardrobe'),
    ('profile.saves', 'Favoris', MuIcons.save, '/saves'),
    ('profile.collections', 'Collections', MuIcons.collection, '/collections'),
    ('profile.progress', 'Progrès', MuIcons.level, '/progress'),
  ];

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Te déconnecter ?', style: MuText.d3),
        content: Text('Tes tenues, tes brouillons et ta progression restent sur ton compte.', style: MuText.body),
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
      color: MuColors.ink,
      onRefresh: () async {
        await ref.read(sessionProvider.notifier).refreshMe();
        ref.invalidate(myOutfitsProvider);
        ref.invalidate(myProfileProvider);
        ref.invalidate(followRequestsProvider);
      },
      child: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(MuSpace.lg, MuSpace.lg, MuSpace.lg, MuSpace.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('Profil', style: MuText.h2)),
                IconButton(
                  key: const Key('profile.settings'), tooltip: 'Réglages', constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: Icon(MuIcons.settings, color: MuColors.tx),
                  onPressed: () => showModalBottomSheet<void>(
                    context: context, isScrollControlled: true, useSafeArea: true,
                    builder: (_) => _Settings(on3D: () => context.push('/demo/sneaker'), onBlocked: () => context.push('/blocked'), onDelete: () => context.push('/account/delete'), onLogout: () => _logout(context, ref)),
                  ),
                ),
              ]),
              ProfileOpening(
                handle: me.user.handle, handleKey: const Key('profile.handle'), latest: outfits.value?.items.firstOrNull, bio: pr?.bio, tags: me.universes,
                lines: [
                  (countLine(me.outfits, 'tenue', 'tenues'), null), (countLine(me.mutations, 'pièce reprise', 'pièces reprises'), null),
                  (countLine(pr?.followers ?? 0, 'abonné·e', 'abonné·es'), const Key('profile.followers')), (countLine(pr?.following ?? 0, 'abonnement', 'abonnements'), null),
                  ('Niveau ${me.user.level}, ${me.user.rank}', null),
                ],
              ),
              if (pr != null && pr.dna.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('ADN de style', style: MuText.label),
                Text([for (final (n, p) in pr.dna.take(3)) '$n $p %'].join(', '), style: MuText.body),
              ] else if (pr != null && pr.outfits < 3) ...[
                const SizedBox(height: 12),
                Text('ADN de style : ${pr.outfits} création${pr.outfits > 1 ? 's' : ''} sur 3', key: const Key('profile.dnaSoon'), style: MuText.label),
              ],
              const SizedBox(height: 16),
              // Quatre accès sur une rangée (2 × 2 si la police est grande) : les tenues remontent d'autant.
              for (final row in big ? [[0, 1], [2, 3]] : [[0, 1, 2, 3]])
                Padding(
                  padding: const EdgeInsets.only(bottom: MuSpace.sm),
                  child: Row(spacing: 8, children: [for (final i in row) Expanded(child: _Access(_accesses[i]))]),
                ),
              ...switch (ref.watch(followRequestsProvider)) {
                AsyncData(:final value) when value.isNotEmpty => [
                    const SizedBox(height: 8),
                    Text('Demandes d\'abonnement · ${value.length}', style: MuText.label),
                    for (final u in value)
                      Row(children: [
                        Expanded(child: Text('@${u.handle}', style: MuText.body)),
                        IconButton(key: Key('request.accept.${u.id}'), tooltip: 'Accepter', iconSize: 28, constraints: const BoxConstraints(minWidth: 52, minHeight: 52), icon: Icon(MuIcons.check, color: MuColors.ink), onPressed: () => _answer(context, ref, u, true)),
                        IconButton(key: Key('request.decline.${u.id}'), tooltip: 'Refuser', iconSize: 28, constraints: const BoxConstraints(minWidth: 52, minHeight: 52), icon: const Icon(MuIcons.close), onPressed: () => _answer(context, ref, u, false)),
                      ]),
                  ],
                _ => const <Widget>[],
              },
            ]),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: MuSpace.md)),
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
  const _Settings({required this.onBlocked, required this.onLogout, required this.onDelete, required this.on3D});
  final VoidCallback on3D, onBlocked, onLogout, onDelete;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pr = ref.watch(myProfileProvider).value;
    final alerts = ref.watch(_pieceAlertsProvider);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(MuSpace.lg, 0, MuSpace.lg, MuSpace.md),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SheetHandle(),
          Semantics(header: true, child: Text('Réglages', style: MuText.d2)),
          const SizedBox(height: 8),
          const _ThemeRow(),
          Semantics(
            toggled: pr?.isPrivate ?? false,
            child: SwitchListTile(
              key: const Key('profile.private'),
              contentPadding: EdgeInsets.zero,
                title: Text('Compte privé', style: MuText.body),
              subtitle: Text('Tes tenues sont réservées aux abonné·es que tu acceptes.', style: MuText.sm),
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
                title: Text('Nouvelles de tes pièces', style: MuText.body),
              subtitle: Text(alerts.hasError ? 'Réglage indisponible pour le moment.' : 'Une alerte quand une pièce que tu as introduite passe à un autre styliste.', style: MuText.sm),
              value: alerts.value ?? false,
              onChanged: alerts.value == null ? null : (v) async {
                try { await ref.read(apiProvider).updateSettings({'notifications': {'pieceSurvival': v}}); } catch (e) { if (context.mounted) showError(context, e.toString()); }
                ref.invalidate(_pieceAlertsProvider);
              },
            ),
          ),
          TextButton(
            key: const Key('settings.demo3d'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48), padding: EdgeInsets.zero),
            onPressed: () { Navigator.pop(context); on3D(); },
            child: Text('Sneaker 3D de démonstration', style: MuText.body),
          ),
          TextButton(
            key: const Key('profile.blocked'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48), padding: EdgeInsets.zero),
            onPressed: () { Navigator.pop(context); onBlocked(); },
            child: Text('Comptes bloqués', style: MuText.body),
          ),
          TextButton(
            key: const Key('profile.logout'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48), padding: EdgeInsets.zero),
            onPressed: () { Navigator.pop(context); onLogout(); },
            child: Text('Déconnexion', style: MuText.body),
          ),
          TextButton(
            key: const Key('settings.delete'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48), padding: EdgeInsets.zero),
            onPressed: () { Navigator.pop(context); onDelete(); },
            child: Text('Supprimer mon compte', style: MuText.body.copyWith(color: MuColors.red)),
          ),
        ]),
      ),
    );
  }
}

/// Clair (par défaut), sombre, ou comme le téléphone. Le choix est gardé sur l'appareil.
class _ThemeRow extends ConsumerWidget {
  const _ThemeRow();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final choice = ref.watch(themeChoiceProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Thème', style: MuText.body),
      Wrap(spacing: MuSpace.sm, children: [
        for (final c in MuThemeChoice.values)
          MuChip(c.label, key: Key('settings.theme.${c.name}'), selected: c == choice, onTap: () => ref.read(themeChoiceProvider.notifier).set(c)),
      ]),
    ]);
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
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(horizontal: MuSpace.xs, vertical: MuSpace.sm),
            decoration: BoxDecoration(color: MuColors.s3, borderRadius: MuRadius.control),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(a.$3, size: 24, color: MuColors.tx),
              const SizedBox(height: 6),
              FittedBox(fit: BoxFit.scaleDown, child: Text(a.$2, style: MuText.caption.copyWith(color: MuColors.tx))),
            ]),
          ),
        ),
      );
}
