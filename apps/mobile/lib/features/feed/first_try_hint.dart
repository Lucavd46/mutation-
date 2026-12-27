import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/session.dart';
import '../../core/theme.dart';

/// Aide au premier essai : proposée à un invité ou à un compte sans mutation, fermée pour de bon sur cet appareil.
class FirstTryHidden extends AsyncNotifier<bool> {
  static const _key = 'guide.firstTry';
  @override
  Future<bool> build() async => await ref.read(apiProvider).store.read(_key) == 'closed';
  void close() {
    state = const AsyncData(true);
    ref.read(apiProvider).store.write(_key, 'closed');
  }
}

final firstTryHiddenProvider = AsyncNotifierProvider<FirstTryHidden, bool>(FirstTryHidden.new);

/// « Garde une pièce. Change le reste. » Une ligne au-dessus du fil, facultative.
class FirstTryHint extends ConsumerWidget {
  const FirstTryHint({super.key, required this.outfitId, this.onReturn});
  final String outfitId;
  final VoidCallback? onReturn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider).value;
    final hidden = ref.watch(firstTryHiddenProvider).value ?? true;
    // Sous 600 dp de haut, la ligne prendrait la place des boutons de la tenue : MUTER suffit.
    if (MediaQuery.sizeOf(context).height < 600) return const SizedBox.shrink();
    if (hidden || (me?.mutations ?? 0) > 0) return const SizedBox.shrink();
    Future<void> open() async {
      await context.push('/try/$outfitId');
      onReturn?.call();
    }
    return Container(
      decoration: BoxDecoration(color: MuColors.s1, border: Border(bottom: BorderSide(color: MuColors.line))),
      child: Row(children: [
        Expanded(child: Semantics(
          button: true, label: 'Garde une pièce. Change le reste. Essayer', excludeSemantics: true, onTap: open,
          child: InkWell(
            key: const Key('feed.guide'),
            onTap: open,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(MuSpace.lg, 6, MuSpace.sm, 6),
                child: Align(alignment: Alignment.centerLeft, child: Text.rich(TextSpan(children: [
                  const TextSpan(text: 'Garde une pièce. Change le reste. '),
                  TextSpan(text: 'Essayer', style: MuText.label.copyWith(color: MuColors.tx, decoration: TextDecoration.underline)),
                ]), style: MuText.sm.copyWith(color: MuColors.tx))),
              ),
            ),
          ),
        )),
        IconButton(
          key: const Key('feed.guide.close'), tooltip: 'Masquer cette aide', constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: Icon(MuIcons.close, size: 20, color: MuColors.tx2), onPressed: () => ref.read(firstTryHiddenProvider.notifier).close(),
        ),
      ]),
    );
  }
}
