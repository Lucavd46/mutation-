import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../social/collections_screen.dart' show RetryMessage;
import 'piece_frame.dart';

typedef PieceBranch = ({String id, String? through, int? max});

/// Toute la branche, page par page ; arrêtée à `max` pour rejouer le résultat d'un Drop.
final pieceBranchProvider = FutureProvider.autoDispose.family<(PieceLife, List<LineageNode>), PieceBranch>((ref, r) async {
  ref.watch(accountIdProvider); // les porteurs visibles dépendent du lecteur
  final api = ref.read(apiProvider);
  final life = await api.piece(r.id, through: r.through, limit: 100);
  final steps = [for (final s in life.steps) s.node];
  var cursor = life.nextCursor;
  while (cursor != null && (r.max == null || steps.last.generation < r.max!)) {
    final page = await api.piece(r.id, cursor: cursor, limit: 100);
    steps.addAll([for (final s in page.steps) s.node]);
    cursor = page.nextCursor;
  }
  return (life, r.max == null ? steps : steps.where((n) => n.generation <= r.max!).toList());
});

class PieceReplayScreen extends ConsumerWidget {
  const PieceReplayScreen({super.key, required this.pieceId, this.through, this.maxGeneration});
  final String pieceId;
  final String? through;
  final int? maxGeneration;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = (id: pieceId, through: through, max: maxGeneration);
    return Scaffold(
      appBar: AppBar(title: Text('REPLAY', style: MuText.mono.copyWith(color: MuColors.cobaltText))),
      body: SafeArea(
        child: switch (ref.watch(pieceBranchProvider(request))) {
          AsyncData(value: (final life, final steps)) => _Replay(life: life, steps: steps),
          AsyncError(:final error) => Center(child: RetryMessage(error, onRetry: () => ref.invalidate(pieceBranchProvider(request)))),
          _ => const Center(child: CircularProgressIndicator(color: MuColors.acc)),
        },
      ),
    );
  }
}

class _Replay extends StatefulWidget {
  const _Replay({required this.life, required this.steps});
  final PieceLife life;
  final List<LineageNode> steps;
  @override
  State<_Replay> createState() => _ReplayState();
}

class _ReplayState extends State<_Replay> {
  int _frame = 0;
  Timer? _timer;
  List<LineageNode> get _steps => widget.steps;
  bool get _last => _frame == _steps.length - 1;

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  void _move(int by) => setState(() { _stop(); _frame += by; });

  void _toggle() => setState(() {
        if (_timer != null) return _stop();
        if (_last) _frame = 0;
        _timer = Timer.periodic(const Duration(milliseconds: 1500), (_) => setState(() {
              _frame++;
              if (_last) _stop();
            }));
      });

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = _steps[_frame];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Les commandes restent à l'écran : c'est la tenue qui s'adapte à la hauteur.
      Expanded(
        child: LayoutBuilder(builder: (_, c) => ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), children: [
              Text(familyLabel(widget.life.garment.family), style: MuText.mono),
              Text(widget.life.garment.name.toUpperCase(), style: MuText.d2),
              const SizedBox(height: 8),
              Text('G${_steps.first.generation} → G${_steps.last.generation} · ${_steps.length} GÉNÉRATION${_steps.length > 1 ? 'S' : ''}', style: MuText.mono.copyWith(color: MuColors.acc)),
              const SizedBox(height: 12),
              SizedBox(
                height: (c.maxHeight - 150).clamp(220, (c.maxWidth - 32) / .94).toDouble(),
                child: PieceFrame(pieceId: widget.life.id, garment: widget.life.garment, node: n),
              ),
            ])),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LinearProgressIndicator(value: (_frame + 1) / _steps.length, semanticsLabel: 'Progression du replay'),
          const SizedBox(height: 12),
          Semantics(liveRegion: true, child: Text('G${n.generation}  /  ${wearerName(n)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.h2)),
          if (_steps.length > 1)
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              IconButton(tooltip: 'Précédente', onPressed: _frame == 0 ? null : () => _move(-1), icon: const Icon(Icons.skip_previous)),
              IconButton(
                key: const Key('dna.play'),
                tooltip: _timer != null ? 'Pause' : _last ? 'Rejouer' : 'Lire',
                onPressed: _toggle, iconSize: 40, color: MuColors.acc,
                icon: Icon(_timer != null ? Icons.pause_circle : _last ? Icons.replay : Icons.play_circle),
              ),
              IconButton(tooltip: 'Suivante', onPressed: _last ? null : () => _move(1), icon: const Icon(Icons.skip_next)),
            ]),
        ]),
      ),
    ]);
  }
}
