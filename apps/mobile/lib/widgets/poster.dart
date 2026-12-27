import 'dart:ui' as ui;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:material_ui/material_ui.dart';
import '../core/png_export.dart';
import '../core/theme.dart';
import 'ui.dart';

/// Aperçu exact d'une affiche 9:16, enregistrée en 1080 × 1920. [child] occupe 360 × 640.
class Poster extends StatefulWidget {
  const Poster({super.key, required this.filename, required this.child});
  final String filename;
  final Widget child;
  @override
  State<Poster> createState() => _PosterState();
}

class _PosterState extends State<Poster> {
  final _boundary = GlobalKey();
  bool _busy = false;

  /// Toutes les images de l'affiche sont chargées avant la capture, à la taille où elles s'affichent.
  Future<bool> _loaded() async {
    final images = <ImageProvider>{};
    void visit(Element e) {
      final w = e.widget;
      if (w is Image) images.add(w.image);
      e.visitChildren(visit);
    }
    _boundary.currentContext!.visitChildElements(visit);
    var complete = true;
    await Future.wait([for (final i in images) precacheImage(i, context, onError: (_, _) => complete = false)]).timeout(const Duration(seconds: 15));
    return complete;
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final complete = await _loaded();
      if (!mounted) return;
      if (!complete) return showError(context, 'Image manquante. Reviens en arrière puis réessaie.');
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final image = await (_boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png).whenComplete(image.dispose);
      if (bytes == null) throw StateError('Encodage PNG impossible');
      final saved = await exportPng(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes), widget.filename);
      if (mounted && saved) showNote(context, 'Poster enregistré');
    } catch (_) {
      if (mounted) showError(context, 'Impossible d’enregistrer le poster.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(MuSpace.md),
        child: Column(children: [
          Expanded(
            child: FittedBox(
              child: RepaintBoundary(
                key: _boundary,
                child: MediaQuery.withNoTextScaling(
                  child: SizedBox(width: 360, height: 640, child: ColoredBox(color: MuColors.s1, child: Padding(padding: const EdgeInsets.all(MuSpace.lg), child: widget.child))),
                ),
              ),
            ),
          ),
          Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Text('PNG · 1080 × 1920 · sans pseudo', style: MuText.sm)),
          MuButton('Enregistrer', key: const Key('dna.save'), loading: _busy, onPressed: _save),
        ]),
      );
}
