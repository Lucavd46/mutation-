import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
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
  ('tshirt', 'T-shirt', 'Hauts'), ('maillot', 'Maillot', 'Hauts'), ('hoodie', 'Hoodie', 'Hauts'), ('pull', 'Pull', 'Hauts'),
  ('veste', 'Veste', 'Couches'), ('manteau', 'Manteau', 'Couches'),
  ('jean', 'Jean', 'Bas'), ('baggy', 'Baggy', 'Bas'), ('cargo', 'Cargo', 'Bas'), ('jogging', 'Jogging', 'Bas'), ('short', 'Short', 'Bas'),
  ('chaussures', 'Chaussures', 'Pieds'),
  ('casquette', 'Casquette', 'Accessoires'), ('bonnet', 'Bonnet', 'Accessoires'), ('lunettes', 'Lunettes', 'Accessoires'),
  ('sac', 'Sac', 'Accessoires'), ('bijoux', 'Bijoux', 'Accessoires'), ('accessoire', 'Accessoire', 'Accessoires'),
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
      sheetAnimationStyle: _noAnim(context) ? AnimationStyle.noAnimation : null,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(MuSpace.lg, MuSpace.lg, MuSpace.lg, MuSpace.md),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Importer depuis', style: MuText.label.copyWith(color: MuColors.tx)),
            const SizedBox(height: 12),
            MuButton('Galerie', key: const Key('wardrobe.source.gallery'), icon: MuIcons.gallery, onPressed: () => Navigator.pop(c, ImageSource.gallery)),
            const SizedBox(height: 8),
            MuButton('Appareil photo', key: const Key('wardrobe.source.camera'), icon: MuIcons.camera, primary: false, onPressed: () => Navigator.pop(c, ImageSource.camera)),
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
        shape: RoundedRectangleBorder(borderRadius: MuRadius.card, side: BorderSide(color: MuColors.line)),
        title: Text('Retirer « ${g.name} » ?', style: MuText.d3),
        content: Text('La pièce quitte ton dressing. Les tenues déjà publiées ne changent pas.', style: MuText.sm),
        actions: [
          TextButton(style: TextButton.styleFrom(minimumSize: const Size(48, 48)), onPressed: () => Navigator.pop(c, false), child: Text('Annuler', style: MuText.label.copyWith(color: MuColors.tx))),
          TextButton(key: const Key('wardrobe.confirmDelete'), style: TextButton.styleFrom(minimumSize: const Size(48, 48)), onPressed: () => Navigator.pop(c, true), child: Text('Retirer', style: MuText.label.copyWith(color: MuColors.red))),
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
        title: Text('Mon dressing', style: MuText.h2),
      ),
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(MuSpace.lg, 0, MuSpace.lg, MuSpace.md),
            child: Row(children: [
              Icon(MuIcons.private, size: 18, color: MuColors.tx2),
              const SizedBox(width: 8),
              Expanded(child: Text('Privé, visible par toi seul', key: const Key('wardrobe.private'), style: MuText.sm)),
              if (items.value case final l? when l.isNotEmpty) Text('${l.length} pièce${l.length > 1 ? 's' : ''}', style: MuText.label),
            ]),
          ),
          Expanded(
            child: items.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(MuSpace.xl),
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
                        padding: const EdgeInsets.all(MuSpace.xxl),
                        child: Text('Ton dressing est vide.\nImporte la photo d\'une pièce que tu possèdes pour l\'utiliser dans tes tenues.',
                            key: const Key('wardrobe.empty'), style: MuText.sm, textAlign: TextAlign.center),
                      ),
                    )
                  : GridView.builder(
                      key: const Key('wardrobe.grid'),
                      padding: const EdgeInsets.fromLTRB(MuSpace.md, 0, MuSpace.md, MuSpace.md),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.76),
                      itemCount: list.length,
                      itemBuilder: (_, i) => _WardrobeTile(key: Key('wardrobe.item.${list[i].id}'), garment: list[i], onRemove: () => _remove(context, ref, list[i])),
                    ),
            ),
          ),
          Container(
            decoration: BoxDecoration(border: Border(top: BorderSide(color: MuColors.line))),
            padding: const EdgeInsets.fromLTRB(MuSpace.md, 10, MuSpace.md, MuSpace.md),
            child: MuButton('Importer une pièce', key: const Key('wardrobe.import'), icon: MuIcons.addPhoto, onPressed: () => _import(context, ref)),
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
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: ClipRRect(
            borderRadius: MuRadius.card,
            child: ColoredBox(color: MuColors.support, child: Stack(children: [
              if (garment.imagePath != null)
                Positioned.fill(child: GarmentShot(garment: garment, url: api.imageUrl(garment.imagePath!), padding: 0.05, fallback: Center(child: Icon(MuIcons.missingImage, color: MuColors.tx3)))),
              Positioned(
                right: 0, top: 0,
                child: PopupMenuButton<String>(
                  key: Key('wardrobe.menu.${garment.id}'),
                  tooltip: 'Actions pour ${garment.name}',
                  constraints: const BoxConstraints(minWidth: 180),
                  icon: DecoratedBox(decoration: BoxDecoration(color: MuColors.s1, borderRadius: MuRadius.pill), child: Padding(padding: const EdgeInsets.all(3), child: Icon(MuIcons.more, size: 20, color: MuColors.tx))),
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
            ])),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 6, 2, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(garment.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.label.copyWith(color: MuColors.tx)),
            Text(cat, maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.caption),
          ]),
        ),
      ]),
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
        title: Text('Importer une pièce', style: MuText.h2),
      ),
      body: SafeArea(
        child: _error != null
            ? Center(child: Padding(padding: const EdgeInsets.all(MuSpace.xl), child: Text('Image illisible : $_error', style: MuText.sm, textAlign: TextAlign.center)))
            : _img == null
                ? const Center(child: CircularProgressIndicator())
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(
                      child: Form(
                        key: _form,
                        child: ListView(scrollCacheExtent: const ScrollCacheExtent.pixels(2000), padding: const EdgeInsets.fromLTRB(MuSpace.md, 0, MuSpace.md, MuSpace.md), children: [
                          SizedBox(height: (MediaQuery.sizeOf(context).height * 0.38).clamp(200.0, 420.0), child: _cropper(_img!)),
                          const SizedBox(height: 8),
                          _cropControls(),
                          const SizedBox(height: 6),
                          Text('Détourage automatique : bientôt', key: const Key('import.cutout'), style: MuText.caption),
                          const SizedBox(height: 16),
                          TextFormField(
                            key: const Key('import.name'),
                            controller: _name,
                            maxLength: 80,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: const InputDecoration(labelText: 'Nom de la pièce', counterText: ''),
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
                            decoration: const InputDecoration(labelText: 'Catégorie'),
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
                            decoration: const InputDecoration(labelText: 'Couleur (facultatif)'),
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
                              checkColor: MuColors.onInk,
                              title: Text('Je certifie être l\'auteur de la photo et j\'accorde la licence d\'usage dans les descendants', style: MuText.sm.copyWith(color: MuColors.tx)),
                              subtitle: _licenseError ? Text('Obligatoire pour importer', key: const Key('import.licenseError'), style: MuText.caption.copyWith(color: MuColors.red)) : null,
                            ),
                          ),
                        ]),
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(border: Border(top: BorderSide(color: MuColors.line))),
                      padding: const EdgeInsets.fromLTRB(MuSpace.md, 10, MuSpace.md, MuSpace.md),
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
                    child: Container(decoration: BoxDecoration(border: Border.all(color: MuColors.ink, width: 2), borderRadius: MuRadius.control)),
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
                      child: Center(child: Container(width: 16, height: 16, color: MuColors.ink)),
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
          button: true, label: label, excludeSemantics: true, onTap: onPressed,
          child: SizedBox(
            width: 48, height: 48,
            child: IconButton(key: Key(key), tooltip: label, onPressed: onPressed, icon: Icon(icon, color: MuColors.tx),
                style: IconButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: MuRadius.control, side: BorderSide(color: MuColors.line2)))),
          ),
        );
    Widget row(List<Widget> buttons) => Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 6, children: buttons);
    // Déplacer, puis taille : deux rangées courtes, jamais un bouton seul à la ligne.
    return Column(mainAxisSize: MainAxisSize.min, spacing: 6, children: [row([
      b('crop.left', MuIcons.back, 'Déplacer le cadre à gauche', () => _move(-_step, 0)),
      b('crop.up', MuIcons.up, 'Déplacer le cadre vers le haut', () => _move(0, -_step)),
      b('crop.down', MuIcons.down, 'Déplacer le cadre vers le bas', () => _move(0, _step)),
      b('crop.right', MuIcons.forward, 'Déplacer le cadre à droite', () => _move(_step, 0)),
    ]), row([
      b('crop.smaller', MuIcons.minus, 'Réduire le cadre', () => _scale(0.9)),
      b('crop.bigger', MuIcons.add, 'Agrandir le cadre', () => _scale(1 / 0.9)),
      b('crop.reset', MuIcons.fit, 'Cadre sur toute l\'image', () => _setCrop(const Rect.fromLTRB(0, 0, 1, 1))),
    ])]);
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
    c.drawPath(p, Paint()..color = MuColors.scrim);
  }

  @override
  bool shouldRepaint(covariant _ShadePainter old) => old.r != r;
}
