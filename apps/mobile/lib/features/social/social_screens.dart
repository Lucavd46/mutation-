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
import 'changes_card.dart';
import 'collections_screen.dart' show RetryMessage;
import 'outfit_actions.dart';
import 'paged_outfits.dart';

String _ago(DateTime d) {
  final m = DateTime.now().difference(d).inMinutes;
  if (m < 1) return 'À l\'instant';
  if (m < 60) return 'Il y a $m min';
  if (m < 1440) return 'Il y a ${m ~/ 60} h';
  return 'Il y a ${m ~/ 1440} j';
}

String notificationText(AppNotification n) {
  final who = n.actor == null ? 'Quelqu\'un' : '@${n.actor!.handle}';
  final others = n.groupCount > 1 ? ' et ${n.groupCount - 1} autre${n.groupCount > 2 ? 's' : ''}' : '';
  return switch (n.type) {
    'outfit_mutated' => '$who$others ${n.groupCount > 1 ? 'ont' : 'a'} muté ta tenue en ${genLabel((n.data['generation'] as num?)?.toInt() ?? 1)}${n.data['garmentName'] != null ? ' · garde ${(n.data['garmentName'] as String).toLowerCase()}' : ''}',
    'likes_grouped' => '$who$others ${n.groupCount > 1 ? 'ont' : 'a'} aimé ta tenue',
    'critique_received' => '${n.groupCount} personne${n.groupCount > 1 ? 's ont' : ' a'} réagi à ta tenue', // anonyme (B-099)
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
  // « Depuis ta dernière visite » (D-070).
  List<PieceChange> _changes = const [], _newer = const [];
  final _reading = <String>{}, _unsent = <String>{};
  int _changeReads = 0;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Entrer dans l'onglet ouvre une nouvelle visite : ce qui a été vu, supprimé ou bloqué entre-temps n'est plus affiché.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = Visibility.of(context);
    if (shown && !_shown && _items != null) _load();
    _shown = shown;
  }

  /// En arrière-plan ([keep]), une carte en cours de lecture reste en place ; la suite est proposée par un bouton.
  Future<void> _loadChanges({bool keep = false}) async {
    final read = ++_changeReads;
    try {
      await _sendSeen();
      final fresh = await ref.read(apiProvider).changes();
      if (!mounted || read != _changeReads) return;
      setState(() {
        if (!keep) _reading.clear();
        final kept = [for (final c in _changes) if (_reading.contains(c.originId)) c];
        final known = {for (final c in kept) for (final b in c.branches) for (final s in b.steps) s.outfitId};
        _newer = [for (final c in fresh) if (_reading.contains(c.originId) && c.branches.any((b) => b.steps.any((s) => !known.contains(s.outfitId)))) c];
        _changes = [...kept, ...fresh.where((c) => !_reading.contains(c.originId))];
      });
    } catch (_) {
      // Hors ligne ou serveur plus ancien : les alertes ordinaires suffisent. Une nouvelle visite n'affiche rien de périmé.
      if (mounted && read == _changeReads && !keep) setState(() { _changes = const []; _newer = const []; });
    }
  }

  void _showNewer(PieceChange c) => setState(() {
        _changes = [for (final x in _changes) x.originId == c.originId ? c : x];
        _newer = [for (final x in _newer) if (x.originId != c.originId) x];
      });

  Future<void> _seen(Iterable<String> ids) async {
    _unsent.addAll(ids);
    try {
      await _sendSeen();
      if (mounted) ref.read(unreadProvider.notifier).refresh();
    } catch (_) {} // renvoyé à la prochaine lecture
  }

  Future<void> _sendSeen() async {
    final ids = _unsent.take(100).toList();
    if (ids.isEmpty) return;
    await ref.read(apiProvider).markSeen(ids);
    _unsent.removeAll(ids);
  }

  Future<void> _openPiece(String route) async {
    await context.push(route);
    if (mounted) unawaited(_loadChanges()); // une personne a pu être bloquée depuis
  }

  /// Relit la première page. En arrière-plan ([keep]), les pages plus anciennes déjà lues restent en place.
  Future<void> _load({bool keep = false}) async {
    final read = ++_reads;
    unawaited(_loadChanges(keep: keep));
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
      // Jusqu'à la plus récente affichée : ce qui arrive pendant la lecture reste à lire.
      await ref.read(apiProvider).markRead(null, _items!.first.createdAt);
      if (!mounted) return;
      _reading.clear();
      unawaited(_loadChanges());
      setState(() { for (final n in _items!) { n.read = true; } });
      ref.read(unreadProvider.notifier).refresh();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _open(AppNotification n) async {
    if (!n.read) {
      setState(() => n.read = true);
      ref.read(apiProvider).markRead([n.id], n.createdAt).then((_) => ref.read(unreadProvider.notifier).refresh(), onError: (_) {});
    }
    if (n.type == 'new_follower' || n.type == 'follow_request') {
      if (n.actor != null) await context.push('/user/${n.actor!.id}');
    } else if (n.type == 'piece_survival' && n.pieceId != null) {
      await _openPiece(pieceRoute(n.pieceId!, n.lineageOutfitId));
    } else if (n.lineageOutfitId != null) {
      await context.push('/lineage/${n.lineageOutfitId}');
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(blockedUserProvider, (_, id) {
      if (id == null) return;
      setState(() {
        _items?.removeWhere((n) => n.actor?.id == id);
        _changes = const []; // recomposées par le serveur, sans cette personne
        _newer = const [];
        _reading.clear();
      });
      _load(keep: true);
    });
    ref.listen(unreadProvider, (prev, next) { if (prev != next) _load(keep: true); });
    final told = {for (final c in _changes) ...c.alertIds};
    final items = _items?.where((n) => !told.contains(n.id)).toList();
    final unread = _items?.where((n) => !n.read).length ?? 0;
    final head = _changes.isEmpty ? 0 : 1;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(MuSpace.lg, MuSpace.md, MuSpace.sm, MuSpace.xs),
        child: Row(children: [
          Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('Alertes', style: MuText.d2))),
          if (unread > 0)
            TextButton(
              key: const Key('notif.readAll'),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: _readAll,
              child: Text('Tout lire', style: MuText.label),
            ),
        ]),
      ),
      Expanded(
        child: RefreshIndicator(
          color: MuColors.ink,
          onRefresh: _load,
          child: items == null
              ? ListView(children: [Padding(padding: const EdgeInsets.all(MuSpace.xxl), child: _error == null ? const Center(child: CircularProgressIndicator()) : RetryMessage(_error!, onRetry: _load))])
              : items.isEmpty && _changes.isEmpty
                  ? ListView(padding: const EdgeInsets.all(MuSpace.xxl), children: [
                      Text('Rien pour l\'instant. Publie une tenue : chaque mutation, abonnement et réaction arrivera ici.', style: MuText.sm, textAlign: TextAlign.center),
                      if (widget.onFeed != null) ...[
                        const SizedBox(height: 20),
                        MuButton('Voir les tenues à muter', key: const Key('notif.feed'), primary: false, onPressed: widget.onFeed),
                      ],
                    ])
                  : ListView.separated(
                      itemCount: head + items.length + (_cursor == null ? 0 : 1),
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, at) {
                        if (at < head) {
                          return ChangesSection(
                            changes: _changes, newer: _newer, reading: _reading,
                            onRead: (id) => setState(() => _reading.add(id)), onNewer: _showNewer, onSeen: _seen, onOpen: _openPiece,
                          );
                        }
                        final i = at - head;
                        if (i >= items.length - 3 && _cursor != null && !_loadingMore && _moreError == null) scheduleMicrotask(_more);
                        if (i == items.length) {
                          return Padding(
                            padding: const EdgeInsets.all(MuSpace.lg),
                            child: _moreError == null
                                ? const Center(child: CircularProgressIndicator())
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
                              padding: const EdgeInsets.symmetric(horizontal: MuSpace.lg, vertical: 10),
                              color: n.read ? null : MuColors.accDim,
                              child: Row(children: [
                                Container(width: 8, height: 8, color: n.read ? Colors.transparent : MuColors.ink),
                                const SizedBox(width: 12),
                                Icon(switch (n.type) { 'outfit_mutated' => MuIcons.mutate, 'likes_grouped' => MuIcons.like, 'critique_received' => MuIcons.tag, 'piece_survival' => MuIcons.garment, _ => MuIcons.follow }, color: n.type == 'outfit_mutated' ? MuColors.ink : MuColors.tx2),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(notificationText(n), style: MuText.body),
                                    const SizedBox(height: 2),
                                    Text('${_ago(n.createdAt)}${switch (n.type) { 'outfit_mutated' when n.lineageOutfitId != null => ' · voir la lignée', 'piece_survival' => '${n.groupCount > 1 ? ' · ${n.groupCount} stylistes' : ''} · voir sa vie', _ => '' }}', style: n.read ? MuText.caption : MuText.caption.copyWith(color: MuColors.tx2)),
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
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => RetryMessage(e, onRetry: () => ref.invalidate(_profileProvider(userId))),
        data: (pr) => CustomScrollView(slivers: [
          SliverToBoxAdapter(child: ProfileHeader(profile: pr, latest: pr.canSeeContent ? ref.watch(_userOutfitsProvider(userId)).value?.items.firstOrNull : null)),
          if (!pr.isSelf)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(MuSpace.lg, MuSpace.xs, MuSpace.lg, MuSpace.sm),
                child: MuButton(
                  pr.follow == 'accepted' ? 'Abonné·e' : pr.follow == 'pending' ? 'Demande envoyée' : pr.isPrivate ? 'Demander à suivre' : 'Suivre',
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
            SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(MuSpace.xl), child: Text('Compte privé : ses tenues sont réservées à ses abonné·es.', style: MuText.label, textAlign: TextAlign.center)))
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

/// Ouverture d'un profil : le nom en grand, la dernière tenue, puis les chiffres. Partagée avec « mon profil ».
class ProfileOpening extends StatelessWidget {
  const ProfileOpening({super.key, required this.handle, required this.handleKey, required this.lines, this.latest, this.bio, this.tags = const []});
  final String handle;
  final Key handleKey;
  /// Chiffres du profil, une ligne chacun (clé facultative).
  final List<(String, Key?)> lines;
  final Outfit? latest;
  final String? bio;
  final List<String> tags;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width, big = MediaQuery.textScalerOf(context).scale(10) > 12.5;
    final o = latest;
    final facts = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      if ((bio ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: MuSpace.md), child: Text(bio!, style: MuText.sm.copyWith(color: MuColors.tx), maxLines: 5, overflow: TextOverflow.ellipsis)),
      for (final (line, key) in lines) Text(line, key: key, style: MuText.sm),
      if (tags.isNotEmpty) Padding(padding: const EdgeInsets.only(top: MuSpace.md), child: Wrap(spacing: 6, runSpacing: 6, children: [for (final t in tags) MuTag(t)])),
    ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('@$handle', key: handleKey, style: MuText.hero)),
      if (o == null || big) Padding(padding: const EdgeInsets.only(top: MuSpace.md), child: facts),
      if (o != null) SizedBox(
        height: (width * (big ? 0.9 : 0.98)).clamp(280, 480),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          if (!big) Expanded(flex: 38, child: Padding(padding: const EdgeInsets.only(bottom: MuSpace.sm), child: SingleChildScrollView(child: facts))),
          if (!big) const SizedBox(width: MuSpace.sm),
          Expanded(flex: 62, child: SizedBox.expand(child: Semantics(
            button: true, label: 'Dernière tenue : ${o.pieces.map((p) => p.garment.name).join(', ')}. Ouvrir la lignée', excludeSemantics: true, onTap: () => context.push('/lineage/${o.id}'),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque, onTap: () => context.push('/lineage/${o.id}'),
              child: DecoratedBox(
                decoration: BoxDecoration(color: MuColors.isDark ? MuColors.support : null, borderRadius: MuRadius.card),
                child: FlatLay(pieces: o.pieces, placements: o.placements, background: false, highlightInherited: false),
              ),
            ),
          ))),
        ]),
      ),
    ]);
  }
}

String countLine(int n, String one, String many) => '$n ${n > 1 ? many : one}';

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key, required this.profile, this.latest});
  final PublicProfile profile;
  final Outfit? latest;
  @override
  Widget build(BuildContext context) {
    final p = profile;
    return Padding(
      padding: const EdgeInsets.fromLTRB(MuSpace.lg, 0, MuSpace.lg, MuSpace.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ProfileOpening(
          handle: p.user.handle, handleKey: const Key('user.handle'), latest: latest, bio: p.bio,
          tags: [if (p.isPrivate) 'Privé', 'Niv. ${p.user.level} · ${p.user.rank}'],
          lines: [
            (countLine(p.outfits, 'tenue', 'tenues'), null), (countLine(p.rootsStarted, 'racine', 'racines'), null),
            (countLine(p.followers, 'abonné·e', 'abonné·es'), const Key('user.followers')), (countLine(p.following, 'abonnement', 'abonnements'), null),
          ],
        ),
        if (p.dna.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text('ADN de style, calculé sur ses pièces publiées', style: MuText.label),
          const SizedBox(height: 2),
          Text([for (final (name, pct) in p.dna.take(4)) '$name $pct %'].join(', '), style: MuText.body),
        ],
      ]),
    );
  }
}

final savesProvider = AsyncNotifierProvider.autoDispose<PagedOutfits, OutfitPages>(
    () => PagedOutfits((api, cursor) => api.saves(cursor: cursor)));

class SavesScreen extends ConsumerWidget {
  const SavesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(backgroundColor: MuColors.bg, title: Text('Favoris', style: MuText.h2)),
        body: CustomScrollView(slivers: [
          OutfitGrid(
            pages: ref.watch(savesProvider), keyPrefix: 'saves.outfit', empty: 'Touche Favori dans le fil pour retrouver une tenue ici.', action: ('Voir le fil', () => context.go('/')),
            onMore: () => ref.read(savesProvider.notifier).more(), onRetry: () => ref.invalidate(savesProvider),
          ),
        ]),
      );
}
