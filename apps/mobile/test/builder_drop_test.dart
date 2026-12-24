import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/core/theme.dart';
import 'package:mutation/features/builder/builder_screen.dart';
import 'package:mutation/features/builder/canvas_state.dart';
import 'builder_screen_test.dart' show FakeApi, loadFonts, g;

Map<String, dynamic> _outfit(String id, List<Garment> pieces) => {
      'id': id, 'rootId': id, 'publishedAt': '2026-12-24T18:00:00Z',
      'items': [for (final p in pieces) {'garment': p.toJson()}],
    };

class _DropApi extends FakeApi {
  final old = [g('p-tee', Family.top), g('p-jean', Family.bottom), g('p-shoes', Family.footwear)];
  bool dropLive = true, dropReachable = true, catalogDown = false, parentDown = false;
  Completer<void>? gate;
  final sent = <String?>[];
  final srv = <Draft>[];

  @override
  Future<List<Garment>> catalog() async => catalogDown ? throw ApiError(0, 'NETWORK', 'Serveur injoignable.') : super.catalog();
  @override
  Future<Outfit> outfit(String id) async => parentDown ? throw ApiError(0, 'NETWORK', 'Serveur injoignable.') : Outfit.fromJson(_outfit(id, old));
  @override
  Future<Map<String, dynamic>> currentDrop() async {
    if (!dropReachable) throw ApiError(0, 'NETWORK', 'Serveur injoignable.');
    if (!dropLive) throw ApiError(404, 'DAILY_DROP_NOT_FOUND', 'Absent');
    return {'id': 'drop', 'status': 'live', 'rootOutfit': _outfit('root', old), 'imposedGarment': old[1].toJson()};
  }

  @override
  Future<List<Draft>> drafts() async => srv;
  @override
  Future<void> deleteDraft(String id) async => srv.removeWhere((d) => d.id == id);
  @override
  Future<Outfit> mutate({required String parentId, required List<Placement> items, required String inheritedGarmentId, String? caption, Map<String, dynamic>? canvas, String? dailyDropId, String? idempotencyKey}) async {
    sent.add(dailyDropId);
    await gate?.future;
    if (dailyDropId != null && !dropLive) throw ApiError(409, 'DAILY_DROP_CLOSED', 'Terminé');
    if (dropLive && inheritedGarmentId != 'p-jean') throw ApiError(422, 'DAILY_DROP_GARMENT_REQUIRED', 'Pièce imposée');
    return Outfit.fromJson(_outfit('child', old));
  }
}

Finder k(String s) => find.byKey(Key(s));

Future<void> _pump(WidgetTester t, _DropApi api, String location) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.625;
  addTearDown(t.view.reset);
  final router = GoRouter(initialLocation: location, routes: [
    GoRoute(path: '/', builder: (_, _) => const BuilderScreen()),
    GoRoute(path: '/mutate/:id', builder: (_, s) => BuilderScreen(
      parentId: s.pathParameters['id'], draftId: s.uri.queryParameters['draftId'],
      dailyDropId: s.uri.queryParameters['dailyDropId'], imposedId: s.uri.queryParameters['imposedId'],
    )),
    GoRoute(path: '/lineage/:id', builder: (_, s) => Scaffold(body: Text('ARBRE ${s.pathParameters['id']}'))),
  ]);
  await t.pumpWidget(ProviderScope(
    overrides: [apiProvider.overrideWithValue(api)],
    child: MaterialApp.router(theme: buildTheme(), routerConfig: router),
  ));
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(k(key));
  await t.pumpAndSettle();
}

Future<void> _addTopAndShoes(WidgetTester t) async {
  await _tap(t, 'tab.top');
  await _tap(t, 'garment.tee');
  await _tap(t, 'tab.footwear');
  await _tap(t, 'garment.runner');
}

void main() {
  setUpAll(loadFonts);

  testWidgets('E1 · racine du Drop ouverte sans paramètre : Drop et pièce imposée adoptés', (t) async {
    final api = _DropApi();
    await _pump(t, api, '/mutate/root');
    expect(find.text('DAILY DROP · COMPOSER'), findsOneWidget);
    expect(k('canvas.p-jean'), findsOneWidget);
    await _addTopAndShoes(t);
    await _tap(t, 'builder.publish');
    expect(api.sent, ['drop']);
    expect(find.text('ARBRE child'), findsOneWidget);
  });

  testWidgets('E1 · autre parent, ou Drop injoignable : mutation ordinaire', (t) async {
    await _pump(t, _DropApi(), '/mutate/autre');
    expect(find.text('MUTATION · 1/2 GARDER'), findsOneWidget);
    await _pump(t, _DropApi()..dropReachable = false, '/mutate/root');
    expect(find.text('MUTATION · 1/2 GARDER'), findsOneWidget);
  });

  testWidgets('E1 · Drop connu seulement au refus du serveur : la pièce imposée est remise', (t) async {
    final api = _DropApi()..dropReachable = false;
    await _pump(t, api, '/mutate/root');
    await _tap(t, 'keep.p-shoes');
    await _tap(t, 'garment.tee');
    await _tap(t, 'tab.bottom');
    await _tap(t, 'garment.cargo');
    api.dropReachable = true;
    await _tap(t, 'builder.publish');
    expect(find.text('DAILY DROP · COMPOSER'), findsOneWidget);
    expect(k('canvas.p-jean'), findsOneWidget);
    expect(k('canvas.p-shoes'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('E10 · Drop fermé pendant la composition : publier hors défi', (t) async {
    final api = _DropApi();
    await _pump(t, api, '/mutate/root?dailyDropId=drop&imposedId=p-jean');
    await _addTopAndShoes(t);
    api.dropLive = false;
    await _tap(t, 'builder.publish');
    expect(find.text('LE DROP EST TERMINÉ'), findsOneWidget);
    await _tap(t, 'drop.closed.no');
    expect(k('canvas.p-jean'), findsOneWidget, reason: 'la tenue reste à l\'écran');
    await _tap(t, 'builder.publish');
    await _tap(t, 'drop.closed.yes');
    expect(api.sent, ['drop', 'drop', null]);
    expect(find.text('ARBRE child'), findsOneWidget);
  });

  testWidgets('E6 · brouillon de mutation visible depuis CRÉER et repris sur son écran', (t) async {
    final api = _DropApi();
    final canvas = CanvasModel()..add(api.old[2])..add(g('tee', Family.top));
    api.srv.add(Draft(id: 'dm', parentOutfitId: 'autre', payload: canvas.toPayload(caption: 'nuit', keptGarmentId: 'p-shoes'), updatedAt: DateTime(2026)));
    await _pump(t, api, '/');
    await _tap(t, 'builder.drafts');
    expect(find.textContaining('MUTATION · 2 PIÈCES'), findsOneWidget);
    await t.tap(find.text('nuit'));
    await t.pumpAndSettle();
    expect(find.text('MUTATION · 2/2 COMPOSER'), findsOneWidget);
    expect(k('canvas.p-shoes'), findsOneWidget);
    expect(k('canvas.tee'), findsOneWidget);
    expect(find.text('nuit'), findsOneWidget);
    expect(api.saved, isEmpty, reason: 'ouvrir ne réenregistre rien');
  });

  testWidgets('1.5 · catalogue puis parent en échec : Réessayer', (t) async {
    final api = _DropApi()..catalogDown = true;
    await _pump(t, api, '/');
    expect(k('builder.retryCatalog'), findsOneWidget);
    expect(t.getSize(k('builder.retryCatalog')).height, greaterThanOrEqualTo(48));
    api.catalogDown = false;
    await _tap(t, 'builder.retryCatalog');
    expect(k('garment.tee'), findsOneWidget);
    api.parentDown = true;
    await _pump(t, api, '/mutate/autre');
    api.parentDown = false;
    await _tap(t, 'builder.retryParent');
    expect(find.text('MUTATION · 1/2 GARDER'), findsOneWidget);
  });

  testWidgets('Retour à l\'étape 2/2 : on rechoisit la pièce gardée, les autres pièces restent', (t) async {
    await _pump(t, _DropApi(), '/mutate/autre');
    await _tap(t, 'keep.p-shoes');
    await _tap(t, 'garment.tee');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('MUTATION · 1/2 GARDER'), findsOneWidget);
    await _tap(t, 'keep.p-jean');
    expect(k('canvas.p-jean'), findsOneWidget);
    expect(k('canvas.tee'), findsOneWidget);
    expect(k('canvas.p-shoes'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('B-050 · retour Android pendant la publication d\'une mutation : l\'écran attend la réponse', (t) async {
    final api = _DropApi()..gate = Completer();
    await _pump(t, api, '/mutate/root');
    await _addTopAndShoes(t);
    await t.tap(k('builder.publish'));
    await t.pump(const Duration(milliseconds: 100));
    expect(api.sent, ['drop']);
    await t.binding.handlePopRoute();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(BuilderScreen), findsOneWidget);
    api.gate!.complete();
    await t.pumpAndSettle();
    expect(find.text('ARBRE child'), findsOneWidget);
  });
}
