import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/next_route.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/ui.dart';
import '../piece/piece_screen.dart' show pieceRoute;
import 'collections_screen.dart' show RetryMessage;
import 'outfit_actions.dart';
import 'paged_outfits.dart';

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
    'outfit_mutated' => '$who$others ${n.groupCount > 1 ? 'ont' : 'a'} muté ta tenue en ${genLabel((n.data['generation'] as num?)?.toInt() ?? 1)}${n.data['garmentName'] != null ? ' · garde ${(n.data['garmentName'] as String).toLowerCase()}' : ''}',
    'likes_grouped' => '$who$others ${n.groupCount > 1 ? 'ont' : 'a'} aimé ta tenue',
    'critique_received' => '$who$others ${n.groupCount > 1 ? 'ont' : 'a'} réagi à ta tenue',
    'new_follower' => n.data['accepted'] == true ? '$who a accepté ta demande' : '$who s\'est abonné·e à toi',
    'follow_request' => '$who demande à s\'abonner',
    'piece_survival' => 'Ta pièce${n.data['garmentName'] == null ? '' : ' « ${n.data['garmentName']} »'} '
        '${n.data['record'] == false ? 'repart en' : 'est passée en'} ${genLabel((n.data['generation'] as num?)?.toInt() ?? 1)}, '
        'portée par ${n.actor == null ? 'un compte privé' : who}',
    _ => 'Nouvelle activité',
  };
}

/// Notifications internes persistantes : non lues en évidence, lien vers la lignée ou le profil.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key, this.onFeed});
  /// Ouvre l'onglet FIL, proposé quand il n'y a aucune alerte.
  final VoidCallback? onFeed;
  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsState();
}

class _NotificationsState extends ConsumerState<NotificationsScreen> {
  List<AppNotification>? _items;
  String? _cursor;
  int _pages = 1, _reads = 0;
  bool _loadingMore = false;
  Object? _error, _moreError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Relit la première page. En arrière-plan ([keep]), les pages plus anciennes déjà lues restent en place.
  Future<void> _load({bool keep = false}) async {
    final read = ++_reads;
    if (_items == null && _error != null) setState(() => _error = null);
    try {
      final (list, next) = await ref.read(apiProvider).notifications();
      if (!mounted || read != _reads) return;
      final fresh = {for (final n in list) n.id};
      final old = _items ?? const <AppNotification>[];
      setState(() {
        // Sans alerte commune, il manquerait des lignes entre les deux : on repart de la première page.
        if (keep && _pages > 1 && old.any((n) => fresh.contains(n.id))) {
          _items = [...list, ...old.where((n) => !fresh.contains(n.id))];
        } else {
          _items = list;
          _cursor = next;
          _pages = 1;
          _moreError = null;
        }
        _error = null;
      });
    } catch (e) {
      if (!mounted || read != _reads) return;
      setState(() => _error = e);
      if (_items != null && !keep) showError(context, e);
    }
    if (mounted) ref.read(unreadProvider.notifier).refresh();
  }

  Future<void> _more() async {
    final cursor = _cursor;
    if (cursor == null || _loadingMore) return;
    setState(() { _loadingMore = true; _moreError = null; });
    try {
      final (list, next) = await ref.read(apiProvider).notifications(cursor: cursor);
      if (!mounted) return;
      if (cursor == _cursor) { // sinon la liste est repartie de zéro entre-temps
        final known = {for (final n in _items!) n.id};
        setState(() { _items = [..._items!, ...list.where((n) => !known.contains(n.id))]; _cursor = next; _pages++; });
      }
    } catch (e) {
      if (mounted) setState(() => _moreError = e);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _readAll() async {
    try {
      await ref.read(apiProvider).markRead();
      if (!mounted) return;
      setState(() { for (final n in _items!) { n.read = true; } });
      ref.read(unreadProvider.notifier).set(0);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _open(AppNotification n) async {
    if (!n.read) {
      setState(() => n.read = true);
      ref.read(apiProvider).markRead([n.id]).then((_) => ref.read(unreadProvider.notifier).refresh(), onError: (_) {});
    }
    if (n.type == 'new_follower' || n.type == 'follow_request') {
      if (n.actor != null) await context.push('/user/${n.actor!.id}');
    } else if (n.type == 'piece_survival' && n.pieceId != null) {
      await context.push(pieceRoute(n.pieceId!, n.lineageOutfitId));
    } else if (n.lineageOutfitId != null) {
      await context.push('/lineage/${n.lineageOutfitId}');
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(unreadProvider, (prev, next) { if (prev != next) _load(keep: true); });
    final items = _items;
    final unread = items?.where((n) => !n.read).length ?? 0;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Row(children: [
          const Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('ALERTES', style: MuText.d2))),
          if (unread > 0)
            TextButton(
              key: const Key('notif.readAll'),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: _readAll,
              child: const Text('TOUT LIRE', style: MuText.mono),
            ),
        ]),
      ),
      Expanded(
        child: RefreshIndicator(
          color: MuColors.acc,
          onRefresh: _load,
          child: items == null
              ? ListView(children: [Padding(padding: const EdgeInsets.all(32), child: _error == null ? const Center(child: CircularProgressIndicator(color: MuColors.acc)) : RetryMessage(_error!, onRetry: _load))])
              : items.isEmpty
                  ? ListView(padding: const EdgeInsets.all(32), children: [
                      const Text('Rien pour l\'instant. Publie une tenue : chaque mutation, abonnement et réaction arrivera ici.', style: MuText.sm, textAlign: TextAlign.center),
                      if (widget.onFeed != null) ...[
                        const SizedBox(height: 20),
                        MuButton('Voir les tenues à muter', key: const Key('notif.feed'), primary: false, onPressed: widget.onFeed),
                      ],
                    ])
                  : ListView.separated(
                      itemCount: items.length + (_cursor == null ? 0 : 1),
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        if (i >= items.length - 3 && _cursor != null && !_loadingMore && _moreError == null) scheduleMicrotask(_more);
                        if (i == items.length) {
                          return Padding(
                            padding: const EdgeInsets.all(16),
                            child: _moreError == null
                                ? const Center(child: CircularProgressIndicator(color: MuColors.acc))
                                : MuButton('Suite indisponible · Réessayer', key: const Key('notif.more'), primary: false, onPressed: _more),
                          );
                        }
                        final n = items[i];
                        return Semantics(
                          button: true, label: '${n.read ? '' : 'Non lue. '}${notificationText(n)}',
                          excludeSemantics: true, onTap: () => _open(n),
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
                                Icon(switch (n.type) { 'outfit_mutated' => Icons.call_split, 'likes_grouped' => Icons.favorite_border, 'critique_received' => Icons.local_offer_outlined, 'piece_survival' => Icons.checkroom, _ => Icons.person_add_alt }, color: n.type == 'outfit_mutated' ? MuColors.acc : MuColors.tx2),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(notificationText(n), style: MuText.body),
                                    const SizedBox(height: 2),
                                    Text('${_ago(n.createdAt)}${switch (n.type) { 'outfit_mutated' when n.lineageOutfitId != null => ' · VOIR LA LIGNÉE', 'piece_survival' => '${n.groupCount > 1 ? ' · ${n.groupCount} STYLISTES' : ''} · VOIR SA VIE', _ => '' }}', style: n.read ? MuText.monoSm : MuText.monoSm.copyWith(color: MuColors.tx2)),
                                  ]),
                                ),
                                if (n.type == 'piece_survival' && n.thumbnail != null) ...[
                                  const SizedBox(width: 12),
                                  SizedBox.square(dimension: 52, child: GarmentImage(url: ref.read(apiProvider).imageUrl(n.thumbnail!), side: 52, cacheWidth: 256)),
                                ],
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

final _profileProvider = FutureProvider.autoDispose.family<PublicProfile, String>((ref, id) {
  ref.watch(accountIdProvider); // abonnement et accès dépendent du lecteur
  return ref.read(apiProvider).profile(id);
});
final _userOutfitsProvider = AsyncNotifierProvider.autoDispose.family<PagedOutfits, OutfitPages, String>(
    (id) => PagedOutfits((api, cursor) => api.userOutfits(id, cursor: cursor), personal: false));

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
        error: (e, _) => RetryMessage(e, onRetry: () => ref.invalidate(_profileProvider(userId))),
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
                    if (ref.read(sessionProvider).value == null) { context.push(authRoute('/register', '/user/$userId')); return; }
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
            OutfitGrid(
              pages: ref.watch(_userOutfitsProvider(userId)), keyPrefix: 'user.outfit',
              onMore: () => ref.read(_userOutfitsProvider(userId).notifier).more(),
              onRetry: () => ref.invalidate(_userOutfitsProvider(userId)),
            ),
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
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('@${p.user.handle}'.toUpperCase(), key: const Key('user.handle'), style: MuText.d1)),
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

final savesProvider = AsyncNotifierProvider.autoDispose<PagedOutfits, OutfitPages>(
    () => PagedOutfits((api, cursor) => api.saves(cursor: cursor)));

class SavesScreen extends ConsumerWidget {
  const SavesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(backgroundColor: MuColors.bg, title: const Text('FAVORIS · PRIVÉS', style: MuText.mono)),
        body: CustomScrollView(slivers: [
          OutfitGrid(
            pages: ref.watch(savesProvider), keyPrefix: 'saves.outfit', empty: 'Touche FAVORI dans le fil pour retrouver une tenue ici.', action: ('Voir le fil', () => context.go('/')),
            onMore: () => ref.read(savesProvider.notifier).more(), onRetry: () => ref.invalidate(savesProvider),
          ),
        ]),
      );
}
