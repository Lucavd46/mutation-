import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/next_route.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/ui.dart';

const _letters = ['A', 'B', 'C', 'D'];

/// « Devine l'ancêtre » : laquelle de ces quatre tenues est l'origine de celle-ci ? Ni vie, ni minuteur, ni score (D-059).
class GuessScreen extends ConsumerStatefulWidget {
  const GuessScreen({super.key, this.first});
  /// Question déjà montrée dans le fil.
  final AncestorQuestion? first;
  @override
  ConsumerState<GuessScreen> createState() => _GuessState();
}

class _GuessState extends ConsumerState<GuessScreen> {
  final _scroll = ScrollController();
  final _seen = <String>[];
  AncestorQuestion? _q;
  String? _choice;
  AncestorAnswer? _answer;
  List<LineageNode> _path = const [];
  Outfit? _outfit;
  bool _loading = false, _over = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    widget.first == null ? _next() : _show(widget.first!);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _show(AncestorQuestion q) {
    _q = q;
    _seen.add(q.outfit.id);
    if (_seen.length > 50) _seen.removeAt(0); // limite de la route
  }

  Future<void> _next() async {
    setState(() { _loading = true; _error = null; });
    try {
      final q = await ref.read(apiProvider).ancestorQuestion(exclude: _seen);
      if (!mounted) return;
      setState(() {
        if (q == null) { _over = true; return; }
        _show(q);
        _choice = null; _answer = null; _path = const []; _outfit = null;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _choose(LineageNode option) async {
    if (_choice != null) return;
    final id = _q!.outfit.id, api = ref.read(apiProvider);
    setState(() => _choice = option.id);
    unawaited(HapticFeedback.selectionClick());
    try {
      final answer = await api.answerAncestor(id, option.id);
      if (!mounted || _q!.outfit.id != id) return;
      setState(() => _answer = answer);
      // Le chemin et le droit de muter complètent la réponse ; leur absence ne la bloque pas.
      final (lineage, outfit) = await (api.lineage(id).then<Lineage?>((l) => l, onError: (_) => null), api.outfit(id).then<Outfit?>((o) => o, onError: (_) => null)).wait;
      if (mounted && _q!.outfit.id == id) setState(() { _path = lineage == null ? const [] : [...lineage.ancestors, lineage.focus]; _outfit = outfit; });
    } catch (e) {
      if (!mounted || _q!.outfit.id != id) return;
      setState(() => _choice = null);
      showError(context, e);
    }
  }

  void _mutate(Outfit o, bool guest) => context.push(guest ? authRoute('/register', '/mutate/${o.id}') : '/mutate/${o.id}');

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Devine l\'ancêtre', style: MuText.h2)),
        body: SafeArea(child: _q == null || _over ? _empty() : _game(_q!)),
      );

  Widget _empty() => Center(
        child: _loading
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(MuSpace.xl),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_over ? (_q == null ? 'Pas encore assez de lignées pour jouer. Reviens quand elles auront grandi.' : 'Tu as vu toutes les lignées assez longues. Reviens bientôt.') : '$_error', key: const Key('guess.empty'), textAlign: TextAlign.center, style: MuText.body),
                  const SizedBox(height: 16),
                  if (_over) MuButton('Retour au fil', expand: false, primary: false, onPressed: () => context.canPop() ? context.pop() : context.go('/'))
                  else MuButton('Réessayer', key: const Key('guess.retry'), expand: false, primary: false, onPressed: _next),
                ]),
              ),
      );

  Widget _game(AncestorQuestion q) {
    final a = _answer, guest = ref.watch(sessionProvider).value == null;
    final right = a == null ? -1 : q.options.indexWhere((o) => o.id == a.rootId);
    final title = a == null ? 'Laquelle est son origine ?' : a.correct ? 'Oui, c\'est la ${_letters[right]}.' : 'Non, c\'était la ${_letters[right]}.';
    return ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(MuSpace.lg, 0, MuSpace.lg, MuSpace.xl), children: [
      SizedBox(
        height: (MediaQuery.sizeOf(context).height * .32).clamp(180, 340),
        child: ClipRRect(borderRadius: MuRadius.card, child: Stack(fit: StackFit.expand, children: [
          Semantics(label: 'Tenue de génération ${q.outfit.generation} : ${q.outfit.pieces.map((p) => p.garment.name).join(', ')}', excludeSemantics: true, child: FlatLay(pieces: q.outfit.pieces, placements: q.outfit.placements, highlightInherited: false)),
          Positioned(left: 10, top: 6, child: ExcludeSemantics(child: Text(genLabel(q.outfit.generation), style: MuText.d2.copyWith(color: MuColors.onSupport)))),
          if (q.isDemo) Positioned(right: 10, top: 12, child: Semantics(label: 'Données de démonstration', excludeSemantics: true, child: const MuTag('Démo'))),
        ])),
      ),
      const SizedBox(height: 14),
      Semantics(header: true, liveRegion: true, child: Text(title, key: const Key('guess.title'), style: MuText.d2)),
      const SizedBox(height: 4),
      Text(a == null ? 'Une seule de ses pièces survit à chaque mutation. Ici, il y en a eu ${q.outfit.generation}.' : 'Voici le chemin, une pièce gardée à la fois.', style: MuText.sm),
      const SizedBox(height: 14),
      if (a != null && _path.length > 1) ...[_Path(_path, onOpen: (n) => context.push('/lineage/${n.id}')), const SizedBox(height: 16)],
      if (a != null) ...[
        if (_outfit case final o? when o.canMutate || guest) ...[MuButton('Muter cette tenue', key: const Key('guess.mutate'), onPressed: () => _mutate(o, guest)), const SizedBox(height: 8)],
        Row(children: [
          Expanded(child: MuButton('Voir la lignée', key: const Key('guess.lineage'), primary: false, onPressed: () => context.push('/lineage/${q.outfit.id}'))),
          const SizedBox(width: 8),
          Expanded(child: MuButton('Une autre', key: const Key('guess.next'), primary: false, loading: _loading, onPressed: _next)),
        ]),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: MuSpace.sm), child: Text('$_error', style: MuText.sm.copyWith(color: MuColors.red))),
        const SizedBox(height: 16),
      ],
      for (final row in [0, 2])
        Padding(
          padding: const EdgeInsets.only(bottom: MuSpace.sm),
          child: Row(children: [
            for (var i = row; i < row + 2; i++) ...[
              if (i > row) const SizedBox(width: 8),
              Expanded(
                child: _Option(
                  key: Key('guess.option.$i'), node: q.options[i], letter: _letters[i],
                  waiting: _choice == q.options[i].id && a == null, verdict: a == null ? null : i == right ? 'Origine' : _choice == q.options[i].id ? 'Ton choix' : '',
                  onTap: _choice == null ? () => _choose(q.options[i]) : null,
                ),
              ),
            ],
          ]),
        ),
    ]);
  }
}

class _Option extends StatelessWidget {
  const _Option({super.key, required this.node, required this.letter, required this.waiting, required this.verdict, required this.onTap});
  final LineageNode node;
  final String letter;
  final bool waiting;
  /// Nul avant la réponse, vide pour une option ni juste ni choisie.
  final String? verdict;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final right = verdict == 'Origine', color = right ? MuColors.ink : verdict == 'Ton choix' ? MuColors.red : Colors.transparent;
    return Semantics(
      button: onTap != null, onTap: onTap, excludeSemantics: true,
      label: 'Tenue $letter : ${node.pieces.map((p) => p.garment.name).join(', ')}${(verdict ?? '').isEmpty ? '' : '. ${right ? 'C\'est l\'origine' : 'Ton choix'}'}',
      child: InkWell(
        onTap: onTap,
        child: AspectRatio(
          aspectRatio: .8,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(border: Border.all(color: color, width: (verdict ?? '').isEmpty ? 1 : 2.5), borderRadius: MuRadius.card),
            child: ClipRRect(borderRadius: MuRadius.card, child: Stack(fit: StackFit.expand, children: [
              FlatLay(pieces: node.pieces, placements: node.placements, compact: true),
              if (verdict == '') ColoredBox(color: MuColors.scrim),
              Align(alignment: Alignment.topLeft, child: Container(margin: const EdgeInsets.all(MuSpace.sm), padding: const EdgeInsets.symmetric(horizontal: MuSpace.sm, vertical: 2), decoration: BoxDecoration(color: MuColors.bg, borderRadius: MuRadius.tag), child: Text(letter, style: MuText.h1))),
              if ((verdict ?? '').isNotEmpty) Align(alignment: Alignment.bottomLeft, child: Padding(padding: const EdgeInsets.all(10), child: MuTag(verdict!, filled: right, icon: right ? MuIcons.check : MuIcons.close))),
              if (waiting) const Center(child: CircularProgressIndicator()),
            ])),
          ),
        ),
      ),
    );
  }
}

/// De l'origine à la tenue, génération par génération.
class _Path extends StatelessWidget {
  const _Path(this.nodes, {required this.onOpen});
  final List<LineageNode> nodes;
  final void Function(LineageNode) onOpen;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 150,
        child: ListView.separated(
          key: const Key('guess.path'), scrollDirection: Axis.horizontal, itemCount: nodes.length,
          separatorBuilder: (_, _) => Center(child: SizedBox(width: 14, height: 2, child: ColoredBox(color: MuColors.tx2))),
          itemBuilder: (_, i) {
            final n = nodes[i], open = n.visible && !n.ghost;
            return Semantics(
              button: open, label: 'Génération ${n.generation}${n.author == null ? '' : ', @${n.author!.handle}'}', excludeSemantics: true, onTap: open ? () => onOpen(n) : null,
              child: InkWell(
                onTap: open ? () => onOpen(n) : null,
                child: SizedBox(
                  width: 92,
                  child: ClipRRect(borderRadius: MuRadius.control, child: Stack(fit: StackFit.expand, children: [
                    n.visible ? FlatLay(pieces: n.pieces, placements: n.placements, compact: true) : ColoredBox(color: MuColors.s2, child: Icon(MuIcons.private, color: MuColors.tx3)),
                    Align(alignment: Alignment.topLeft, child: ColoredBox(color: MuColors.bg, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), child: Text(genLabel(n.generation), textScaler: TextScaler.noScaling, style: MuText.label.copyWith(color: MuColors.tx))))),
                  ])),
                ),
              ),
            );
          },
        ),
      );
}

/// Carte glissée une fois dans le fil : la tenue, la question, et l'entrée du jeu.
class GuessTeaser extends StatelessWidget {
  const GuessTeaser(this.question, {super.key});
  final AncestorQuestion question;
  @override
  Widget build(BuildContext context) {
    final q = question;
    return Stack(fit: StackFit.expand, children: [
      FlatLayBackground(),
      Padding(
        padding: EdgeInsets.all(MuSpace.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Flexible(child: Text('Devine l\'ancêtre', style: MuText.d2)), if (q.isDemo) ...[SizedBox(width: 10), Semantics(label: 'Données de démonstration', excludeSemantics: true, child: const MuTag('Démo'))]]),
          Expanded(child: ExcludeSemantics(child: FlatLay(pieces: q.outfit.pieces, placements: q.outfit.placements, background: false, highlightInherited: false))),
          const SizedBox(height: 8),
          Text('Cette tenue est une G${q.outfit.generation}. Laquelle de ces quatre tenues est son origine ?', style: MuText.h2),
          const SizedBox(height: 10),
          SizedBox(
            height: 92,
            child: ExcludeSemantics(child: Row(children: [
              for (final (i, o) in q.options.indexed) ...[if (i > 0) const SizedBox(width: 6), Expanded(child: ClipRRect(borderRadius: MuRadius.control, child: ColoredBox(color: MuColors.bg, child: FlatLay(pieces: o.pieces, placements: o.placements, compact: true, background: MuColors.isDark))))],
            ])),
          ),
          const SizedBox(height: 12),
          MuButton('Deviner', key: const Key('feed.quiz.play'), onPressed: () => context.push('/guess', extra: q)),
        ]),
      ),
    ]);
  }
}
