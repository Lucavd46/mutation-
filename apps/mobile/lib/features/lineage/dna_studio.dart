import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api.dart';
import '../../core/models.dart';
import '../../core/png_export.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/ui.dart';
import 'transmission.dart';

class DnaTools extends StatelessWidget {
  const DnaTools({
    super.key,
    required this.nodes,
    required this.paths,
    required this.selected,
    required this.code,
  });
  final List<LineageNode> nodes;
  final List<Transmission> paths;
  final String selected;
  final String? code;

  @override
  Widget build(BuildContext context) {
    final current = nodes.where((n) => n.id == selected).firstOrNull;
    final options = [...paths]
      ..sort((a, b) {
        final left = a.steps.any((n) => n.id == selected);
        final right = b.steps.any((n) => n.id == selected);
        return left == right
            ? b.steps.length.compareTo(a.steps.length)
            : left
            ? -1
            : 1;
      });
    void open(String title, Widget child) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (ctx) => Scaffold(
            appBar: AppBar(title: Text(title.toUpperCase(), style: MuText.mono)),
            body: SafeArea(child: child),
          ),
        ),
      );
    }

    Widget action(String id, String label, IconData icon, VoidCallback onTap) {
      return Expanded(
        child: TextButton(
          key: Key('dna.$id'),
          onPressed: onTap,
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 64),
            padding: const EdgeInsets.symmetric(horizontal: 2),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: MuText.mono.copyWith(color: MuColors.tx),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        if (options.isEmpty)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'Le passeport et le replay se débloquent dès la première transmission visible.',
              style: MuText.sm,
              textAlign: TextAlign.center,
            ),
          ),
        Row(
          children: [
            if (options.isNotEmpty) ...[
              action(
                'compare',
                'Comparer',
                Icons.compare,
                () => open(
                  'AVANT / APRÈS',
                  _Journey(
                    paths: options,
                    selected: selected,
                    mode: _Mode.compare,
                  ),
                ),
              ),
              action(
                'passport',
                'Passeport',
                Icons.book_outlined,
                () => open(
                  'PASSEPORT',
                  _Journey(
                    paths: options,
                    selected: selected,
                    mode: _Mode.passport,
                  ),
                ),
              ),
              action(
                'replay',
                'Replay',
                Icons.play_circle_outline,
                () => open(
                  'SURVIVOR',
                  _Journey(
                    paths: options,
                    selected: selected,
                    mode: _Mode.replay,
                  ),
                ),
              ),
            ],
            if (current != null && current.exportable)
              action(
                'poster',
                'Poster',
                Icons.download_outlined,
                () => open('POSTER 9:16', _Poster(node: current, code: code)),
              ),
          ],
        ),
      ],
    );
  }
}

enum _Mode { compare, passport, replay }

class _Journey extends StatefulWidget {
  const _Journey({
    required this.paths,
    required this.selected,
    required this.mode,
  });
  final List<Transmission> paths;
  final String selected;
  final _Mode mode;
  @override
  State<_Journey> createState() => _JourneyState();
}

class _JourneyState extends State<_Journey> {
  int index = 0;
  @override
  Widget build(BuildContext context) {
    final path = widget.paths[index];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(familyLabel(path.garment.family), style: MuText.mono),
        Text(path.garment.name.toUpperCase(), style: MuText.d2),
        const SizedBox(height: 8),
        if (widget.paths.length > 1)
          DropdownButton<int>(
            isExpanded: true,
            value: index,
            items: [
              for (final (i, p) in widget.paths.indexed)
                DropdownMenuItem(
                  value: i,
                  child: Text(
                    '${i + 1} · ${p.garment.name} · ${p.span} · @${p.steps.last.author?.handle ?? "anonyme"}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => index = v);
            },
          ),
        Text(
          '${path.span}   /   ${path.steps.length} GÉNÉRATIONS VISIBLES',
          style: MuText.mono.copyWith(color: MuColors.acc),
        ),
        const SizedBox(height: 16),
        switch (widget.mode) {
          _Mode.compare => _Compare(
            key: ValueKey(index),
            path: path,
            selected: widget.selected,
          ),
          _Mode.passport => _Passport(path: path),
          _Mode.replay => _Replay(key: ValueKey(index), path: path),
        },
      ],
    );
  }
}

class _Compare extends StatefulWidget {
  const _Compare({super.key, required this.path, required this.selected});
  final Transmission path;
  final String selected;
  @override
  State<_Compare> createState() => _CompareState();
}

class _CompareState extends State<_Compare> {
  late final steps = widget.path.steps;
  int before = 0;
  late int after = steps.indexWhere((s) => s.id == widget.selected) > 0
      ? steps.indexWhere((s) => s.id == widget.selected)
      : steps.length - 1;
  double ratio = .5;

  @override
  Widget build(BuildContext context) {
    final a = steps[before], b = steps[after];
    Widget choose(bool first) => Expanded(
      child: DropdownButton<int>(
        isExpanded: true,
        value: first ? before : after,
        items: [
          for (final (i, s) in steps.indexed)
            DropdownMenuItem(
              value: i,
              enabled: first ? i < after : i > before,
              child: Text(
                'G${s.generation} · @${s.author?.handle ?? "anonyme"}',
                style: MuText.sm,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (v) {
          if (v == null) return;
          setState(() {
            if (first) {
              before = v;
            } else {
              after = v;
            }
          });
        },
      ),
    );
    Widget look(LineageNode node) => FlatLay(
      placements: node.placements,
      pieces: [
        for (final p in node.pieces)
          Piece(
            garment: p.garment,
            isInherited: p.garment.id == widget.path.garment.id,
          ),
      ],
      compact: true,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            choose(true),
            const Icon(Icons.arrow_forward),
            choose(false),
          ],
        ),
        AspectRatio(
          aspectRatio: .88,
          child: LayoutBuilder(
            builder: (context, c) {
              return GestureDetector(
                onHorizontalDragUpdate: (d) => setState(
                  () => ratio = (d.localPosition.dx / c.maxWidth)
                      .clamp(0, 1)
                      .toDouble(),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    look(b),
                    ClipRect(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: c.maxWidth * ratio,
                          child: ClipRect(
                            child: OverflowBox(
                              alignment: Alignment.centerLeft,
                              minWidth: c.maxWidth,
                              maxWidth: c.maxWidth,
                              child: look(a),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 0,
                      bottom: 0,
                      left: c.maxWidth * ratio - 1,
                      width: 2,
                      child: const ColoredBox(color: MuColors.tx),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        Slider(
          key: const Key('dna.slider'),
          value: ratio,
          onChanged: (r) => setState(() => ratio = r),
          semanticFormatterCallback: (v) =>
              '${(100 * v).round()} pour cent avant',
        ),
        Text(
          'PIÈCE TRANSMISE · ${widget.path.garment.name}',
          style: MuText.mono.copyWith(color: MuColors.acc),
        ),
        const SizedBox(height: 12),
        for (final p in b.pieces)
          if (!a.pieces.any((q) => p.garment.id == q.garment.id))
            Text('+  ${p.garment.name}', style: MuText.body),
        for (final p in a.pieces)
          if (!b.pieces.any((q) => p.garment.id == q.garment.id))
            Text('−  ${p.garment.name}', style: MuText.sm),
      ],
    );
  }
}

class _Passport extends StatelessWidget {
  const _Passport({required this.path});
  final Transmission path;
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final (i, n) in path.steps.indexed)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: MuColors.s1,
              border: Border.all(color: MuColors.line2),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 76,
                  height: 100,
                  child: FlatLay(placements: n.placements, pieces: n.pieces, compact: true, marks: false),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'G${n.generation}',
                        style: MuText.d2.copyWith(color: MuColors.acc),
                      ),
                      Text(
                        '@${n.author?.handle ?? "anonyme"}',
                        style: MuText.body,
                      ),
                      Text(
                        i == 0
                            ? 'DÉPART VISIBLE'
                            : 'TRANSMISSION ${i.toString().padLeft(2, '0')}',
                        style: MuText.mono,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Replay extends ConsumerStatefulWidget {
  const _Replay({super.key, required this.path});
  final Transmission path;
  @override
  ConsumerState<_Replay> createState() => _ReplayState();
}

class _ReplayState extends ConsumerState<_Replay> {
  int frame = 0;
  Timer? timer;
  List<LineageNode> get steps => widget.path.steps;
  bool get last => frame == steps.length - 1;

  void stop() {
    timer?.cancel();
    timer = null;
  }

  void toggle() {
    setState(() {
      if (timer != null) {
        stop();
        return;
      }
      if (last) frame = 0;
      timer = Timer.periodic(const Duration(milliseconds: 1500), (_) {
        setState(() {
          frame++;
          if (last) stop();
        });
      });
    });
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = steps[frame];
    final hero = widget.path.garment;
    final rest = n.pieces.where((p) => p.garment.id != hero.id).toList();
    Widget render(Garment garment, {bool kept = false}) => FlatLayPiece(
      piece: Piece(garment: garment, isInherited: kept),
      url: garment.imagePath == null
          ? null
          : ref.watch(apiProvider).imageUrl(garment.imagePath!),
      highlight: kept,
      compact: true,
    );
    return Column(
      children: [
        AspectRatio(
          aspectRatio: .94,
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Positioned.fill(child: FlatLayBackground()),
              const Positioned.fill(child: FlatLayMarks()),
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 320),
                  child: Column(
                    key: ValueKey(frame),
                    children: [
                      for (final row in [0, 1]) ...[
                        if (row == 1) const Spacer(flex: 5),
                        Expanded(
                          flex: 3,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              for (final (i, p) in rest.indexed)
                                if (i % 2 == row)
                                  Flexible(
                                    child: Padding(
                                      padding: const EdgeInsets.all(8),
                                      child: render(p.garment),
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              FractionallySizedBox(
                widthFactor: .55,
                heightFactor: .43,
                child: render(hero, kept: true),
              ),
            ],
          ),
        ),
        LinearProgressIndicator(
          value: (frame + 1) / steps.length,
          semanticsLabel: 'Progression du replay',
        ),
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Text(
            'G${n.generation}  /  @${n.author?.handle ?? "anonyme"}',
            style: MuText.h2,
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              tooltip: 'Précédente',
              onPressed: frame == 0
                  ? null
                  : () => setState(() {
                      stop();
                      frame--;
                    }),
              icon: const Icon(Icons.skip_previous),
            ),
            IconButton(
              key: const Key('dna.play'),
              tooltip: timer != null
                  ? 'Pause'
                  : last
                  ? 'Rejouer'
                  : 'Lire',
              onPressed: toggle,
              iconSize: 40,
              color: MuColors.acc,
              icon: Icon(
                timer != null
                    ? Icons.pause_circle
                    : last
                    ? Icons.replay
                    : Icons.play_circle,
              ),
            ),
            IconButton(
              tooltip: 'Suivante',
              onPressed: last
                  ? null
                  : () => setState(() {
                      stop();
                      frame++;
                    }),
              icon: const Icon(Icons.skip_next),
            ),
          ],
        ),
      ],
    );
  }
}

class _Poster extends ConsumerStatefulWidget {
  const _Poster({required this.node, required this.code});
  final LineageNode node;
  final String? code;
  @override
  ConsumerState<_Poster> createState() => _PosterState();
}

class _PosterState extends ConsumerState<_Poster> {
  final boundaryKey = GlobalKey();
  bool busy = false;
  Future<void> save() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      // Wait for the same image providers as FlatLay before capturing the frame.
      final api = ref.read(apiProvider);
      var missing = false;
      final urls = widget.node.pieces
          .map((p) => p.garment.imagePath)
          .whereType<String>()
          .map(api.imageUrl);
      await Future.wait([
        for (final url in urls)
          precacheImage(
            NetworkImage(url, headers: Api.imageHeaders(url)),
            context,
            onError: (error, stack) => missing = true,
          ),
      ]).timeout(const Duration(seconds: 15));
      if (!mounted) return;
      if (missing) {
        showError(
          context,
          'Image manquante. Recharge la lignée puis réessaie.',
        );
        return;
      }
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final boundary =
          boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image
          .toByteData(format: ui.ImageByteFormat.png)
          .whenComplete(image.dispose);
      if (bytes == null) throw StateError('Encodage PNG impossible');
      if (!mounted) return;
      final saved = await exportPng(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        'mutation-g${widget.node.generation}.png',
      );
      if (mounted && saved) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Poster enregistré')));
      }
    } catch (_) {
      if (mounted) showError(context, 'Impossible d’enregistrer le poster.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final node = widget.node;
    final inherited = node.pieces.where((p) => p.isInherited).firstOrNull;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Expanded(
            child: FittedBox(
              child: RepaintBoundary(
                key: boundaryKey,
                child: MediaQuery.withNoTextScaling(
                  child: SizedBox(
                    width: 360,
                    height: 640,
                    child: ColoredBox(
                      color: MuColors.s1,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'MUTATION   /   FASHION DNA',
                              style: MuText.mono.copyWith(color: MuColors.tx),
                            ),
                            const SizedBox(height: 12),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                widget.code ?? 'ORIGINAL',
                                style: MuText.d1,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Expanded(
                              child: FlatLay(
                                placements: node.placements,
                                pieces: node.pieces,
                                compact: true,
                                fullResolution: true, // exporté en 1080 × 1920
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'G${node.generation}',
                              style: MuText.hero.copyWith(color: MuColors.acc),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              inherited == null
                                  ? 'À TOI DE LA MUTER'
                                  : 'HÉRITÉE   /   ${inherited.garment.name.toUpperCase()}',
                              style: MuText.mono,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text('PNG · 1080 × 1920 · sans pseudo', style: MuText.sm),
          ),
          MuButton(
            'Enregistrer',
            key: const Key('dna.save'),
            loading: busy,
            onPressed: save,
          ),
        ],
      ),
    );
  }
}
