import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/next_route.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/ui.dart';
import '../builder/keep_chooser.dart' show neededLabel, stillNeeded;

/// « Trouver une pièce à reprendre » (D-069) : exploration voulue, par catégorie. Une lecture par page, aucune par carte.
class RelaysScreen extends ConsumerStatefulWidget {
  const RelaysScreen({super.key});
  @override
  ConsumerState<RelaysScreen> createState() => _RelaysState();
}

class _RelaysState extends ConsumerState<RelaysScreen> {
  Family _family = Family.bottom;
  final _cards = <RelayCard>[];
  List<Family> _alternatives = const [];
  String? _cursor;
  bool _loading = false, _done = false;
  Object? _error;
  int _read = 0;

  static const _names = {Family.top: 'HAUT', Family.outerwear: 'COUCHE', Family.bottom: 'BAS', Family.footwear: 'CHAUSSURES'};

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (!reset && (_loading || _done)) return;
    final read = reset ? ++_read : _read; // changer de catégorie abandonne la lecture en cours
    setState(() {
      _loading = true;
      _error = null;
      if (reset) { _cards.clear(); _cursor = null; _done = false; }
    });
    try {
      final p = await ref.read(apiProvider).relays(_family, cursor: _cursor);
      if (!mounted || read != _read) return;
      final known = {for (final c in _cards) c.outfit.id};
      setState(() {
        _cards.addAll(p.cards.where((c) => known.add(c.outfit.id)));
        _cursor = p.nextCursor;
        _done = p.nextCursor == null;
        _alternatives = p.alternatives;
      });
    } catch (e) {
      if (mounted && read == _read) setState(() => _error = e);
    } finally {
      if (mounted && read == _read) setState(() => _loading = false);
    }
  }

  void _choose(Family f) {
    if (f == _family) return;
    _family = f;
    _load(reset: true);
  }

  Future<void> _keep(RelayCard c) async {
    final route = Uri(path: '/mutate/${c.outfit.id}', queryParameters: {'keep': c.garmentId}).toString();
    final guest = ref.read(sessionProvider).value == null;
    await context.push(guest ? authRoute('/register', route) : route);
    if (mounted && !guest) unawaited(_load(reset: true)); // la tenue mutée n'attend plus personne
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: MuColors.bg, elevation: 0, scrolledUnderElevation: 0,
          title: Text('UNE PIÈCE À REPRENDRE', style: MuText.mono.copyWith(color: MuColors.acc)),
        ),
        body: SafeArea(top: false, child: Column(children: [
          SizedBox(
            height: 52,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
              for (final MapEntry(key: f, value: label) in _names.entries)
                Padding(padding: const EdgeInsets.only(right: 8), child: Semantics(
                  button: true, selected: f == _family,
                  child: InkWell(
                    key: Key('relays.${f.name}'), onTap: () => _choose(f),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48, minWidth: 64), alignment: Alignment.center, padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(color: f == _family ? MuColors.acc : null, border: Border.all(color: f == _family ? MuColors.acc : MuColors.line2)),
                      child: Text(label, style: MuText.mono.copyWith(color: f == _family ? MuColors.onAcc : MuColors.tx)),
                    ),
                  ),
                )),
            ]),
          ),
          Expanded(child: _body()),
        ])),
      );

  Widget _body() {
    if (_cards.isEmpty) {
      return Center(child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: _loading ? const CircularProgressIndicator(color: MuColors.acc) : _error != null ? _retry() : Column(key: const Key('relays.empty'), mainAxisSize: MainAxisSize.min, children: [
          const Text('Rien à reprendre ici aujourd\'hui.', style: MuText.body, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          for (final f in _alternatives)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: MuButton('Voir : ${_names[f]!.toLowerCase()}', key: Key('relays.alt.${f.name}'), primary: false, onPressed: () => _choose(f))),
          MuButton('Jouer le Daily Drop', key: const Key('relays.drop'), onPressed: () => context.push('/drop')),
        ]),
      ));
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.extentAfter < 600) _load();
        return false;
      },
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: _cards.length + (_done ? 0 : 1),
        itemBuilder: (_, i) => i < _cards.length ? _card(_cards[i])
            : Padding(padding: const EdgeInsets.all(24), child: Center(child: _error == null ? const CircularProgressIndicator(color: MuColors.acc) : _retry())),
      ),
    );
  }

  Widget _retry() => Column(mainAxisSize: MainAxisSize.min, children: [
        Text('$_error', style: MuText.sm, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        MuButton('Réessayer', key: const Key('relays.retry'), primary: false, expand: false, onPressed: () => _load(reset: _cards.isEmpty)),
      ]);

  Widget _card(RelayCard c) {
    final o = c.outfit, piece = o.pieces.firstWhere((p) => p.garment.id == c.garmentId), g = piece.garment;
    final need = [for (final f in stillNeeded(g)) neededLabel(f)].join(' et ');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: MuColors.s1, border: Border.all(color: MuColors.line2)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 124, child: AspectRatio(aspectRatio: 9 / 16, child: Semantics(
          label: '${g.name}, sur la tenue de @${o.author?.handle ?? 'anonyme'}', excludeSemantics: true,
          child: FlatLay(pieces: [for (final p in o.pieces) Piece(garment: p.garment, isInherited: p.garment.id == g.id)], placements: o.placements, compact: true, marks: false,
              dimmed: {for (final p in o.pieces) if (p.garment.id != g.id) p.garment.id}),
        ))),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(g.name, style: MuText.h2),
          const SizedBox(height: 2),
          Text('${_names[g.family]} · ${genLabel(o.generation)}${piece.survivalStreak > 0 ? ' · TIENT DEPUIS ${piece.survivalStreak + 1} GÉNÉRATIONS' : ''}', style: MuText.monoSm),
          Text('@${o.author?.handle ?? 'anonyme'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.sm),
          if (o.isDemo) const Padding(padding: EdgeInsets.only(top: 4), child: MuTag('Démo')),
          const SizedBox(height: 8),
          Text('Tu gardes ${g.name.toLowerCase()}. Tu choisis $need.', style: MuText.sm.copyWith(color: MuColors.tx)),
          const SizedBox(height: 10),
          MuButton('Garder', key: Key('relay.${o.id}'), onPressed: () => _keep(c)),
        ])),
      ]),
    );
  }
}
