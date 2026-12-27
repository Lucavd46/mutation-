// Audit du 27/12 : rien n'est publié deux fois (B-096), ni perdu sans être dit (B-097, B-098), même si l'application est tuée.
import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/app.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/core/session.dart';
import 'builder_screen_test.dart' show loadFonts;
import 'first_try_test.dart' show compose, end, k, settle, tap;
import 'variants_test.dart' show Disk, Server, on, twoVariants;

/// Serveur qui garde brouillons et créations, avec la même idempotence que l'API : même clé et mêmes pièces = même tenue.
class Memory extends Server {
  Memory(super.disk);
  final kept = <String, Draft>{};
  final created = <String, String>{}; // clé d'envoi → pièces
  Completer<void>? silent; // le serveur ne répond plus
  bool hang = false; // reçue, mais l'application meurt avant la réponse
  int n = 0;
  @override
  Future<Draft> saveDraft({String? id, String? parentOutfitId, required Map<String, dynamic> payload}) async {
    if (silent != null) await silent!.future;
    if (offline) throw ApiError(0, 'NETWORK', 'Serveur injoignable.');
    if (id != null && !kept.containsKey(id)) throw ApiError(404, 'DRAFT_NOT_FOUND', 'x');
    final d = Draft(id: id ?? 'd${++n}', parentOutfitId: parentOutfitId, payload: payload, updatedAt: DateTime(2026));
    return kept[d.id] = d;
  }
  @override
  Future<List<Draft>> drafts() async => kept.values.toList();
  @override
  Future<void> deleteDraft(String id) async => kept.remove(id);
  @override
  Future<Outfit> publish({required List<Placement> items, String? caption, Map<String, dynamic>? canvas, String? idempotencyKey}) async {
    final what = ([for (final p in items) p.garment.id]..sort()).join('+');
    if (created.containsKey(idempotencyKey) && created[idempotencyKey] != what) throw ApiError(409, 'IDEMPOTENCY_KEY_REUSED', 'x');
    created[idempotencyKey!] = what;
    if (hang) { hang = false; await Completer<void>().future; }
    if (loseReply) { loseReply = false; throw ApiError(0, 'NETWORK', 'Serveur injoignable.'); }
    return outfit('o1');
  }
}

/// Application (re)lancée : l'écran précédent est abandonné sans prévenir, comme par Android.
Future<Memory> start(WidgetTester t, {Memory? server, bool create = true}) async {
  t.view.physicalSize = const Size(411, 891); t.view.devicePixelRatio = 1; addTearDown(t.view.reset);
  final api = server ?? Memory(Disk());
  api.login_('neo');
  await t.pumpWidget(ProviderScope(key: UniqueKey(), overrides: [apiProvider.overrideWithValue(api)], child: const MutationApp()));
  await settle(t);
  if (create) { await tap(t, 'nav.1'); } else { await openMutation(t); }
  return api;
}
Future<void> openMutation(WidgetTester t, [String query = 'keep=jean']) async {
  ProviderScope.containerOf(t.element(find.byType(MutationApp))).read(routerProvider).push('/mutate/o1?$query');
  await settle(t);
}
Future<void> threePieces(WidgetTester t) async {
  await tap(t, 'garment.hood');
  await tap(t, 'tab.bottom');
  await tap(t, 'garment.cargo');
  await tap(t, 'tab.footwear');
  await tap(t, 'garment.boots');
  expect(on(t), {'hood', 'cargo', 'boots'});
}
Future<void> wait(WidgetTester t, [int seconds = 3]) async { await t.pump(Duration(seconds: seconds)); await settle(t); }
Future<void> openDraft(WidgetTester t, String id) async { await tap(t, 'builder.drafts'); await tap(t, 'draft.$id'); }

void main() {
  setUpAll(loadFonts);

  group('B-096 · une création n\'est publiée qu\'une fois', () {
    testWidgets('application tuée pendant l\'envoi, tenue jamais enregistrée : elle revient avec sa clé', (t) async {
      final api = await start(t);
      await threePieces(t);
      api.hang = true;
      await tap(t, 'builder.publish');
      expect(api.created, hasLength(1));
      await start(t, server: api);
      expect(on(t), {'hood', 'cargo', 'boots'});
      await tap(t, 'builder.publish');
      expect(api.created, hasLength(1));
      await end(t);
    });

    testWidgets('réponse perdue, puis reprise depuis « Brouillons » après un redémarrage', (t) async {
      final api = await start(t);
      await threePieces(t);
      await wait(t);
      api.loseReply = true;
      await tap(t, 'builder.publish');
      await wait(t);
      await start(t, server: api);
      await openDraft(t, 'd1');
      expect(on(t), {'hood', 'cargo', 'boots'});
      await tap(t, 'builder.publish');
      expect(api.created, hasLength(1));
      await end(t);
    });

    testWidgets('un autre brouillon publié entre-temps ne fait pas oublier la clé du premier', (t) async {
      final api = await start(t);
      await threePieces(t);
      await wait(t);
      api.kept['autre'] = Draft(id: 'autre', parentOutfitId: null, payload: {...api.kept['d1']!.payload, 'items': [for (final i in api.kept['d1']!.payload['items'] as List) if (i['garmentId'] != 'hood') i, {...(api.kept['d1']!.payload['items'] as List).first as Map, 'garmentId': 'sweat', 'garment': {'id': 'sweat', 'name': 'sweat', 'category': 'x', 'family': 'TOP', 'image': null}}]}, updatedAt: DateTime(2026));
      api.loseReply = true;
      await tap(t, 'builder.publish');
      await wait(t);
      await openDraft(t, 'autre');
      await tap(t, 'builder.publish');
      expect(api.created.values, hasLength(2));
      await t.binding.handlePopRoute(); await settle(t); // l'arbre se ferme
      await start(t, server: api);
      await openDraft(t, 'd1');
      await tap(t, 'builder.publish');
      expect(api.created, hasLength(2), reason: 'la première tenue était déjà en ligne');
      await end(t);
    });

    testWidgets('une nouvelle tenue n\'hérite pas de la clé de la précédente', (t) async {
      final api = await start(t);
      await threePieces(t);
      await wait(t);
      api.loseReply = true;
      await tap(t, 'builder.publish');
      await wait(t);
      await start(t, server: api);
      await tap(t, 'garment.sweat');
      await tap(t, 'tab.bottom');
      await tap(t, 'garment.cargo');
      await tap(t, 'tab.footwear');
      await tap(t, 'garment.boots');
      await tap(t, 'builder.publish');
      expect(find.textContaining('déjà été publiée'), findsNothing);
      expect(api.created.values.toSet(), {'boots+cargo+hood', 'boots+cargo+sweat'});
      await end(t);
    });

    testWidgets('deux variantes reprises plusieurs fois : un seul brouillon, supprimé après la publication', (t) async {
      final api = await start(t);
      await threePieces(t);
      await wait(t);
      await tap(t, 'builder.variant');
      await wait(t);
      for (var i = 0; i < 3; i++) { await start(t, server: api); await wait(t); }
      expect(k('builder.variants'), findsOneWidget);
      expect(api.kept.keys, ['d1']);
      await tap(t, 'builder.publish');
      await tap(t, 'variant.other.no');
      expect(api.kept, isEmpty);
      await end(t);
    });
  });

  group('B-097 · l\'autre variante n\'est supprimée que sur demande', () {
    Future<Memory> published(WidgetTester t) async {
      final api = await start(t, create: false);
      await twoVariants(t);
      await tap(t, 'builder.publish');
      expect(k('variant.other.yes'), findsOneWidget);
      return api;
    }
    bool saved(Memory api) => api.kept.values.any((d) => d.parentOutfitId == null && (d.payload['items'] as List).any((i) => i['garmentId'] == 'hood'));

    testWidgets('question fermée en touchant à côté : gardée', (t) async {
      final api = await published(t);
      await t.tapAt(const Offset(5, 5));
      await settle(t);
      expect(k('variant.other.yes'), findsNothing);
      expect(saved(api), isTrue);
      expect(k('node.enfant'), findsOneWidget);
      await end(t);
    });
    testWidgets('application tuée pendant la question : gardée', (t) async {
      final api = await published(t);
      await t.pumpWidget(const SizedBox());
      await wait(t);
      expect(saved(api), isTrue);
    });
    testWidgets('« Supprimer » la supprime vraiment', (t) async {
      final api = await published(t);
      await tap(t, 'variant.other.no');
      expect(saved(api), isFalse);
      await end(t);
    });
  });

  group('B-098 · les dernières retouches survivent à un enregistrement qui échoue', () {
    Future<void> leaveWhileSaving(WidgetTester t, Memory api) async {
      api.silent = Completer();
      await tap(t, 'tab.top');
      await tap(t, 'garment.sweat'); // dernière retouche
      await wait(t, 2); // enregistrement parti, sans réponse
    }
    Future<void> serverFails(WidgetTester t, Memory api) async {
      api.offline = true;
      api.silent!.complete();
      api.silent = null;
      await settle(t);
      api.offline = false;
    }

    testWidgets('mutation quittée par Retour pendant l\'envoi', (t) async {
      final api = await start(t, create: false);
      await compose(t);
      await wait(t);
      await leaveWhileSaving(t, api);
      final now = on(t);
      expect(now, contains('sweat'));
      await t.binding.handlePopRoute(); await settle(t); // retour au choix de la pièce
      await t.binding.handlePopRoute(); await settle(t); // puis au fil
      await serverFails(t, api);
      await openMutation(t, 'draftId=d1'); // depuis « Brouillons »
      expect(on(t), now);
      await end(t);
    });
    testWidgets('application tuée pendant l\'envoi', (t) async {
      final api = await start(t);
      await threePieces(t);
      await wait(t);
      await leaveWhileSaving(t, api);
      final now = on(t);
      final disk = Disk()..data.addAll(api.disk.data); // le téléphone, à l'instant où Android tue l'application
      final after = Memory(disk)..kept.addAll(api.kept)..n = 1;
      await serverFails(t, api);
      await start(t, server: after);
      expect(on(t), now);
      await wait(t);
      expect(after.kept.keys, ['d1']);
      expect(disk.data.keys.where((x) => x.startsWith('draft.')), isEmpty, reason: 'enregistrée : la copie du téléphone part');
      await end(t);
    });
  });
}
