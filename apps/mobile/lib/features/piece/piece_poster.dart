import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/poster.dart';
import '../../widgets/ui.dart';
import '../social/collections_screen.dart' show RetryMessage;
import 'piece_replay.dart';

const _maxWearers = 8;

/// Au plus huit porteurs, le premier et le dernier toujours compris, répartis sur toute la chaîne.
List<LineageNode> posterWearers(List<LineageNode> steps) {
  final shown = steps.where((n) => n.exportable).toList();
  if (shown.length <= _maxWearers) return shown;
  return [for (var i = 0; i < _maxWearers; i++) shown[(i * (shown.length - 1) / (_maxWearers - 1)).round()]];
}

/// SURVIVOR : la chaîne sur une affiche. La pièce au centre, ses porteurs autour, aucun pseudo (D-058).
class PiecePosterScreen extends ConsumerWidget {
  const PiecePosterScreen({super.key, required this.pieceId, this.through});
  final String pieceId;
  final String? through;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final branch = pieceBranchProvider((id: pieceId, through: through, max: null));
    return Scaffold(
      appBar: AppBar(title: Text('AFFICHE', style: MuText.mono.copyWith(color: MuColors.cobaltText))),
      body: SafeArea(
        child: switch (ref.watch(branch)) {
          AsyncData(value: (final life, _)) when !life.exportable => const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Cette pièce vient d\'un dressing privé : elle n\'a pas d\'affiche.', textAlign: TextAlign.center, style: MuText.body))),
          AsyncData(value: (final life, final steps)) => Poster(filename: 'mutation-${life.lineageCode ?? 'piece'}.png', child: _Sheet(life: life, wearers: posterWearers(steps))),
          AsyncError(:final error) => Center(child: RetryMessage(error, onRetry: () => ref.invalidate(branch))),
          _ => const Center(child: CircularProgressIndicator(color: MuColors.acc)),
        },
      ),
    );
  }
}

class _Sheet extends ConsumerWidget {
  const _Sheet({required this.life, required this.wearers});
  final PieceLife life;
  final List<LineageNode> wearers;

  Widget _column(List<LineageNode> nodes) => SizedBox(
        width: 76,
        child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          for (final n in nodes)
            Flexible(
              child: AspectRatio(
                aspectRatio: .78,
                child: Stack(fit: StackFit.expand, children: [
                  FlatLay(pieces: n.pieces, placements: n.placements, compact: true, marks: false),
                  Align(alignment: Alignment.topLeft, child: ColoredBox(color: MuColors.bg, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1), child: Text(genLabel(n.generation), style: MuText.monoSm.copyWith(color: MuColors.tx))))),
                ]),
              ),
            ),
        ]),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final left = (wearers.length / 2).ceil(), g = life.garment;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('MUTATION   /   SURVIVOR', style: MuText.mono.copyWith(color: MuColors.tx)),
      const SizedBox(height: 10),
      SizedBox(height: 42, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(g.name.toUpperCase(), style: MuText.d2))),
      const SizedBox(height: 10),
      Expanded(
        child: Stack(children: [
          const Positioned.fill(child: FlatLayBackground()),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _column(wearers.take(left).toList()),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: FlatLayPiece(
                      piece: Piece(garment: g, isInherited: true), url: g.imagePath == null ? null : ref.watch(apiProvider).imageUrl(g.imagePath!),
                      highlight: true, compact: false, fullResolution: true,
                    ),
                  ),
                ),
              ),
              _column(wearers.skip(left).toList()),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 10),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('${life.generations}', style: MuText.hero.copyWith(color: MuColors.acc)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(life.generations > 1 ? 'GÉNÉRATIONS' : 'GÉNÉRATION', style: MuText.d3),
            Text('${life.stylists} STYLISTE${life.stylists > 1 ? 'S' : ''}${life.lineageCode == null ? '' : ' · ${life.lineageCode}'}', key: const Key('poster.stats'), style: MuText.mono.copyWith(color: MuColors.tx)),
          ]),
        ),
      ]),
    ]);
  }
}
