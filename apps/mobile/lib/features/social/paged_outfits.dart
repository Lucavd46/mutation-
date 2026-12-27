import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/api.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/ui.dart';

/// Tenues déjà chargées d'une liste paginée par curseur.
class OutfitPages {
  const OutfitPages(this.items, this.next, {this.loading = false, this.error});
  final List<Outfit> items;
  final String? next;
  final bool loading;
  /// Échec de la page suivante seulement : les tenues déjà chargées restent affichées.
  final Object? error;
}

typedef OutfitPageLoader = Future<(List<Outfit>, String?)> Function(Api api, String? cursor);

/// Liste paginée propre au compte connecté : vide et sans appel réseau pour un invité si [personal].
class PagedOutfits extends AsyncNotifier<OutfitPages> {
  PagedOutfits(this.load, {this.personal = true});
  final OutfitPageLoader load;
  final bool personal;

  @override
  Future<OutfitPages> build() async {
    final account = ref.watch(accountIdProvider);
    ref.listen(deletedOutfitProvider, (_, id) { if (id != null) remove(id); });
    ref.listen(blockedUserProvider, (_, id) { if (id != null) _removeWhere((o) => o.author?.id == id); });
    if (personal && account == null) return const OutfitPages([], null);
    final (items, next) = await load(ref.read(apiProvider), null);
    return OutfitPages(items, next);
  }

  Future<void> more() async {
    final cur = state.value;
    if (cur == null || cur.next == null || cur.loading || state.isLoading) return;
    final pending = OutfitPages(cur.items, cur.next, loading: true);
    state = AsyncData(pending);
    OutfitPages done;
    try {
      final (items, next) = await load(ref.read(apiProvider), cur.next);
      final known = {for (final o in cur.items) o.id};
      done = OutfitPages([...cur.items, ...items.where((o) => !known.contains(o.id))], next);
    } catch (e) {
      done = OutfitPages(cur.items, cur.next, error: e);
    }
    // Rechargée ou modifiée entre-temps : cette réponse ne correspond plus à la liste affichée.
    if (!ref.mounted || state.isLoading) return;
    if (identical(state.value, pending)) {
      state = AsyncData(done);
    } else if (state.value?.loading == true) {
      state = AsyncData(OutfitPages(state.value!.items, state.value!.next));
    }
  }

  void remove(String id) => _removeWhere((o) => o.id == id);

  void _removeWhere(bool Function(Outfit) test) {
    final cur = state.value;
    if (cur == null || state.isLoading) return;
    state = AsyncData(OutfitPages([for (final o in cur.items) if (!test(o)) o], cur.next, loading: cur.loading, error: cur.error));
  }
}

/// Grille 2 colonnes de tenues (profil, favoris, collection), avec suite chargée en défilant.
class OutfitGrid extends StatelessWidget {
  const OutfitGrid({super.key, required this.pages, required this.keyPrefix, required this.onMore, required this.onRetry, this.onRemove, this.empty = 'Pas encore de tenue.', this.action});
  final AsyncValue<OutfitPages> pages;
  final String keyPrefix, empty;
  /// Que faire quand la grille est vide (libellé, geste).
  final (String, VoidCallback)? action;
  final VoidCallback onMore, onRetry;
  /// Bouton « Retirer » sur chaque tenue (collections).
  final ValueChanged<Outfit>? onRemove;

  Widget _message(Object text, {VoidCallback? retry, (String, VoidCallback)? action}) => SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            Text('$text', style: MuText.sm, textAlign: TextAlign.center),
            if (retry != null) ...[
              const SizedBox(height: 12),
              MuButton('Réessayer', key: Key('$keyPrefix.retry'), primary: false, expand: false, onPressed: retry),
            ],
            if (action != null) ...[
              const SizedBox(height: 16),
              MuButton(action.$1, key: Key('$keyPrefix.empty'), expand: false, onPressed: action.$2),
            ],
          ]),
        ),
      );

  static const _spinner = SliverToBoxAdapter(child: Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(color: MuColors.acc))));

  @override
  Widget build(BuildContext context) => pages.when(
        loading: () => _spinner,
        error: (e, _) => _message(e, retry: onRetry),
        data: (p) {
          void more() { if (p.next != null && !p.loading && p.error == null) scheduleMicrotask(onMore); }
          if (p.items.isEmpty) {
            if (p.next == null) return _message(empty, action: action);
            more(); // tout ce qui était chargé a été retiré
          }
          return SliverMainAxisGroup(slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                  sliver: SliverGrid.builder(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 9 / 14),
                    itemCount: p.items.length,
                    itemBuilder: (context, i) {
                      if (i >= p.items.length - 4) more();
                      return _tile(context, p.items[i]);
                    },
                  ),
                ),
                if (p.error != null)
                  _message('Suite indisponible. ${p.error}', retry: onMore)
                else if (p.next != null)
                  _spinner,
              ]);
        },
      );

  Widget _tile(BuildContext context, Outfit o) => Stack(children: [
        Positioned.fill(
          child: Semantics(
            button: true, label: 'Tenue ${genLabel(o.generation)} de ${o.author?.handle ?? 'styliste anonyme'}, ouvrir la lignée',
            child: InkWell(
              key: Key('$keyPrefix.${o.id}'),
              onTap: () => context.push('/lineage/${o.id}'),
              child: Container(
                decoration: BoxDecoration(border: Border.all(color: MuColors.line)),
                child: Stack(children: [
                  Positioned.fill(top: 32, bottom: 30, child: FlatLay(pieces: o.pieces, placements: o.placements, compact: true, marks: false)),
                  Positioned(left: 8, top: 6, child: Text(genLabel(o.generation), style: MuText.d3.copyWith(color: o.generation > 0 ? MuColors.acc : MuColors.tx))),
                  if (o.lineageCode != null) Positioned(left: 8, bottom: 6, child: MuTag(o.lineageCode!, color: MuColors.cobaltText)),
                ]),
              ),
            ),
          ),
        ),
        if (onRemove != null)
          Positioned(
            right: 0, top: 0,
            child: IconButton(
              key: Key('$keyPrefix.remove.${o.id}'),
              tooltip: 'Retirer de la collection',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.close, color: MuColors.tx),
              onPressed: () => onRemove!(o),
            ),
          ),
      ]);
}
