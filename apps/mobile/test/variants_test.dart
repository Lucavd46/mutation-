// Lot 05 : deux variantes privées d'un même brouillon, une seule publiée.
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/app.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/features/builder/draft_saver.dart';
import 'package:mutation/widgets/flat_lay.dart';
import 'builder_screen_test.dart' show loadFonts;
import 'first_try_test.dart' show FirstTryApi, compose, end, k, settle, tap;

/// Stockage qui survit à l'application, et qui peut casser.
class Disk extends TokenStore {
  final data = <String, String>{};
  bool full = false;
  int? cut; // coupe la prochaine écriture après n caractères : application tuée en plein milieu
  @override
  Future<String?> read(String k) async => data[k];
  @override
  Future<bool> write(String k, String? v) async {
    if (v == null) { data.remove(k); return true; }
    if (full) return false;
    if (cut != null) { data[k] = v.substring(0, cut!); cut = null; return false; }
    data[k] = v;
    return true;
  }
}

/// Serveur fidèle à la règle : une mutation par personne et par tenue, clé d'idempotence comprise.
class Server extends FirstTryApi {
  Server(this.disk);
  final Disk disk;
  @override
  TokenStore get store => disk;
  bool loseReply = false, offline = false;
  final online = <(String, String)>[]; // (clé, pièces)
  final roots = <Map<String, dynamic>>[];
  @override
  Future<Draft> saveDraft({String? id, String? parentOutfitId, required Map<String, dynamic> payload}) async {
    if (offline) throw ApiError(0, 'NETWORK', 'Serveur injoignable.');
    if (parentOutfitId == null) roots.add(payload);
    return super.saveDraft(id: id, parentOutfitId: parentOutfitId, payload: payload);
  }
  @override
  Future<Outfit> mutate({required String parentId, required List<Placement> items, required String inheritedGarmentId, String? caption, Map<String, dynamic>? canvas, String? dailyDropId, String? idempotencyKey}) async {
    if (offline) throw ApiError(0, 'NETWORK', 'Serveur injoignable.');
    if (refuse != null) throw refuse!;
    final what = ([for (final p in items) p.garment.id]..sort()).join('+') + (caption ?? '');
    final same = online.where((o) => o.$1 == idempotencyKey).firstOrNull;
    if (same != null && same.$2 != what) throw ApiError(409, 'IDEMPOTENCY_KEY_REUSED', 'x');
    if (same == null && online.isNotEmpty) throw ApiError(409, 'MUTATION_ALREADY_EXISTS', 'x');
    if (same == null) online.add((idempotencyKey!, what));
    final o = await super.mutate(parentId: parentId, items: items, inheritedGarmentId: inheritedGarmentId, caption: caption, idempotencyKey: idempotencyKey);
    if (loseReply) { loseReply = false; throw ApiError(0, 'NETWORK', 'Serveur injoignable.'); }
    return o;
  }
}

Future<Server> launch(WidgetTester t, Disk disk, {String me = 'neo', Server? server}) async {
  t.view.physicalSize = const Size(360, 640); t.view.devicePixelRatio = 1; addTearDown(t.view.reset);
  final api = server ?? Server(disk);
  api.login_(me);
  await t.pumpWidget(ProviderScope(key: UniqueKey(), overrides: [apiProvider.overrideWithValue(api)], child: const MutationApp()));
  await settle(t);
  ProviderScope.containerOf(t.element(find.byType(MutationApp))).read(routerProvider).push('/mutate/o1?keep=jean');
  await settle(t);
  return api;
}

Set<String> on(WidgetTester t) => {for (final x in t.widget<FlatLay>(find.byType(FlatLay).last).placements!) x.garment.id};

/// A : hood + boots. B : même tenue, hood retiré puis remplacé par sweat.
Future<void> twoVariants(WidgetTester t) async {
  await compose(t);
  await tap(t, 'builder.variant');
  expect(k('builder.variants'), findsOneWidget);
  await tap(t, 'tab.top');
  await tap(t, 'garment.hood'); // retiré de B
  await tap(t, 'tab.top');
  await tap(t, 'garment.sweat');
  expect(on(t), {'jean', 'boots', 'sweat'});
}

void main() {
  setUpAll(loadFonts);

  group('Écriture sur le téléphone', () {
    const v1 = {'schemaVersion': 1, 'items': <Object>[], 'caption': 'un'}, v2 = {'schemaVersion': 1, 'items': <Object>[], 'caption': 'deux'};
    test('application tuée en pleine écriture : la version d\'avant est rendue, jamais un mélange', () async {
      final disk = Disk(), s = StudioStore(disk, 'neo', 'o1');
      expect(await s.write(StudioSpace(variants: [v1, v1], active: 0)), isTrue);
      for (var n = 0; n < 60; n += 7) {
        disk.cut = n;
        expect(await s.write(StudioSpace(variants: [v2, v2], active: 1)), isFalse);
        expect((await StudioStore(disk, 'neo', 'o1').read())!.variants!.first['caption'], 'un', reason: 'coupée à $n');
      }
      expect(await s.write(StudioSpace(variants: [v2, v2], active: 1)), isTrue);
      expect((await StudioStore(disk, 'neo', 'o1').read())!.active, 1);
    });
    test('stockage plein : refus dit, ancienne version intacte ; autre compte et autre tenue : rien', () async {
      final disk = Disk(), s = StudioStore(disk, 'neo', 'o1');
      await s.write(StudioSpace(variants: [v1, v1], active: 0));
      disk.full = true;
      expect(await s.write(StudioSpace(variants: [v2, v2], active: 0)), isFalse);
      expect((await s.read())!.variants!.first['caption'], 'un');
      expect(await StudioStore(disk, 'eve', 'o1').read(), isNull);
      expect(await StudioStore(disk, 'neo', 'o2').read(), isNull);
      await s.clear();
      expect(await s.read(), isNull);
      expect(disk.data, isEmpty);
    });
    test('ancien format (0.8) toujours lu ; format plus récent ignoré sans être effacé', () async {
      final disk = Disk();
      disk.data['draft.unsent.neo.o1'] = jsonEncode({'id': 'd9', 'payload': v1});
      expect((await UnsentDrafts(disk, 'neo', 'o1').read())!.id, 'd9');
      disk.data['studio.neo.o1.0'] = jsonEncode({'v': 99, 'seq': 1, 'sum': 0, 'data': '{}'});
      expect(await StudioStore(disk, 'neo', 'o1').read(), isNull);
      expect(disk.data, contains('studio.neo.o1.0'));
    });
  });

  testWidgets('Le message « Variante B prête » ne couvre pas « 3 looks »', (t) async {
    await launch(t, Disk());
    await compose(t);
    await tap(t, 'builder.variant');
    expect(find.byType(SnackBar), findsOneWidget);
    expect(k('builder.looks').hitTestable(), findsOneWidget);
  });

  testWidgets('Canvas agrandi pendant le réglage : aucun débordement', (t) async {
    await launch(t, Disk());
    await compose(t);
    t.widget<Semantics>(k('canvas.boots')).properties.onTap!();
    await settle(t);
    await tap(t, 'tool.expand');
    expect(t.takeException(), isNull);
    expect(k('builder.toolbar'), findsOneWidget);
    expect(k('builder.tab.catalog'), findsNothing);
  });

  testWidgets('A et B gardent chacune pièces, places, légende et annulations ; les différences sont nommées', (t) async {
    await launch(t, Disk());
    await twoVariants(t);
    await t.enterText(k('builder.caption'), 'légende B');
    await tap(t, 'variant.0');
    expect(on(t), {'jean', 'boots', 'hood'});
    expect(t.widget<TextField>(k('builder.caption')).controller!.text, '');
    await tap(t, 'variant.1');
    expect(on(t), {'jean', 'boots', 'sweat'});
    expect(t.widget<TextField>(k('builder.caption')).controller!.text, 'légende B');
    await tap(t, 'variant.compare');
    expect(k('compare.a'), findsOneWidget);
    expect(k('compare.b'), findsOneWidget);
    expect(find.textContaining('hood → sweat'), findsOneWidget);
    expect(find.textContaining('Légende'), findsWidgets);
    await tap(t, 'compare.keep.0');
    expect(on(t), {'jean', 'boots', 'hood'});
    await end(t);
  });

  testWidgets('Une seule publiée ; l\'autre devient une création indépendante, sans la filiation', (t) async {
    final api = await launch(t, Disk());
    await twoVariants(t);
    // Double tap : une seule demande.
    await t.tap(k('builder.publish'));
    await t.tap(k('builder.publish'), warnIfMissed: false);
    await settle(t);
    expect(api.online, hasLength(1));
    expect(api.online.single.$2, contains('sweat'));
    await tap(t, 'variant.other.yes');
    expect(api.roots, hasLength(1));
    expect(api.roots.single['keptGarmentId'], isNull);
    expect([for (final i in api.roots.single['items'] as List) i['garmentId']], containsAll(['hood', 'boots']));
    expect(k('node.enfant'), findsOneWidget);
    expect((api.disk.data.keys.where((k) => k.startsWith('studio.'))), isEmpty);
    await end(t);
  });

  testWidgets('Réponse perdue sur B, puis essai de publier A : B est retrouvée, rien n\'est publié deux fois', (t) async {
    final api = await launch(t, Disk());
    await twoVariants(t);
    api.loseReply = true;
    await tap(t, 'builder.publish');
    expect(k('node.enfant'), findsNothing);
    await tap(t, 'variant.0');
    await tap(t, 'builder.publish');
    expect(api.online, hasLength(1));
    await tap(t, 'mutation.exists.yes');
    expect(k('node.enfant'), findsOneWidget);
    await end(t);
  });

  testWidgets('Application tuée après l\'envoi : variantes et clé retrouvées, une seule mutation', (t) async {
    final disk = Disk();
    final api = await launch(t, disk);
    await twoVariants(t);
    api.loseReply = true;
    await tap(t, 'builder.publish');
    api.mine = null; // l'arbre n'a pas encore été relu
    final again = await launch(t, disk, server: api);
    expect(k('builder.variants'), findsOneWidget);
    expect(on(t), {'jean', 'boots', 'sweat'});
    await tap(t, 'builder.publish');
    expect(again.online, hasLength(1));
    expect(k('node.enfant').evaluate().isNotEmpty || k('variant.other.yes').evaluate().isNotEmpty, isTrue);
    await end(t);
  });

  testWidgets('Autre compte sur le même téléphone : aucune variante du précédent', (t) async {
    final disk = Disk();
    await launch(t, disk);
    await twoVariants(t);
    await t.pump(const Duration(seconds: 6));
    await launch(t, disk, me: 'eve');
    expect(k('builder.variants'), findsNothing);
    expect(on(t), {'jean'});
    await launch(t, disk);
    expect(k('builder.variants'), findsOneWidget);
    await end(t);
  });

  testWidgets('Publiée ailleurs : les deux variantes restent privées, la version en ligne est proposée', (t) async {
    final api = await launch(t, Disk());
    await twoVariants(t);
    api.online.add(('autre-appareil', 'x'));
    api.mine = 'enfant';
    await tap(t, 'builder.publish');
    expect(k('mutation.exists.yes'), findsOneWidget);
    await tap(t, 'mutation.exists.no');
    await tap(t, 'variant.0');
    expect(on(t), {'jean', 'boots', 'hood'});
    expect(api.online, hasLength(1));
    await end(t);
  });

  testWidgets('Import supprimé pendant la composition : la pièce est nommée et sélectionnée', (t) async {
    final api = await launch(t, Disk());
    await compose(t);
    api.refuse = ApiError(422, 'GARMENT_NOT_FOUND', 'x', garments: ['hood']);
    await tap(t, 'builder.publish');
    expect(find.textContaining('hood n\'existe plus'), findsOneWidget);
    expect(k('builder.toolbar'), findsOneWidget);
    await end(t);
  });

  testWidgets('Stockage plein : dit, et le travail reste à l\'écran', (t) async {
    final disk = Disk();
    await launch(t, disk);
    disk.full = true;
    await twoVariants(t);
    await t.pump(const Duration(seconds: 2));
    expect(find.textContaining('Stockage plein'), findsOneWidget);
    await tap(t, 'variant.0');
    expect(on(t), {'jean', 'boots', 'hood'});
    await end(t);
  });
}
