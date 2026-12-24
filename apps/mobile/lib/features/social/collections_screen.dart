import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/api.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/ui.dart';
import 'paged_outfits.dart';

final collectionsProvider = FutureProvider.autoDispose<List<CollectionInfo>>((ref) async =>
    ref.watch(accountIdProvider) == null ? const [] : ref.read(apiProvider).collections());

final _collectionOutfits = AsyncNotifierProvider.autoDispose.family<PagedOutfits, OutfitPages, String>(
    (id) => PagedOutfits((api, cursor) => api.collectionOutfits(id, cursor: cursor)));

/// Saisie d'un titre (création ou renommage). Renvoie null si annulé, vide ou inchangé.
Future<String?> _askTitle(BuildContext context, {required String heading, required String action, String initial = ''}) async {
  var title = initial;
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      backgroundColor: MuColors.s1,
      shape: const RoundedRectangleBorder(side: BorderSide(color: MuColors.line2)),
      title: Text(heading, style: MuText.d3),
      content: TextFormField(
        key: const Key('collection.title'), initialValue: initial, autofocus: true, maxLength: 60, style: MuText.body,
        decoration: const InputDecoration(labelText: 'NOM'),
        onChanged: (v) => title = v, onFieldSubmitted: (_) => Navigator.pop(d, true),
      ),
      actions: [
        TextButton(style: _action, onPressed: () => Navigator.pop(d, false), child: Text('ANNULER', style: MuText.mono.copyWith(color: MuColors.tx))),
        TextButton(key: const Key('collection.title.ok'), style: _action, onPressed: () => Navigator.pop(d, true), child: Text(action, style: MuText.mono.copyWith(color: MuColors.acc))),
      ],
    ),
  );
  title = title.trim();
  return ok != true || title.isEmpty || title == initial ? null : title;
}

final _action = TextButton.styleFrom(minimumSize: const Size(48, 48));

/// Mes collections (privées par défaut), depuis le profil.
class CollectionsScreen extends ConsumerWidget {
  const CollectionsScreen({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final title = await _askTitle(context, heading: 'NOUVELLE COLLECTION', action: 'CRÉER');
    if (title == null || !context.mounted) return;
    try {
      await ref.read(apiProvider).createCollection(title);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
    if (context.mounted) ref.invalidate(collectionsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(
          backgroundColor: MuColors.bg,
          title: const Text('COLLECTIONS', style: MuText.mono),
          actions: [IconButton(key: const Key('collections.new'), tooltip: 'Nouvelle collection', icon: const Icon(Icons.add), onPressed: () => _create(context, ref))],
        ),
        body: SafeArea(
          child: ref.watch(collectionsProvider).when(
                loading: () => const Center(child: CircularProgressIndicator(color: MuColors.acc)),
                error: (e, _) => RetryMessage(e, onRetry: () => ref.invalidate(collectionsProvider)),
                data: (list) => list.isEmpty
                    ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Aucune collection. Dans le fil, touche PLUS puis « Ajouter à une collection ».', style: MuText.sm, textAlign: TextAlign.center)))
                    : ListView.separated(
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final c = list[i];
                          return ListTile(
                            key: Key('collections.item.${c.id}'),
                            minTileHeight: 64,
                            leading: const Icon(Icons.folder_outlined, color: MuColors.tx2),
                            title: Text(c.title, style: MuText.h2, maxLines: 2, overflow: TextOverflow.ellipsis),
                            subtitle: Text('${c.itemsCount} TENUE${c.itemsCount > 1 ? 'S' : ''} · ${c.isPublic ? 'PUBLIQUE' : 'PRIVÉE'}', style: MuText.monoSm),
                            trailing: const Icon(Icons.chevron_right, color: MuColors.tx3),
                            onTap: () async {
                              await context.push('/collections/${c.id}');
                              if (context.mounted) ref.invalidate(collectionsProvider);
                            },
                          );
                        },
                      ),
              ),
        ),
      );
}

/// Contenu d'une collection : ouvrir, retirer une tenue, renommer, supprimer.
class CollectionScreen extends ConsumerWidget {
  const CollectionScreen({super.key, required this.id});
  final String id;

  Future<void> _rename(BuildContext context, WidgetRef ref, String current) async {
    final title = await _askTitle(context, heading: 'RENOMMER', action: 'ENREGISTRER', initial: current);
    if (title == null || !context.mounted) return;
    try {
      await ref.read(apiProvider).renameCollection(id, title);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
    if (context.mounted) ref.invalidate(collectionsProvider);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, String title) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: MuColors.s1,
        shape: const RoundedRectangleBorder(side: BorderSide(color: MuColors.line2)),
        title: Text('SUPPRIMER « ${title.toUpperCase()} » ?', style: MuText.d3),
        content: const Text('La collection disparaît. Les tenues qu\'elle contient restent publiées.', style: MuText.sm),
        actions: [
          TextButton(style: _action, onPressed: () => Navigator.pop(d, false), child: Text('ANNULER', style: MuText.mono.copyWith(color: MuColors.tx))),
          TextButton(key: const Key('collection.delete.confirm'), style: _action, onPressed: () => Navigator.pop(d, true), child: Text('SUPPRIMER', style: MuText.mono.copyWith(color: MuColors.red))),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref.read(apiProvider).deleteCollection(id);
      if (context.mounted) context.pop();
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _remove(BuildContext context, WidgetRef ref, Outfit o) async {
    final list = ref.read(_collectionOutfits(id).notifier);
    try {
      await ref.read(apiProvider).removeFromCollection(id, o.id);
      if (!context.mounted) return;
      list.remove(o.id);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Tenue retirée de la collection', style: MuText.body)));
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Titre lu dans ma liste : aucun second état à garder à jour après un renommage.
    final title = ref.watch(collectionsProvider).value?.where((c) => c.id == id).firstOrNull?.title;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: MuColors.bg,
        title: Text(title ?? 'COLLECTION', key: const Key('collection.heading'), style: MuText.h2),
        actions: [
          if (title != null)
            PopupMenuButton<String>(
              key: const Key('collection.menu'),
              tooltip: 'Gérer la collection',
              onSelected: (v) => v == 'rename' ? _rename(context, ref, title) : _delete(context, ref, title),
              itemBuilder: (_) => const [
                PopupMenuItem(key: Key('collection.rename'), value: 'rename', height: 52, child: Text('Renommer')),
                PopupMenuItem(key: Key('collection.delete'), value: 'delete', height: 52, child: Text('Supprimer')),
              ],
            ),
        ],
      ),
      body: CustomScrollView(slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: 8)),
        OutfitGrid(
          pages: ref.watch(_collectionOutfits(id)), keyPrefix: 'collection.outfit',
          empty: 'Collection vide. Ajoute des tenues depuis le fil : PLUS, puis « Ajouter à une collection ».',
          onMore: () => ref.read(_collectionOutfits(id).notifier).more(),
          onRetry: () => ref.invalidate(_collectionOutfits(id)),
          onRemove: (o) => _remove(context, ref, o),
        ),
      ]),
    );
  }
}

final blockedProvider = FutureProvider.autoDispose<List<UserSummary>>((ref) async =>
    ref.watch(accountIdProvider) == null ? const [] : ref.read(apiProvider).blocks());

/// Comptes bloqués : seul chemin de retour, un profil bloqué n'étant plus consultable.
class BlockedScreen extends ConsumerWidget {
  const BlockedScreen({super.key});

  Future<void> _unblock(BuildContext context, WidgetRef ref, UserSummary u) async {
    final Api api = ref.read(apiProvider);
    try {
      await api.setBlock(u.id, false);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('@${u.handle} est débloqué. Réabonne-toi si tu veux le suivre.', style: MuText.body)));
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
    if (context.mounted) ref.invalidate(blockedProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(backgroundColor: MuColors.bg, title: const Text('COMPTES BLOQUÉS', style: MuText.mono)),
        body: SafeArea(
          child: ref.watch(blockedProvider).when(
                loading: () => const Center(child: CircularProgressIndicator(color: MuColors.acc)),
                error: (e, _) => RetryMessage(e, onRetry: () => ref.invalidate(blockedProvider)),
                data: (list) => list.isEmpty
                    ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Tu n\'as bloqué personne.', style: MuText.sm, textAlign: TextAlign.center)))
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, i) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(children: [
                            Expanded(child: Text('@${list[i].handle}', style: MuText.body, overflow: TextOverflow.ellipsis)),
                            const SizedBox(width: 12),
                            MuButton('Débloquer', key: Key('blocked.unblock.${list[i].id}'), primary: false, expand: false, onPressed: () => _unblock(context, ref, list[i])),
                          ]),
                        ),
                      ),
              ),
        ),
      );
}

/// Erreur de lecture pleine page, avec une issue.
class RetryMessage extends StatelessWidget {
  const RetryMessage(this.error, {super.key, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$error', style: MuText.sm, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            MuButton('Réessayer', key: const Key('retry'), primary: false, expand: false, onPressed: onRetry),
          ]),
        ),
      );
}
