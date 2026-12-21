import 'dart:math' as math;
import '../../core/models.dart';

/// Modèles de disposition du canvas 9:16.
enum LayoutTemplate { flatLay, column, stacked }

String templateLabel(LayoutTemplate t) => switch (t) {
      LayoutTemplate.flatLay => 'FLAT LAY',
      LayoutTemplate.column => 'COLONNE',
      LayoutTemplate.stacked => 'SUPERPOSÉ',
    };

/// Bornes des transforms (cohérentes avec `Placement.toItemJson`, contrat `Transform`).
abstract final class CanvasBounds {
  static const minScale = 0.2, maxScale = 3.0;
  static const minPos = -0.2, maxPos = 1.2; // une pièce peut déborder un peu du cadre, jamais disparaître
  static const scaleStep = 1.15, rotateStep = 15.0, nudge = 0.03;
}

/// Disposition automatique en repère normalisé (x, y = centre ; scale 1 = 50 % de la largeur ; canvas 9:16).
/// [LayoutTemplate.flatLay] reproduit la composition historique de `FlatLay`.
List<Placement> autoLayout(List<Garment> garments, LayoutTemplate t) {
  const ar = 16 / 9; // hauteur / largeur
  // Taille d'une pièce (fraction de la HAUTEUR, comme FlatLay) → scale (fraction de 0,5 × largeur).
  double sc(double rh, double maxW) => math.min(rh * ar, maxW) / 0.5;
  const h = {Family.top: 0.34, Family.outerwear: 0.38, Family.bottom: 0.44, Family.footwear: 0.14, Family.accessory: 0.12};
  final tops = garments.where((g) => g.family == Family.top || g.family == Family.outerwear).toList()
    ..sort((a, b) => a.family.index.compareTo(b.family.index));
  final bottoms = garments.where((g) => g.family == Family.bottom).toList();
  final shoes = garments.where((g) => g.family == Family.footwear).toList();
  final acc = garments.where((g) => g.family == Family.accessory).toList();
  final out = <String, Placement>{};
  var z = 0;
  void put(Garment g, double x, double y, double s) => out[g.id] = Placement(garment: g, x: x, y: y, scale: s, z: z++);

  switch (t) {
    case LayoutTemplate.flatLay:
      for (final (i, g) in tops.indexed) {
        final n = tops.length;
        put(g, n == 1 ? 0.5 : 0.36 + 0.28 * i / (n - 1), 0.24 + i * 0.02, sc(h[g.family]!, n == 1 ? 0.7 : 0.55));
      }
      for (final (i, g) in bottoms.indexed) {
        final n = bottoms.length;
        put(g, n == 1 ? 0.5 : 0.38 + 0.24 * i / (n - 1), 0.58, sc(h[Family.bottom]!, 0.6));
      }
      for (final (i, g) in shoes.indexed) {
        final n = shoes.length;
        put(g, n == 1 ? 0.5 : 0.32 + 0.36 * i / (n - 1), 0.88, sc(h[Family.footwear]!, 0.4));
      }
      for (final (i, g) in acc.indexed) {
        put(g, i.isEven ? 0.86 : 0.14, 0.1 + (i ~/ 2) * 0.16, sc(h[Family.accessory]!, 0.24));
      }
    case LayoutTemplate.column:
      final mains = [...tops, ...bottoms, ...shoes];
      final n = mains.length;
      for (final (i, g) in mains.indexed) {
        put(g, 0.4, n == 1 ? 0.5 : 0.1 + 0.8 * i / (n - 1), math.min(0.9, 1.5 / math.max(n, 1)));
      }
      for (final (i, g) in acc.indexed) {
        put(g, 0.84, 0.12 + i * 0.2, 0.36);
      }
    case LayoutTemplate.stacked:
      // Superposé : pièces principales qui se chevauchent sur l'axe central, accessoires en éventail.
      for (final (i, g) in shoes.indexed) {
        put(g, 0.42 + 0.16 * i, 0.82, 0.7);
      }
      for (final (i, g) in bottoms.indexed) {
        put(g, 0.5 + 0.06 * i, 0.6, 1.4);
      }
      for (final (i, g) in tops.indexed) {
        put(g, 0.46 + 0.08 * i, 0.3 + 0.04 * i, 1.3);
      }
      for (final (i, g) in acc.indexed) {
        put(g, 0.2 + 0.2 * (i % 4), 0.08, 0.36);
      }
  }
  // Ordre d'origine conservé (la liste suit la sélection), z déjà attribué par calque.
  return [for (final g in garments) out[g.id]!];
}

/// État éditable du canvas : pièces posées, sélection, pile annuler/rétablir. Logique pure, testable sans widget.
class CanvasModel {
  CanvasModel({List<Placement>? items, this.template = LayoutTemplate.flatLay}) : _items = items ?? [];

  List<Placement> _items;
  LayoutTemplate template;
  String? selectedId;

  /// true dès qu'un geste ou un outil a modifié la disposition : les nouvelles pièces
  /// prennent alors leur place du modèle sans déplacer les autres.
  bool customized = false;

  final _undo = <_Snap>[];
  final _redo = <_Snap>[];
  static const maxHistory = 50;

  List<Placement> get items => List.unmodifiable(_items);
  List<Placement> get byZ => [..._items]..sort((a, b) => a.z.compareTo(b.z));
  List<Garment> get garments => [for (final p in _items) p.garment];
  Placement? get selected => selectedId == null ? null : _find(selectedId!);
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  Placement? _find(String id) => _items.where((p) => p.garment.id == id).firstOrNull;
  bool contains(String garmentId) => _find(garmentId) != null;

  _Snap _snap() => _Snap([for (final p in _items) p.copy()], template, customized);

  /// À appeler AVANT chaque modification annulable (un geste complet = un seul checkpoint).
  void checkpoint() {
    _undo.add(_snap());
    if (_undo.length > maxHistory) _undo.removeAt(0);
    _redo.clear();
  }

  void _restore(_Snap s) {
    _items = [for (final p in s.items) p.copy()];
    template = s.template;
    customized = s.customized;
    if (selectedId != null && !contains(selectedId!)) selectedId = null;
  }

  bool undo() {
    if (_undo.isEmpty) return false;
    _redo.add(_snap());
    _restore(_undo.removeLast());
    return true;
  }

  bool redo() {
    if (_redo.isEmpty) return false;
    _undo.add(_snap());
    _restore(_redo.removeLast());
    return true;
  }

  int get _topZ => _items.fold(-1, (m, p) => math.max(m, p.z));

  void add(Garment g, {bool record = true}) {
    if (contains(g.id)) return;
    if (record) checkpoint();
    final all = [...garments, g];
    if (!customized) {
      _items = autoLayout(all, template);
    } else {
      final slot = autoLayout(all, template).last;
      _items.add(slot..z = _topZ + 1);
    }
  }

  void remove(String garmentId, {bool record = true}) {
    if (!contains(garmentId)) return;
    if (record) checkpoint();
    _items.removeWhere((p) => p.garment.id == garmentId);
    if (selectedId == garmentId) selectedId = null;
    if (!customized) _items = autoLayout(garments, template);
  }

  /// Remplace tout le contenu (reprise d'un brouillon, ou pièce gardée en mutation).
  /// L'historique est vidé : reprendre un brouillon ouvre une nouvelle session d'édition.
  void load(List<Placement> items, {LayoutTemplate? template, bool customized = true}) {
    _undo.clear();
    _redo.clear();
    _items = [for (final p in items) p.copy()];
    if (template != null) this.template = template;
    this.customized = customized;
    selectedId = null;
  }

  /// « Recadrer » / changement de modèle : disposition automatique, verrous conservés.
  void applyTemplate(LayoutTemplate t) {
    checkpoint();
    final locks = {for (final p in _items) p.garment.id: p.locked};
    template = t;
    _items = autoLayout(garments, t);
    for (final p in _items) {
      p.locked = locks[p.garment.id] ?? false;
    }
    customized = false;
  }

  /// Déplacement en fraction du canvas. Sans effet sur une pièce verrouillée.
  bool moveBy(String id, double dx, double dy) {
    final p = _find(id);
    if (p == null || p.locked) return false;
    p.x = (p.x + dx).clamp(CanvasBounds.minPos, CanvasBounds.maxPos);
    p.y = (p.y + dy).clamp(CanvasBounds.minPos, CanvasBounds.maxPos);
    customized = true;
    return true;
  }

  bool setScale(String id, double s) {
    final p = _find(id);
    if (p == null || p.locked) return false;
    p.scale = s.clamp(CanvasBounds.minScale, CanvasBounds.maxScale);
    customized = true;
    return true;
  }

  bool setRotation(String id, double deg) {
    final p = _find(id);
    if (p == null || p.locked) return false;
    p.rotation = ((deg + 180) % 360) - 180; // normalisé dans [-180, 180)
    customized = true;
    return true;
  }

  bool scaleBy(String id, double f) => _find(id) != null && setScale(id, _find(id)!.scale * f);
  bool rotateBy(String id, double d) => _find(id) != null && setRotation(id, _find(id)!.rotation + d);

  /// Calques : +1 = vers l'avant, −1 = vers l'arrière (échange avec le voisin). Sans effet sur une pièce verrouillée.
  bool shiftLayer(String id, int dir) {
    final p = _find(id);
    if (p == null || p.locked) return false;
    final order = byZ;
    final i = order.indexOf(p), j = i + dir;
    if (j < 0 || j >= order.length) return false;
    order.insert(j, order.removeAt(i));
    for (final (k, q) in order.indexed) {
      q.z = k;
    }
    customized = true;
    return true;
  }

  void toggleLock(String id) {
    final p = _find(id);
    if (p != null) p.locked = !p.locked;
  }

  // --- Brouillon ---
  Map<String, dynamic> toPayload({String? caption, String? keptGarmentId}) => {
        'schemaVersion': 1,
        'items': [for (final p in _items) p.toDraftJson()],
        'caption': caption ?? '',
        'keptGarmentId': keptGarmentId,
        'template': template.name,
        'customized': customized,
      };

  static ({List<Placement> items, String caption, String? keptGarmentId, LayoutTemplate template, bool customized}) parsePayload(Map<String, dynamic> j) => (
        items: [for (final i in (j['items'] as List? ?? const [])) Placement.fromDraftJson((i as Map).cast<String, dynamic>())],
        caption: (j['caption'] as String?) ?? '',
        keptGarmentId: j['keptGarmentId'] as String?,
        template: LayoutTemplate.values.where((t) => t.name == j['template']).firstOrNull ?? LayoutTemplate.flatLay,
        customized: j['customized'] != false,
      );
}

class _Snap {
  _Snap(this.items, this.template, this.customized);
  final List<Placement> items;
  final LayoutTemplate template;
  final bool customized;
}
