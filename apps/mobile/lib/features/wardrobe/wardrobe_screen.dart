import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/api.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/ui.dart';

/// Pièces importées (dressing privé). Pas de nouvel essai automatique : une erreur reste affichée.
final wardrobeProvider = FutureProvider.autoDispose<List<Garment>>((ref) {
  ref.watch(accountIdProvider); // dressing privé : jamais celui du compte précédent
  return ref.read(apiProvider).wardrobe();
}, retry: (_, _) => null);

/// Source d'image injectable (les tests n'ont ni galerie ni caméra). Renvoie les octets bruts, ou null si annulé.
typedef PickImageBytes = Future<Uint8List?> Function(ImageSource source);

final wardrobePickerProvider = Provider<PickImageBytes>((ref) => (source) async {
      final f = await ImagePicker().pickImage(source: source, requestFullMetadata: false);
      return f?.readAsBytes();
    });

/// Catégories acceptées par l'API (slug → libellé), groupées par famille.
const wardrobeCategories = <(String, String, String)>[
  ('tshirt', 'T-shirt', 'HAUTS'), ('maillot', 'Maillot', 'HAUTS'), ('hoodie', 'Hoodie', 'HAUTS'), ('pull', 'Pull', 'HAUTS'),
  ('veste', 'Veste', 'COUCHES'), ('manteau', 'Manteau', 'COUCHES'),
  ('jean', 'Jean', 'BAS'), ('baggy', 'Baggy', 'BAS'), ('cargo', 'Cargo', 'BAS'), ('jogging', 'Jogging', 'BAS'), ('short', 'Short', 'BAS'),
  ('chaussures', 'Chaussures', 'PIEDS'),
  ('casquette', 'Casquette', 'ACCESSOIRES'), ('bonnet', 'Bonnet', 'ACCESSOIRES'), ('lunettes', 'Lunettes', 'ACCESSOIRES'),
  ('sac', 'Sac', 'ACCESSOIRES'), ('bijoux', 'Bijoux', 'ACCESSOIRES'), ('accessoire', 'Accessoire', 'ACCESSOIRES'),
];

/// Couleurs (enum ColorName de l'OpenAPI) → libellé.
const wardrobeColors = <(String, String)>[
  ('black', 'Noir'), ('white', 'Blanc'), ('grey', 'Gris'), ('beige', 'Beige'), ('brown', 'Marron'), ('red', 'Rouge'),
  ('orange', 'Orange'), ('yellow', 'Jaune'), ('green', 'Vert'), ('khaki', 'Kaki'), ('blue', 'Bleu'), ('navy', 'Marine'),
  ('purple', 'Violet'), ('pink', 'Rose'), ('silver', 'Argent'), ('gold', 'Or'), ('multicolor', 'Multicolore'),
];

// ---------- Traitement d'image (Dart pur, exécuté hors du fil d'interface) ----------

/// Image normalisée : orientation EXIF appliquée, métadonnées retirées, ≤ 2048 px. PNG si transparence, sinon JPEG.
class PreparedImage {
  const PreparedImage(this.bytes, this.width, this.height, this.png);
  final Uint8List bytes;
  final int width, height;
  final bool png;
}

PreparedImage prepareImage(Uint8List raw) {
  final d = img.decodeImage(raw);
  if (d == null) throw const FormatException('Format d\'image non reconnu');
  var o = img.bakeOrientation(d);
  const maxSide = 2048;
  if (math.max(o.width, o.height) > maxSide) {
    o = o.width >= o.height ? img.copyResize(o, width: maxSide) : img.copyResize(o, height: maxSide);
  }
  final png = o.hasAlpha;
  return PreparedImage(png ? img.encodePng(o) : img.encodeJpg(o, quality: 92), o.width, o.height, png);
}

/// Recadre `bytes` selon un rectangle normalisé (l, t, r, b ∈ 0..1).
Uint8List cropImage((Uint8List, bool, double, double, double, double) a) {
  final (bytes, png, l, t, r, b) = a;
  final d = img.decodeImage(bytes)!;
  final x = (l * d.width).round().clamp(0, d.width - 1);
  final y = (t * d.height).round().clamp(0, d.height - 1);
  final w = ((r - l) * d.width).round().clamp(1, d.width - x);
  final h = ((b - t) * d.height).round().clamp(1, d.height - y);
  final c = img.copyCrop(d, x: x, y: y, width: w, height: h);
  return png ? img.encodePng(c) : img.encodeJpg(c, quality: 92);
}

bool _noAnim(BuildContext context) => MediaQuery.of(context).disableAnimations;

// ---------- Écran du dressing ----------

class WardrobeScreen extends ConsumerWidget {
  const WardrobeScreen({super.key});

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: MuColors.s1,
      shape: const RoundedRectangleBorder(),
      sheetAnimationStyle: _noAnim(context) ? AnimationStyle.noAnimation : null,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('IMPORTER DEPUIS', style: MuText.mono.copyWith(color: MuColors.tx)),
            const SizedBox(height: 12),
            MuButton('Galerie', key: const Key('wardrobe.source.gallery'), icon: Icons.photo_library_outlined, onPressed: () => Navigator.pop(c, ImageSource.gallery)),
            const SizedBox(height: 8),
            MuButton('Appareil photo', key: const Key('wardrobe.source.camera'), icon: Icons.photo_camera_outlined, primary: false, onPressed: () => Navigator.pop(c, ImageSource.camera)),
          ]),
        ),
      ),
    );
    if (source == null || !context.mounted) return;
    Uint8List? raw;
    try {
      raw = await ref.read(wardrobePickerProvider)(source);
    } catch (e) {
      if (context.mounted) showError(context, 'Image inaccessible : $e');
      return;
    }
    if (raw == null || !context.mounted) return;
    final noAnim = _noAnim(context);
    final created = await Navigator.of(context).push<Garment>(PageRouteBuilder(
      transitionDuration: noAnim ? Duration.zero : const Duration(milliseconds: 220),
      reverseTransitionDuration: noAnim ? Duration.zero : const Duration(milliseconds: 180),
      pageBuilder: (_, _, _) => WardrobeImportScreen(raw: raw!),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ));
    if (created != null && context.mounted) {
      ref.invalidate(wardrobeProvider);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('« ${created.name} » ajoutée à ton dressing', style: MuText.body)));
    }
  }

  Future<void> _remove(BuildContext context, WidgetRef ref, Garment g) async {
    final ok = await showDialog<bool>(
      context: context,
      animationStyle: _noAnim(context) ? AnimationStyle.noAnimation : null,
      builder: (c) => AlertDialog(
        backgroundColor: MuColors.s1,
        shape: const RoundedRectangleBorder(side: BorderSide(color: MuColors.line2)),
        title: Text('RETIRER « ${g.name.toUpperCase()} » ?', style: MuText.d3),
        content: Text('La pièce quitte ton dressing. Les tenues déjà publiées ne changent pas.', style: MuText.sm),
        actions: [
          TextButton(style: TextButton.styleFrom(minimumSize: const Size(48, 48)), onPressed: () => Navigator.pop(c, false), child: Text('ANNULER', style: MuText.mono.copyWith(color: MuColors.tx))),
          TextButton(key: const Key('wardrobe.confirmDelete'), style: TextButton.styleFrom(minimumSize: const Size(48, 48)), onPressed: () => Navigator.pop(c, true), child: Text('RETIRER', style: MuText.mono.copyWith(color: MuColors.red))),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref.read(apiProvider).removeFromWardrobe(g.id);
      ref.invalidate(wardrobeProvider);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(wardrobeProvider);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: MuColors.bg, elevation: 0, scrolledUnderElevation: 0,
        title: Text('MON DRESSING', style: MuText.d3),
      ),
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(
            container: true,
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(border: Border.all(color: MuColors.line2)),
              child: Row(children: [
                const Icon(Icons.lock_outline, size: 16, color: MuColors.acc),
                const SizedBox(width: 8),
                Expanded(child: Text('PRIVÉ · visible par toi seul', key: const Key('wardrobe.private'), style: MuText.mono.copyWith(color: MuColors.tx))),
              ]),
            ),
          ),
          Expanded(
            child: items.when(
              loading: () => const Center(child: CircularProgressIndicator(color: MuColors.acc)),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(e.toString(), style: MuText.sm, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    MuButton('Réessayer', primary: false, expand: false, onPressed: () => ref.invalidate(wardrobeProvider)),
                  ]),
                ),
              ),
              data: (list) => list.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text('Ton dressing est vide.\nImporte la photo d\'une pièce que tu possèdes pour l\'utiliser dans tes tenues.',
                            key: const Key('wardrobe.empty'), style: MuText.sm, textAlign: TextAlign.center),
                      ),
                    )
                  : GridView.builder(
                      key: const Key('wardrobe.grid'),
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.7),
                      itemCount: list.length,
                      itemBuilder: (_, i) => _WardrobeTile(key: Key('wardrobe.item.${list[i].id}'), garment: list[i], onRemove: () => _remove(context, ref, list[i])),
                    ),
            ),
          ),
          Container(
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: MuColors.line))),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: MuButton('Importer une pièce', key: const Key('wardrobe.import'), icon: Icons.add_a_photo_outlined, onPressed: () => _import(context, ref)),
          ),
        ]),
      ),
    );
  }
}

class _WardrobeTile extends ConsumerWidget {
  const _WardrobeTile({super.key, required this.garment, required this.onRemove});
  final Garment garment;
  final VoidCallback onRemove;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final api = ref.watch(apiProvider);
    final cat = wardrobeCategories.where((c) => c.$1 == garment.category).map((c) => c.$2).firstOrNull ?? garment.category;
    return Semantics(
      label: '${garment.name}, $cat, pièce privée',
      child: Container(
        decoration: BoxDecoration(color: MuColors.s1, border: Border.all(color: MuColors.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: Stack(children: [
              Positioned.fill(
                child: Container(
                  color: MuColors.floor,
                  padding: const EdgeInsets.all(4),
                  child: garment.imagePath == null
                      ? const SizedBox.shrink()
                      : Image.network(api.imageUrl(garment.imagePath!), headers: Api.imageHeaders(api.imageUrl(garment.imagePath!)), fit: BoxFit.contain, excludeFromSemantics: true,
                          errorBuilder: (_, _, _) => const Center(child: Icon(Icons.broken_image_outlined, color: MuColors.tx3))),
                ),
              ),
              const Positioned(left: 0, top: 0, child: MuTag('PRIVÉ')),
              Positioned(
                right: 0, top: 0,
                child: PopupMenuButton<String>(
                  key: Key('wardrobe.menu.${garment.id}'),
                  tooltip: 'Actions pour ${garment.name}',
                  icon: const Icon(Icons.more_vert, color: MuColors.tx),
                  color: MuColors.s2,
                  shape: const RoundedRectangleBorder(side: BorderSide(color: MuColors.line2)),
                  popUpAnimationStyle: _noAnim(context) ? AnimationStyle.noAnimation : null,
                  onSelected: (v) {
                    if (v == 'remove') onRemove();
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'remove', key: const Key('wardrobe.delete'), height: 48,
                        child: Text('Retirer du dressing', style: MuText.body.copyWith(color: MuColors.red))),
                  ],
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
            child: Text(garment.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: MuText.monoSm.copyWith(color: MuColors.tx2, fontSize: 10.5)),
          ),
        ]),
      ),
    );
  }
}

// ---------- Recadrage + formulaire ----------

class WardrobeImportScreen extends ConsumerStatefulWidget {
  const WardrobeImportScreen({super.key, required this.raw});
  final Uint8List raw;
  @override
  ConsumerState<WardrobeImportScreen> createState() => _ImportState();
}

class _ImportState extends ConsumerState<WardrobeImportScreen> {
  static const _minSide = 0.1, _step = 0.05;
  PreparedImage? _img;
  Object? _error;
  Rect _crop = const Rect.fromLTRB(0, 0, 1, 1);
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  String? _category, _color;
  bool _license = false, _licenseError = false, _sending = false;

  @override
  void initState() {
    super.initState();
    compute(prepareImage, widget.raw).then((p) {
      if (mounted) setState(() => _img = p);
    }, onError: (Object e) {
      if (mounted) setState(() => _error = e);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _setCrop(Rect r) {
    var w = r.width.clamp(_minSide, 1.0), h = r.height.clamp(_minSide, 1.0);
    final l = r.left.clamp(0.0, 1 - w), t = r.top.clamp(0.0, 1 - h);
    setState(() => _crop = Rect.fromLTWH(l, t, w, h));
  }

  void _move(double dx, double dy) => _setCrop(_crop.shift(Offset(dx, dy)));
  void _scale(double f) {
    final c = _crop.center;
    final w = (_crop.width * f).clamp(_minSide, 1.0), h = (_crop.height * f).clamp(_minSide, 1.0);
    _setCrop(Rect.fromCenter(center: c, width: w, height: h));
  }

  Future<void> _submit() async {
    final okForm = _form.currentState!.validate();
    setState(() => _licenseError = !_license);
    if (!okForm || !_license || _img == null) return;
    setState(() => _sending = true);
    try {
      final p = _img!;
      final bytes = await compute(cropImage, (p.bytes, p.png, _crop.left, _crop.top, _crop.right, _crop.bottom));
      final g = await ref.read(apiProvider).importGarment(
            bytes: bytes, mimeType: p.png ? 'image/png' : 'image/jpeg',
            name: _name.text.trim(), category: _category!, colors: [?_color],
          );
      if (mounted) Navigator.of(context).pop(g);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: MuColors.bg, elevation: 0, scrolledUnderElevation: 0,
        title: Text('IMPORTER UNE PIÈCE', style: MuText.mono.copyWith(color: MuColors.acc)),
      ),
      body: SafeArea(
        child: _error != null
            ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Image illisible : $_error', style: MuText.sm, textAlign: TextAlign.center)))
            : _img == null
                ? const Center(child: CircularProgressIndicator(color: MuColors.acc))
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(
                      child: Form(
                        key: _form,
                        child: ListView(padding: const EdgeInsets.fromLTRB(12, 0, 12, 12), children: [
                          SizedBox(height: (MediaQuery.sizeOf(context).height * 0.38).clamp(200.0, 420.0), child: _cropper(_img!)),
                          const SizedBox(height: 8),
                          _cropControls(),
                          const SizedBox(height: 6),
                          Text('Détourage automatique : bientôt', key: const Key('import.cutout'), style: MuText.monoSm),
                          const SizedBox(height: 16),
                          TextFormField(
                            key: const Key('import.name'),
                            controller: _name,
                            maxLength: 80,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: const InputDecoration(labelText: 'NOM DE LA PIÈCE', counterText: ''),
                            validator: (v) {
                              final n = (v ?? '').trim().length;
                              return n < 2 ? 'Au moins 2 caractères' : n > 80 ? '80 caractères maximum' : null;
                            },
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            key: const Key('import.category'),
                            initialValue: _category,
                            dropdownColor: MuColors.s2,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'CATÉGORIE'),
                            items: [
                              for (final (slug, label, group) in wardrobeCategories)
                                DropdownMenuItem(value: slug, child: Text('$label · ${group.toLowerCase()}', style: MuText.body)),
                            ],
                            onChanged: (v) => setState(() => _category = v),
                            validator: (v) => v == null ? 'Choisis une catégorie' : null,
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String?>(
                            key: const Key('import.color'),
                            initialValue: _color,
                            dropdownColor: MuColors.s2,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'COULEUR (FACULTATIF)'),
                            items: [
                              DropdownMenuItem<String?>(value: null, child: Text('Non précisée', style: MuText.body)),
                              for (final (v, label) in wardrobeColors) DropdownMenuItem<String?>(value: v, child: Text(label, style: MuText.body)),
                            ],
                            onChanged: (v) => setState(() => _color = v),
                          ),
                          const SizedBox(height: 12),
                          Semantics(
                            container: true,
                            child: CheckboxListTile(
                              key: const Key('import.license'),
                              value: _license,
                              onChanged: (v) => setState(() {
                                _license = v ?? false;
                                if (_license) _licenseError = false;
                              }),
                              controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: EdgeInsets.zero,
                              activeColor: MuColors.acc,
                              checkColor: MuColors.onAcc,
                              title: Text('Je certifie être l\'auteur de la photo et j\'accorde la licence d\'usage dans les descendants', style: MuText.sm.copyWith(color: MuColors.tx)),
                              subtitle: _licenseError ? Text('Obligatoire pour importer', key: const Key('import.licenseError'), style: MuText.monoSm.copyWith(color: MuColors.red)) : null,
                            ),
                          ),
                        ]),
                      ),
                    ),
                    Container(
                      decoration: const BoxDecoration(border: Border(top: BorderSide(color: MuColors.line))),
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                      child: MuButton('Ajouter au dressing', key: const Key('import.submit'), loading: _sending, onPressed: _sending ? null : _submit),
                    ),
                  ]),
      ),
    );
  }

  Widget _cropper(PreparedImage p) => LayoutBuilder(builder: (_, c) {
        final ar = p.width / p.height;
        final size = c.maxWidth / c.maxHeight > ar ? Size(c.maxHeight * ar, c.maxHeight) : Size(c.maxWidth, c.maxWidth / ar);
        final r = Rect.fromLTRB(_crop.left * size.width, _crop.top * size.height, _crop.right * size.width, _crop.bottom * size.height);
        return Center(
          child: SizedBox.fromSize(
            size: size,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(child: Image.memory(p.bytes, fit: BoxFit.fill, gaplessPlayback: true, excludeFromSemantics: true)),
              Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _ShadePainter(r)))),
              Positioned.fromRect(
                rect: r,
                child: Semantics(
                  label: 'Zone de recadrage, ${(_crop.width * 100).round()} % sur ${(_crop.height * 100).round()} %. Utilise les boutons sous l\'image pour la déplacer ou la redimensionner.',
                  child: GestureDetector(
                    key: const Key('crop.frame'),
                    behavior: HitTestBehavior.opaque,
                    onPanUpdate: (d) => _move(d.delta.dx / size.width, d.delta.dy / size.height),
                    child: Container(decoration: BoxDecoration(border: Border.all(color: MuColors.acc, width: 2))),
                  ),
                ),
              ),
              Positioned(
                left: r.right - 22, top: r.bottom - 22,
                child: ExcludeSemantics(
                  child: GestureDetector(
                    key: const Key('crop.handle'),
                    behavior: HitTestBehavior.opaque,
                    onPanUpdate: (d) => _setCrop(Rect.fromLTRB(_crop.left, _crop.top, (_crop.right + d.delta.dx / size.width).clamp(0.0, 1.0), (_crop.bottom + d.delta.dy / size.height).clamp(0.0, 1.0))),
                    child: SizedBox(
                      width: 44, height: 44,
                      child: Center(child: Container(width: 16, height: 16, color: MuColors.acc)),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        );
      });

  Widget _cropControls() {
    Widget b(String key, IconData icon, String label, VoidCallback onPressed) => Semantics(
          button: true, label: label, excludeSemantics: true,
          child: SizedBox(
            width: 48, height: 48,
            child: IconButton(key: Key(key), tooltip: label, onPressed: onPressed, icon: Icon(icon, color: MuColors.tx),
                style: IconButton.styleFrom(shape: const RoundedRectangleBorder(side: BorderSide(color: MuColors.line2)))),
          ),
        );
    return Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
      b('crop.left', Icons.arrow_back, 'Déplacer le cadre à gauche', () => _move(-_step, 0)),
      b('crop.up', Icons.arrow_upward, 'Déplacer le cadre vers le haut', () => _move(0, -_step)),
      b('crop.down', Icons.arrow_downward, 'Déplacer le cadre vers le bas', () => _move(0, _step)),
      b('crop.right', Icons.arrow_forward, 'Déplacer le cadre à droite', () => _move(_step, 0)),
      b('crop.smaller', Icons.remove, 'Réduire le cadre', () => _scale(0.9)),
      b('crop.bigger', Icons.add, 'Agrandir le cadre', () => _scale(1 / 0.9)),
      b('crop.reset', Icons.crop_free, 'Cadre sur toute l\'image', () => _setCrop(const Rect.fromLTRB(0, 0, 1, 1))),
    ]);
  }
}

class _ShadePainter extends CustomPainter {
  _ShadePainter(this.r);
  final Rect r;
  @override
  void paint(Canvas c, Size s) {
    final p = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & s)
      ..addRect(r);
    c.drawPath(p, Paint()..color = const Color(0x99080808));
  }

  @override
  bool shouldRepaint(covariant _ShadePainter old) => old.r != r;
}
