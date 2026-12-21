import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/ui.dart';
import 'outfit_actions.dart';

String _ago(DateTime d) {
  final m = DateTime.now().difference(d).inMinutes;
  if (m < 1) return 'À L\'INSTANT';
  if (m < 60) return 'IL Y A $m MIN';
  if (m < 1440) return 'IL Y A ${m ~/ 60} H';
  return 'IL Y A ${m ~/ 1440} J';
}

String notificationText(AppNotification n) {
  final who = n.actor == null ? 'Quelqu\'un' : '@${n.actor!.handle}';
  final others = n.groupCount > 1 ? ' et ${n.groupCount - 1} autre${n.groupCount > 2 ? 's' : ''}' : '';
  return switch (n.type) {
    'outfit_mutated' => '$who a muté ta tenue en ${genLabel((n.data['generation'] as num?)?.toInt() ?? 1)}${n.data['garmentName'] != null ? ' · garde ${(n.data['garmentName'] as String).toLowerCase()}' : ''}',
    'likes_grouped' => '$who$others ${n.groupCount > 1 ? 'ont' : 'a'} aimé ta tenue',
    'critique_received' => '$who$others ${n.groupCount > 1 ? 'ont' : 'a'} réagi à ta tenue',
    'new_follower' => n.data['accepted'] == true ? '$who a accepté ta demande' : '$who s\'est abonné·e à toi',
    'follow_request' => '$who demande à s\'abonner',
    _ => 'Nouvelle activité',
  };
}

/// Notifications internes persistantes : non lues en évidence, lien vers la lignée ou le profil.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});
  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsState();
}

class _NotificationsState extends ConsumerState<NotificationsScreen> {
  List<AppNotification>? _items;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final (list, _) = await ref.read(apiProvider).notifications();
      if (mounted) setState(() { _items = list; _error = null; });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
    ref.read(unreadProvider.notifier).refresh();
  }

  Future<void> _open(AppNotification n) async {
    if (!n.read) {
      setState(() => n.read = true);
      ref.read(apiProvider).markRead([n.id]).then((_) => ref.read(unreadProvider.notifier).refresh(), onError: (_) {});
    }
    if (n.type == 'new_follower' || n.type == 'follow_request') {
      if (n.actor != null) await context.push('/user/${n.actor!.id}');
    } else if (n.lineageOutfitId != null) {
      await context.push('/lineage/${n.lineageOutfitId}');
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(unreadProvider, (prev, next) { if (prev != next) _load(); });
    final items = _items;
    final unread = items?.where((n) => !n.read).length ?? 0;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Row(children: [
          const Text('ALERTES', style: MuText.d2),
          const Spacer(),
          if (unread > 0)
            TextButton(
              key: const Key('notif.readAll'),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () async {
                await ref.read(apiProvider).markRead();
                setState(() { for (final n in items!) { n.read = true; } });
                ref.read(unreadProvider.notifier).set(0);
              },
              child: const Text('TOUT LIRE', style: MuText.mono),
            ),
        ]),
      ),
      Expanded(
        child: RefreshIndicator(
          color: MuColors.acc,
          onRefresh: _load,
          child: items == null
              ? ListView(children: [Padding(padding: const EdgeInsets.all(32), child: Center(child: _error == null ? const CircularProgressIndicator(color: MuColors.acc) : Text(_error.toString(), style: MuText.sm)))])
              : items.isEmpty
                  ? ListView(children: const [Padding(padding: EdgeInsets.all(32), child: Text('Rien pour l\'instant. Publie une tenue : chaque mutation, abonnement et réaction arrivera ici.', style: MuText.sm, textAlign: TextAlign.center))])
                  : ListView.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final n = items[i];
                        return Semantics(
                          button: true, label: '${n.read ? '' : 'Non lue. '}${notificationText(n)}',
                          excludeSemantics: true,
                          child: InkWell(
                            key: Key('notif.${n.type}.$i'),
                            onTap: () => _open(n),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 64),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              color: n.read ? null : MuColors.accDim,
                              child: Row(children: [
                                Container(width: 8, height: 8, color: n.read ? Colors.transparent : MuColors.acc),
                                const SizedBox(width: 12),
                                Icon(switch (n.type) { 'outfit_mutated' => Icons.call_split, 'likes_grouped' => Icons.favorite_border, 'critique_received' => Icons.local_offer_outlined, _ => Icons.person_add_alt }, color: n.type == 'outfit_mutated' ? MuColors.acc : MuColors.tx2),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(notificationText(n), style: MuText.body),
                                    const SizedBox(height: 2),
                                    Text('${_ago(n.createdAt)}${n.lineageOutfitId != null && n.type == 'outfit_mutated' ? ' · VOIR LA LIGNÉE' : ''}', style: MuText.monoSm),
                                  ]),
                                ),
                              ]),
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ),
    ]);
  }
}

final _profileProvider = FutureProvider.autoDispose.family<PublicProfile, String>((ref, id) => ref.read(apiProvider).profile(id));
final _userOutfitsProvider = FutureProvider.autoDispose.family<List<Outfit>, String>((ref, id) => ref.read(apiProvider).userOutfits(id));

/// Profil d'un autre styliste : abonnement (demande si compte privé), ADN calculé, tenues, blocage.
class UserProfileScreen extends ConsumerWidget {
  const UserProfileScreen({super.key, required this.userId});
  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(_profileProvider(userId));
    return Scaffold(
      appBar: AppBar(
        backgroundColor: MuColors.bg,
        actions: [
          if (p.value != null && !p.value!.isSelf)
            PopupMenuButton<String>(
              key: const Key('user.menu'),
              tooltip: 'Plus d\'actions',
              onSelected: (v) async {
                if (v == 'report') await reportUser(context, ref, userId);
                if (v == 'block' && context.mounted && await confirmBlock(context, ref, p.value!.user) && context.mounted) context.pop();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'report', height: 52, child: Text('Signaler ce profil')),
                PopupMenuItem(value: 'block', height: 52, child: Text('Bloquer')),
              ],
            ),
        ],
      ),
      body: p.when(
        loading: () => const Center(child: CircularProgressIndicator(color: MuColors.acc)),
        error: (e, _) => Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(e.toString(), style: MuText.sm))),
        data: (pr) => CustomScrollView(slivers: [
          SliverToBoxAdapter(child: ProfileHeader(profile: pr)),
          if (!pr.isSelf)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: MuButton(
                  pr.follow == 'accepted' ? 'ABONNÉ·E' : pr.follow == 'pending' ? 'DEMANDE ENVOYÉE' : pr.isPrivate ? 'DEMANDER À SUIVRE' : 'SUIVRE',
                  key: const Key('user.follow'),
                  primary: pr.follow == 'none',
                  onPressed: () async {
                    if (ref.read(sessionProvider).value == null) { context.push('/register'); return; }
                    try {
                      if (pr.follow == 'none') { await ref.read(apiProvider).follow(userId); } else { await ref.read(apiProvider).unfollow(userId); }
                    } catch (e) { if (context.mounted) showError(context, e.toString()); }
                    ref.invalidate(_profileProvider(userId));
                    ref.invalidate(_userOutfitsProvider(userId));
                  },
                ),
              ),
            ),
          const SliverToBoxAdapter(child: Divider(height: 24)),
          if (!pr.canSeeContent)
            const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(24), child: Text('COMPTE PRIVÉ · ses tenues sont réservées à ses abonné·es.', style: MuText.mono, textAlign: TextAlign.center)))
          else
            OutfitGrid(outfits: ref.watch(_userOutfitsProvider(userId)), keyPrefix: 'user.outfit'),
        ]),
      ),
    );
  }
}

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key, required this.profile});
  final PublicProfile profile;
  @override
  Widget build(BuildContext context) {
    final p = profile;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          MuTag('NIV. ${p.user.level} · ${p.user.rank}', color: MuColors.acc),
          const SizedBox(width: 8),
          if (p.isPrivate) const MuTag('PRIVÉ'),
        ]),
        const SizedBox(height: 8),
        Text('@${p.user.handle}'.toUpperCase(), key: const Key('user.handle'), style: MuText.d1),
        if ((p.bio ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(p.bio!, style: MuText.body)),
        const SizedBox(height: 12),
        Wrap(spacing: 24, runSpacing: 8, children: [
          _Stat('${p.outfits}', 'TENUES'),
          _Stat('${p.rootsStarted}', 'RACINES'),
          _Stat('${p.followers}', 'ABONNÉ·ES', key: const Key('user.followers')),
          _Stat('${p.following}', 'ABONNEMENTS'),
        ]),
        if (p.dna.isNotEmpty) ...[
          const SizedBox(height: 14),
          const Text('ADN DE STYLE · CALCULÉ SUR SES PIÈCES PUBLIÉES', style: MuText.monoSm),
          const SizedBox(height: 6),
          for (final (name, pct) in p.dna.take(4))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Semantics(
                label: '$name $pct pour cent',
                excludeSemantics: true,
                child: Row(children: [
                  SizedBox(width: 110, child: Text(name.toUpperCase(), style: MuText.mono, overflow: TextOverflow.ellipsis)),
                  Expanded(child: LinearProgressIndicator(value: pct / 100, minHeight: 6, color: MuColors.acc, backgroundColor: MuColors.s3)),
                  SizedBox(width: 44, child: Text('$pct %', textAlign: TextAlign.right, style: MuText.mono)),
                ]),
              ),
            ),
        ],
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, {super.key});
  final String value, label;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(value, style: MuText.d3), Text(label, style: MuText.monoSm)]);
}

/// Grille 2 colonnes de tenues (profil, favoris).
class OutfitGrid extends StatelessWidget {
  const OutfitGrid({super.key, required this.outfits, required this.keyPrefix, this.empty = 'Pas encore de tenue.'});
  final AsyncValue<List<Outfit>> outfits;
  final String keyPrefix, empty;
  @override
  Widget build(BuildContext context) => outfits.when(
        loading: () => const SliverToBoxAdapter(child: Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(color: MuColors.acc)))),
        error: (e, _) => SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(16), child: Text(e.toString(), style: MuText.sm))),
        data: (list) => list.isEmpty
            ? SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(24), child: Text(empty, style: MuText.sm, textAlign: TextAlign.center)))
            : SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 9 / 14),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final o = list[i];
                    return Semantics(
                      button: true, label: 'Tenue ${genLabel(o.generation)} de ${o.author?.handle ?? 'styliste anonyme'}, ouvrir la lignée',
                      child: InkWell(
                        key: Key('$keyPrefix.${o.id}'),
                        onTap: () => context.push('/lineage/${o.id}'),
                        child: Container(
                          decoration: BoxDecoration(border: Border.all(color: MuColors.line)),
                          child: Stack(children: [
                            Positioned.fill(top: 32, bottom: 30, child: FlatLay(pieces: o.pieces, placements: o.placements, compact: true, marks: false)),
                            Positioned(left: 8, top: 6, child: Text(genLabel(o.generation), style: MuText.d3.copyWith(color: o.generation > 0 ? MuColors.acc : MuColors.tx))),
                            if (o.lineageCode != null) Positioned(left: 8, bottom: 6, child: MuTag(o.lineageCode!, color: MuColors.cobalt)),
                          ]),
                        ),
                      ),
                    );
                  },
                ),
              ),
      );
}

final savesProvider = FutureProvider.autoDispose<List<Outfit>>((ref) => ref.read(apiProvider).saves());

class SavesScreen extends ConsumerWidget {
  const SavesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(backgroundColor: MuColors.bg, title: const Text('FAVORIS · PRIVÉS', style: MuText.mono)),
        body: CustomScrollView(slivers: [OutfitGrid(outfits: ref.watch(savesProvider), keyPrefix: 'saves.outfit', empty: 'Touche GARDER dans le fil pour retrouver une tenue ici.')]),
      );
}
