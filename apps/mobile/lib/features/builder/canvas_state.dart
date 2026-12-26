import 'dart:math' as math;
import '../../core/models.dart';
import '../../widgets/garment_layout.dart';
export '../../widgets/garment_layout.dart' show LayoutTemplate, autoLayout;

String templateLabel(LayoutTemplate t) => switch (t) {
      LayoutTemplate.flatLay => 'FLAT LAY',
      LayoutTemplate.column => 'COLONNE',
      LayoutTemplate.stacked => 'SUPERPOSÉ',
    };

/// Bornes des transforms (cohérentes avec `Placement.toItemJson`, contrat `Transform`).
abstract final class CanvasBounds {
  static const minScale = 0.2, maxScale = 3.0;
  /// Le centre de la partie visible reste dans le cadre : au moins un quart de la pièce est toujours visible et touchable.
  static const minPos = 0.0, maxPos = 1.0;
  static const scaleStep = 1.15, rotateStep = 15.0, nudge = 0.03;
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
  void forgetHistory() {
    _undo.clear();
    _redo.clear();
  }

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  Placement? _find(String id) => _items.where((p) => p.garment.id == id).firstOrNull;
  bool contains(String garmentId) => _find(garmentId) != null;

  _Snap _snap() => _Snap([for (final p in _items) p.copy()], template, customized);

  /// À appeler AVANT chaque modification annulable (un geste complet = un seul checkpoint).
  void checkpoint() => _record(_snap());

  void _record(_Snap s) {
    _undo.add(s);
    if (_undo.length > maxHistory) _undo.removeAt(0);
    _redo.clear();
  }

  /// Exécute [op] et n'enregistre une étape d'annulation que si la tenue a changé : une action sans effet
  /// (borne atteinte, pièce déjà devant) ne vide pas la pile « rétablir ». [record] faux : suite d'un même geste.
  bool attempt(void Function() op, {bool record = true}) {
    final before = _snap();
    op();
    if (_snap().same(before)) return false;
    if (record) _record(before);
    return true;
  }

  void _restore(_Snap s) {
    // Le verrou n'est pas une étape d'historique : annuler un geste ne déverrouille rien.
    final locks = {for (final p in _items) p.garment.id: p.locked};
    _items = [for (final p in s.items) p.copy()..locked = locks[p.garment.id] ?? p.locked];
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

  /// Calques renumérotés 0..n-1 (le contrat refuse z > 100).
  void _renumber() {
    for (final (i, p) in byZ.indexed) {
      p.z = i;
    }
  }

  /// Disposition automatique de [garments] ; une pièce verrouillée garde sa place, sa taille et son calque.
  void _autoLayout(List<Garment> garments) {
    final locked = [for (final (i, p) in byZ.indexed) if (p.locked && garments.any((g) => g.id == p.garment.id)) (i, p)];
    final auto = autoLayout(garments, template);
    final order = [...auto]..sort((a, b) => a.z.compareTo(b.z));
    for (final (_, p) in locked) {
      order.removeWhere((q) => q.garment.id == p.garment.id);
    }
    for (final (i, p) in locked) {
      order.insert(math.min(i, order.length), p);
    }
    for (final (i, p) in order.indexed) {
      p.z = i;
    }
    _items = [for (final g in garments) order.firstWhere((p) => p.garment.id == g.id)];
  }

  /// Ramène dans le cadre une pièce dont le centre visible en est sorti.
  void _keepVisible(Placement p) {
    final c = visibleBounds(p).center;
    p.x += c.dx.clamp(CanvasBounds.minPos, CanvasBounds.maxPos) - c.dx;
    p.y += c.dy.clamp(CanvasBounds.minPos, CanvasBounds.maxPos) - c.dy;
  }

  /// [at] : place exacte à reprendre (pièce gardée, posée comme sur la tenue d'origine).
  void add(Garment g, {bool record = true, Placement? at}) {
    if (contains(g.id)) return;
    if (record) checkpoint();
    final all = [...garments, g];
    if (!customized) {
      _autoLayout(all);
    } else {
      // À sa place dans les calques : un bas ajouté après une retouche ne passe pas devant le haut.
      final order = byZ;
      final above = order.indexWhere((p) => _layer(p.garment) > _layer(g));
      final fresh = autoLayout(all, template).last;
      order.insert(above < 0 ? order.length : above, fresh);
      for (final (i, p) in order.indexed) {
        p.z = i;
      }
      _items.add(fresh);
    }
    if (at != null) {
      _find(g.id)!
        ..x = at.x
        ..y = at.y
        ..scale = at.scale.clamp(CanvasBounds.minScale, CanvasBounds.maxScale)
        ..rotation = at.rotation;
      customized = true;
    }
  }

  /// Pose un look entier : les pièces communes gardent leur place, les autres prennent celle du modèle.
  /// Une seule étape d'annulation.
  bool applyLook(List<Garment> pieces) => attempt(() {
        final ids = {for (final g in pieces) g.id};
        for (final g in garments) {
          if (!ids.contains(g.id)) remove(g.id, record: false);
        }
        for (final g in pieces) {
          add(g, record: false);
        }
        selectedId = null;
      });

  static int _layer(Garment g) => const [Family.bottom, Family.top, Family.outerwear, Family.footwear, Family.accessory].indexOf(g.family);

  /// Échange une pièce contre une autre au même endroit : centre, rotation, calque et taille relative conservés.
  void replace(String oldId, Garment g) {
    final i = _items.indexWhere((p) => p.garment.id == oldId);
    if (i < 0 || _items[i].locked || contains(g.id)) return;
    checkpoint();
    final old = _items[i], was = autoLayout(garments, template)[i];
    final all = [...garments]..[i] = g;
    if (!customized) {
      _autoLayout(all);
    } else {
      final fresh = autoLayout(all, template)[i];
      fresh
        ..scale = (fresh.scale * old.scale / was.scale).clamp(CanvasBounds.minScale, CanvasBounds.maxScale)
        ..rotation = old.rotation
        ..z = old.z;
      final to = visibleBounds(old).center, from = visibleBounds(fresh).center;
      fresh
        ..x += to.dx - from.dx
        ..y += to.dy - from.dy;
      _items[i] = fresh;
    }
    selectedId = g.id;
  }

  void remove(String garmentId, {bool record = true}) {
    if (!contains(garmentId)) return;
    if (record) checkpoint();
    _items.removeWhere((p) => p.garment.id == garmentId);
    if (selectedId == garmentId) selectedId = null;
    customized ? _renumber() : _autoLayout(garments);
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
    _items.forEach(_keepVisible);
    _renumber();
  }

  /// « Recadrer » / changement de modèle : disposition automatique, sauf pour les pièces verrouillées.
  void applyTemplate(LayoutTemplate t) {
    attempt(() {
      template = t;
      _autoLayout(garments);
      customized = false;
    });
  }

  /// Applique [f] à une pièce libre ; renvoie vrai si elle a vraiment changé.
  bool _change(String id, void Function(Placement p) f) {
    final p = _find(id);
    if (p == null || p.locked) return false;
    final before = (p.x, p.y, p.scale, p.rotation);
    f(p);
    _keepVisible(p);
    if ((p.x - before.$1).abs() < 1e-9 && (p.y - before.$2).abs() < 1e-9 && p.scale == before.$3 && p.rotation == before.$4) {
      p.x = before.$1; // bruit d'arrondi à la borne
      p.y = before.$2;
      return false;
    }
    customized = true;
    return true;
  }

  /// Déplacement en fraction du canvas. Sans effet sur une pièce verrouillée.
  bool moveBy(String id, double dx, double dy) => _change(id, (p) {
        p.x += dx;
        p.y += dy;
      });

  /// Position absolue et, à deux doigts, taille et rotation. Une pièce presque droite se redresse (±4°).
  bool transform(String id, {required double x, required double y, double? scale, double? rotation}) => _change(id, (p) {
        p.x = x;
        p.y = y;
        if (scale != null) p.scale = scale.clamp(CanvasBounds.minScale, CanvasBounds.maxScale);
        if (rotation != null) {
          final r = ((rotation + 180) % 360) - 180;
          p.rotation = r.abs() < 4 ? 0 : r;
        }
      });

  /// Milieu de la partie visible au milieu de la largeur : la hauteur, la taille et l'angle ne bougent pas.
  bool center(String id) => _change(id, (p) => p.x += 0.5 - visibleBounds(p).center.dx);

  bool setScale(String id, double s) => _change(id, (p) => p.scale = s.clamp(CanvasBounds.minScale, CanvasBounds.maxScale));

  /// Rotation normalisée dans [-180, 180).
  bool setRotation(String id, double deg) => _change(id, (p) => p.rotation = ((deg + 180) % 360) - 180);

  bool scaleBy(String id, double f) => _find(id) != null && setScale(id, _find(id)!.scale * f);

  /// Pivote jusqu'au prochain multiple de [d] : les boutons ramènent toujours une pièce penchée à 0°.
  bool rotateBy(String id, double d) {
    final p = _find(id);
    if (p == null) return false;
    return setRotation(id, ((p.rotation / d + 1e-6).floor() + 1) * d);
  }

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

  /// Même tenue ? Le verrou est ignoré : il n'est pas annulable.
  bool same(_Snap o) =>
      template == o.template && customized == o.customized && items.length == o.items.length &&
      [for (final (i, p) in items.indexed) (p, o.items[i])].every((e) {
        final (a, b) = e;
        return a.garment.id == b.garment.id && a.x == b.x && a.y == b.y && a.scale == b.scale && a.rotation == b.rotation && a.z == b.z;
      });
}
