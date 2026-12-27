import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/next_route.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/ui.dart';
import 'keep_chooser.dart';

/// Premier essai guidé, ouvert aux invités : choisir la pièce sur la tenue, voir ce qu'il reste à trouver,
/// puis composer. Le compte n'est demandé qu'à ce moment-là, et le choix est rendu après la connexion (D-022).
class FirstTryScreen extends ConsumerStatefulWidget {
  const FirstTryScreen({super.key, required this.outfitId});
  final String outfitId;
  @override
  ConsumerState<FirstTryScreen> createState() => _FirstTryState();
}

class _FirstTryState extends ConsumerState<FirstTryScreen> {
  late Future<Outfit> _outfit = _load();
  Garment? _kept, _imposed;

  /// La racine du Drop en cours impose sa pièce : dit ici, pas découvert après la connexion.
  Future<Outfit> _load() async {
    final api = ref.read(apiProvider);
    final drop = api.currentDrop().timeout(const Duration(seconds: 5)).then<Map<String, dynamic>?>((d) => d, onError: (_) => null);
    final o = await api.outfit(widget.outfitId), d = await drop;
    if (d != null && d['status'] == 'live' && d['rootOutfit']['id'] == o.id) {
      _imposed = o.pieces.map((p) => p.garment).where((g) => g.id == d['imposedGarment']['id']).firstOrNull;
    }
    return o;
  }

  void _go({bool ideas = false}) {
    final route = Uri(path: '/mutate/${widget.outfitId}', queryParameters: {'keep': _kept!.id, 'guided': '1', if (ideas) 'ideas': '1'}).toString();
    if (ref.read(sessionProvider).value == null) {
      unawaited(context.push(authRoute('/register', route)));
    } else {
      context.pushReplacement(route);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _kept == null,
        onPopInvokedWithResult: (popped, _) { if (!popped) setState(() => _kept = null); },
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: MuColors.bg, elevation: 0, scrolledUnderElevation: 0,
            title: Text('Premier essai', style: MuText.h2),
          ),
          body: SafeArea(top: false, child: FutureBuilder<Outfit>(
            future: _outfit,
            builder: (_, s) {
              if (s.hasError) {
                return Center(child: Padding(padding: const EdgeInsets.all(MuSpace.xl), child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${s.error}', style: MuText.sm, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  MuButton('Réessayer', key: const Key('try.retry'), primary: false, expand: false, onPressed: () => setState(() => _outfit = _load())),
                ])));
              }
              if (!s.hasData) return const Center(child: CircularProgressIndicator());
              final o = s.data!;
              if (o.myMutationId != null || !o.isOpen) return ClosedParent(o);
              final kept = _kept;
              return kept == null ? KeepChooser(parent: o, imposed: _imposed, onKeep: (g) => setState(() => _kept = g)) : _chosen(o, kept);
            },
          )),
        ),
      );

  Widget _chosen(Outfit o, Garment kept) {
    final need = [for (final f in stillNeeded(kept)) neededLabel(f)];
    return Column(children: [
      Expanded(child: Padding(
        padding: const EdgeInsets.fromLTRB(MuSpace.lg, MuSpace.xs, MuSpace.lg, MuSpace.md),
        child: Center(child: KeepCanvas(parent: o, kept: kept, imposed: _imposed, onKeep: (g) => setState(() => _kept = g))),
      )),
      Container(
        decoration: BoxDecoration(color: MuColors.bg, border: Border(top: BorderSide(color: MuColors.line))),
        padding: const EdgeInsets.fromLTRB(MuSpace.lg, MuSpace.md, MuSpace.lg, MuSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(liveRegion: true, child: Text.rich(TextSpan(children: [
            TextSpan(text: _imposed == null ? '${kept.name} reste. ' : 'Drop du jour : tout le monde garde ${kept.name}. ', style: TextStyle(color: MuColors.ink)),
            TextSpan(text: 'À trouver : ${need.join(' et ')}.'),
          ]), key: const Key('try.needed'), style: MuText.body)),
          const SizedBox(height: 10),
          MuButton('Composer moi-même', key: const Key('try.compose'), onPressed: _go),
          const SizedBox(height: 8),
          MuButton('Voir trois idées', key: const Key('try.ideas'), primary: false, onPressed: () => _go(ideas: true)),
        ]),
      ),
    ]);
  }
}
