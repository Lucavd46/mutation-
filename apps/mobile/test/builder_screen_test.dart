import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/core/theme.dart';
import 'package:mutation/features/builder/builder_screen.dart';

Garment g(String id, Family f) => Garment(id: id, name: id, category: 'x', family: f, imagePath: null);

/// Api factice : catalogue en mémoire, brouillons enregistrés localement (aucun réseau).
class FakeApi extends Api {
  FakeApi() : super(baseUrl: 'http://127.0.0.1:9', store: TokenStore());
  final saved = <Map<String, dynamic>>[];
  bool failDrafts = false;
  @override
  Future<List<Garment>> catalog() async => [g('tee', Family.top), g('cargo', Family.bottom), g('runner', Family.footwear)];
  @override
  Future<Draft> saveDraft({String? id, String? parentOutfitId, required Map<String, dynamic> payload}) async {
    if (failDrafts) throw ApiError(503, 'NETWORK', 'hors ligne');
    saved.add(payload);
    return Draft(id: id ?? 'd${saved.length}', parentOutfitId: parentOutfitId, payload: payload, updatedAt: DateTime(2026));
  }
}

Future<FakeApi> pumpBuilder(WidgetTester t, {bool failDrafts = false}) async {
  t.view.physicalSize = const Size(1080, 2340); // Galaxy A56 (≈ 412 × 892 dp)
  t.view.devicePixelRatio = 2.625;
  addTearDown(t.view.reset);
  final api = FakeApi()..failDrafts = failDrafts;
  await t.pumpWidget(ProviderScope(
    overrides: [apiProvider.overrideWithValue(api)],
    child: MaterialApp(theme: buildTheme(), home: const BuilderScreen()),
  ));
  await t.pumpAndSettle();
  return api;
}

Future<void> pickThree(WidgetTester t) async {
  await t.tap(find.byKey(const Key('garment.tee')));
  await t.tap(find.byKey(const Key('tab.bottom')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('garment.cargo')));
  await t.tap(find.byKey(const Key('tab.footwear')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('garment.runner')));
  await t.pumpAndSettle();
}

/// Polices réelles de l'app (la police de test Ahem, bien plus large, fausserait les débordements).
Future<void> loadFonts() async {
  for (final (family, files) in [
    ('Anton', ['Anton-Regular.ttf']),
    ('InterTight', ['InterTight-Variable.ttf']),
    ('IBMPlexMono', ['IBMPlexMono-Regular.ttf', 'IBMPlexMono-Medium.ttf']),
  ]) {
    final l = FontLoader(family);
    for (final f in files) {
      l.addFont(rootBundle.load('assets/fonts/$f'));
    }
    await l.load();
  }
}

void main() {
  setUpAll(loadFonts);
  testWidgets('3 pièces sans geste sur le canvas → Publier actif, brouillon auto-enregistré', (t) async {
    final api = await pumpBuilder(t);
    await pickThree(t);
    for (final id in ['tee', 'cargo', 'runner']) {
      expect(find.byKey(Key('canvas.$id')), findsOneWidget);
    }
    final publish = t.widget<Widget>(find.byKey(const Key('builder.publish')));
    expect((publish as dynamic).onPressed, isNotNull);
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(api.saved, isNotEmpty);
    expect((api.saved.last['items'] as List).length, 3);
    expect(find.text('BROUILLON ENREGISTRÉ'), findsOneWidget);
  });

  testWidgets('sélection → barre d\'outils ; verrou désactive les transforms ; annuler retire la dernière pièce', (t) async {
    await pumpBuilder(t);
    await pickThree(t);
    await t.tap(find.byKey(const Key('canvas.cargo')), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('builder.toolbar')), findsOneWidget);
    IconButton btn(String k) => t.widget<IconButton>(find.descendant(of: find.byKey(Key(k)), matching: find.byType(IconButton)).first);
    expect(btn('tool.bigger').onPressed, isNotNull);
    await t.tap(find.byKey(const Key('tool.lock')));
    await t.pumpAndSettle();
    expect(btn('tool.bigger').onPressed, isNull);
    expect(find.bySemanticsLabel(RegExp('cargo, verrouillée')), findsOneWidget);
    await t.tap(find.byKey(const Key('tool.close')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('builder.toolbar')), findsNothing);
    // Annuler : le verrouillage n'est pas un état d'historique, l'ajout de « runner » si.
    await t.tap(find.byKey(const Key('builder.undo')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('canvas.runner')), findsNothing);
    await t.tap(find.byKey(const Key('builder.redo')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('canvas.runner')), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('glisser une pièce d\'un doigt la déplace, annulable', (t) async {
    await pumpBuilder(t);
    await pickThree(t);
    final f = find.byKey(const Key('canvas.tee'));
    final before = t.getCenter(f);
    await t.drag(f, const Offset(30, 40));
    await t.pumpAndSettle();
    final after = t.getCenter(f);
    expect(after.dx, greaterThan(before.dx + 10));
    expect(after.dy, greaterThan(before.dy + 10));
    await t.tap(find.byKey(const Key('builder.undo')));
    await t.pumpAndSettle();
    expect(t.getCenter(f).dx, closeTo(before.dx, 0.5));
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('erreur API des brouillons : travail conservé, message discret', (t) async {
    await pumpBuilder(t, failDrafts: true);
    await pickThree(t);
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(find.text('HORS LIGNE · GARDÉ ICI'), findsOneWidget);
    expect(find.byKey(const Key('canvas.runner')), findsOneWidget);
  });

  testWidgets('boutons d\'outils ≥ 48 dp', (t) async {
    await pumpBuilder(t);
    await pickThree(t);
    for (final k in ['builder.undo', 'builder.redo', 'builder.drafts', 'builder.export']) {
      final s = t.getSize(find.byKey(Key(k)));
      expect(s.width, greaterThanOrEqualTo(48), reason: k);
      expect(s.height, greaterThanOrEqualTo(48), reason: k);
    }
    await t.pump(const Duration(seconds: 2));
  });
}
