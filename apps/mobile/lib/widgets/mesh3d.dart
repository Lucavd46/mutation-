import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../core/theme.dart';

/// Modèles 3D originaux du projet (`scripts/brand3d/mesh.py`). Trois rendus distincts, jamais confondus :
/// vraie 3D interactive ([Mesh3D], maillage éclairé sur l'appareil), rendu pré-calculé ([still], image Blender)
/// et photo détourée d'un vêtement (`GarmentImage`), qui ne tourne jamais.
enum Model3D {
  monogram('monogramme', 900 / 756, -14, 8),
  sneaker('sneaker', 1080 / 756, -32, 16);
  const Model3D(this.file, this.aspect, this.yaw, this.pitch);
  final String file;
  /// Rapport largeur / hauteur du rendu, et angles de départ : l'image fixe et la 3D se superposent.
  final double aspect, yaw, pitch;
  String get still => 'assets/3d/${file}_rendu.webp';
}

/// Maillage chargé à la demande : sommets, normales, occlusion ambiante, texture.
class Mesh {
  Mesh._(this.positions, this.normals, this.occlusion, this.uv, this.triangles, this.first, this.texture);
  final Float32List positions, normals, occlusion, uv;
  final Uint16List triangles;
  /// Nombre de triangles peints avant tous les autres : la semelle, toujours sous la tige.
  final int first;
  final ui.Image texture;

  static final _cache = <Model3D, Future<Mesh>>{};
  static Future<Mesh> load(Model3D m) => _cache[m] ??= _read(m).onError((e, s) { _cache.remove(m); return Future.error(e!, s); });

  static Future<Mesh> _read(Model3D m) async {
    final d = await rootBundle.load('assets/3d/${m.file}.mu3d');
    final t = await rootBundle.load('assets/3d/${m.file}.webp');
    final codec = await ui.instantiateImageCodec(t.buffer.asUint8List(t.offsetInBytes, t.lengthInBytes));
    final texture = (await codec.getNextFrame()).image;
    return parse(d, texture);
  }

  /// Format « MU3D » : voir l'en-tête de `scripts/brand3d/mesh.py`.
  static Mesh parse(ByteData d, ui.Image texture) {
    if (d.getUint32(0) != 0x4D553344) throw const FormatException('maillage MU3D attendu');
    const le = Endian.little;
    final n = d.getUint16(4, le), f = d.getUint16(6, le);
    final p = Float32List(n * 3), q = Float32List(n * 3), ao = Float32List(n), uv = Float32List(n * 2), tri = Uint16List(f * 3);
    final first = d.getUint16(8, le);
    var o = 10;
    for (var i = 0; i < n; i++, o += 14) {
      for (var k = 0; k < 3; k++) {
        p[i * 3 + k] = d.getInt16(o + 2 * k, le) / 32767;
        q[i * 3 + k] = d.getInt8(o + 6 + k) / 127;
      }
      ao[i] = d.getUint8(o + 9) / 255;
      uv[i * 2] = d.getUint16(o + 10, le) / 65535 * texture.width;
      uv[i * 2 + 1] = d.getUint16(o + 12, le) / 65535 * texture.height;
    }
    for (var i = 0; i < f * 3; i++, o += 2) { tri[i] = d.getUint16(o, le); }
    return Mesh._(p, q, ao, uv, tri, first, texture);
  }
}

/// Objet 3D : image pré-calculée d'abord, maillage seulement quand on demande à le tourner.
/// Rien ne bouge tout seul. Avec le mouvement réduit, l'image reste et les boutons tournent par pas.
class Mesh3D extends StatefulWidget {
  const Mesh3D(this.model, {super.key, required this.label, this.interactive = true, this.buttons = false, this.shadow = false, this.onFirstTurn});
  final Model3D model;
  final String label;
  /// Tourner au doigt (glissement horizontal), et boutons « tourner » si [buttons].
  final bool interactive, buttons, shadow;
  final VoidCallback? onFirstTurn;
  @override
  State<Mesh3D> createState() => Mesh3DState();
}

class Mesh3DState extends State<Mesh3D> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this)..addListener(_step);
  final _view = ValueNotifier<(double, double)>((0, 0));
  Mesh? _mesh;
  bool _asked = false, _failed = false;
  double _from = 0, _to = 0;

  /// La 3D locale a pris la place de l'image (tests, mesures de fluidité).
  bool get live => _mesh != null;
  (double, double) get view => _view.value;

  @override
  void initState() {
    super.initState();
    _view.value = (widget.model.yaw, widget.model.pitch);
  }

  @override
  void dispose() {
    _turn.dispose();
    _view.dispose();
    super.dispose();
  }

  Future<void> wake() async {
    if (_asked) return;
    _asked = true;
    widget.onFirstTurn?.call();
    try {
      final m = await Mesh.load(widget.model);
      if (mounted) setState(() { _mesh = m; _failed = false; });
    } catch (_) {
      _asked = false;
      if (mounted) setState(() => _failed = true); // l'image fixe reste
    }
  }

  void _step() => _view.value = (_from + (_to - _from) * Curves.easeOutCubic.transform(_turn.value), _view.value.$2);

  void turn(double degrees) {
    wake();
    final still = MediaQuery.disableAnimationsOf(context);
    _from = _view.value.$1;
    _to = (_turn.isAnimating ? _to : _from) + degrees;
    if (still) { _view.value = (_to, _view.value.$2); return; }
    _turn.duration = MuMotion.slow;
    _turn.forward(from: 0);
  }

  void _drag(DragUpdateDetails d, double width) {
    _turn.stop();
    _view.value = (_view.value.$1 + d.delta.dx / width * 200, widget.model.pitch);
  }

  @override
  Widget build(BuildContext context) {
    final mesh = _mesh;
    Widget object = AspectRatio(
      aspectRatio: widget.model.aspect,
      child: LayoutBuilder(builder: (_, c) {
        final Widget drawn = mesh == null
            ? Image.asset(widget.model.still, fit: BoxFit.contain, filterQuality: FilterQuality.medium, excludeFromSemantics: true)
            : RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _MeshPainter(mesh, _view)));
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: widget.interactive ? (_) => wake() : null,
          onHorizontalDragUpdate: widget.interactive ? (d) => _drag(d, c.maxWidth) : null,
          child: Stack(fit: StackFit.expand, children: [
            if (widget.shadow) CustomPaint(painter: _GroundPainter(MuColors.shadow)),
            drawn,
          ]),
        );
      }),
    );
    object = Semantics(
      image: true, label: widget.label, excludeSemantics: true,
      onIncrease: widget.interactive ? () => turn(30) : null, onDecrease: widget.interactive ? () => turn(-30) : null,
      value: widget.interactive ? '${_view.value.$1.round() % 360} degrés' : null,
      increasedValue: widget.interactive ? '${(_view.value.$1.round() + 30) % 360} degrés' : null,
      decreasedValue: widget.interactive ? '${(_view.value.$1.round() - 30) % 360} degrés' : null,
      child: object,
    );
    if (!widget.buttons) return object;
    Widget button(String key, String label, IconData icon, double by) => IconButton.outlined(
          key: Key(key), tooltip: label, iconSize: 24, icon: Icon(icon, color: MuColors.tx),
          style: IconButton.styleFrom(minimumSize: const Size(56, 48), side: BorderSide(color: MuColors.field), shape: const RoundedRectangleBorder(borderRadius: MuRadius.control)),
          onPressed: () => turn(by),
        );
    return Column(mainAxisSize: MainAxisSize.min, children: [
      object,
      const SizedBox(height: MuSpace.md),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        button('mesh.left', 'Tourner vers la gauche', MuIcons.rotateLeft, -45),
        const SizedBox(width: MuSpace.md),
        button('mesh.right', 'Tourner vers la droite', MuIcons.rotateRight, 45),
      ]),
      if (_failed) Padding(padding: const EdgeInsets.only(top: MuSpace.sm), child: Text('Le modèle 3D ne s\'est pas chargé : voici son rendu fixe.', style: MuText.caption)),
    ]);
  }
}

/// Ombre de contact au sol, fixe : elle ne dépend pas de l'angle.
class _GroundPainter extends CustomPainter {
  _GroundPainter(this.color);
  final Color color;
  @override
  void paint(Canvas c, Size s) => c.drawOval(
      Rect.fromCenter(center: Offset(s.width * 0.5, s.height * 0.78), width: s.width * 0.72, height: s.height * 0.16),
      Paint()..color = color..maskFilter = MaskFilter.blur(BlurStyle.normal, s.width * 0.03));
  @override
  bool shouldRepaint(covariant _GroundPainter old) => old.color != color;
}

/// Projection, éclairage par sommet et tri en profondeur sur l'appareil, puis un seul appel `drawVertices`.
class _MeshPainter extends CustomPainter {
  _MeshPainter(this.mesh, this.view)
      : _screen = Float32List(mesh.positions.length ~/ 3 * 2), _depth = Float32List(mesh.positions.length ~/ 3), _colors = Int32List(mesh.positions.length ~/ 3),
        _paint = (Paint()
          ..filterQuality = FilterQuality.medium
          ..shader = ui.ImageShader(mesh.texture, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage)),
        super(repaint: view);
  final Mesh mesh;
  final ValueNotifier<(double, double)> view;
  final Float32List _screen, _depth;
  final Int32List _colors;
  final Paint _paint;

  /// Caméra du rendu Blender : focale 85 mm sur 36 mm, à 4,9 unités.
  static const _lens = 85 / 36, _distance = 4.9;
  /// Lumière principale douce, en haut à gauche, et léger débouchage à droite.
  static const _key = (-0.47, 0.66, 0.59), _fill = (0.80, 0.14, 0.58);

  @override
  void paint(Canvas canvas, Size size) {
    final (yawDeg, pitchDeg) = view.value;
    final cy = math.cos(yawDeg * math.pi / 180), sy = math.sin(yawDeg * math.pi / 180);
    final cp = math.cos(pitchDeg * math.pi / 180), sp = math.sin(pitchDeg * math.pi / 180);
    final p = mesh.positions, n = mesh.normals, ao = mesh.occlusion, f = _lens * size.width;
    final count = _depth.length;
    var near = -10.0, far = 10.0;
    for (var i = 0, j = 0; i < count; i++, j += 3) {
      final x = p[j], y = p[j + 1], z = p[j + 2];
      final x1 = x * cy + z * sy, z1 = -x * sy + z * cy;
      final y2 = y * cp - z1 * sp, z2 = y * sp + z1 * cp;
      final k = f / (_distance - z2);
      _screen[i * 2] = size.width / 2 + x1 * k;
      _screen[i * 2 + 1] = size.height / 2 - y2 * k;
      _depth[i] = z2;
      if (z2 > near) near = z2;
      if (z2 < far) far = z2;
      final nx = n[j], ny = n[j + 1], nz = n[j + 2];
      final a = nx * cy + nz * sy, b1 = -nx * sy + nz * cy;
      final b = ny * cp - b1 * sp, c = ny * sp + b1 * cp;
      final key = math.max(0.0, a * _key.$1 + b * _key.$2 + c * _key.$3), fill = math.max(0.0, a * _fill.$1 + b * _fill.$2 + c * _fill.$3);
      final open = 0.30 + 0.70 * ao[i]; // l'occlusion assombrit les creux sans les noircir
      final light = (0.62 + 0.10 * b) * open + 0.48 * key * open + 0.14 * fill;
      final l = (math.min(1.0, light) * 255).round();
      _colors[i] = 0xFF000000 | l << 16 | l << 8 | l;
    }
    // Tri par paquets de profondeur, faces arrière écartées.
    final t = mesh.triangles, faces = t.length ~/ 3;
    const buckets = 1024;
    final head = Int32List(buckets * 2)..fillRange(0, buckets * 2, -1), next = Int32List(faces);
    final scale = (buckets - 1) / math.max(1e-6, near - far);
    var kept = 0;
    for (var i = 0; i < faces; i++) {
      final a = t[i * 3], b = t[i * 3 + 1], c = t[i * 3 + 2];
      final ax = _screen[a * 2], ay = _screen[a * 2 + 1];
      final area = (_screen[b * 2] - ax) * (_screen[c * 2 + 1] - ay) - (_screen[b * 2 + 1] - ay) * (_screen[c * 2] - ax);
      if (area >= 0) continue;
      final k = (((_depth[a] + _depth[b] + _depth[c]) / 3 - far) * scale).toInt().clamp(0, buckets - 1) + (i < mesh.first ? 0 : buckets);
      next[i] = head[k];
      head[k] = i;
      kept++;
    }
    final order = Uint16List(kept * 3);
    var o = 0;
    for (var k = 0; k < buckets * 2; k++) {
      for (var i = head[k]; i >= 0; i = next[i]) {
        order[o++] = t[i * 3];
        order[o++] = t[i * 3 + 1];
        order[o++] = t[i * 3 + 2];
      }
    }
    if (kept == 0) return;
    final v = ui.Vertices.raw(VertexMode.triangles, _screen, textureCoordinates: mesh.uv, colors: _colors, indices: order);
    canvas.drawVertices(v, BlendMode.modulate, _paint);
    v.dispose();
  }

  @override
  bool shouldRepaint(covariant _MeshPainter old) => old.mesh != mesh;
}
