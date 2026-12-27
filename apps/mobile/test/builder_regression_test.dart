import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/core/theme.dart';
import 'package:mutation/features/builder/builder_screen.dart';
import 'package:mutation/features/builder/canvas_state.dart';
import 'package:mutation/widgets/flat_lay.dart';
import 'builder_screen_test.dart' show FakeApi, loadFonts, pickThree, g;

/// Serveur de brouillons fidèle à l'API réelle : PUT sur un id inconnu = 404.
class DraftApi extends FakeApi {
  final srv = <String, Map<String, dynamic>>{};
  final log = <String>[];
  int n = 0;
  Completer<void>? gate;
  ApiError? fail;
  @override
  Future<Draft> saveDraft({String? id, String? parentOutfitId, required Map<String, dynamic> payload}) async {
    if (gate != null) await gate!.future;
    if (fail != null) throw fail!;
    if (id != null && !srv.containsKey(id)) { log.add('PUT $id 404'); throw ApiError(404, 'DRAFT_NOT_FOUND', 'Brouillon introuvable'); }
    final k = id ?? 'd${++n}';
    srv[k] = payload; log.add('${id == null ? 'POST' : 'PUT'} $k (${(payload['items'] as List).map((i) => i['garmentId']).join('+')})');
    return Draft(id: k, parentOutfitId: parentOutfitId, payload: payload, updatedAt: DateTime(2026));
  }
  final keys = <String?>[];
  final publishErrors = <ApiError>[];
  @override
  Future<Outfit> publish({required List<Placement> items, String? caption, Map<String, dynamic>? canvas, String? idempotencyKey}) async {
    keys.add(idempotencyKey);
    throw publishErrors.removeAt(0);
  }
  @override
  Future<List<Draft>> drafts() async => [for (final e in srv.entries) Draft(id: e.key, parentOutfitId: null, payload: e.value, updatedAt: DateTime(2026))];
  @override
  Future<void> deleteDraft(String id) async { srv.remove(id); log.add('DELETE $id'); }
}

class _BigCatalog extends DraftApi {
  @override
  Future<List<Garment>> catalog() async => [for (final f in [Family.top, Family.bottom]) for (var i = 0; i < 40; i++) g('${f.name}$i', f)];
}

class _Session extends SessionNotifier {
  _Session([this.first = 'alice']);
  final String first;
  @override
  Future<Me?> build() async => _me(first);
  void lose() => state = const AsyncData(null);
  void become(String id) => state = AsyncData(_me(id));
  static Me _me(String id) => Me(user: UserSummary(id: id, handle: id, displayName: id, level: 1, rank: 'rookie'), universes: const [], outfits: 0, mutations: 0);
}

Future<DraftApi> pump(WidgetTester t, [DraftApi? a]) async {
  t.view.physicalSize = const Size(1080, 2340); t.view.devicePixelRatio = 2.625; addTearDown(t.view.reset);
  final api = a ?? DraftApi();
  await t.pumpWidget(ProviderScope(overrides: [apiProvider.overrideWithValue(api)], child: MaterialApp(theme: buildTheme(), home: const BuilderScreen())));
  await t.pumpAndSettle();
  return api;
}
Finder k(String s) => find.byKey(Key(s));
IconButton btn(WidgetTester t, String s) => t.widget<IconButton>(find.descendant(of: k(s), matching: find.byType(IconButton)).first);

void main() {
  setUpAll(loadFonts);
  final tee = g('tee', Family.top), cargo = g('cargo', Family.bottom), runner = g('runner', Family.footwear), cap = g('cap', Family.accessory);
  CanvasModel three() => CanvasModel()..add(tee)..add(cargo)..add(runner);

  testWidgets('4-03 · une pièce pivotée de 90° suit le doigt', (t) async {
    await pump(t); await pickThree(t);
    await t.tap(k('canvas.tee')); await t.pumpAndSettle();
    for (var i = 0; i < 6; i++) { await t.tap(k('tool.rotR')); await t.pumpAndSettle(); }
    final a = t.getCenter(k('canvas.tee'));
    await t.drag(k('canvas.tee'), const Offset(40, 0)); await t.pumpAndSettle();
    final d = t.getCenter(k('canvas.tee')) - a;
    await t.pump(const Duration(seconds: 2));
    expect(d.dx, greaterThan(15)); expect(d.dy.abs(), lessThan(3));
  });
  testWidgets('4-03 · une pièce pivotée de 180° suit le doigt', (t) async {
    await pump(t); await pickThree(t);
    await t.tap(k('canvas.tee')); await t.pumpAndSettle();
    for (var i = 0; i < 12; i++) { await t.tap(k('tool.rotR')); await t.pumpAndSettle(); }
    final a = t.getCenter(k('canvas.tee'));
    await t.drag(k('canvas.tee'), const Offset(40, 0)); await t.pumpAndSettle();
    final d = t.getCenter(k('canvas.tee')) - a;
    await t.pump(const Duration(seconds: 2));
    expect(d.dx, greaterThan(15));
  });
  testWidgets('B-085 · changer d\'onglet ouvre la liste au début, même après un long défilement', (t) async {
    await pump(t, _BigCatalog());
    await t.drag(k('builder.grid'), const Offset(-1500, 0)); await t.pumpAndSettle();
    expect(k('garment.top0'), findsNothing);
    await t.tap(k('tab.bottom')); await t.pumpAndSettle();
    expect(k('garment.bottom0').hitTestable(), findsOneWidget);
  });
  testWidgets('4-16 · une action sans effet garde la pile « rétablir »', (t) async {
    await pump(t); await pickThree(t);
    await t.tap(k('builder.undo')); await t.pumpAndSettle(); // runner annulé -> rétablir le ramènerait
    expect(btn(t, 'builder.redo').onPressed, isNotNull);
    await t.tap(k('canvas.tee')); await t.pumpAndSettle();
    await t.drag(k('tool.rotL'), const Offset(-160, 0)); await t.pumpAndSettle();
    await t.tap(k('tool.front')); await t.pumpAndSettle(); // déjà devant : sans effet
    await t.tap(k('builder.redo')); await t.pumpAndSettle();
    final back = k('canvas.runner').evaluate().isNotEmpty;
    await t.pump(const Duration(seconds: 2));
    expect(back, isTrue);
  });
  testWidgets('4-06 · quitter l\'écran avant 1,5 s enregistre le brouillon', (t) async {
    final api = await pump(t); await pickThree(t);
    await t.pump(const Duration(milliseconds: 900));
    await t.pumpWidget(const SizedBox()); await t.pump(const Duration(seconds: 5));
    expect(api.log, ['POST d1 (tee+cargo+runner)']);
  });
  testWidgets('4-06 · mise en arrière-plan : enregistrement immédiat, une seule fois', (t) async {
    final api = await pump(t); await pickThree(t);
    addTearDown(() => t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await t.pump();
    expect(api.log, ['POST d1 (tee+cargo+runner)']);
    await t.pumpWidget(const SizedBox());
    expect(api.log.length, 1, reason: 'rien de neuf à enregistrer en sortant');
  });
  testWidgets('4-06 · des gestes sans pause sont enregistrés au plus tard après 5 s', (t) async {
    final api = await pump(t);
    await t.tap(k('garment.tee')); await t.pumpAndSettle();
    await t.tap(k('canvas.tee')); await t.pumpAndSettle();
    for (var i = 0; i < 7; i++) {
      await t.tap(k('tool.rotR'));
      await t.pump(const Duration(seconds: 1));
    }
    expect(api.log, isNotEmpty);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('4-06 · les erreurs de brouillon ne sont pas toutes « hors ligne »', (t) async {
    final api = await pump(t);
    await t.tap(k('garment.tee')); await t.pumpAndSettle();
    for (final (code, status, text) in [
      ('DRAFT_LIMIT', 422, '50 brouillons max'),
      ('VALIDATION_FAILED', 400, 'Non enregistré · gardé ici'),
      ('NETWORK', 0, 'Hors ligne · gardé ici'),
    ]) {
      api.fail = ApiError(status, code, code);
      await t.tap(k('canvas.tee')); await t.pumpAndSettle();
      await t.tap(k('tool.rotR')); await t.pump(const Duration(seconds: 2)); await t.pumpAndSettle();
      expect(find.text(text), findsOneWidget, reason: code);
    }
    api.fail = null; // le réseau revient : nouvel essai sans rien toucher
    await t.pump(const Duration(seconds: 11)); await t.pumpAndSettle();
    expect(find.text('Brouillon enregistré'), findsOneWidget);
    expect(api.srv.length, 1);
  });
  testWidgets('4-04 · un brouillon supprimé sur un autre appareil est recréé', (t) async {
    final api = await pump(t); await pickThree(t);
    await t.pump(const Duration(seconds: 2)); await t.pumpAndSettle();
    api.srv.clear();
    await t.tap(k('canvas.tee')); await t.pumpAndSettle();
    await t.tap(k('tool.bigger')); await t.pump(const Duration(seconds: 2)); await t.pumpAndSettle();
    expect(api.log.sublist(1), ['PUT d1 404', 'POST d2 (tee+cargo+runner)']);
    expect(find.text('Brouillon enregistré'), findsOneWidget);
  });
  testWidgets('4-07 · le brouillon d\'un compte n\'est ni montré ni enregistré chez un autre', (t) async {
    final api = DraftApi();
    final session = _Session();
    t.view.physicalSize = const Size(1080, 2340); t.view.devicePixelRatio = 2.625; addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [apiProvider.overrideWithValue(api), sessionProvider.overrideWith(() => session)],
      child: MaterialApp(theme: buildTheme(), home: const BuilderScreen()),
    ));
    await t.pumpAndSettle(); await pickThree(t);
    session.become('bob');
    await t.pump(const Duration(seconds: 6)); await t.pumpAndSettle();
    expect(k('canvas.tee'), findsNothing);
    expect(api.log, isEmpty);
  });
  testWidgets('B-049 · tenue non envoyée : retrouvée par le même compte, jamais par un autre', (t) async {
    final api = DraftApi()..fail = ApiError(0, 'NETWORK', 'hors ligne');
    t.view.physicalSize = const Size(1080, 2340); t.view.devicePixelRatio = 2.625; addTearDown(t.view.reset);
    Future<void> open(_Session s) async {
      await t.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [apiProvider.overrideWithValue(api), sessionProvider.overrideWith(() => s)],
        child: MaterialApp(theme: buildTheme(), home: Consumer(builder: (_, ref, _) => ref.watch(sessionProvider).value == null ? const SizedBox() : const BuilderScreen())),
      ));
      await t.pumpAndSettle();
    }

    final alice = _Session();
    await open(alice);
    await pickThree(t);
    alice.lose(); // session expirée avant tout enregistrement : le studio se ferme
    await t.pumpAndSettle();
    expect(api.srv, isEmpty);
    await open(_Session('bob'));
    expect(k('canvas.tee'), findsNothing);
    api.fail = null;
    await open(_Session());
    for (final id in ['tee', 'cargo', 'runner']) { expect(k('canvas.$id'), findsOneWidget); }
    await t.pump(const Duration(seconds: 2)); await t.pumpAndSettle();
    expect(api.srv.length, 1);
    await open(_Session()); // enregistrée : la copie du téléphone n'a plus lieu d'être
    expect(k('canvas.tee'), findsNothing);
  });
  testWidgets('B-051 · même clé après une coupure, même si la légende change ; déjà publiée = dit clairement', (t) async {
    final api = await pump(t); await pickThree(t);
    api.publishErrors.addAll([ApiError(0, 'NETWORK', 'Serveur injoignable.'), ApiError(409, 'IDEMPOTENCY_KEY_REUSED', 'x')]);
    await t.tap(k('builder.publish')); await t.pumpAndSettle();
    await t.enterText(k('builder.caption'), 'retouche'); await t.pumpAndSettle();
    await t.tap(k('builder.publish')); await t.pumpAndSettle();
    expect(api.keys.length, 2);
    expect(api.keys.toSet().length, 1);
    expect(find.textContaining('déjà été publiée'), findsOneWidget);
    await t.pump(const Duration(seconds: 6)); await t.pumpAndSettle();
  });
  testWidgets('4-04 · supprimer le brouillon ouvert puis continuer en crée un neuf', (t) async {
    final api = await pump(t); await pickThree(t);
    await t.pump(const Duration(seconds: 2)); await t.pumpAndSettle();
    await t.tap(k('builder.drafts')); await t.pumpAndSettle();
    await t.tap(k('draft.delete.d1')); await t.pumpAndSettle();
    await t.tapAt(const Offset(200, 100)); await t.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await t.tap(k('canvas.tee')); await t.pumpAndSettle();
      await t.tap(k('tool.bigger')); await t.pump(const Duration(seconds: 2)); await t.pumpAndSettle();
    }
    expect(api.srv, isNotEmpty);
  });
  testWidgets('4-05 · ouvrir un autre brouillon pendant une sauvegarde lente n\'écrase rien', (t) async {
    final api = DraftApi();
    api.srv['ancien'] = (CanvasModel()..add(cap)).toPayload(caption: 'ancien');
    await pump(t, api); await pickThree(t);
    api.gate = Completer(); // réseau lent
    await t.pump(const Duration(milliseconds: 1600)); // POST en vol
    await t.tap(k('builder.drafts')); await t.pumpAndSettle();
    await t.tap(find.text('ancien')); await t.pumpAndSettle();
    api.gate!.complete(); api.gate = null; await t.pumpAndSettle(); // le POST répond -> _draftId = d1
    await t.tap(k('canvas.cap')); await t.pumpAndSettle();
    await t.tap(k('tool.bigger')); await t.pump(const Duration(seconds: 2)); await t.pumpAndSettle();
    expect((api.srv['d1']!['items'] as List).length, 3, reason: 'la tenue de 3 pièces doit survivre');
  });
  testWidgets('4-17 · une petite pièce poussée hors du cadre reste visible', (t) async {
    await pump(t); await pickThree(t);
    await t.tap(k('canvas.runner')); await t.pumpAndSettle();
    for (var i = 0; i < 12; i++) { await t.tap(k('tool.smaller')); await t.pumpAndSettle(); }
    for (var i = 0; i < 6; i++) { await t.drag(k('canvas.runner'), const Offset(-60, 0), warnIfMissed: false); await t.pumpAndSettle(); }
    await t.tap(k('tool.close')); await t.pumpAndSettle();
    final r = t.getRect(k('canvas.runner')); final c = t.getRect(find.byType(FlatLay).first);
    await t.pump(const Duration(seconds: 2));
    expect(r.overlaps(c), isTrue);
  });
  group('modèle', () {
    test('4-15 · pièce verrouillée et ajout d\'une autre pièce', () {
      final h2 = g('hoodie', Family.top);
      final m = three()..toggleLock('tee');
      final p = m.items.first; final a = (p.x, p.y, p.scale);
      m.add(h2);
      final q = m.items.first;
      expect((q.x, q.y, q.scale), a);
    });
    test('4-15 · pièce verrouillée et changement de modèle', () {
      final m = three()..moveBy('tee', .1, .1)..toggleLock('tee');
      final p = m.items.first; final a = (p.x, p.y);
      m.applyTemplate(LayoutTemplate.column);
      expect((m.items.first.x, m.items.first.y), a);
    });
    test('4-17 · jamais hors du cadre', () {
      final m = three()..setScale('runner', .2)..moveBy('runner', -9, 0);
      final r = FlatLay.rectFor(m.items.last, const Size(180, 320));
      expect(r.right, greaterThan(0));
    });
    test('4-18 · z reste sous 100 après des ajouts et retraits répétés', () {
      final m = three()..moveBy('tee', .01, 0);
      for (var i = 0; i < 60; i++) { m..add(cap)..add(g('b', Family.accessory))..remove('cap')..remove('b')..add(tee); }
      final n = three()..moveBy('tee', .01, 0);
      for (var i = 0; i < 120; i++) { n..add(g('x$i', Family.accessory))..remove(i == 0 ? 'runner' : 'x${i - 1}'); }
      expect(n.byZ.last.z, lessThanOrEqualTo(100));
    });
    test('4-16 · un déplacement à la borne ne change rien', () {
      final m = three()..moveBy('tee', 9, 0);
      expect(m.moveBy('tee', .1, 0), isFalse);
    });
    test('4-15 · annuler ne déverrouille pas', () {
      final m = three()..checkpoint()..moveBy('tee', .1, 0)..toggleLock('tee');
      m.undo();
      expect(m.items.first.locked, isTrue);
    });
  });
}
