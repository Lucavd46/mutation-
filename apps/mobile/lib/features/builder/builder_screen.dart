import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/api.dart';
import '../../core/models.dart';
import '../../core/png_export.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../wardrobe/wardrobe_screen.dart';
import '../../widgets/ui.dart';
import 'canvas_state.dart';
import 'rules.dart';

/// Fit Builder : sélection de pièces + canvas 9:16 éditable (déplacement, taille, rotation, calques,
/// verrouillage, annuler/rétablir, modèles), brouillons serveur et export PNG. Avec [parentId] : écran
/// MUTATION — on garde exactement 1 pièce principale du parent, puis on compose le reste.
class BuilderScreen extends ConsumerStatefulWidget {
  const BuilderScreen({super.key, this.parentId, this.dailyDropId, this.imposedId});
  final String? parentId;
  final String? dailyDropId, imposedId;
  @override
  ConsumerState<BuilderScreen> createState() => _BuilderState();
}

enum _DraftStatus { idle, saving, saved, error }

class _BuilderState extends ConsumerState<BuilderScreen> {
  Outfit? _parent;
  Garment? _kept;
  CanvasModel _canvas = CanvasModel();
  Family _tab = Family.top;
  bool _wardrobeTab = false; // onglet « DRESSING » : pièces importées (privées)
  final _caption = TextEditingController();
  bool _busy = false;
  Object? _loadError;

  // Brouillon serveur (sauvegarde automatique débouncée).
  String? _draftId;
  Timer? _draftTimer;
  Future<void>? _saving;
  bool _savePending = false, _publishing = false;
  _DraftStatus _draft = _DraftStatus.idle;

  // Geste en cours sur une pièce.
  double _gScale = 1, _gRot = 0;
  bool _gRecorded = false;

  final _boundary = GlobalKey();

  bool get _isMutation => widget.parentId != null;
  List<Garment> get _selected => _canvas.garments;

  @override
  void initState() {
    super.initState();
    if (_isMutation) _loadParent();
    _caption.addListener(_scheduleSave);
  }

  @override
  void dispose() {
    _draftTimer?.cancel();
    _caption.dispose();
    super.dispose();
  }

  Future<void> _loadParent() async {
    try {
      final p = await ref.read(apiProvider).outfit(widget.parentId!);
      if (!mounted) return;
      if (widget.dailyDropId != null) {
        final imposed = p.pieces.map((piece) => piece.garment)
            .where((g) => g.id == widget.imposedId && g.isPrincipal).firstOrNull;
        if (imposed == null) {
          setState(() => _loadError = 'Pièce imposée indisponible. Rouvre le Daily Drop.');
          return;
        }
        _keep(imposed);
      }
      setState(() => _parent = p);
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  void _keep(Garment g) => setState(() {
        if (_kept != null) _canvas.remove(_kept!.id, record: false);
        _kept = g;
        _canvas.add(g, record: false);
        _tab = g.family == Family.top || g.family == Family.outerwear ? Family.bottom : Family.top;
      });

  void _toggle(Garment g, RuleCheck rc) {
    if (g.id == _kept?.id) return;
    if (rc.forbidden.contains(g.id)) {
      showError(context, 'Une seule pièce du parent peut survivre : celle-ci est déjà dans la tenue d\'origine.');
      return;
    }
    _edit(() => _canvas.contains(g.id) ? _canvas.remove(g.id) : _canvas.add(g));
  }

  /// Applique une modification du canvas, rafraîchit et planifie la sauvegarde du brouillon.
  void _edit(void Function() f) {
    setState(f);
    _scheduleSave();
  }

  /// Outil sur la pièce sélectionnée : un checkpoint d'annulation, puis l'opération.
  void _tool(bool Function(String id) op) {
    final id = _canvas.selectedId;
    if (id == null) return;
    _canvas.checkpoint();
    if (!op(id)) _canvas.undo(); // rien n'a changé (pièce verrouillée, borne) : on retire le checkpoint
    _edit(() {});
  }

  // ---------- Brouillons ----------

  Map<String, dynamic> _payload() => _canvas.toPayload(caption: _caption.text.trim(), keptGarmentId: _kept?.id);

  void _scheduleSave() {
    _draftTimer?.cancel();
    if (_publishing || _canvas.items.isEmpty) return;
    _draftTimer = Timer(const Duration(milliseconds: 1500), _flushDraft);
  }

  /// Une seule requête à la fois (évite deux POST concurrents qui créeraient deux brouillons).
  Future<void> _flushDraft() {
    if (_saving != null) {
      _savePending = true;
      return _saving!;
    }
    return _saving = () async {
      do {
        _savePending = false;
        if (!mounted || _publishing) break;
        setState(() => _draft = _DraftStatus.saving);
        try {
          final d = await ref.read(apiProvider).saveDraft(id: _draftId, parentOutfitId: widget.parentId, payload: _payload());
          _draftId = d.id;
          if (mounted) setState(() => _draft = _DraftStatus.saved);
        } catch (_) {
          // Le travail reste en mémoire ; message discret dans l'en-tête du canvas.
          if (mounted) setState(() => _draft = _DraftStatus.error);
        }
      } while (_savePending);
      _saving = null;
    }();
  }

  Future<void> _openDrafts() async {
    final api = ref.read(apiProvider);
    final picked = await showModalBottomSheet<Draft>(
      context: context,
      backgroundColor: MuColors.s1,
      shape: const RoundedRectangleBorder(),
      isScrollControlled: true,
      builder: (_) => _DraftsSheet(api: api, parentId: widget.parentId, currentId: _draftId),
    );
    if (picked == null || !mounted) return;
    final d = CanvasModel.parsePayload(picked.payload);
    if (widget.dailyDropId != null && (d.keptGarmentId != widget.imposedId ||
        !d.items.any((p) => p.garment.id == widget.imposedId))) {
      showError(context, 'Ce brouillon ne garde pas la pièce du jour.');
      return;
    }
    setState(() {
      _canvas.load(d.items, template: d.template, customized: d.customized);
      _caption.removeListener(_scheduleSave);
      _caption.text = d.caption;
      _caption.addListener(_scheduleSave);
      _draftId = picked.id;
      _draft = _DraftStatus.saved;
      if (_isMutation && d.keptGarmentId != null) {
        _kept = d.items.where((p) => p.garment.id == d.keptGarmentId).firstOrNull?.garment ?? _kept;
      }
    });
  }

  /// Duplique la tenue en cours dans un NOUVEAU brouillon (l'édition continue sur l'original).
  Future<void> _duplicate() async {
    if (_canvas.items.isEmpty) return;
    try {
      await ref.read(apiProvider).saveDraft(parentOutfitId: widget.parentId, payload: _payload());
      if (mounted) _snack('Copie enregistrée dans BROUILLONS.');
    } catch (e) {
      if (mounted) showError(context, 'Copie impossible pour l\'instant : $e');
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
      if (mounted) showError(context, 'Export impossible : $e');
    }
  }

  void _snack(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m, style: MuText.body)));

  // ---------- Publication ----------

  Future<void> _publish() async {
    setState(() => _busy = true);
    _publishing = true;
    _draftTimer?.cancel();
    try {
      await _saving; // une sauvegarde en vol ne doit pas recréer le brouillon après publication
      final api = ref.read(apiProvider);
      final items = _canvas.items;
      final Outfit o = _isMutation
          ? await api.mutate(parentId: widget.parentId!, items: items, inheritedGarmentId: _kept!.id,
              dailyDropId: widget.dailyDropId, caption: _caption.text.trim())
          : await api.publish(items: items, caption: _caption.text.trim());
      final draftId = _draftId;
      _draftId = null;
      if (draftId != null) unawaited(api.deleteDraft(draftId).catchError((_) {}));
      await ref.read(sessionProvider.notifier).refreshMe();
      if (!mounted) return;
      _snack(_isMutation ? 'Mutation publiée · ${genLabel(o.generation)} de ${o.lineageCode}' : 'Tenue publiée · lignée ${o.lineageCode}');
      if (_isMutation) {
        // Une seule transition : l'écran de mutation est remplacé par l'arbre (deux transitions
        // simultanées pop + push déclenchaient une assertion Hero, vue au test de bout en bout).
        context.pushReplacement('/lineage/${o.id}');
      } else {
        setState(() {
          _canvas = CanvasModel();
          _caption.clear();
          _draft = _DraftStatus.idle;
        });
        _publishing = false;
        context.push('/lineage/${o.id}');
      }
    } catch (e) {
      _publishing = false;
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _search(List<Garment> source, RuleCheck rc) async {
    final picked = await showModalBottomSheet<Garment>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: MuColors.s1,
      shape: const RoundedRectangleBorder(),
      builder: (_) => _GarmentSearch(source: source, wardrobe: _wardrobeTab, rules: rc),
    );
    if (!mounted) return;
    if (picked != null) _toggle(picked, rc);
  }

  // ---------- Interface ----------

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final rc = RuleCheck(_selected, parent: _parent, kept: _kept);
    final body = _isMutation && _parent == null
        ? Center(child: _loadError != null ? Text(_loadError.toString(), style: MuText.sm) : const CircularProgressIndicator(color: MuColors.acc))
        : _isMutation && _kept == null
            ? _KeepStep(parent: _parent!, onKeep: _keep)
            : _compose(catalog, rc);
    return Scaffold(
      appBar: _isMutation
          ? AppBar(
              backgroundColor: MuColors.bg, elevation: 0, scrolledUnderElevation: 0,
              title: Text(widget.dailyDropId != null ? 'DAILY DROP · COMPOSER' :
                _kept == null ? 'MUTATION · 1/2 GARDER' : 'MUTATION · 2/2 COMPOSER', style: MuText.mono.copyWith(color: MuColors.acc)),
            )
          : null,
      body: SafeArea(top: !_isMutation, child: body),
    );
  }

  Widget _compose(AsyncValue<List<Garment>> catalog, RuleCheck rc) {
    final screenH = MediaQuery.sizeOf(context).height;
    final regionH = (screenH * 0.36).clamp(150.0, 380.0);
    final sel = _canvas.selected;
    final source = _wardrobeTab ? ref.watch(wardrobeProvider) : catalog;
    final available = source.asData?.value;
    final studio = Column(children: [
      SizedBox(
        height: regionH,
        child: Column(children: [
          SizedBox(
            height: 22,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [
                Flexible(
                  child: Text(_isMutation ? '${genLabel((_parent?.generation ?? 0) + 1)} · ${_parent?.lineageCode ?? ''}' : 'NOUVELLE RACINE · G0',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.monoSm.copyWith(color: _isMutation ? MuColors.acc : MuColors.tx)),
                ),
                const SizedBox(width: 8),
                Text(
                  switch (_draft) {
                    _DraftStatus.idle => templateLabel(_canvas.template),
                    _DraftStatus.saving => 'BROUILLON…',
                    _DraftStatus.saved => 'BROUILLON ENREGISTRÉ',
                    _DraftStatus.error => 'HORS LIGNE · GARDÉ ICI',
                  },
                  key: const Key('builder.draftStatus'),
                  maxLines: 1,
                  style: MuText.monoSm.copyWith(color: _draft == _DraftStatus.error ? MuColors.red : MuColors.tx3, fontSize: 10),
                ),
              ]),
            ),
          ),
          Expanded(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: _SideTools(children: [
                _ToolBtn(Icons.undo, 'Annuler', key: const Key('builder.undo'), onPressed: _canvas.canUndo ? () => _edit(() => _canvas.undo()) : null),
                _ToolBtn(Icons.redo, 'Rétablir', key: const Key('builder.redo'), onPressed: _canvas.canRedo ? () => _edit(() => _canvas.redo()) : null),
                _ToolBtn(Icons.crop_free, 'Recadrer : disposition automatique', key: const Key('builder.reframe'),
                    onPressed: _selected.isEmpty ? null : () => _edit(() => _canvas.applyTemplate(LayoutTemplate.flatLay))),
                _ToolBtn(Icons.dashboard_customize_outlined, 'Modèle suivant (actuel : ${templateLabel(_canvas.template)})', key: const Key('builder.template'),
                    onPressed: _selected.isEmpty ? null : () => _edit(() => _canvas.applyTemplate(LayoutTemplate.values[(_canvas.template.index + 1) % LayoutTemplate.values.length]))),
              ])),
              AspectRatio(aspectRatio: 9 / 16, child: _editableCanvas()),
              Expanded(child: _SideTools(children: [
                _ToolBtn(Icons.inventory_2_outlined, 'Brouillons', key: const Key('builder.drafts'), onPressed: _openDrafts),
                _ToolBtn(Icons.copy_all, 'Dupliquer la tenue en brouillon', key: const Key('builder.duplicate'), onPressed: _selected.isEmpty ? null : _duplicate),
                _ToolBtn(Icons.image_outlined, 'Exporter en PNG', key: const Key('builder.export'), onPressed: _selected.isEmpty ? null : _exportPng),
              ])),
            ]),
          ),
        ]),
      ),
      if (sel != null) _pieceToolbar(sel),
      _RulesBar(rc: rc),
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
        _ToolBtn(Icons.search, _wardrobeTab ? 'Rechercher dans mon dressing' : 'Rechercher dans le catalogue',
            key: const Key('builder.search'),
            onPressed: available == null || available.isEmpty ? null : () => _search(available, rc)),
      ]),
      Expanded(
        child: source.when(
          loading: () => const Center(child: CircularProgressIndicator(color: MuColors.acc)),
          error: (e, _) => Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(e.toString(), style: MuText.sm, textAlign: TextAlign.center))),
          data: (all) {
            final list = _wardrobeTab ? all : all.where((g) => g.family == _tab).toList();
            if (_wardrobeTab && list.isEmpty) {
              return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Ton dressing est vide. Importe tes pièces depuis ton profil.', key: const Key('builder.wardrobeEmpty'), style: MuText.sm, textAlign: TextAlign.center)));
            }
            return GridView.builder(
              key: const Key('builder.grid'),
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.78),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final g = list[i];
                return _GarmentTile(
                  key: Key('garment.${g.id}'), garment: g,
                  selected: _canvas.contains(g.id), kept: g.id == _kept?.id, forbidden: rc.forbidden.contains(g.id),
                  onTap: () => _toggle(g, rc),
                );
              },
            );
          },
        ),
      ),
      Container(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: MuColors.line))),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Row(children: [
          Expanded(
            child: TextField(
              key: const Key('builder.caption'), controller: _caption, maxLength: 200, style: MuText.body,
              decoration: const InputDecoration(labelText: 'LÉGENDE', counterText: '', isDense: true),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 150,
            child: MuButton(_isMutation ? 'Muter' : 'Publier', key: const Key('builder.publish'), loading: _busy, onPressed: rc.ok && !_busy ? _publish : null),
          ),
        ]),
      ),
    ]);
    // Le clavier peut réduire le Scaffold parent, y compris derrière la recherche.
    // Garder les gestes et le cadrage du studio, et permettre de rejoindre la légende.
    return LayoutBuilder(builder: (_, bounds) {
      final minHeight = regionH + (sel == null ? 310 : 370);
      if (bounds.maxHeight >= minHeight) return studio;
      return SingleChildScrollView(child: SizedBox(height: minHeight, child: studio));
    });
  }

  /// Canvas 9:16 : un doigt déplace la pièce, deux doigts règlent taille et rotation.
  /// Chaque geste a son équivalent dans la barre d'outils et dans les actions TalkBack.
  Widget _editableCanvas() {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final pieces = {for (final g in _selected) g.id: Piece(garment: g, isInherited: g.id == _kept?.id)};
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      return Stack(clipBehavior: Clip.hardEdge, children: [
        Positioned.fill(
          child: RepaintBoundary(
            key: _boundary,
            child: FlatLay(pieces: pieces.values.toList(), placements: _canvas.items, compact: true),
          ),
        ),
        // Fond : un toucher hors des pièces désélectionne.
        Positioned.fill(
          child: Semantics(
            label: 'Canvas de la tenue, format 9:16',
            child: GestureDetector(behavior: HitTestBehavior.translucent, onTap: () => setState(() => _canvas.selectedId = null)),
          ),
        ),
        if (_selected.isEmpty) const Center(child: Text('CHOISIS TES PIÈCES ↓', style: MuText.mono)),
        for (final p in _canvas.byZ) _pieceHandle(p, size, pieces[p.garment.id]!, reduce),
      ]);
    });
  }

  Widget _pieceHandle(Placement p, Size size, Piece piece, bool reduce) {
    final id = p.garment.id;
    final selected = _canvas.selectedId == id;
    void select() => setState(() => _canvas.selectedId = id);
    void nudge(double dx, double dy) => _tool((i) => _canvas.moveBy(i, dx, dy));
    return Positioned.fromRect(
      rect: FlatLay.rectFor(p, size),
      child: Transform.rotate(
        angle: p.rotation * math.pi / 180,
        child: Semantics(
          key: Key('canvas.$id'),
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
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: select,
            onScaleStart: (_) {
              _canvas.selectedId = id;
              _gScale = p.scale;
              _gRot = p.rotation;
              _gRecorded = false;
              setState(() {});
            },
            onScaleUpdate: (d) {
              if (p.locked) return;
              if (!_gRecorded) {
                _canvas.checkpoint();
                _gRecorded = true;
              }
              setState(() {
                _canvas.moveBy(id, d.focalPointDelta.dx / size.width, d.focalPointDelta.dy / size.height);
                if (d.pointerCount > 1) {
                  _canvas.setScale(id, _gScale * d.scale);
                  _canvas.setRotation(id, _gRot + d.rotation * 180 / math.pi);
                }
              });
            },
            onScaleEnd: (_) {
              if (_gRecorded) _scheduleSave();
            },
            child: AnimatedContainer(
              duration: reduce ? Duration.zero : const Duration(milliseconds: 140),
              decoration: BoxDecoration(border: Border.all(color: selected ? MuColors.tx : Colors.transparent, width: 1.5)),
              child: p.locked && selected
                  ? const Align(alignment: Alignment.topRight, child: Icon(Icons.lock, size: 14, color: MuColors.tx))
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  /// Barre d'outils de la pièce sélectionnée, en bas de zone du pouce (boutons 52 dp).
  Widget _pieceToolbar(Placement p) {
    final id = p.garment.id;
    final free = !p.locked;
    final isKept = id == _kept?.id;
    final n = CanvasBounds.nudge;
    return Container(
      key: const Key('builder.toolbar'),
      height: 56,
      decoration: const BoxDecoration(color: MuColors.s2, border: Border(top: BorderSide(color: MuColors.line2), bottom: BorderSide(color: MuColors.line2))),
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 4), children: [
        _ToolBtn(Icons.close, 'Fermer les outils', key: const Key('tool.close'), onPressed: () => setState(() => _canvas.selectedId = null)),
        _ToolBtn(p.locked ? Icons.lock : Icons.lock_open, p.locked ? 'Déverrouiller' : 'Verrouiller', key: const Key('tool.lock'),
            onPressed: () => _edit(() => _canvas.toggleLock(id))),
        _ToolBtn(Icons.remove, 'Réduire', key: const Key('tool.smaller'), onPressed: free ? () => _tool((i) => _canvas.scaleBy(i, 1 / CanvasBounds.scaleStep)) : null),
        _ToolBtn(Icons.add, 'Agrandir', key: const Key('tool.bigger'), onPressed: free ? () => _tool((i) => _canvas.scaleBy(i, CanvasBounds.scaleStep)) : null),
        _ToolBtn(Icons.rotate_left, 'Pivoter de −15°', key: const Key('tool.rotL'), onPressed: free ? () => _tool((i) => _canvas.rotateBy(i, -CanvasBounds.rotateStep)) : null),
        _ToolBtn(Icons.rotate_right, 'Pivoter de +15°', key: const Key('tool.rotR'), onPressed: free ? () => _tool((i) => _canvas.rotateBy(i, CanvasBounds.rotateStep)) : null),
        _ToolBtn(Icons.flip_to_back, 'Calque vers l\'arrière', key: const Key('tool.back'), onPressed: free ? () => _tool((i) => _canvas.shiftLayer(i, -1)) : null),
        _ToolBtn(Icons.flip_to_front, 'Calque vers l\'avant', key: const Key('tool.front'), onPressed: free ? () => _tool((i) => _canvas.shiftLayer(i, 1)) : null),
        _ToolBtn(Icons.delete_outline, isKept ? 'La pièce héritée ne peut pas être retirée' : 'Retirer la pièce', key: const Key('tool.remove'),
            onPressed: isKept ? null : () => _edit(() => _canvas.remove(id))),
        _ToolBtn(Icons.arrow_back, 'Déplacer à gauche', onPressed: free ? () => _tool((i) => _canvas.moveBy(i, -n, 0)) : null),
        _ToolBtn(Icons.arrow_upward, 'Déplacer vers le haut', onPressed: free ? () => _tool((i) => _canvas.moveBy(i, 0, -n)) : null),
        _ToolBtn(Icons.arrow_downward, 'Déplacer vers le bas', onPressed: free ? () => _tool((i) => _canvas.moveBy(i, 0, n)) : null),
        _ToolBtn(Icons.arrow_forward, 'Déplacer à droite', onPressed: free ? () => _tool((i) => _canvas.moveBy(i, n, 0)) : null),
      ]),
    );
  }
}

/// Bouton d'outil carré (angles vifs), cible 52 dp, libellé lu par TalkBack et affiché en infobulle.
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
          shape: const RoundedRectangleBorder(),
          fixedSize: const Size(52, 52),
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

/// Liste des brouillons du contexte courant (création ou mutation du même parent) : reprendre ou supprimer.
class _DraftsSheet extends StatefulWidget {
  const _DraftsSheet({required this.api, required this.parentId, required this.currentId});
  final Api api;
  final String? parentId, currentId;
  @override
  State<_DraftsSheet> createState() => _DraftsSheetState();
}

class _DraftsSheetState extends State<_DraftsSheet> {
  late Future<List<Draft>> _f = _load();

  Future<List<Draft>> _load() async {
    final all = await widget.api.drafts();
    return all.where((d) => d.parentOutfitId == widget.parentId).toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  Future<void> _delete(Draft d) async {
    try {
      await widget.api.deleteDraft(d.id);
    } catch (e) {
      if (mounted) showError(context, e);
    }
    if (mounted) setState(() => _f = _load());
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.6,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), child: Text('BROUILLONS', style: MuText.d3)),
            Expanded(
              child: FutureBuilder<List<Draft>>(
                future: _f,
                builder: (context, s) {
                  if (s.hasError) return Padding(padding: const EdgeInsets.all(16), child: Text('Brouillons indisponibles : ${s.error}', style: MuText.sm));
                  if (!s.hasData) return const Center(child: CircularProgressIndicator(color: MuColors.acc));
                  final list = s.data!;
                  if (list.isEmpty) return const Padding(padding: EdgeInsets.all(16), child: Text('Aucun brouillon. Ton canvas est enregistré automatiquement.', style: MuText.sm));
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final d = list[i];
                      final p = CanvasModel.parsePayload(d.payload);
                      final when = d.updatedAt.toLocal();
                      final label = p.caption.isEmpty ? '${p.items.length} pièces' : p.caption;
                      return Container(
                        key: Key('draft.${d.id}'),
                        decoration: BoxDecoration(color: MuColors.bg, border: Border.all(color: d.id == widget.currentId ? MuColors.tx2 : MuColors.line2)),
                        child: Row(children: [
                          Expanded(
                            child: Semantics(
                              button: true,
                              label: 'Reprendre le brouillon : $label',
                              excludeSemantics: true,
                              child: InkWell(
                                onTap: () => Navigator.of(context).pop(d),
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Row(children: [
                                    SizedBox(width: 54, height: 96, child: FlatLay(pieces: [for (final x in p.items) Piece(garment: x.garment, isInherited: x.garment.id == p.keptGarmentId)], placements: p.items, compact: true, marks: false)),
                                    const SizedBox(width: 12),
                                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: MuText.body),
                                      const SizedBox(height: 4),
                                      Text('${p.items.length} PIÈCES · ${when.day.toString().padLeft(2, '0')}/${when.month.toString().padLeft(2, '0')} ${when.hour.toString().padLeft(2, '0')}:${when.minute.toString().padLeft(2, '0')}', style: MuText.monoSm),
                                    ])),
                                  ]),
                                ),
                              ),
                            ),
                          ),
                          _ToolBtn(Icons.delete_outline, 'Supprimer le brouillon', key: Key('draft.delete.${d.id}'), onPressed: () => _delete(d)),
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

class _KeepStep extends StatelessWidget {
  const _KeepStep({required this.parent, required this.onKeep});
  final Outfit parent;
  final void Function(Garment) onKeep;
  @override
  Widget build(BuildContext context) {
    final mains = parent.pieces.where((p) => p.garment.isPrincipal).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      Text('GARDE UNE PIÈCE', style: MuText.d1),
      const SizedBox(height: 6),
      Text('De la tenue de @${parent.author?.handle ?? 'anonyme'} (${genLabel(parent.generation)}, ${parent.lineageCode}). Elle survivra dans ta mutation ; tout le reste change.', style: MuText.sm),
      const SizedBox(height: 16),
      SizedBox(height: 300, child: FlatLay(pieces: parent.pieces, placements: parent.placements)),
      const SizedBox(height: 16),
      for (final p in mains)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            key: Key('keep.${p.garment.id}'),
            onTap: () => onKeep(p.garment),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: MuColors.s1, border: Border.all(color: MuColors.line2)),
              child: Row(children: [
                SizedBox(width: 56, height: 56, child: _Thumb(garment: p.garment)),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.garment.name, style: MuText.h2),
                  Text(familyLabel(p.garment.family) + (p.survivalStreak > 0 ? ' · SURVIE ×${p.survivalStreak}' : ''), style: MuText.monoSm),
                ])),
                Text('GARDER →', style: MuText.mono.copyWith(color: MuColors.acc)),
              ]),
            ),
          ),
        ),
    ]);
  }
}

class _RulesBar extends StatelessWidget {
  const _RulesBar({required this.rc});
  final RuleCheck rc;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: MuColors.s1,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Wrap(spacing: 12, runSpacing: 4, children: [
          for (final (label, ok) in rc.lines)
            Text('${ok ? '✓' : '·'} ${label.toUpperCase()}', style: MuText.monoSm.copyWith(color: ok ? MuColors.acc : MuColors.tx3)),
        ]),
      );
}

/// Comparaison locale, y compris les accents décomposés et les noms avec tiret.
String _searchKey(String text) => text.toLowerCase()
    .replaceAll(RegExp(r'[àáâäãå]'), 'a')
    .replaceAll(RegExp(r'[éèêë]'), 'e')
    .replaceAll(RegExp(r'[íîïì]'), 'i')
    .replaceAll(RegExp(r'[òóôöõ]'), 'o')
    .replaceAll(RegExp(r'[úùûü]'), 'u')
    .replaceAll('ç', 'c').replaceAll('œ', 'oe').replaceAll('æ', 'ae').replaceAll('ÿ', 'y')
    .replaceAll(RegExp(r'[\u0300-\u036f]'), '')
    .replaceAll(RegExp(r"[\s\-_’']+"), '');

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
  late final _index = {
    for (final g in widget.source) g: (_searchKey(g.name), _searchKey(g.category), _searchKey(familyLabel(g.family))),
  };

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchKey(_text.text);
    final matches = [
      for (final item in _index.entries)
        if (item.value.$1.contains(query) || item.value.$2.contains(query) || item.value.$3.contains(query)) item.key,
    ];
    final forbidden = widget.rules.forbidden;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: FractionallySizedBox(
          heightFactor: 0.9,
          child: Column(children: [
            Row(children: [
              _ToolBtn(Icons.arrow_back, 'Fermer la recherche', key: const Key('search.close'),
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
                  hintText: 'Nom ou catégorie',
                  isDense: true,
                ),
              )),
              _ToolBtn(Icons.clear, 'Effacer la recherche', key: const Key('search.clear'),
                  onPressed: _text.text.isEmpty ? null : () => setState(_text.clear)),
            ]),
            const SizedBox(height: 8),
            Expanded(child: matches.isEmpty
                ? const Center(child: Text('Aucune pièce trouvée', style: MuText.body))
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
                        trailing: Icon(kept || blocked ? Icons.lock_outline : selected ? Icons.remove_circle_outline : Icons.add_circle_outline,
                            semanticLabel: kept || blocked ? 'Verrouillée' : selected ? 'Retirer' : 'Ajouter'),
                        onTap: kept || blocked ? null : () => Navigator.pop(context, g),
                      );
                    },
                  )),
          ]),
        ),
      ),
    );
  }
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
        height: 44,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
          for (final f in Family.values)
            InkWell(
              key: Key('tab.${f.name}'),
              onTap: () => onChanged(f),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: f == value ? MuColors.acc : Colors.transparent, width: 2))),
                child: Text('${familyLabel(f)}${counts[f]! > 0 ? ' ${counts[f]}' : ''}', style: MuText.mono.copyWith(color: f == value ? MuColors.tx : MuColors.tx3)),
              ),
            ),
          Semantics(
            button: true, selected: value == null, label: 'Mon dressing, pièces importées privées',
            child: InkWell(
              key: const Key('tab.wardrobe'),
              onTap: onWardrobe,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: value == null ? MuColors.acc : Colors.transparent, width: 2))),
                child: ExcludeSemantics(
                  child: Text('DRESSING${wardrobeCount > 0 ? ' $wardrobeCount' : ''}', style: MuText.mono.copyWith(color: value == null ? MuColors.tx : MuColors.tx3)),
                ),
              ),
            ),
          ),
        ]),
      );
}

class _Thumb extends ConsumerWidget {
  const _Thumb({required this.garment});
  final Garment garment;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
        color: MuColors.floor,
        padding: const EdgeInsets.all(4),
        child: garment.imagePath == null
            ? const SizedBox.shrink()
            : Image.network(ref.watch(apiProvider).imageUrl(garment.imagePath!), headers: Api.imageHeaders(ref.watch(apiProvider).imageUrl(garment.imagePath!)), fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink()),
      );
}

class _GarmentTile extends StatelessWidget {
  const _GarmentTile({super.key, required this.garment, required this.selected, required this.kept, required this.forbidden, required this.onTap});
  final Garment garment;
  final bool selected, kept, forbidden;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true, selected: selected, label: garment.name,
        child: InkWell(
          onTap: onTap,
          child: Opacity(
            opacity: forbidden ? 0.35 : 1,
            child: Container(
              decoration: BoxDecoration(color: MuColors.s1, border: Border.all(color: selected ? MuColors.acc : MuColors.line, width: selected ? 2 : 1)),
              child: Column(children: [
                Expanded(child: Stack(children: [
                  Positioned.fill(child: _Thumb(garment: garment)),
                  if (kept) const Positioned(left: 0, top: 0, child: MuTag('HÉRITÉE', color: MuColors.acc, filled: true)),
                  if (selected && !kept) const Positioned(right: 4, top: 4, child: Icon(Icons.check_box, color: MuColors.acc, size: 18)),
                  if (forbidden) const Positioned(left: 0, top: 0, child: MuTag('PARENT', color: MuColors.tx3)),
                ])),
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
                  child: Text(garment.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: MuText.monoSm.copyWith(color: MuColors.tx2, fontSize: 10.5)),
                ),
              ]),
            ),
          ),
        ),
      );
}
