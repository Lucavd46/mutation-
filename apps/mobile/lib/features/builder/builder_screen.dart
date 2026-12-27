import 'dart:async';
import 'dart:async' as async show AsyncError;
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/api.dart';
import '../../core/models.dart';
import '../../core/png_export.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/uuid.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/garment_layout.dart';
import '../progression/xp_gain.dart';
import '../wardrobe/wardrobe_screen.dart';
import '../../widgets/ui.dart';
import 'canvas_state.dart';
import 'draft_saver.dart';
import 'garment_search.dart';
import 'keep_chooser.dart';
import 'looks.dart';
import 'looks_sheet.dart';
import 'rules.dart';
import 'variants.dart';

/// Fit Builder : sélection de pièces + canvas 9:16 éditable (déplacement, taille, rotation, calques,
/// verrouillage, annuler/rétablir, modèles), brouillons serveur et export PNG. Avec [parentId] : écran
/// MUTATION — on garde exactement 1 pièce principale du parent, puis on compose le reste.
class BuilderScreen extends ConsumerStatefulWidget {
  const BuilderScreen({super.key, this.parentId, this.dailyDropId, this.imposedId, this.draftId, this.keepId, this.guided = false, this.ideas = false});
  final String? parentId;

  /// Premier essai guidé : l'aperçu avant / après précède la publication.
  final bool guided;

  /// Ouvrir tout de suite les trois looks.
  final bool ideas;

  /// Brouillon de mutation à reprendre (ouvert depuis CRÉER).
  final String? draftId;
  final String? dailyDropId, imposedId;
  /// Pièce du parent déjà gardée en arrivant (« Prendre le relais ») ; on peut encore en choisir une autre.
  final String? keepId;
  @override
  ConsumerState<BuilderScreen> createState() => _BuilderState();
}

class _BuilderState extends ConsumerState<BuilderScreen> with WidgetsBindingObserver {
  Outfit? _parent;
  Garment? _kept;
  CanvasModel _canvas = CanvasModel();
  Family _tab = Family.top;
  bool _wardrobeTab = false; // onglet « DRESSING » : pièces importées (privées)
  final _caption = TextEditingController();
  bool _busy = false;
  Object? _loadError;

  // Daily Drop en cours : reçu de l'écran Drop, ou reconnu quand le parent est sa racine.
  late String? _dropId = widget.dailyDropId, _imposedId = widget.imposedId;

  // Brouillon serveur : enregistré 1,5 s après la dernière action, au plus tard 5 s après la première,
  // et tout de suite en quittant l'écran ou l'application.
  late final ProviderContainer _container;
  late DraftSaver _saver;
  Timer? _draftTimer, _maxTimer;
  String? _owner; // compte qui a fait la dernière modification
  bool _dirty = false, _failed = false, _publishing = false, _disposed = false;

  // Geste en cours sur une pièce.
  String? _gId, _touched; // pièce manipulée, pièce sous le premier doigt
  double _gX = 0, _gY = 0, _gScale = 1, _gRot = 0;
  Offset _gFocal = Offset.zero, _firstTouch = Offset.zero;
  int _fingers = 0;
  bool _gRecorded = false, _gStarted = false;

  late final TokenStore _store;

  // Deux variantes privées d'un même brouillon (D-068) : celle à l'écran est `_variants[_active]`.
  List<Variant>? _variants;
  int _active = 0;
  StudioStore? _space;
  bool _diskFull = false;
  final _boundary = GlobalKey();

  bool get _isMutation => widget.parentId != null;
  List<Garment> get _selected => _canvas.garments;

  @override
  void initState() {
    super.initState();
    _container = ProviderScope.containerOf(context, listen: false);
    _store = ref.read(apiProvider).store;
    _saver = _newSaver();
    WidgetsBinding.instance.addObserver(this);
    _isMutation ? _loadParent() : _recoverUnsent();
    _caption.addListener(_captionChanged);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _flushDraft(); // le système peut tuer l'application sans prévenir
  }

  @override
  void dispose() {
    _disposed = true;
    if (_dirty && _variants != null) unawaited(_keepSpace());
    if (_dirty) _keepUnsent(); // effacée si l'envoi ci-dessous aboutit
    if (!_failed) _flushDraft(); // un envoi qui vient d'échouer n'est pas répété
    _cancelTimers();
    WidgetsBinding.instance.removeObserver(this);
    _caption.dispose();
    _page.dispose();
    super.dispose();
  }

  /// La vraie cause d'une lecture à plusieurs (B-087). `AsyncError` sans préfixe désigne ici celui de Riverpod, qui n'a rien à voir.
  static Object _cause(Object e) {
    if (e is! ParallelWaitError) return e;
    final (a, b, c) = e.errors as (async.AsyncError?, async.AsyncError?, async.AsyncError?);
    return (a ?? b ?? c)!.error;
  }

  Future<void> _loadParent() async {
    setState(() => _loadError = null);
    try {
      final api = ref.read(apiProvider);
      final (p, drop, draft) = await (api.outfit(widget.parentId!), _dropOnParent(), _requestedDraft()).wait;
      if (!mounted) return;
      if (drop != null) _adopt(drop);
      if (_dropId != null) {
        final imposed = _imposedIn(p);
        if (imposed == null) {
          setState(() => _loadError = 'Pièce imposée indisponible. Rouvre le Daily Drop.');
          return;
        }
        _keep(imposed, p);
      } else {
        final relayed = p.pieces.map((x) => x.garment).where((g) => g.id == widget.keepId && p.whyNotKept(g, me: _userId()) == null).firstOrNull;
        if (relayed != null) _keep(relayed, p);
      }
      setState(() => _parent = p);
      // Choix fait avant de se connecter, devenu impossible entre-temps : dit, jamais remplacé en silence.
      if (widget.keepId != null && _kept == null && !_closed) _error('Cette pièce ne peut plus être gardée. Choisis-en une autre.');
      if (draft != null) {
        await _openRequested(draft);
      } else if (widget.draftId != null) {
        _error('Ce brouillon n\'existe plus.');
      } else {
        await _recoverUnsent();
      }
    } catch (e) {
      if (mounted) setState(() => _loadError = _cause(e));
      return;
    }
    if (!widget.ideas || !mounted || _kept == null || _closed || _canvas.items.length > 1) return;
    try {
      await _openLooks(await ref.read(catalogProvider.future));
    } catch (_) {} // catalogue injoignable : le studio propose déjà de réessayer
  }

  /// « Proposer trois looks » : calcul local. Rien n'est enregistré ni publié tant que rien n'est essayé.
  Future<void> _openLooks(List<Garment> catalog) async {
    if (!mounted) return;
    final locked = {for (final p in _canvas.items) if (p.locked) p.garment.id};
    final look = await showLooks(context, kept: _kept,
      propose: (seed) => proposeLooks(catalog: catalog, current: _selected, kept: _kept, parent: _parent, locked: locked, seed: seed),
      again: (look, f, seed) => reroll(look, f, catalog: catalog, kept: _kept, parent: _parent, seed: seed),
    );
    if (look == null || !mounted) return;
    if (_canvas.applyLook(look.pieces)) _edit(() {});
    if (_page.hasClients) _page.jumpTo(0);
    _snack('Look posé. « Annuler » rend ta tenue d\'avant.');
  }

  void _adopt((String, String) drop) {
    _dropId = drop.$1;
    _imposedId = drop.$2;
  }

  Garment? _imposedIn(Outfit parent) => parent.pieces.map((piece) => piece.garment)
      .where((g) => g.id == _imposedId && g.isPrincipal).firstOrNull;

  /// Le parent est-il la racine du Drop en cours ? Alors le serveur exige la pièce imposée, d'où que vienne
  /// l'utilisateur (fil, arbre, brouillon) : on adopte le Drop tout de suite plutôt que de refuser à la fin.
  Future<(String, String)?> _dropOnParent() async {
    if (_dropId != null) return null;
    try {
      final d = await ref.read(apiProvider).currentDrop().timeout(const Duration(seconds: 5));
      if (d['status'] != 'live' || d['rootOutfit']['id'] != widget.parentId) return null;
      return (d['id'] as String, d['imposedGarment']['id'] as String);
    } catch (_) {
      return null; // pas de Drop, ou injoignable : le serveur reste juge à la publication
    }
  }

  Future<Draft?> _requestedDraft() async => widget.draftId == null
      ? null
      : (await ref.read(apiProvider).drafts()).where((d) => d.id == widget.draftId && d.parentOutfitId == widget.parentId).firstOrNull;

  /// Mutation impossible dès l'ouverture : déjà faite par ce compte, ou tenue fermée par son auteur.
  /// Un brouillon rouvert reste modifiable : la publication dira la même chose.
  bool get _closed => _parent != null && widget.draftId == null && _dropId == null && (_parent!.myMutationId != null || !_parent!.isOpen);

  void _keep(Garment g, Outfit parent) => setState(() {
        if (_kept != null) _canvas.remove(_kept!.id, record: false);
        _kept = g;
        _canvas.add(g, record: false, at: movedPlacement(parent, g));
        _canvas.forgetHistory(); // annuler ne doit pas ramener la pièce gardée précédente
        _tab = g.family == Family.top || g.family == Family.outerwear ? Family.bottom : Family.top;
      });

  /// Retour depuis 2/2 : on rechoisit la pièce gardée, les nouvelles pièces restent sur le canvas.
  bool get _canRechoose => _isMutation && _parent != null && _kept != null && _dropId == null;
  void _rechoose() {
    // Dans l'onglet CRÉER, le retour de l'accueil passe aussi par ici : rien à rechoisir.
    if (_busy || !_canRechoose) return;
    unawaited(_flushDraft());
    setState(() {
      _canvas.remove(_kept!.id, record: false);
      _canvas.forgetHistory();
      _canvas.selectedId = null;
      _kept = null;
    });
  }

  void _toggle(Garment g, RuleCheck rc) {
    if (g.id == _kept?.id) return;
    if (rc.forbidden.contains(g.id)) {
      _error('Une seule pièce du parent peut survivre : celle-ci est déjà dans la tenue d\'origine.');
      return;
    }
    final before = rc.missingFamily;
    // Une pièce est sélectionnée sur le canvas : choisir une autre pièce de sa famille la remplace sur place.
    final old = _canvas.selected;
    final swap = old != null && !old.locked && old.garment.id != _kept?.id && old.garment.family == g.family && !_canvas.contains(g.id);
    _edit(() => _canvas.contains(g.id) ? _canvas.remove(g.id) : swap ? _canvas.replace(old.garment.id, g) : _canvas.add(g));
    unawaited(HapticFeedback.selectionClick());
    // La pièce vient de combler un manque : on ouvre la famille suivante à choisir.
    final next = RuleCheck(_selected, parent: _parent, kept: _kept).missingFamily;
    if (!_wardrobeTab && _canvas.contains(g.id) && next != null && next != before) setState(() => _tab = next);
  }

  /// Applique une modification du canvas, rafraîchit et planifie la sauvegarde du brouillon.
  void _edit(void Function() f) {
    setState(f);
    _scheduleSave();
  }

  /// Outil sur la pièce sélectionnée : une étape d'annulation, seulement si l'opération a changé quelque chose.
  /// [record] faux : suite d'un même appui long, qui ne compte que pour une annulation. Renvoie vrai si la pièce a bougé.
  bool _tool(bool Function(String id) op, {bool record = true}) {
    final id = _canvas.selectedId;
    if (id == null || !_canvas.attempt(() => op(id), record: record)) return false;
    _edit(() {});
    return true;
  }

  /// Sélection : le canvas et les outils reviennent en haut, la pièce reste visible au-dessus d'eux (B-057).
  final _page = ScrollController();
  bool _expanded = false;
  bool _adjust = false; // panneau « Ajuster » (sinon « Catalogue »)
  bool _folded = false; // panneau replié : le canvas prend la place
  void _select(String? id) {
    setState(() {
      _canvas.selectedId = id;
      _adjust = id != null;
      if (id == null) _expanded = false;
    });
    if (id != null && _page.hasClients && _page.offset > 0) _page.jumpTo(0);
  }

  // ---------- Brouillons ----------

  Map<String, dynamic> _payload() => _canvas.toPayload(caption: _caption.text.trim(), keptGarmentId: _kept?.id);

  String? _userId() {
    try {
      return _container.read(sessionProvider).value?.user.id;
    } catch (_) {
      return null; // application en cours de fermeture
    }
  }

  DraftSaver _newSaver([String? id]) => DraftSaver(
        ref.read(apiProvider),
        id: id,
        parentOutfitId: widget.parentId,
        allowed: () => _owner == null || _owner == _userId(),
        onChange: (s) {
          if (!identical(s, _saver)) return;
          if (s.error == null) _saved(s);
          if (_disposed) return;
          setState(() {});
          if (s.error == null || _dirty) return;
          _keepUnsent();
          _dirty = _failed = true; // à renvoyer : prochaine modification, mise en arrière-plan ou nouvel essai
          if (s.error case ApiError(code: 'NETWORK')) _draftTimer = Timer(const Duration(seconds: 10), _flushDraft);
        },
      );

  UnsentDrafts? get _unsent => _owner == null ? null : UnsentDrafts(_store, _owner!, widget.parentId);
  Attempts? get _attempts => _owner == null ? null : Attempts(_store, _owner!);

  /// Écritures de la copie du téléphone, l'une après l'autre : un effacement ne double jamais la copie qu'il suit.
  Future<void> _copies = Future.value();
  void _keepUnsent() {
    if (_canvas.items.isEmpty || (_isMutation && _kept == null)) return;
    final to = _unsent, id = _saver.id, payload = _payload(), attempt = _attempt;
    if (to != null) _copies = _copies.then((_) => to.keep(id, payload, attempt: attempt));
  }

  void _clearUnsent() {
    final from = _unsent;
    if (from != null) _copies = _copies.then((_) => from.clear());
  }

  /// Le serveur a la tenue. La clé d'un envoi sans réponse est notée avant que la copie du téléphone parte.
  void _saved(DraftSaver s) {
    final id = s.id, attempt = _attempt, keys = _attempts;
    if (id != null && attempt != null && keys != null) _copies = _copies.then((_) => keys.keep(id, attempt));
    if (_variants != null) unawaited(_keepSpace());
    if ((_disposed || !_dirty) && !_publishing) _clearUnsent();
  }

  Future<String?> _attemptOf(String draftId) async {
    final me = _userId();
    return me == null ? null : Attempts(_store, me).of(draftId);
  }

  /// Brouillon demandé depuis « Brouillons ». Des retouches que le serveur n'a pas reçues passent avant sa version.
  Future<void> _openRequested(Draft draft) async {
    final me = _userId();
    final copy = me == null ? null : await UnsentDrafts(_store, me, widget.parentId).read();
    final attempt = await _attemptOf(draft.id);
    if (!mounted) return;
    if (copy == null || copy.id != draft.id) {
      _applyDraft(draft, attempt: attempt);
      return;
    }
    if (_applyDraft(Draft(id: draft.id, parentOutfitId: draft.parentOutfitId, payload: copy.payload, updatedAt: draft.updatedAt), attempt: copy.attempt ?? attempt)) _resend();
  }

  /// Tenue rendue par le téléphone : à renvoyer au serveur.
  void _resend() {
    _saver.saved = false;
    _scheduleSave();
    _snack('Tenue non enregistrée retrouvée.');
  }

  /// Reprend la tenue que le serveur n'a jamais reçue, pour le même compte seulement.
  Future<void> _recoverUnsent() async {
    final me = _userId();
    if (me == null) return;
    if (!_isMutation) unawaited(_sendLeftOver(me));
    if (await _recoverSpace()) return;
    final unsent = UnsentDrafts(_store, me, widget.parentId);
    final kept = await unsent.read();
    if (kept == null || !mounted || _canvas.items.any((p) => p.garment.id != _kept?.id)) return;
    if (!_applyDraft(Draft(id: kept.id ?? '', parentOutfitId: widget.parentId, payload: kept.payload, updatedAt: DateTime.now()), attempt: kept.attempt ?? _attempt)) return;
    if (kept.id == null) _saver.id = null;
    _resend();
  }

  // ---------- Variantes ----------

  StudioStore? _spaceOf(String? me) => me == null ? null : _space?.owner == me ? _space : _space = StudioStore(_store, me, widget.parentId);

  /// Variantes et clé de publication laissées sur ce téléphone par ce compte, pour cette tenue. Vrai si deux variantes reviennent.
  Future<bool> _recoverSpace() async {
    final space = await _spaceOf(_userId())?.read();
    if (space == null || !mounted) return false;
    // Une publication envoyée sans réponse garde sa clé : la renvoyer ne publie jamais deux fois.
    // Dans CRÉER, sans variantes, la clé suit la tenue ou son brouillon : elle ferait refuser une tenue neuve.
    final saved = space.variants;
    if (_isMutation || saved != null) _attempt = space.attempt ?? _attempt;
    if (saved == null) return false;
    final both = [for (final v in saved) Variant.of(v, _kept)];
    if (_dropId != null && both.any((v) => v.kept?.id != _imposedId)) return false;
    setState(() {
      _saver = _newSaver(space.draftId);
      _variants = both;
      _active = space.active;
      _showVariant();
    });
    _scheduleSave();
    _snack('Tes deux variantes sont là.');
    return true;
  }

  void _showVariant() {
    final v = _variants![_active];
    _canvas = v.canvas;
    _kept = v.kept ?? _kept;
    _lastCaption = v.caption;
    _caption.text = v.caption;
  }

  bool get _spaceEmpty => _variants == null && (_attempt == null || !_isMutation);
  void _syncSpace() => unawaited(_spaceEmpty ? _space?.clear() : _keepSpace());

  Future<void> _keepSpace() async {
    final both = _variants;
    if (_spaceEmpty) return;
    if (both != null) {
      both[_active]
        ..caption = _caption.text.trim()
        ..kept = _kept;
    }
    final ok = await _spaceOf(_owner ?? _userId())?.write(StudioSpace(attempt: _attempt, active: _active, draftId: _saver.id, variants: both == null ? null : [for (final v in both) v.payload])) ?? true;
    if (!_disposed && _diskFull == ok) setState(() => _diskFull = !ok);
  }

  void _tryVariant() {
    final a = Variant(_canvas, _caption.text.trim(), _kept);
    setState(() {
      _variants = [a, a.copy()];
      _active = 1;
      _showVariant();
    });
    unawaited(_keepSpace());
    // Après la mise en page : la rangée A / B rehausse le panneau, et le message couvrait « 3 looks ».
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _snack('Variante B prête. A ne bouge pas. Une seule sera publiée.'); });
  }

  void _switchTo(int i) {
    if (_variants == null || i == _active || _busy) return;
    _variants![_active]
      ..caption = _caption.text.trim()
      ..kept = _kept;
    setState(() {
      _active = i;
      _expanded = false;
      _showVariant();
      _canvas.selectedId = null;
    });
    unawaited(_keepSpace());
    _scheduleSave(); // le brouillon du compte suit la variante à l'écran
  }

  Future<void> _compareVariants() async {
    _variants![_active]
      ..caption = _caption.text.trim()
      ..kept = _kept;
    final i = await compareVariants(context, _variants!, _active);
    if (i != null && mounted) _switchTo(i);
  }

  Future<void> _dropVariant() async {
    final other = variantNames[1 - _active];
    if (!await _confirm('Supprimer la variante $other ?', 'La variante ${variantNames[_active]} reste à l\'écran.', 'Garder les deux', 'Supprimer $other', keys: 'variant.drop') || !mounted) return;
    setState(() => _variants = null);
    _syncSpace();
  }

  /// L'une est publiée : l'autre ne peut plus l'être sur cette tenue. Elle peut devenir une création à part.
  /// Mise à l'abri AVANT la question (B-097) : la fermer, ou perdre l'application à ce moment, ne la supprime pas.
  Future<void> _offerOther(Future<Future<void> Function()> kept) async {
    final name = variantNames[1 - _active];
    final keep = await _ask('Et la variante $name ?', _isMutation
            ? 'Elle ne peut plus être publiée ici : une seule mutation par tenue. Tu peux la garder comme nouvelle création, sans pièce héritée ni lien avec cette lignée.'
            : 'Tu peux la garder dans tes brouillons.',
        'Supprimer $name', 'Garder en création', keys: 'variant.other');
    _variants = null;
    final remove = await kept;
    if (keep == false) await remove();
  }

  /// Enregistre l'autre variante comme création à part. Rend de quoi la supprimer.
  Future<Future<void> Function()> _keepOther(Map<String, dynamic> payload) async {
    final api = _container.read(apiProvider), space = _space;
    late final Future<void> Function() remove;
    try {
      final d = await api.saveDraft(payload: payload);
      remove = () => api.deleteDraft(d.id).catchError((_) {});
    } catch (_) {
      // Pas de réseau : gardée sur le téléphone, à part de la tenue en cours dans CRÉER, qui l'enverra dans « Brouillons ».
      final left = UnsentDrafts(_store, _owner!, _leftOver);
      await left.keep(null, payload);
      remove = left.clear;
    }
    await space?.clear();
    return remove;
  }

  static const _leftOver = 'variante';
  Future<void> _sendLeftOver(String me) async {
    final left = UnsentDrafts(_store, me, _leftOver);
    final kept = await left.read();
    if (kept == null || !mounted) return;
    try {
      await ref.read(apiProvider).saveDraft(payload: kept.payload);
      await left.clear();
    } catch (_) {} // toujours hors ligne : au prochain lancement
  }

  Widget _variantBar() {
    Widget choice(int i) => Expanded(child: Semantics(
          button: true, selected: _active == i, label: 'Variante ${variantNames[i]}', excludeSemantics: true, onTap: () => _switchTo(i),
          child: InkWell(
            key: Key('variant.$i'), onTap: () => _switchTo(i),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _active == i ? MuColors.ink : Colors.transparent, width: 2))),
              child: Text(_active == i ? '● ${variantNames[i]}' : variantNames[i], style: MuText.h2.copyWith(color: _active == i ? MuColors.tx : MuColors.tx3)),
            ),
          ),
        ));
    return Container(
      key: const Key('builder.variants'), height: 48, color: MuColors.bg,
      child: Row(children: [
        choice(0), choice(1),
        InkWell(key: const Key('variant.compare'), onTap: _compareVariants, child: Container(
          alignment: Alignment.center, padding: const EdgeInsets.symmetric(horizontal: 14), child: Text('Comparer', style: MuText.label.copyWith(color: MuColors.ink)))),
        _ToolBtn(MuIcons.close, 'Supprimer l\'autre variante', key: const Key('variant.drop'), onPressed: _busy ? null : _dropVariant),
      ]),
    );
  }

  String _lastCaption = '';
  void _captionChanged() {
    if (_caption.text == _lastCaption) return; // simple déplacement du curseur
    _lastCaption = _caption.text;
    _scheduleSave();
  }

  void _scheduleSave() {
    _draftTimer?.cancel();
    if (_publishing || _canvas.items.isEmpty) return;
    _owner = _userId();
    _dirty = true;
    _failed = false;
    _draftTimer = Timer(const Duration(milliseconds: 1500), _flushDraft);
    _maxTimer ??= Timer(const Duration(seconds: 5), _flushDraft);
  }

  void _cancelTimers() {
    _draftTimer?.cancel();
    _maxTimer?.cancel();
    _draftTimer = _maxTimer = null;
  }

  /// La copie du téléphone d'abord : l'écran peut se fermer, ou Android tuer l'application, avant la réponse (B-098).
  Future<void> _flushDraft() {
    _cancelTimers();
    if (!_dirty || _publishing || _canvas.items.isEmpty || (_isMutation && _kept == null)) return _saver.done;
    if (_variants != null) unawaited(_keepSpace());
    _keepUnsent();
    _dirty = false;
    final done = _saver.save(_payload());
    if (!_disposed) setState(() {});
    return done;
  }

  /// Remplace la tenue à l'écran par un autre brouillon (ou par rien).
  void _reset(DraftSaver saver, {String caption = ''}) {
    _cancelTimers();
    _dirty = false;
    _saver = saver;
    _attempt = null;
    _lastCaption = caption;
    _caption.text = caption;
  }

  /// [attempt] : clé d'un envoi de cette même tenue resté sans réponse.
  bool _applyDraft(Draft draft, {String? attempt}) {
    final d = CanvasModel.parsePayload(draft.payload);
    if (_dropId != null && (d.keptGarmentId != _imposedId || !d.items.any((p) => p.garment.id == _imposedId))) {
      _error('Ce brouillon ne garde pas la pièce du jour.');
      return false;
    }
    setState(() {
      _reset(_newSaver(draft.id)..saved = true, caption: d.caption);
      _attempt = attempt;
      _canvas.load(d.items, template: d.template, customized: d.customized);
      if (_isMutation) _kept = d.items.where((p) => p.garment.id == d.keptGarmentId).firstOrNull?.garment ?? _kept;
    });
    return true;
  }

  Future<void> _openDrafts() async {
    final saving = _flushDraft();
    final picked = await showModalBottomSheet<Draft>(
      context: context,
      backgroundColor: MuColors.s1,
      isScrollControlled: true,
      builder: (_) => _DraftsSheet(api: ref.read(apiProvider), parentId: widget.parentId, currentId: _saver.id, saving: saving, onDelete: _deleteDraft),
    );
    if (picked == null || !mounted) return;
    if (picked.parentOutfitId != widget.parentId) {
      // Brouillon de mutation repris depuis CRÉER : il s'édite sur l'écran de sa tenue d'origine.
      context.push(Uri(path: '/mutate/${picked.parentOutfitId}', queryParameters: {'draftId': picked.id}).toString());
      return;
    }
    await _saver.done; // la tenue en cours d'abord : elle garde son propre brouillon
    if (!mounted || (picked.id == _saver.id && _canvas.items.isNotEmpty)) return;
    if (_dirty && _canvas.items.isNotEmpty && !await _confirm('Tenue non enregistrée', 'La tenue à l\'écran n\'a pas pu être enregistrée. Ouvrir ce brouillon la remplacera.', 'Rester', 'Ouvrir')) return;
    final attempt = await _attemptOf(picked.id);
    if (mounted) _applyDraft(picked, attempt: attempt);
  }

  /// Suppression depuis la liste. Brouillon ouvert : la tenue reste à l'écran, la prochaine modification en crée un neuf.
  Future<void> _deleteDraft(Draft d) async {
    await _flushDraft(); // un enregistrement en vol recréerait le brouillon supprimé
    final open = d.id == _saver.id;
    try {
      await ref.read(apiProvider).deleteDraft(d.id);
    } on ApiError catch (e) {
      if (e.code != 'DRAFT_NOT_FOUND') rethrow; // déjà supprimé ailleurs : le but est atteint
    }
    if (!mounted) return;
    if (open) {
      setState(() {
        _cancelTimers();
        _dirty = false;
        _saver = _newSaver();
      });
    } else if (_dirty) {
      _scheduleSave(); // la limite de 50 brouillons vient peut-être d'être levée
    }
  }

  Future<bool> _confirm(String title, String text, String no, String yes, {String keys = 'confirm'}) async => await _ask(title, text, no, yes, keys: keys) ?? false;

  /// null : fermé sans choisir.
  Future<bool?> _ask(String title, String text, String no, String yes, {required String keys}) => showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: MuColors.s1,
          shape: RoundedRectangleBorder(borderRadius: MuRadius.card, side: BorderSide(color: MuColors.line)),
          title: Text(title, style: MuText.d3),
          content: Text(text, style: MuText.body),
          actionsOverflowButtonSpacing: 8,
          actions: [
            MuButton(no, key: Key('$keys.no'), primary: false, expand: false, onPressed: () => Navigator.pop(c, false)),
            MuButton(yes, key: Key('$keys.yes'), expand: false, onPressed: () => Navigator.pop(c, true)),
          ],
        ),
      );

  /// Un autre compte s'est connecté sur ce téléphone : rien de la tenue précédente ne lui est montré.
  void _accountChanged(String? next) {
    if (next == null || _owner == null || next == _owner) return;
    setState(() {
      _owner = null;
      _variants = null;
      _space = null;
      _reset(_newSaver());
      _canvas = CanvasModel();
      if (_dropId == null) _kept = null;
      if (_kept != null) _canvas.add(_kept!, record: false);
    });
  }

  /// Duplique la tenue en cours dans un NOUVEAU brouillon (l'édition continue sur l'original).
  Future<void> _duplicate() async {
    if (_canvas.items.isEmpty) return;
    try {
      await ref.read(apiProvider).saveDraft(parentOutfitId: widget.parentId, payload: _payload());
      if (mounted) _snack('Copie enregistrée dans tes brouillons.');
    } catch (e) {
      if (mounted) _error(draftErrorMessage(e));
    }
  }

  // ---------- Export PNG ----------

  Future<void> _exportPng() async {
    if (_canvas.items.isEmpty) return;
    setState(() => _canvas.selectedId = null); // pas de cadre de sélection dans l'image
    await WidgetsBinding.instance.endOfFrame;
    try {
      final ro = _boundary.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (ro == null) throw StateError('canvas absent');
      final image = await ro.toImage(pixelRatio: 1080 / ro.size.width); // 1080 × 1920
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final filename = 'mutation_${DateTime.now().millisecondsSinceEpoch}.png';
      final saved = await exportPng(bytes!.buffer.asUint8List(), filename);
      if (mounted && saved) _snack('PNG exporté · $filename');
    } catch (e) {
      if (mounted) _error('Export impossible : $e');
    }
  }

  double _covered = 0; // hauteur du panneau, mesurée à la mise en page

  /// Au-dessus de la barre légende + Publier et du panneau : le catalogue et les outils restent utilisables pendant
  /// le message. Clavier ouvert, la place manque : au-dessus de la barre seulement.
  double get _overBar => 84 + (MediaQuery.viewInsetsOf(context).bottom > 0 ? 8 : _covered);
  void _snack(String m) => showNote(context, m, bottom: _overBar);
  void _error(Object e) => showError(context, e, bottom: _overBar);

  // ---------- Publication ----------

  /// Même clé jusqu'à la réussite (coupure réseau, double tap), même si la légende est retouchée entre-temps :
  /// une tenue déjà reçue par le serveur n'est pas publiée deux fois.
  String? _attempt;

  void _forgetAttempt() {
    _attempt = null;
    final id = _saver.id, keys = _attempts;
    if (id != null && keys != null) _copies = _copies.then((_) => keys.forget(id));
    _syncSpace();
  }

  Future<void> _publish() async {
    if (_busy) return;
    setState(() => _busy = true);
    _publishing = true;
    _cancelTimers();
    try {
      _saver.dropPending();
      await _saver.done; // une sauvegarde en vol ne doit pas recréer le brouillon après publication
      final api = ref.read(apiProvider);
      final items = _canvas.items;
      final key = _attempt ??= newUuid();
      // La clé d'abord, avec la tenue : application fermée après l'envoi, le prochain essai retrouve les deux.
      _owner ??= _userId();
      _keepUnsent();
      if (_saver.id case final id?) await _attempts?.keep(id, key);
      await _copies;
      await _keepSpace();
      final (o, gain) = await withXpGain(api, () => _isMutation
          ? api.mutate(parentId: widget.parentId!, items: items, inheritedGarmentId: _kept!.id,
              dailyDropId: _dropId, caption: _caption.text.trim(), idempotencyKey: key)
          : api.publish(items: items, caption: _caption.text.trim(), idempotencyKey: key));
      final both = _variants;
      final other = both == null ? null : _keepOther(both[1 - _active].asRoot); // efface aussi les variantes du téléphone, une fois celle-ci à l'abri
      _attempt = null;
      if (other == null) _syncSpace();
      unawaited(HapticFeedback.mediumImpact());
      final draftId = _saver.id;
      _dirty = false;
      _clearUnsent();
      // La clé part après le brouillon : s'il n'a pas pu être supprimé, le republier rend la même tenue.
      final keys = _attempts;
      if (draftId != null) unawaited(api.deleteDraft(draftId).then((_) => keys?.forget(draftId)).catchError((_) {}));
      await ref.read(sessionProvider.notifier).refreshMe();
      if (!mounted) return;
      if (other != null) await _offerOther(other);
      if (!mounted) return;
      _snack([
        _isMutation ? 'Mutation publiée · ${genLabel(o.generation)} de ${o.lineageCode}' : 'Ta tenue est en ligne. Tu recevras une alerte quand quelqu\'un la mute',
        ?gain?.label,
      ].join(' · '));
      if (_isMutation) {
        // Une seule transition : l'écran de mutation est remplacé par l'arbre (deux transitions
        // simultanées pop + push déclenchaient une assertion Hero, vue au test de bout en bout).
        context.pushReplacement('/lineage/${o.id}');
      } else {
        setState(() {
          _canvas = CanvasModel();
          _reset(_newSaver());
        });
        _publishing = false;
        context.push('/lineage/${o.id}');
      }
    } catch (e) {
      _publishing = false;
      if (mounted) await _publishFailed(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Aperçu fixe, sans animation : la tenue d'origine et la nouvelle, côte à côte.
  Future<void> _preview() async {
    FocusScope.of(context).unfocus();
    final publish = await showBeforeAfter(context, parent: _parent!, kept: _kept!, after: _canvas.items);
    if (publish && mounted) await _publish();
  }

  Future<void> _publishFailed(Object e) async {
    setState(() => _busy = false);
    _scheduleSave(); // la sauvegarde a été suspendue pendant l'essai
    final code = e is ApiError ? e.code : null;
    if (_isMutation && (code == 'MUTATION_ALREADY_EXISTS' || code == 'IDEMPOTENCY_KEY_REUSED')) {
      // Publiée depuis un autre appareil, ou par un envoi précédent dont la réponse s'est perdue :
      // le brouillon reste, la version en ligne est à une touche.
      _forgetAttempt();
      final open = await _confirm('Déjà mutée', code == 'IDEMPOTENCY_KEY_REUSED'
              ? 'Ton envoi précédent était bien passé : ta mutation de cette tenue est en ligne. Une seule est possible par tenue. Celle-ci reste privée.'
              : 'Tu as publié une mutation de cette tenue depuis un autre écran. Une seule est possible par tenue. Celle-ci reste en brouillon, visible par toi seul.',
          'Rester ici', 'Voir ma version', keys: 'mutation.exists');
      if (!open || !mounted) return;
      try {
        final mine = (await ref.read(apiProvider).outfit(widget.parentId!)).myMutationId;
        if (mounted) context.pushReplacement('/lineage/${mine ?? widget.parentId}');
      } catch (e) {
        if (mounted) _error(e);
      }
      return;
    }
    if (_isMutation && (code == 'MUTATION_NOT_ALLOWED' || code == 'OUTFIT_NOT_FOUND')) {
      final other = await _confirm('Tenue fermée', 'Son auteur n\'accepte plus de mutation, ou l\'a retirée. Ta composition reste en brouillon, visible par toi seul. Elle ne sera pas rattachée à une autre tenue.',
          'Garder mon brouillon', 'Choisir une autre tenue', keys: 'parent.closed');
      if (!other || !mounted) return;
      await _flushDraft();
      if (mounted) context.go('/');
      return;
    }
    if (_isMutation && _dropId == null && _parent != null && (code == 'MUTATION_INHERITED_PRIVATE' || code == 'GARMENT_NOT_FOUND')) {
      // La pièce gardée a pu être retirée ou protégée pendant la composition : on relit la tenue.
      try {
        final fresh = await ref.read(apiProvider).outfit(widget.parentId!);
        if (!mounted) return;
        final kept = fresh.pieces.map((x) => x.garment).where((g) => g.id == _kept?.id).firstOrNull;
        if (code == 'MUTATION_INHERITED_PRIVATE' || kept == null || fresh.whyNotKept(kept, me: _userId()) != null) {
          setState(() => _parent = fresh);
          _rechoose();
          _error('Cette pièce ne peut plus être gardée. Choisis-en une autre : tes nouvelles pièces sont conservées.');
          return;
        }
      } catch (_) {} // le refus d'origine s'affiche
      if (!mounted) return;
    }
    if (e is ApiError && e.garments.isNotEmpty) {
      final gone = [for (final g in _selected) if (e.garments.contains(g.id)) g];
      if (gone.isNotEmpty) {
        if (gone.first.id != _kept?.id) _select(gone.first.id);
        _error('${gone.map((g) => g.name).join(', ')} n\'existe plus${gone.first.isPrivate ? ' dans ton dressing' : ' au catalogue'}. Retire la pièce ou remplace-la.');
        return;
      }
    }
    if (code == 'DAILY_DROP_CLOSED' && _dropId != null) {
      final free = await _confirm('Le drop est terminé', 'Ta tenue n\'entre plus dans le défi. Tu peux la publier comme une mutation normale.',
          'Garder en brouillon', 'Publier hors défi', keys: 'drop.closed');
      if (!free || !mounted) return;
      setState(() => _dropId = _imposedId = null);
      return _publish();
    }
    if (code == 'IDEMPOTENCY_KEY_REUSED') {
      _forgetAttempt(); // une nouvelle publication redevient possible, en connaissance de cause
      _error('Cette tenue a déjà été publiée avant ta dernière retouche. Retrouve-la dans ton profil.');
      return;
    }
    if (code == 'DAILY_DROP_GARMENT_REQUIRED' && _dropId == null) {
      // Drop injoignable à l'ouverture, ou commencé pendant la composition.
      final drop = await _dropOnParent();
      if (!mounted) return;
      if (drop != null) {
        _adopt(drop);
        final imposed = _imposedIn(_parent!);
        if (imposed != null) {
          _keep(imposed, _parent!);
          _error('Cette tenue lance le Daily Drop : la pièce imposée est remise. Vérifie, puis publie.');
          return;
        }
      }
    }
    _error(e);
  }

  Future<void> _search(List<Garment> source, RuleCheck rc) async {
    final picked = await showModalBottomSheet<Garment>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: MuColors.s1,
      builder: (_) => _GarmentSearch(source: source, wardrobe: _wardrobeTab, rules: rc),
    );
    if (!mounted) return;
    if (picked != null) _toggle(picked, rc);
  }

  // ---------- Interface ----------

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    ref.listen(sessionProvider.select((s) => s.value?.user.id), (_, next) => _accountChanged(next));
    final rc = RuleCheck(_selected, parent: _parent, kept: _kept);
    final body = _isMutation && _parent == null
        ? _loadError is ApiError && (_loadError! as ApiError).status == 404 ? const GoneParent()
        : _loadError != null ? _LoadError(_loadError!, retryKey: 'builder.retryParent', onRetry: _loadParent) : const Center(child: CircularProgressIndicator())
        : _closed
        ? ClosedParent(_parent!)
        : _isMutation && _kept == null
            ? KeepChooser(parent: _parent!, onKeep: (g) => _keep(g, _parent!))
            : _compose(catalog, rc);
    return PopScope(canPop: !_canRechoose && !(_isMutation && _busy), onPopInvokedWithResult: (didPop, _) { if (!didPop) _rechoose(); }, child: Scaffold(
      appBar: _isMutation
          ? AppBar(
              backgroundColor: MuColors.bg, elevation: 0, scrolledUnderElevation: 0,
              title: Text(_dropId != null ? 'Daily Drop · composer' :
                _kept == null ? 'Mutation · 1/2 garder' : 'Mutation · 2/2 composer', style: MuText.h2),
            )
          : null,
      body: SafeArea(top: !_isMutation, child: body),
    ));
  }

  /// Studio en deux zones : la scène (canvas 9:16 exact, le plus grand possible) et un panneau repliable à portée
  /// du pouce. « Catalogue » et « Ajuster » ont la même hauteur : toucher une pièce ne déplace pas le canvas.
  Widget _compose(AsyncValue<List<Garment>> catalog, RuleCheck rc) => LayoutBuilder(builder: (_, room) {
    final sel = _canvas.selected;
    final adjust = _adjust && sel != null;
    final source = _wardrobeTab ? ref.watch(wardrobeProvider) : catalog;
    final available = source.asData?.value;
    final panelH = _folded ? 0.0 : (MediaQuery.sizeOf(context).height * 0.25).clamp(_toolsH, 208.0);
    final wide = adjust && _expanded && !_folded; // outils visibles, tout le reste au canvas
    final sheetH = panelH + (wide ? 1 : 52) + (_variants != null && !wide ? 48 : 0);
    _covered = sheetH;
    final ready = catalog.hasValue;

    final sheet = Container(
      height: sheetH,
      decoration: BoxDecoration(color: MuColors.bg, borderRadius: MuRadius.sheet, border: Border(top: BorderSide(color: MuColors.line))),
      child: Column(children: [
        if (!wide) SizedBox(height: 51, child: Padding(
          padding: const EdgeInsets.only(left: MuSpace.md),
          child: Row(children: [
            _Segments(adjust: adjust, onCatalog: () => setState(() { _adjust = false; _folded = false; _expanded = false; }), onAdjust: sel == null
                ? () => _snack('Touche une pièce de la tenue pour l\'ajuster.')
                : () => setState(() { _adjust = true; _folded = false; })),
            const Spacer(),
            if (_variants == null) _textAction('builder.variant', 'A/B', 'Essayer une variante', _selected.isEmpty || _busy ? null : _tryVariant),
            _textAction('builder.looks', '3 looks', 'Proposer trois looks', ready ? () => _openLooks(catalog.value!) : null),
            _ToolBtn(_folded ? MuIcons.fold : MuIcons.unfold, _folded ? 'Déplier le panneau' : 'Replier le panneau : canvas plus grand', key: const Key('builder.fold'),
                onPressed: () => setState(() => _folded = !_folded)),
          ]),
        )),
        if (_variants != null && !wide) _variantBar(),
        if (!_folded) SizedBox(height: panelH, child: adjust ? _pieceToolbar(sel) : Column(children: [
          Row(children: [
            Expanded(child: _FamilyTabs(
              value: _wardrobeTab ? null : _tab,
              onChanged: (f) => setState(() {
                _tab = f;
                _wardrobeTab = false;
              }),
              counts: {for (final f in Family.values) f: _selected.where((g) => g.family == f && !g.isPrivate).length},
              wardrobeCount: _selected.where((g) => g.isPrivate).length,
              onWardrobe: () => setState(() => _wardrobeTab = true),
            )),
            _ToolBtn(MuIcons.search, _wardrobeTab ? 'Rechercher dans mon dressing' : 'Rechercher dans le catalogue',
                key: const Key('builder.search'),
                onPressed: available == null || available.isEmpty ? null : () => _search(available, rc)),
          ]),
          Expanded(
            child: source.when(
              skipLoadingOnRefresh: false,
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => _LoadError(e, retryKey: 'builder.retryCatalog', onRetry: () => _wardrobeTab ? ref.invalidate(wardrobeProvider) : ref.invalidate(catalogProvider)),
              data: (all) {
                final list = _wardrobeTab ? all : all.where((g) => g.family == _tab).toList();
                if (_wardrobeTab && list.isEmpty) {
                  return Center(child: Padding(padding: const EdgeInsets.symmetric(horizontal: MuSpace.xl), child: Text('Ton dressing est vide. Importe tes pièces depuis ton profil.', key: const Key('builder.wardrobeEmpty'), style: MuText.sm, textAlign: TextAlign.center)));
                }
                // Une liste par onglet : sans cela, le défilement d'un onglet reste appliqué au suivant (B-085).
                return KeyedSubtree(key: ValueKey(_wardrobeTab ? null : _tab), child: ListView.separated(
                  key: const Key('builder.grid'),
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(MuSpace.md, 2, MuSpace.md, MuSpace.sm),
                  separatorBuilder: (_, _) => const SizedBox(width: MuSpace.sm),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final g = list[i];
                    return _GarmentTile(
                      key: Key('garment.${g.id}'), garment: g, width: (panelH * 0.62).clamp(88, 116),
                      selected: _canvas.contains(g.id), kept: g.id == _kept?.id, forbidden: rc.forbidden.contains(g.id),
                      onTap: () => _toggle(g, rc),
                    );
                  },
                ));
              },
            ),
          ),
        ])),
      ]),
    );

    final stage = ColoredBox(
      color: MuColors.support,
      child: Column(children: [
        _statusLine(rc),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: MuSpace.xs),
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: _SideTools(children: [
                _ToolBtn(MuIcons.undo, 'Annuler', key: const Key('builder.undo'), onPressed: _canvas.canUndo ? () => _edit(() => _canvas.undo()) : null),
                _ToolBtn(MuIcons.redo, 'Rétablir', key: const Key('builder.redo'), onPressed: _canvas.canRedo ? () => _edit(() => _canvas.redo()) : null),
                _ToolBtn(MuIcons.fit, 'Recadrer : disposition automatique', key: const Key('builder.reframe'),
                    onPressed: _selected.isEmpty ? null : () => _edit(() => _canvas.applyTemplate(_canvas.template))),
                _ToolBtn(MuIcons.templates, 'Modèle suivant (actuel : ${templateLabel(_canvas.template)})', key: const Key('builder.template'),
                    onPressed: _selected.isEmpty ? null : () => _edit(() => _canvas.applyTemplate(LayoutTemplate.values[(_canvas.template.index + 1) % LayoutTemplate.values.length]))),
              ])),
              // Le cadre 9:16 reste exact : ce qu'on y voit est ce qui est publié et exporté.
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: math.max(120, room.maxWidth - 2 * 50)),
                child: Center(widthFactor: 1, child: AspectRatio(aspectRatio: 9 / 16, child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(border: Border.all(color: MuColors.onSupport.withValues(alpha: 0.22))),
                  child: _editableCanvas(),
                ))),
              ),
              Expanded(child: _SideTools(children: [
                _ToolBtn(MuIcons.box, 'Brouillons', key: const Key('builder.drafts'), onPressed: _openDrafts),
                _ToolBtn(MuIcons.duplicate, 'Dupliquer la tenue en brouillon', key: const Key('builder.duplicate'), onPressed: _selected.isEmpty ? null : _duplicate),
                if (_isMutation)
                  _ToolBtn(MuIcons.compare, 'Comparer avant et après', key: const Key('builder.compare'), onPressed: rc.ok && !_busy ? _preview : null),
                _ToolBtn(MuIcons.image, 'Exporter en PNG', key: const Key('builder.export'), onPressed: _selected.isEmpty ? null : _exportPng),
              ])),
            ]),
          ),
        ),
      ]),
    );

    final missing = rc.missingFamily;
    // Barre toujours visible, hors du défilement : le clavier ne la cache pas.
    final bar = Container(
        decoration: BoxDecoration(color: MuColors.bg, border: Border(top: BorderSide(color: MuColors.line))),
        padding: const EdgeInsets.fromLTRB(MuSpace.md, MuSpace.sm, MuSpace.md, MuSpace.sm),
        child: Row(children: [
          Expanded(
            child: TextField(
              key: const Key('builder.caption'), controller: _caption, maxLength: 200, style: MuText.body,
              decoration: const InputDecoration(labelText: 'Légende', counterText: '', isDense: true),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 150,
            // Incomplète : le bouton dit ce qui manque et y conduit.
            child: missing != null && !_busy
                ? MuButton(switch (missing) { Family.bottom => 'Ajoute un bas', Family.footwear => 'Ajoute des chaussures', _ => 'Ajoute un haut' },
                    key: const Key('builder.missing'), primary: false, onPressed: () => setState(() { _tab = missing; _wardrobeTab = false; _adjust = false; _folded = false; _expanded = false; }))
                : widget.guided && rc.ok && !_busy
                ? MuButton('Avant / après', key: const Key('builder.preview'), onPressed: _preview)
                : MuButton('${_isMutation ? 'Muter' : 'Publier'}${_variants == null ? '' : ' ${variantNames[_active]}'}', key: const Key('builder.publish'), loading: _busy, onPressed: rc.ok && !_busy ? _publish : null),
          ),
        ]),
      );
    // Le clavier réduit la hauteur disponible : même arbre dans tous les cas, sinon le champ de légende
    // était recréé à son ouverture, perdait le focus et le clavier se refermait.
    return Column(children: [
      Expanded(
        child: LayoutBuilder(builder: (_, bounds) => SingleChildScrollView(
          controller: _page,
          child: SizedBox(height: math.max(bounds.maxHeight, sheetH + 224), child: Column(children: [Expanded(child: stage), sheet])),
        )),
      ),
      Offstage(offstage: wide, child: bar),
    ]);
  });

  /// Où en est la tenue : génération, règles, brouillon. Une ligne au-dessus de la scène.
  Widget _statusLine(RuleCheck rc) {
    // Ce qu'il faut ajouter d'abord, le compte ensuite : sur un petit écran la fin de la ligne est écourtée.
    final count = RegExp(r'^\d');
    final all = [for (final (label, ok) in rc.lines) if (!ok) '${label[0].toLowerCase()}${label.substring(1)}'];
    final failing = [...all.where((l) => !l.startsWith(count)), ...all.where((l) => l.startsWith(count))];
    final origin = _isMutation ? '${genLabel((_parent?.generation ?? 0) + 1)}${_parent?.lineageCode == null ? '' : ' · ${_parent!.lineageCode}'}' : 'Nouvelle tenue';
    final problem = _diskFull || (_saver.error != null && !_saver.saving);
    return Container(
      constraints: const BoxConstraints(minHeight: 28),
      padding: const EdgeInsets.symmetric(horizontal: MuSpace.md, vertical: MuSpace.xs),
      child: Row(children: [
        Expanded(child: rc.ok
            ? Text('$origin · complète, ${rc.pieces.length} pièces', key: const Key('builder.complete'), maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.caption.copyWith(color: MuColors.onSupport))
            : Text('$origin · il manque : ${failing.join(', ')}', key: const Key('builder.rules'), maxLines: MediaQuery.sizeOf(context).height < 700 ? 1 : 2, overflow: TextOverflow.ellipsis, style: MuText.caption.copyWith(color: MuColors.onSupport))),
        const SizedBox(width: MuSpace.sm),
        Flexible(flex: 0, child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.46),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (problem) Padding(padding: const EdgeInsets.only(right: MuSpace.xs), child: Icon(MuIcons.warning, size: 14, color: MuColors.onSupport)),
            Flexible(child: Text(
              _diskFull ? 'Stockage plein · variantes à l\'écran seulement' : _saver.saving ? 'Brouillon…' : _saver.error != null ? draftErrorLabel(_saver.error!) : _saver.saved ? 'Brouillon enregistré' : templateLabel(_canvas.template),
              key: const Key('builder.draftStatus'),
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: MuText.caption.copyWith(color: MuColors.onSupport, fontWeight: problem ? FontWeight.w700 : FontWeight.w400),
            )),
          ]),
        )),
      ]),
    );
  }

  Widget _textAction(String key, String text, String label, VoidCallback? onTap) => Semantics(
        button: true, enabled: onTap != null, label: label, excludeSemantics: true, onTap: onTap,
        child: InkWell(
          key: Key(key), onTap: onTap, borderRadius: MuRadius.control,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 44), alignment: Alignment.center, padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(text, maxLines: 1, textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15), style: MuText.label.copyWith(color: onTap == null ? MuColors.tx3 : MuColors.tx)),
          ),
        ),
      );

  /// Canvas 9:16 : un doigt déplace la pièce, deux doigts règlent taille et rotation.
  /// Chaque geste a son équivalent dans la barre d'outils et dans les actions TalkBack.
  Widget _editableCanvas() {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final pieces = {for (final g in _selected) g.id: Piece(garment: g, isInherited: g.id == _kept?.id)};
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      return _gestures(size, Stack(clipBehavior: Clip.hardEdge, children: [
        Positioned.fill(
          child: RepaintBoundary(
            key: _boundary,
            child: FlatLay(pieces: pieces.values.toList(), placements: _canvas.items, compact: true, fullResolution: true),
          ),
        ),
        // Fond : un toucher hors des pièces désélectionne.
        Positioned.fill(
          child: Semantics(
            label: 'Canvas de la tenue, format 9:16',
            child: GestureDetector(behavior: HitTestBehavior.translucent, onTap: () => _select(null)),
          ),
        ),
        if (_selected.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(MuSpace.md), child: Text('Choisis tes pièces en bas', textAlign: TextAlign.center, style: MuText.sm.copyWith(color: MuColors.onSupport)))),
        for (final p in _canvas.byZ) _pieceHandle(p, size, pieces[p.garment.id]!, reduce),
      ]));
    });
  }

  /// Gestes de tout le canvas. Ils agissent sur la pièce sous le premier doigt, sinon, à deux doigts, sur la pièce
  /// sélectionnée : une petite pièce se pince sans poser les deux doigts dessus. Un geste complet = une annulation.
  Widget _gestures(Size size, Widget child) {
    String? target() {
      final id = _touched ?? (_fingers > 1 ? _canvas.selectedId : null);
      return id == null || !_canvas.contains(id) || _canvas.byZ.any((p) => p.garment.id == id && p.locked) ? null : id;
    }

    void lift(PointerEvent _) {
      _fingers = math.max(0, _fingers - 1);
      if (_fingers == 0) _touched = null;
    }

    return Listener(
      onPointerDown: (e) {
        if (_fingers++ == 0) {
          _gRecorded = _gStarted = false;
          _firstTouch = e.position;
        }
      },
      onPointerUp: lift,
      onPointerCancel: lift,
      child: RawGestureDetector(
        gestures: {
          _CanvasGesture: GestureRecognizerFactoryWithHandlers<_CanvasGesture>(_CanvasGesture.new, (r) => r
            ..grabs = (() => target() != null)
            ..onStart = (d) {
              _gId = target();
              final p = _canvas.byZ.where((p) => p.garment.id == _gId).firstOrNull;
              if (p == null) return;
              // Le trajet fait avant la reconnaissance du geste compte : la pièce reste sous le doigt.
              _gFocal = !_gStarted && d.pointerCount == 1 ? _firstTouch : d.focalPoint;
              _gStarted = true;
              _gX = p.x;
              _gY = p.y;
              _gScale = p.scale;
              _gRot = p.rotation;
              setState(() { _canvas.selectedId = _gId; _adjust = true; });
            }
            ..onUpdate = (d) {
              final id = _gId;
              if (id == null) return;
              // Depuis le départ, pas image par image : une pièce retenue au bord retrouve ensuite le doigt.
              final delta = d.focalPoint - _gFocal, pinch = d.pointerCount > 1;
              setState(() {
                final changed = _canvas.attempt(
                  () => _canvas.transform(id, x: _gX + delta.dx / size.width, y: _gY + delta.dy / size.height,
                      scale: pinch ? _gScale * d.scale : null, rotation: pinch ? _gRot + d.rotation * 180 / math.pi : null),
                  record: !_gRecorded,
                );
                _gRecorded = _gRecorded || changed;
              });
            }
            ..onEnd = (_) {
              if (_gRecorded) _scheduleSave();
            }),
        },
        child: child,
      ),
    );
  }

  Widget _pieceHandle(Placement p, Size size, Piece piece, bool reduce) {
    final id = p.garment.id;
    final selected = _canvas.selectedId == id;
    void select() => _select(id);
    void nudge(double dx, double dy) => _tool((i) => _canvas.moveBy(i, dx, dy));
    final rect = FlatLay.rectFor(p, size);
    // Zone de toucher : le vêtement, pas le carré transparent de sa photo, qui captait les pièces voisines. 48 dp au moins.
    final box = garmentBox(p.garment);
    final seen = Rect.fromLTWH(box.left * rect.width, box.top * rect.height, box.width * rect.width, box.height * rect.height);
    final touch = Rect.fromCenter(center: seen.center, width: math.max(48, seen.width), height: math.max(48, seen.height));
    const pad = 48.0; // la zone d'une petite pièce peut dépasser de sa photo
    return Positioned.fromRect(
      rect: rect.inflate(pad),
      child: Transform.rotate(
        angle: p.rotation * math.pi / 180,
        child: Stack(children: [Positioned.fromRect(rect: touch.shift(const Offset(pad, pad)), child: Semantics(
          key: Key('canvas.$id'),
          // Ordre de lecture : celui de la tenue, pas celui des calques, qui change à chaque retouche.
          sortKey: OrdinalSortKey(_selected.indexWhere((g) => g.id == id).toDouble()),
          button: true,
          selected: selected,
          label: '${p.garment.name}${piece.isInherited ? ', pièce héritée' : ''}${p.locked ? ', verrouillée' : ''}',
          hint: 'Toucher pour sélectionner, puis utiliser la barre d\'outils',
          onTap: select,
          customSemanticsActions: p.locked
              ? null
              : {
                  CustomSemanticsAction(label: 'Déplacer à gauche'): () { select(); nudge(-CanvasBounds.nudge, 0); },
                  CustomSemanticsAction(label: 'Déplacer à droite'): () { select(); nudge(CanvasBounds.nudge, 0); },
                  CustomSemanticsAction(label: 'Déplacer vers le haut'): () { select(); nudge(0, -CanvasBounds.nudge); },
                  CustomSemanticsAction(label: 'Déplacer vers le bas'): () { select(); nudge(0, CanvasBounds.nudge); },
                },
          excludeSemantics: true,
          child: Listener(
            onPointerDown: (_) => _touched ??= id, // avant l'écouteur du canvas
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                select();
                // Sa famille s'ouvre : la remplacer ne demande plus qu'une touche.
                if (!_wardrobeTab && !piece.isInherited && !p.garment.isPrivate) setState(() => _tab = p.garment.family);
              },
              child: AnimatedContainer(
                duration: reduce ? Duration.zero : MuMotion.quick,
                foregroundDecoration: selected ? const _SelectionFrame() : null,
                child: p.locked && selected
                    ? Align(alignment: Alignment.topRight, child: Icon(MuIcons.private, size: 16, color: MuColors.onSupport))
                    : null,
              ),
            ),
          ),
        ))]),
      ),
    );
  }

  static const _toolsH = 148.0;

  /// Commandes de la pièce sélectionnée, toutes visibles : une touche, un pas ; un appui long répète.
  /// Tout ce que font un ou deux doigts sur le canvas se fait ici sans glisser.
  Widget _pieceToolbar(Placement p) {
    final id = p.garment.id;
    final free = !p.locked;
    final isKept = id == _kept?.id;
    const n = CanvasBounds.nudge;
    Widget step(String key, IconData icon, String label, bool Function(String id) op) => Expanded(child: _HoldBtn(
          key: Key('tool.$key'), icon: icon, label: label, onStep: free ? (first) => _tool(op, record: first) : null));
    Widget once(String key, IconData icon, String label, VoidCallback? onPressed) =>
        Expanded(child: Center(child: _ToolBtn(icon, label, key: Key('tool.$key'), onPressed: onPressed)));
    return Container(
      key: const Key('builder.toolbar'),
      color: MuColors.bg,
      alignment: Alignment.center,
      child: FocusTraversalGroup(child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(height: 48, child: Row(children: [
          const SizedBox(width: 12),
          Expanded(child: Semantics(
            liveRegion: true,
            child: Text('${p.garment.name}${isKept ? ', héritée' : ''}${p.locked ? ', verrouillée' : ''}', key: const Key('tool.name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.h2),
          )),
          _ToolBtn(_expanded ? MuIcons.shrink : MuIcons.expand, _expanded ? 'Réduire le canvas' : 'Agrandir le canvas', key: const Key('tool.expand'),
              onPressed: () => setState(() => _expanded = !_expanded)),
          _ToolBtn(MuIcons.close, 'Fermer les outils', key: const Key('tool.close'), onPressed: () => _select(null)),
        ])),
        SizedBox(height: 48, child: Row(children: [
          step('left', MuIcons.back, 'Déplacer à gauche', (i) => _canvas.moveBy(i, -n, 0)),
          step('up', MuIcons.up, 'Déplacer vers le haut', (i) => _canvas.moveBy(i, 0, -n)),
          step('down', MuIcons.down, 'Déplacer vers le bas', (i) => _canvas.moveBy(i, 0, n)),
          step('right', MuIcons.forward, 'Déplacer à droite', (i) => _canvas.moveBy(i, n, 0)),
          step('smaller', MuIcons.minus, 'Réduire', (i) => _canvas.scaleBy(i, 1 / CanvasBounds.scaleStep)),
          step('bigger', MuIcons.add, 'Agrandir', (i) => _canvas.scaleBy(i, CanvasBounds.scaleStep)),
        ])),
        SizedBox(height: 48, child: Row(children: [
          step('rotL', MuIcons.rotateLeft, 'Pivoter de −15°', (i) => _canvas.rotateBy(i, -CanvasBounds.rotateStep)),
          step('rotR', MuIcons.rotateRight, 'Pivoter de +15°', (i) => _canvas.rotateBy(i, CanvasBounds.rotateStep)),
          once('center', MuIcons.alignCenter, 'Recentrer la pièce', free ? () => _tool(_canvas.center) : null),
          once('back', MuIcons.toBack, 'Calque vers l\'arrière', free ? () => _tool((i) => _canvas.shiftLayer(i, -1)) : null),
          once('front', MuIcons.toFront, 'Calque vers l\'avant', free ? () => _tool((i) => _canvas.shiftLayer(i, 1)) : null),
          once('lock', p.locked ? MuIcons.private : MuIcons.unlock, p.locked ? 'Déverrouiller' : 'Verrouiller', () => _edit(() => _canvas.toggleLock(id))),
          once('remove', MuIcons.delete, isKept ? 'La pièce héritée ne peut pas être retirée' : 'Retirer la pièce', isKept ? null : () => _edit(() => _canvas.remove(id))),
        ])),
      ])),
    );
  }
}

/// Cadre de sélection : trait cobalt fin, doublé d'un filet clair (sombre en thème sombre) pour rester lisible sur toute photo.
class _SelectionFrame extends Decoration {
  const _SelectionFrame();
  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _SelectionPainter();
}

class _SelectionPainter extends BoxPainter {
  @override
  void paint(Canvas c, Offset offset, ImageConfiguration configuration) {
    final r = RRect.fromRectAndRadius((offset & configuration.size!).inflate(2), const Radius.circular(4));
    c.drawRRect(r, Paint()..color = MuColors.onAcc..style = PaintingStyle.stroke..strokeWidth = 4);
    c.drawRRect(r, Paint()..color = MuColors.acc..style = PaintingStyle.stroke..strokeWidth = 2);
  }
}

/// Commande qui répète tant que le doigt reste posé : le premier pas compte pour une annulation, la suite non.
/// S'arrête au relâchement, à la sortie du bouton, à l'annulation du geste ou à la borne.
class _HoldBtn extends StatefulWidget {
  const _HoldBtn({super.key, required this.icon, required this.label, required this.onStep});
  final IconData icon;
  final String label;
  final bool Function(bool first)? onStep;
  @override
  State<_HoldBtn> createState() => _HoldBtnState();
}

class _HoldBtnState extends State<_HoldBtn> {
  Timer? _timer;
  bool _held = false;

  void _down(PointerDownEvent _) {
    _held = false;
    if (widget.onStep == null) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 450), () {
      _held = true;
      if (!(widget.onStep?.call(true) ?? false)) return;
      _timer = Timer.periodic(const Duration(milliseconds: 110), (t) { if (!(widget.onStep?.call(false) ?? false)) t.cancel(); });
    });
  }

  void _stop([_]) => _timer?.cancel();

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: _down,
        onPointerUp: _stop,
        onPointerCancel: _stop,
        onPointerMove: (e) { if (!(Offset.zero & context.size!).inflate(12).contains(e.localPosition)) _stop(); },
        // L'infobulle s'ouvrait à l'appui long, qui sert ici à répéter ; son texte reste lu par TalkBack.
        child: Center(child: TooltipTheme(
          data: const TooltipThemeData(triggerMode: TooltipTriggerMode.manual),
          child: _ToolBtn(widget.icon, widget.label, onPressed: widget.onStep == null ? null : () { if (!_held) widget.onStep!(true); }),
        )),
      );
}

/// Prend la main dès 8 dp quand un doigt est sur une pièce : sinon la page, qui défile sur les écrans moins hauts,
/// gagnait tous les glissers verticaux et la pièce ne bougeait pas (B-069). Ailleurs, la page défile normalement.
class _CanvasGesture extends ScaleGestureRecognizer {
  bool Function() grabs = () => false;
  final _from = <int, Offset>{};

  @override
  void handleEvent(PointerEvent event) {
    super.handleEvent(event);
    if (event is PointerDownEvent) _from[event.pointer] = event.position;
    if (event is PointerUpEvent || event is PointerCancelEvent) _from.remove(event.pointer);
    final from = _from[event.pointer];
    if (event is PointerMoveEvent && from != null && (event.position - from).distance > 8 && grabs()) resolve(GestureDisposition.accepted);
  }
}

/// Bouton d'outil, cible 48 dp, libellé lu par TalkBack et affiché en infobulle.
class _ToolBtn extends StatelessWidget {
  const _ToolBtn(this.icon, this.label, {super.key, this.onPressed});
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => IconButton(
        icon: Icon(icon, size: 22),
        tooltip: label,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          shape: const RoundedRectangleBorder(borderRadius: MuRadius.control),
          fixedSize: const Size(48, 48), tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          minimumSize: const Size(48, 48),
          foregroundColor: MuColors.tx,
          disabledForegroundColor: MuColors.tx3.withValues(alpha: 0.45),
        ),
      );
}

/// Colonne d'outils à côté du canvas ; se réduit si l'écran est très bas.
class _SideTools extends StatelessWidget {
  const _SideTools({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      );
}

/// Liste des brouillons : tous depuis CRÉER (mutations comprises), ceux du même parent depuis une mutation.
class _DraftsSheet extends StatefulWidget {
  const _DraftsSheet({required this.api, required this.parentId, required this.currentId, required this.saving, required this.onDelete});
  final Api api;
  final String? parentId, currentId;
  final Future<void> saving;
  final Future<void> Function(Draft) onDelete;
  @override
  State<_DraftsSheet> createState() => _DraftsSheetState();
}

class _DraftsSheetState extends State<_DraftsSheet> {
  late Future<List<Draft>> _f = _load();

  @override
  void initState() {
    super.initState();
    widget.saving.then((_) => _reload()); // la tenue en cours apparaît dès qu'elle est enregistrée
  }

  void _reload() {
    if (mounted) setState(() { _f = _load(); });
  }

  Future<List<Draft>> _load() async {
    final all = await widget.api.drafts();
    return all.where((d) => widget.parentId == null || d.parentOutfitId == widget.parentId).toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  Future<void> _delete(Draft d) async {
    try {
      await widget.onDelete(d);
    } catch (e) {
      if (mounted) showError(context, e);
    }
    _reload();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.6,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.fromLTRB(MuSpace.lg, MuSpace.lg, MuSpace.lg, MuSpace.sm), child: Text('Brouillons', style: MuText.d3)),
            Expanded(
              child: FutureBuilder<List<Draft>>(
                future: _f,
                builder: (context, s) {
                  if (s.hasError) return Padding(padding: const EdgeInsets.all(MuSpace.lg), child: Text('Brouillons indisponibles : ${s.error}', style: MuText.sm));
                  if (!s.hasData) return const Center(child: CircularProgressIndicator());
                  final list = s.data!;
                  if (list.isEmpty) return Padding(padding: EdgeInsets.all(MuSpace.lg), child: Text('Aucun brouillon. Ton canvas est enregistré automatiquement.', style: MuText.sm));
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(MuSpace.md, 0, MuSpace.md, MuSpace.md),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final d = list[i];
                      final p = CanvasModel.parsePayload(d.payload);
                      final when = d.updatedAt.toLocal();
                      final label = p.caption.isEmpty ? '${p.items.length} pièces' : p.caption;
                      return Container(
                        key: Key('draft.${d.id}'),
                        decoration: BoxDecoration(color: MuColors.bg, border: Border.all(color: d.id == widget.currentId ? MuColors.tx2 : MuColors.line2), borderRadius: MuRadius.control),
                        child: Row(children: [
                          Expanded(
                            child: Semantics(
                              button: true,
                              label: 'Reprendre le brouillon${d.parentOutfitId == null ? '' : ' de mutation'} : $label',
                              excludeSemantics: true, onTap: () => Navigator.of(context).pop(d),
                              child: InkWell(
                                onTap: () => Navigator.of(context).pop(d),
                                child: Padding(
                                  padding: const EdgeInsets.all(MuSpace.sm),
                                  child: Row(children: [
                                    SizedBox(width: 54, height: 96, child: FlatLay(pieces: [for (final x in p.items) Piece(garment: x.garment, isInherited: x.garment.id == p.keptGarmentId)], placements: p.items, compact: true)),
                                    const SizedBox(width: 12),
                                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: MuText.body),
                                      const SizedBox(height: 4),
                                      Text('${d.parentOutfitId == null ? '' : 'Mutation · '}${p.items.length} pièces · ${when.day.toString().padLeft(2, '0')}/${when.month.toString().padLeft(2, '0')} ${when.hour.toString().padLeft(2, '0')}:${when.minute.toString().padLeft(2, '0')}', style: MuText.caption),
                                    ])),
                                  ]),
                                ),
                              ),
                            ),
                          ),
                          _ToolBtn(MuIcons.delete, 'Supprimer le brouillon', key: Key('draft.delete.${d.id}'), onPressed: () => _delete(d)),
                        ]),
                      );
                    },
                  );
                },
              ),
            ),
          ]),
        ),
      );
}

/// Chargement impossible : message et bouton Réessayer (le travail à l'écran n'est pas touché).
class _LoadError extends StatelessWidget {
  const _LoadError(this.error, {required this.retryKey, required this.onRetry});
  final Object error;
  final String retryKey;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(MuSpace.xl),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$error', style: MuText.sm, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            MuButton('Réessayer', key: Key(retryKey), primary: false, expand: false, onPressed: onRetry),
          ]),
        ),
      );
}

/// « Catalogue | Ajuster » : le contenu du panneau.
class _Segments extends StatelessWidget {
  const _Segments({required this.adjust, required this.onCatalog, required this.onAdjust});
  final bool adjust;
  final VoidCallback onCatalog, onAdjust;
  @override
  Widget build(BuildContext context) {
    Widget part(String key, String label, bool on, VoidCallback tap) => Semantics(
          button: true, selected: on, label: label, excludeSemantics: true, onTap: tap,
          child: InkWell(
            key: Key(key), onTap: tap, borderRadius: MuRadius.control,
            child: SizedBox(height: 48, child: Center(child: Container(
              height: 36, alignment: Alignment.center, padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(color: on ? MuColors.s1 : Colors.transparent, borderRadius: const BorderRadius.all(Radius.circular(8))),
              child: Text(label, maxLines: 1, textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.1), style: MuText.label.copyWith(fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? MuColors.tx : MuColors.tx2)),
            ))),
          ),
        );
    return Stack(alignment: Alignment.center, children: [
      Positioned.fill(top: 4, bottom: 4, child: DecoratedBox(decoration: BoxDecoration(color: MuColors.s3, borderRadius: MuRadius.control))),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Row(mainAxisSize: MainAxisSize.min, children: [
        part('builder.tab.catalog', 'Catalogue', !adjust, onCatalog), part('builder.tab.adjust', 'Ajuster', adjust, onAdjust),
      ])),
    ]);
  }
}

class _GarmentSearch extends StatefulWidget {
  const _GarmentSearch({required this.source, required this.wardrobe, required this.rules});
  final List<Garment> source;
  final bool wardrobe;
  final RuleCheck rules;
  @override
  State<_GarmentSearch> createState() => _GarmentSearchState();
}

class _GarmentSearchState extends State<_GarmentSearch> {
  final _text = TextEditingController();
  late final _index = [for (final g in widget.source) GarmentIndex(g)];
  // Seuls les filtres qui donnent au moins une pièce sont proposés.
  late final _colors = [for (final c in colorFilters) if (_index.any((g) => g.shades.contains(c.$1))) c];
  late final _universes = [for (final u in universeLabels.entries) if (widget.source.any((g) => g.universes.contains(u.key))) u];
  String? _color, _universe;
  bool? _open; // vrai : couleurs ; faux : univers ; null : filtres repliés

  void _toggleFilter(bool colors) {
    FocusScope.of(context).unfocus(); // le clavier laisse la place aux résultats
    setState(() => _open = _open == colors ? null : colors);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final terms = searchTerms(_text.text);
    final matches = [
      for (final i in _index)
        if ((_color == null || i.shades.contains(_color)) && (_universe == null || i.garment.universes.contains(_universe)) && i.matches(terms)) i.garment,
    ];
    final forbidden = widget.rules.forbidden;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: FractionallySizedBox(
          heightFactor: 0.9,
          child: Column(children: [
            const SizedBox(height: MuSpace.md),
            Row(children: [
              _ToolBtn(MuIcons.back, 'Fermer la recherche', key: const Key('search.close'),
                  onPressed: () => Navigator.pop(context)),
              Expanded(child: TextField(
                key: const Key('search.query'),
                controller: _text,
                autofocus: true,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: widget.wardrobe ? 'Mon dressing' : 'Catalogue',
                  hintText: 'Veste noire, sneakers…',
                  isDense: true,
                ),
              )),
              _ToolBtn(MuIcons.close, 'Effacer la recherche', key: const Key('search.clear'),
                  onPressed: _text.text.isEmpty ? null : () => setState(_text.clear)),
            ]),
            const SizedBox(height: 8),
            Expanded(child: matches.isEmpty
                ? Center(child: Text('Aucune pièce trouvée', style: MuText.body))
                : ListView.builder(
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    itemCount: matches.length,
                    itemBuilder: (_, i) {
                      final g = matches[i];
                      final selected = widget.rules.pieces.any((p) => p.id == g.id);
                      final kept = g.id == widget.rules.kept?.id;
                      final blocked = forbidden.contains(g.id);
                      return ListTile(
                        key: Key('search.garment.${g.id}'),
                        enabled: !blocked && !kept,
                        leading: SizedBox.square(dimension: 52, child: _Thumb(garment: g)),
                        title: Text(g.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text(kept ? 'Héritée' : blocked ? 'Déjà dans la tenue d’origine' : familyLabel(g.family)),
                        trailing: Icon(kept || blocked ? MuIcons.private : selected ? MuIcons.removeCircle : MuIcons.addCircle,
                            semanticLabel: kept || blocked ? 'Verrouillée' : selected ? 'Retirer' : 'Ajouter'),
                        onTap: kept || blocked ? null : () => Navigator.pop(context, g),
                      );
                    },
                  )),
            // Filtres en bas de la feuille : à portée du pouce.
            if (_open == true)
              _FilterRow([
                for (final (code, label, argb) in _colors)
                  _FilterChip(label, key: Key('search.color.$code'), swatch: Color(argb), selected: _color == code,
                      onTap: () => setState(() => _color = _color == code ? null : code)),
              ]),
            if (_open == false)
              _FilterRow([
                for (final u in _universes)
                  _FilterChip(u.value, key: Key('search.universe.${u.key}'), selected: _universe == u.key,
                      onTap: () => setState(() => _universe = _universe == u.key ? null : u.key)),
              ]),
            if (_colors.isNotEmpty || _universes.isNotEmpty)
              Padding(padding: const EdgeInsets.fromLTRB(MuSpace.md, MuSpace.xs, MuSpace.md, MuSpace.sm), child: Row(children: [
                if (_colors.isNotEmpty)
                  Expanded(child: _FilterChip('Couleur${_color == null ? '' : ' : ${_colors.firstWhere((c) => c.$1 == _color).$2}'}',
                      key: const Key('search.filter.color'), selected: _color != null, open: _open == true, onTap: () => _toggleFilter(true))),
                if (_colors.isNotEmpty && _universes.isNotEmpty) const SizedBox(width: MuSpace.sm),
                if (_universes.isNotEmpty)
                  Expanded(child: _FilterChip('Univers${_universe == null ? '' : ' : ${universeLabels[_universe]}'}',
                      key: const Key('search.filter.universe'), selected: _universe != null, open: _open == false, onTap: () => _toggleFilter(false))),
              ])),
          ]),
        ),
      ),
    );
  }
}

class _FilterRow extends StatelessWidget {
  const _FilterRow(this.children);
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 48,
        child: SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: MuSpace.md), child: Row(children: [for (final c in children) Padding(padding: const EdgeInsets.only(right: MuSpace.sm), child: c)])),
      );
}

/// Filtre de recherche, cible 48 dp. [open] : bouton qui déplie une rangée de choix.
class _FilterChip extends StatelessWidget {
  const _FilterChip(this.label, {super.key, required this.selected, required this.onTap, this.swatch, this.open});
  final String label;
  final bool selected;
  final bool? open;
  final Color? swatch;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true, selected: selected, expanded: open, label: label, excludeSemantics: true, onTap: onTap,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: MuSpace.md),
            decoration: BoxDecoration(color: selected ? MuColors.ink : MuColors.s1, border: Border.all(color: selected ? MuColors.ink : MuColors.line2), borderRadius: MuRadius.pill),
            child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              if (swatch != null) ...[
                Container(width: 14, height: 14, decoration: BoxDecoration(color: swatch, border: Border.all(color: selected ? MuColors.onInk : MuColors.tx3), shape: BoxShape.circle)),
                const SizedBox(width: 8),
              ],
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: MuText.label.copyWith(color: selected ? MuColors.onInk : MuColors.tx))),
              if (open != null) Icon(open! ? MuIcons.unfold : MuIcons.fold, size: 18, color: selected ? MuColors.onInk : MuColors.tx),
            ]),
          ),
        ),
      );
}

class _FamilyTabs extends StatelessWidget {
  const _FamilyTabs({required this.value, required this.onChanged, required this.counts, required this.wardrobeCount, required this.onWardrobe});
  final Family? value; // null = onglet DRESSING actif
  final ValueChanged<Family> onChanged;
  final Map<Family, int> counts;
  final int wardrobeCount;
  final VoidCallback onWardrobe;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 48,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.only(left: MuSpace.md), children: [
          for (final f in Family.values)
            Padding(padding: const EdgeInsets.only(right: 6), child: MuChip('${familyLabel(f)}${counts[f]! > 0 ? ' ${counts[f]}' : ''}', key: Key('tab.${f.name}'), selected: f == value, onTap: () => onChanged(f))),
          Padding(padding: const EdgeInsets.only(right: 6), child: MuChip('Dressing${wardrobeCount > 0 ? ' $wardrobeCount' : ''}', key: const Key('tab.wardrobe'), semantic: 'Mon dressing, pièces importées privées', selected: value == null, onTap: onWardrobe)),
        ]),
      );
}

class _Thumb extends ConsumerWidget {
  const _Thumb({required this.garment});
  final Garment garment;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ColoredBox(
        color: MuColors.support,
        child: garment.imagePath == null ? const SizedBox.expand() : GarmentShot(garment: garment, url: ref.watch(apiProvider).imageUrl(garment.imagePath!), padding: 0.06),
      );
}

class _GarmentTile extends StatelessWidget {
  const _GarmentTile({super.key, required this.garment, required this.width, required this.selected, required this.kept, required this.forbidden, required this.onTap});
  final Garment garment;
  final double width;
  final bool selected, kept, forbidden;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true, selected: selected, excludeSemantics: true, onTap: onTap,
        label: '${garment.name}${kept ? ', pièce héritée' : forbidden ? ', indisponible : déjà dans la tenue d\'origine' : ''}',
        child: InkWell(
          onTap: onTap, borderRadius: MuRadius.control,
          child: SizedBox(width: width, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(borderRadius: MuRadius.control, border: selected && !kept ? Border.all(color: MuColors.acc, width: 2) : null),
              child: ClipRRect(borderRadius: MuRadius.control, child: Stack(children: [
                Positioned.fill(child: Opacity(opacity: forbidden ? 0.35 : 1, child: _Thumb(garment: garment))),
                if (kept) const Positioned(left: 4, top: 4, child: MuTag('Héritée', filled: true)),
                if (selected && !kept) Positioned(right: 5, top: 5, child: DecoratedBox(decoration: BoxDecoration(color: MuColors.onAcc, shape: BoxShape.circle), child: Icon(MuIcons.selected, color: MuColors.acc, size: 20))),
                if (forbidden) const Positioned(left: 4, top: 4, child: MuTag('Parent')),
              ])),
            )),
            const SizedBox(height: 3),
            Text(garment.name, maxLines: 1, overflow: TextOverflow.ellipsis, textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3), style: MuText.caption.copyWith(color: selected ? MuColors.tx : MuColors.tx2)),
          ])),
        ),
      );
}
