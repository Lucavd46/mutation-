import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/core/theme.dart';
import 'package:mutation/features/builder/builder_screen.dart';
import 'package:mutation/features/wardrobe/wardrobe_screen.dart';
import 'builder_screen_test.dart' show loadFonts;

Garment pg(String id, Family f, String cat) => Garment(id: id, name: id, category: cat, family: f, imagePath: null)..isPrivate = true;

/// Api factice : dressing en mémoire, aucun réseau.
class FakeWardrobeApi extends Api {
  FakeWardrobeApi() : super(baseUrl: 'http://127.0.0.1:9', store: TokenStore());
  final items = <Garment>[pg('w-hoodie', Family.top, 'hoodie'), pg('w-cargo', Family.bottom, 'cargo')];
  final removed = <String>[];
  ({List<int> bytes, String mimeType, String name, String category, List<String> colors})? imported;

  @override
  Future<List<Garment>> catalog() async => [Garment(id: 'tee', name: 'tee', category: 'tshirt', family: Family.top, imagePath: null)];
  @override
  Future<List<Garment>> wardrobe() async => List.of(items);
  @override
  Future<void> removeFromWardrobe(String garmentId) async {
    removed.add(garmentId);
    items.removeWhere((g) => g.id == garmentId);
  }

  @override
  Future<Garment> importGarment({required List<int> bytes, required String mimeType, required String name, required String category, List<String> colors = const []}) async {
    imported = (bytes: bytes, mimeType: mimeType, name: name, category: category, colors: colors);
    final g = pg('w-new', Family.top, category);
    items.add(g);
    return g;
  }
}

/// Photo factice 200 × 100 px, opaque (→ sortie JPEG).
Uint8List testPhoto() => img.encodePng(img.Image(width: 200, height: 100)..clear(img.ColorRgb8(200, 40, 40)));

Future<(FakeWardrobeApi, List<ImageSource>)> pumpWardrobe(WidgetTester t, {bool disableAnimations = false}) async {
  t.view.physicalSize = const Size(1080, 2340); // Galaxy A56 (≈ 412 × 892 dp)
  t.view.devicePixelRatio = 2.625;
  addTearDown(t.view.reset);
  final api = FakeWardrobeApi();
  final sources = <ImageSource>[];
  final photo = testPhoto();
  await t.pumpWidget(ProviderScope(
    overrides: [
      apiProvider.overrideWithValue(api),
      wardrobePickerProvider.overrideWithValue((s) async {
        sources.add(s);
        return photo;
      }),
    ],
    child: MediaQuery(
      data: MediaQueryData(size: const Size(411.4, 891.4), disableAnimations: disableAnimations),
      child: MaterialApp(theme: buildTheme(), home: const WardrobeScreen()),
    ),
  ));
  await t.pumpAndSettle();
  return (api, sources);
}

/// Laisse tourner les isolats de `compute` (temps réel) jusqu'à ce que `f` apparaisse.
Future<void> waitFor(WidgetTester t, Finder f) async {
  for (var i = 0; i < 200 && f.evaluate().isEmpty; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump();
  }
  expect(f, findsWidgets);
}

void main() {
  setUpAll(loadFonts);

  testWidgets('liste privée, bouton d\'import ≥ 52 dp en bas, suppression par menu', (t) async {
    final (api, _) = await pumpWardrobe(t);
    expect(find.text('PRIVÉ · visible par toi seul'), findsOneWidget);
    expect(find.byKey(const Key('wardrobe.item.w-hoodie')), findsOneWidget);
    expect(find.byKey(const Key('wardrobe.item.w-cargo')), findsOneWidget);
    final btn = find.byKey(const Key('wardrobe.import'));
    expect(t.getSize(btn).height, greaterThanOrEqualTo(52));
    expect(t.getRect(btn).bottom, greaterThan(800)); // zone du pouce
    expect(find.bySemanticsLabel(RegExp('Importer une pièce')), findsOneWidget);
    final menu = find.byKey(const Key('wardrobe.menu.w-cargo'));
    expect(t.getSize(menu).height, greaterThanOrEqualTo(48));
    await t.tap(menu);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('wardrobe.delete')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('wardrobe.confirmDelete')));
    await t.pumpAndSettle();
    expect(api.removed, ['w-cargo']);
    expect(find.byKey(const Key('wardrobe.item.w-cargo')), findsNothing);
  });

  testWidgets('import : caméra → recadrage aux boutons → formulaire → envoi de l\'image recadrée', (t) async {
    final (api, sources) = await pumpWardrobe(t, disableAnimations: true);
    await t.tap(find.byKey(const Key('wardrobe.import')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('wardrobe.source.camera')));
    await t.pump();
    await t.pump();
    expect(sources, [ImageSource.camera]);
    await waitFor(t, find.byKey(const Key('crop.frame')));
    expect(find.text('Détourage automatique : bientôt'), findsOneWidget);
    // Cadre réduit de moitié environ (90 %^6 ≈ 53 %) puis déplacé.
    for (var i = 0; i < 6; i++) {
      await t.tap(find.byKey(const Key('crop.smaller')));
    }
    await t.tap(find.byKey(const Key('crop.left')));
    await t.pump();
    for (final k in ['crop.left', 'crop.up', 'crop.bigger', 'crop.reset']) {
      final s = t.getSize(find.byKey(Key(k)));
      expect(s.width, greaterThanOrEqualTo(48), reason: k);
      expect(s.height, greaterThanOrEqualTo(48), reason: k);
    }
    // Envoi sans licence ni champs → refusé.
    await t.tap(find.byKey(const Key('import.submit')));
    await t.pumpAndSettle();
    expect(api.imported, isNull);
    expect(find.text('Au moins 2 caractères'), findsOneWidget);
    expect(find.text('Choisis une catégorie'), findsOneWidget);

    await t.enterText(find.byKey(const Key('import.name')), '  Hoodie gris  ');
    await t.ensureVisible(find.byKey(const Key('import.category')));
    await t.tap(find.byKey(const Key('import.category')));
    await t.pumpAndSettle();
    await t.tap(find.text('Hoodie · hauts').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('import.color')));
    await t.tap(find.byKey(const Key('import.color')));
    await t.pumpAndSettle();
    await t.tap(find.text('Gris').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('import.license')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('import.submit')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('import.licenseError')), findsOneWidget);
    expect(api.imported, isNull);

    await t.tap(find.byKey(const Key('import.license')));
    await t.pump();
    await t.tap(find.byKey(const Key('import.submit')));
    await waitFor(t, find.byKey(const Key('wardrobe.item.w-new')));
    await t.pumpAndSettle();

    final sent = api.imported!;
    expect(sent.name, 'Hoodie gris');
    expect(sent.category, 'hoodie');
    expect(sent.colors, ['grey']);
    expect(sent.mimeType, 'image/jpeg');
    final out = img.decodeImage(Uint8List.fromList(sent.bytes))!;
    expect(out.width, inInclusiveRange(100, 112)); // ≈ 53 % de 200 px
    expect(out.height, inInclusiveRange(50, 56));
    expect(find.text('PRIVÉ · visible par toi seul'), findsOneWidget);
  });

  testWidgets('builder : onglet DRESSING liste les pièces importées, utilisables comme les autres', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [apiProvider.overrideWithValue(FakeWardrobeApi())],
      child: MaterialApp(theme: buildTheme(), home: const BuilderScreen()),
    ));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('garment.tee')), findsOneWidget);
    await t.dragUntilVisible(find.byKey(const Key('tab.wardrobe')), find.byKey(const Key('tab.top')), const Offset(-150, 0));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tab.wardrobe')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('garment.tee')), findsNothing);
    expect(find.byKey(const Key('garment.w-hoodie')), findsOneWidget);
    await t.tap(find.byKey(const Key('garment.w-cargo')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('canvas.w-cargo')), findsOneWidget);
    expect(find.text('DRESSING 1'), findsOneWidget);
    await t.dragUntilVisible(find.byKey(const Key('tab.top')), find.byKey(const Key('tab.wardrobe')), const Offset(150, 0));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tab.top')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('garment.tee')), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
  });
}
