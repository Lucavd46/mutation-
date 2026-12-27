import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/ui.dart';
import '../drop/drop_screen.dart';
import '../guess/guess_screen.dart' show GuessTeaser;
import 'first_try_hint.dart';
import 'open_code.dart';
import 'outfit_card.dart';

/// Fil vertical plein écran (une tenue par page). Rail : J'AIME, FAVORI, ADN, PLUS, MUTER.
/// Modes POUR TOI, ABONNEMENTS et participations du Daily Drop.
/// Rechargé après chaque publication (B-022).
class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key, this.dailyDrop = false});
  final bool dailyDrop;
  @override
  ConsumerState<FeedScreen> createState() => _FeedState();
}

class _FeedState extends ConsumerState<FeedScreen> {
  final _items = <Outfit>[];
  final _pager = PageController();
  String? _cursor;
  bool _loading = false, _done = false, _following = false;
  Object? _error;
  int _page = 0;

  /// Une carte de jeu, une fois par fil, si des lignées assez longues existent.
  static const _quizAt = 8;
  AncestorQuestion? _quiz;
  bool _quizAsked = false;
  bool get _hasQuiz => _quiz != null && !_following && _items.length > _quizAt;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  int _generation = 0; // un rafraîchissement remplace un chargement en cours (sa réponse est ignorée)

  Future<void> _load({bool reset = false}) async {
    if (!reset && (_loading || _done)) return;
    final gen = reset ? ++_generation : _generation;
    setState(() { _loading = true; _error = null; });
    try {
      final (list, next) = await ref.read(apiProvider).feed(
        cursor: reset ? null : _cursor, following: _following, dailyDrop: widget.dailyDrop,
      );
      if (gen != _generation || !mounted) return;
      setState(() {
        if (reset) _items.clear();
        // Une tenue glissée dans une page précédente (« en attente de relais ») peut revenir à sa date.
        final known = {for (final o in _items) o.id};
        _items.addAll(list.where((o) => known.add(o.id)));
        _cursor = next;
        _done = next == null;
      });
      // Nouvelle liste : retour en tête (une publication y apparaît), pas à une autre tenue de même rang.
      if (reset) _page = 0;
      if (reset && _pager.hasClients) _pager.jumpToPage(0);
      if (!widget.dailyDrop && !_following && _items.length > _quizAt) unawaited(_askQuiz());
    } catch (e) {
      if (gen != _generation || !mounted) return;
      setState(() => _error = e);
      if (reset && _items.isNotEmpty) showError(context, e);
    } finally {
      if (gen == _generation && mounted) setState(() => _loading = false);
    }
  }

  Future<void> _askQuiz() async {
    if (_quizAsked) return;
    _quizAsked = true;
    try {
      final q = await ref.read(apiProvider).ancestorQuestion();
      // Déjà plus loin dans le fil : insérer une page avant décalerait celle qu'on regarde.
      if (mounted && q != null && (!_pager.hasClients || (_pager.page ?? 0) < _quizAt - 1)) setState(() => _quiz = q);
    } catch (_) {} // le fil se passe du jeu
  }

  /// Retour de l'écran de mutation : seule cette tenue est relue, la position dans le fil ne bouge pas.
  Future<void> _refreshOne(String id) async {
    try {
      final fresh = await ref.read(apiProvider).outfit(id);
      final i = _items.indexWhere((o) => o.id == id);
      if (mounted && i >= 0) setState(() => _items[i] = fresh);
    } catch (_) {} // la carte garde ses derniers compteurs
  }

  void _removeWhere(bool Function(Outfit) test) {
    setState(() => _items.removeWhere(test));
    if (_items.length < 3) _load(); // sans suite, le fil affiche son état vide
  }

  void _setMode(bool following) {
    if (_following == following) return;
    setState(() { _following = following; _items.clear(); });
    _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(feedVersionProvider, (_, _) => _load(reset: true));
    ref.listen(blockedUserProvider, (_, id) { if (id != null) _removeWhere((o) => o.author?.id == id); });
    ref.listen(deletedOutfitProvider, (_, id) => _removeWhere((o) => o.id == id));
    if (widget.dailyDrop) return _body();
    final loggedIn = ref.watch(sessionProvider).value != null;
    return Column(children: [
        SizedBox(
          height: 48,
          child: Row(children: [
            for (final (i, label) in ['POUR TOI', if (loggedIn) 'ABONNEMENTS'].indexed)
              Expanded(
                child: Semantics(
                  button: true, selected: _following == (i == 1),
                  child: InkWell(
                    key: Key('feed.mode.$i'),
                    onTap: () => _setMode(i == 1),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _following == (i == 1) ? MuColors.acc : MuColors.line, width: 2))),
                      child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: MuText.mono.copyWith(color: _following == (i == 1) ? MuColors.tx : MuColors.tx3))),
                    ),
                  ),
                ),
              ),
            const Expanded(child: DropEntryButton(key: Key('feed.drop'))),
            DecoratedBox(
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: MuColors.line, width: 2))),
              child: IconButton(
                key: const Key('feed.code'), tooltip: 'Chercher une pièce à reprendre, ou ouvrir une lignée avec son code MT-', constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.search, size: 22, color: MuColors.tx2), onPressed: () => showOpenCode(context),
              ),
            ),
          ]),
        ),
      if (_tryTarget case final id?) FirstTryHint(outfitId: id, onReturn: () => _refreshOne(id)),
      Expanded(child: _body()),
    ]);
  }

  /// Tenue proposée par l'aide au premier essai : celle qu'on regarde, sinon la première qui se mute.
  String? get _tryTarget {
    bool open(Outfit o) => o.isOpen && o.myMutationId == null && (o.canMutate || o.cannotMutateReason == 'not_authenticated')
        && o.pieces.any((p) => o.whyNotKept(p.garment, me: ref.read(accountIdProvider)) == null);
    final at = _page - (_hasQuiz && _page > _quizAt ? 1 : 0);
    if (at < _items.length && !(_hasQuiz && _page == _quizAt) && open(_items[at])) return _items[at].id;
    return _items.where(open).firstOrNull?.id;
  }

  Widget _body() {
    if (_items.isEmpty) {
      return Center(
        child: _loading
            ? const CircularProgressIndicator(color: MuColors.acc)
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error?.toString() ?? (widget.dailyDrop ? 'Aucune participation visible pour le moment.' :
                    _following ? 'Abonne-toi à des stylistes pour remplir ce fil.' : 'Aucune tenue pour l\'instant.'), textAlign: TextAlign.center, style: MuText.sm),
                  const SizedBox(height: 16),
                  if (_error == null && _following)
                    MuButton('Découvrir des stylistes', key: const Key('feed.discover'), expand: false, primary: false, onPressed: () => _setMode(false))
                  else
                    MuButton('Réessayer', key: const Key('feed.reload'), expand: false, primary: false, onPressed: () => _load(reset: true)),
                ]),
              ),
      );
    }
    return RefreshIndicator(
      color: MuColors.acc,
      onRefresh: () => _load(reset: true),
      child: PageView.builder(
        key: const Key('feed.pager'),
        scrollDirection: Axis.vertical,
        controller: _pager,
        // Dernière page tant que la suite n'est pas chargée : un échec y reste visible.
        itemCount: _items.length + (_hasQuiz ? 1 : 0) + (_done ? 0 : 1),
        onPageChanged: (i) {
          setState(() => _page = i);
          if (i >= _items.length - 3) _load();
        },
        itemBuilder: (_, page) {
          if (_hasQuiz && page == _quizAt) return GuessTeaser(_quiz!, key: const Key('feed.quiz'));
          final i = page - (_hasQuiz && page > _quizAt ? 1 : 0);
          if (i >= _items.length) return _tail();
          final o = _items[i];
          return OutfitCard(
            key: ValueKey(o.id), outfit: o,
            onChanged: () => _refreshOne(o.id),
            onBlocked: () => _removeWhere((x) => x.author?.id == o.author?.id),
          );
        },
      ),
    );
  }

  Widget _tail() => ColoredBox(
        color: MuColors.floor,
        child: Center(
          child: _error == null
              ? const CircularProgressIndicator(color: MuColors.acc)
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('Suite du fil indisponible. $_error', textAlign: TextAlign.center, style: MuText.sm),
                    const SizedBox(height: 16),
                    MuButton('Réessayer', key: const Key('feed.retry'), expand: false, primary: false, onPressed: _load),
                  ]),
                ),
        ),
      );
}
