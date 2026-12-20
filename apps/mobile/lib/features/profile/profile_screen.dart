import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/ui.dart';

final myOutfitsProvider = FutureProvider.autoDispose<List<Outfit>>((ref) => ref.read(apiProvider).myOutfits());

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider).value;
    final outfits = ref.watch(myOutfitsProvider);
    if (me == null) return const SizedBox.shrink();
    return RefreshIndicator(
      color: MuColors.acc,
      onRefresh: () async {
        await ref.read(sessionProvider.notifier).refreshMe();
        ref.invalidate(myOutfitsProvider);
      },
      child: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                MuTag('NIV. ${me.user.level} · ${me.user.rank}', color: MuColors.acc),
                const Spacer(),
                TextButton(key: const Key('profile.logout'), onPressed: () => ref.read(sessionProvider.notifier).logout(), child: const Text('DÉCONNEXION', style: MuText.monoSm)),
              ]),
              const SizedBox(height: 8),
              Text('@${me.user.handle}'.toUpperCase(), key: const Key('profile.handle'), style: MuText.d1),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final u in me.universes) MuTag(u)]),
              const SizedBox(height: 16),
              Row(children: [
                _Stat('${me.outfits}', 'TENUES'),
                _Stat('${me.mutations}', 'MUTATIONS'),
              ]),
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
                            Positioned.fill(child: FlatLay(pieces: o.pieces, compact: true)),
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
  const _Stat(this.value, this.label);
  final String value, label;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(value, style: MuText.d2), Text(label, style: MuText.monoSm)]),
      );
}
