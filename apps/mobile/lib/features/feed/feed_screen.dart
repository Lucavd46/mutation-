import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/next_route.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/ui.dart';
import '../drop/drop_screen.dart';
import '../guess/guess_screen.dart' show GuessTeaser;
import 'first_try_hint.dart';
import 'home_view.dart';
import 'open_code.dart';
import 'outfit_card.dart';

/// Accueil : « À la une », puis le fil en grille (« Pour toi », « Abonnements »). Une tenue touchée s'ouvre
/// en plein écran, où le fil se poursuit tenue après tenue (D-056). Les participations du Daily Drop s'ouvrent
/// directement en plein écran.
/// Rechargé après chaque publication (B-022).
class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key, this.dailyDrop = false, this.active = true});
  final bool dailyDrop;
  /// L'onglet est affiché : le bouton Retour d'Android le concerne.
  final bool active;
  @override
  ConsumerState<FeedScreen> createState() => _FeedState();
}

enum _View { home, grid, pager }

class _FeedState extends ConsumerState<FeedScreen> {
  final _items = <Outfit>[];
  var _pager = PageController();
  late _View _view = widget.dailyDrop ? _View.pager : _View.home;
  _View _back = _View.home; // d'où la tenue plein écran a été ouverte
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

  void _setMode(bool following, {_View view = _View.grid}) {
    if (_following == following) return setState(() => _view = view);
    setState(() { _view = view; _following = following; _items.clear(); });
    _load(reset: true);
  }

  /// Page du fil plein écran où se trouve la tenue de rang [i] : la carte de jeu décale les suivantes.
  int _pageOf(int i) => i + (_hasQuiz && i >= _quizAt ? 1 : 0);

  void _open(int page) {
    _pager.dispose();
    setState(() { _back = _view; _view = _View.pager; _page = page; _pager = PageController(initialPage: page); });
    if (page >= _items.length - 3) _load();
  }

  void _openOutfit(Outfit o) => _open(_pageOf(_items.indexWhere((x) => x.id == o.id)));

  /// « Garder » depuis l'accueil ou la grille : même parcours que « Muter » en plein écran.
  Future<void> _keep(Outfit o) async {
    if (o.myMutationId != null) { await context.push('/lineage/${o.myMutationId}'); return; }
    final route = '/mutate/${o.id}';
    if (ref.read(sessionProvider).value == null) { await context.push(authRoute('/register', route)); return; } // invité (D-022)
    await context.push(route);
    if (mounted) await _refreshOne(o.id);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(feedVersionProvider, (_, _) => _load(reset: true));
    ref.listen(blockedUserProvider, (_, id) { if (id != null) _removeWhere((o) => o.author?.id == id); });
    ref.listen(deletedOutfitProvider, (_, id) => _removeWhere((o) => o.id == id));
    if (widget.dailyDrop) return _body();
    final loggedIn = ref.watch(sessionProvider).value != null;
    return PopScope(
      canPop: !widget.active || _view != _View.pager,
      onPopInvokedWithResult: (didPop, _) { if (!didPop && widget.active && _view == _View.pager) setState(() => _view = _back); },
      child: Column(children: [
      if (_view == _View.pager) _pagerBar() else ...[_topBar(), _tabs(loggedIn)],
      if (_tryTarget case final id?) FirstTryHint(outfitId: id, onReturn: () => _refreshOne(id)),
      Expanded(child: _body()),
    ]));
  }

  Widget _search() => IconButton(
        key: const Key('feed.code'), tooltip: 'Chercher une pièce à reprendre, ou ouvrir une lignée avec son code MT-', constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        icon: Icon(MuIcons.search, size: 24, color: MuColors.tx), onPressed: () => showOpenCode(context),
      );

  Widget _topBar() => Padding(
        padding: const EdgeInsets.fromLTRB(MuSpace.lg, MuSpace.xs, MuSpace.xs, 0),
        child: SizedBox(height: 48, child: Row(children: [
          const MuMark(word: true, height: 21),
          const Spacer(),
          if (_view == _View.grid) const DropEntryButton(key: Key('feed.drop')),
          _search(),
        ])),
      );

  Widget _tabs(bool loggedIn) => Container(
        width: double.infinity,
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: MuColors.line))),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: MuSpace.sm),
          child: Row(children: [
            for (final (key, label, on, tap) in [
              ('feed.home', 'À la une', _view == _View.home, () => _setMode(false, view: _View.home)),
              ('feed.mode.0', 'Pour toi', _view == _View.grid && !_following, () => _setMode(false)),
              if (loggedIn) ('feed.mode.1', 'Abonnements', _view == _View.grid && _following, () => _setMode(true)),
            ])
              Semantics(button: true, selected: on, child: InkWell(
                key: Key(key), onTap: tap,
                child: Container(
                  height: 48, alignment: Alignment.center, margin: const EdgeInsets.symmetric(horizontal: MuSpace.sm),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: on ? MuColors.ink : Colors.transparent, width: 2))),
                  child: Text(label, style: MuText.body.copyWith(height: 1.2, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? MuColors.tx : MuColors.tx2)),
                ),
              )),
          ]),
        ),
      );

  /// Plein écran : retour à la grille, Drop et recherche restent à portée.
  Widget _pagerBar() => SizedBox(height: 48, child: Row(children: [
        IconButton(
          key: const Key('feed.back'), tooltip: 'Revenir ${_back == _View.home ? 'à la une' : 'au fil'}', constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: Icon(MuIcons.back, color: MuColors.tx), onPressed: () => setState(() => _view = _back),
        ),
        Expanded(child: Text(_following ? 'Abonnements' : 'Pour toi', maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.h2)),
        const DropEntryButton(key: Key('feed.drop')),
        _search(),
      ]));

  /// Tenue proposée par l'aide au premier essai : celle qu'on regarde, sinon la première qui se mute.
  String? get _tryTarget {
    bool open(Outfit o) => o.isOpen && o.myMutationId == null && (o.canMutate || o.cannotMutateReason == 'not_authenticated')
        && o.pieces.any((p) => o.whyNotKept(p.garment, me: ref.read(accountIdProvider)) == null);
    if (_view != _View.pager) return _items.where(open).firstOrNull?.id;
    final at = _page - (_hasQuiz && _page > _quizAt ? 1 : 0);
    if (at < _items.length && !(_hasQuiz && _page == _quizAt) && open(_items[at])) return _items[at].id;
    return _items.where(open).firstOrNull?.id;
  }

  Widget _body() {
    if (_items.isEmpty) {
      return Center(
        child: _loading
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(MuSpace.xl),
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
      color: MuColors.ink,
      backgroundColor: MuColors.s1,
      onRefresh: () => _load(reset: true),
      child: _view == _View.home
          ? HomeView(items: _items, onOpen: _openOutfit, onKeep: _keep, onFeed: () => _setMode(false), rebuild: _redraw)
          : _view == _View.grid ? _grid() : PageView.builder(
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

  void _redraw() { if (mounted) setState(() {}); }

  /// Deux colonnes décalées. Quatre tenues par bloc, de hauteur totale égale : la liste reste paresseuse.
  static const _tall = 1.46, _low = 1.2, _block = 4;
  Widget _grid() {
    final guest = ref.watch(sessionProvider).value == null;
    final blocks = (_items.length / _block).ceil();
    const quizBlock = _quizAt ~/ _block; // la carte de jeu, à la même place qu'en plein écran
    final rows = blocks + (_hasQuiz ? 1 : 0) + (_done ? 0 : 1);
    Widget tile(int i, double ratio) => i >= _items.length ? const SizedBox.shrink() : OutfitTile(
          _items[i], key: ValueKey('tile.${_items[i].id}'), ratio: ratio, guest: guest, onOpen: () => _openOutfit(_items[i]), onKeep: () => _keep(_items[i]), rebuild: _redraw);
    return ListView.builder(
      key: const Key('feed.grid'),
      padding: const EdgeInsets.fromLTRB(MuSpace.md, MuSpace.md, MuSpace.md, MuSpace.xl),
      itemCount: rows,
      itemBuilder: (_, row) {
        if (_hasQuiz && row == quizBlock) return _quizRow();
        final b = row - (_hasQuiz && row > quizBlock ? 1 : 0);
        if (b >= blocks) {
          if (_error == null) scheduleMicrotask(_load);
          return SizedBox(height: 180, child: _tail());
        }
        final i = b * _block;
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(children: [tile(i, _low), tile(i + 2, _tall)])),
          const SizedBox(width: MuSpace.md),
          Expanded(child: Column(children: [tile(i + 1, _tall), tile(i + 3, _low)])),
        ]);
      },
    );
  }

  Widget _quizRow() => Padding(
        padding: const EdgeInsets.only(bottom: MuSpace.lg),
        child: Material(
          color: MuColors.s1, shape: RoundedRectangleBorder(borderRadius: MuRadius.card, side: BorderSide(color: MuColors.line2)), clipBehavior: Clip.antiAlias,
          child: ListTile(
            key: const Key('feed.quizTile'), minTileHeight: 64, onTap: () => _open(_quizAt),
            title: Text('Devine l\'ancêtre', style: MuText.h2), subtitle: Text('Quelle tenue est à l\'origine de celle-ci ?', style: MuText.sm),
            trailing: Icon(MuIcons.forward, color: MuColors.tx),
          ),
        ),
      );

  Widget _tail() => ColoredBox(
        color: _view == _View.pager ? MuColors.support : MuColors.bg,
        child: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(MuSpace.xl),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('Suite du fil indisponible. $_error', textAlign: TextAlign.center, style: MuText.sm),
                    const SizedBox(height: 16),
                    MuButton('Réessayer', key: const Key('feed.retry'), expand: false, primary: false, onPressed: _load),
                  ]),
                ),
        ),
      );
}
