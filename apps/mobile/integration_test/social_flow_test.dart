// Sprint 3 — parcours social sur la VRAIE API et la VRAIE base (aucun mock) :
// Luca publie G0 (pièce importée + pantalon transmissible) → Enzo (dans l'app) le suit, aime,
// enregistre, range dans une collection et crée G1 en gardant le pantalon → Yuki crée G2 →
// Luca se reconnecte : notifications, arbre, liens parent/enfant, pièce héritée, persistance après relance.
// Lancer : flutter test integration_test/social_flow_test.dart --dart-define=API_BASE_URL=http://10.0.2.2:3000
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/app.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/config.dart';
import 'package:mutation/core/session.dart';

import 'helpers.dart';

/// PNG 8×8 valide (la photo « importée » de Luca).
final _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAYAAADED76LAAAAEklEQVR4nGPQcFv1Hx9mGBkKAJ7khcFCcuWyAAAAAElFTkSuQmCC');

/// Tap sans `ensureVisible` : dans le PageView vertical du fil, ensureVisible fait défiler la page.
Future<void> tapInFeed(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await pumpUntil(t, f);
  await t.tap(f.first);
  await t.pump(const Duration(milliseconds: 400));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final dio = Dio(BaseOptions(baseUrl: '$kDefaultApiBaseUrl/v1', validateStatus: (_) => true));
  final run = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  Options as(String token) => Options(headers: {'authorization': 'Bearer $token'});

  Future<Map> register(String name) async {
    final r = await dio.post('/auth/register', data: {
      'email': '$name.$run@test.invalid', 'password': 'mot-de-passe-e2e', 'handle': '${name}_$run',
      'birthDate': '2002-06-01', 'acceptedTermsVersion': '2026-12',
    });
    expect(r.statusCode, 201, reason: '${r.data}');
    return {'token': r.data['tokens']['accessToken'], 'id': r.data['me']['user']['id'], 'handle': '${name}_$run'};
  }

  Future<Map> importPiece(String token, String name, String category) async {
    final t = await dio.post('/uploads', data: {'kind': 'garment_cutout', 'mimeType': 'image/png', 'bytes': _png.length}, options: as(token));
    final put = await dio.put((t.data['url'] as String).replaceFirst('/v1', ''), data: Stream.fromIterable([_png]),
        options: Options(headers: {'authorization': 'Bearer $token', 'content-type': 'image/png', 'content-length': _png.length}));
    expect(put.statusCode, 200, reason: '${put.data}');
    final g = await dio.post('/me/wardrobe', data: {'uploadId': t.data['upload']['id'], 'name': name, 'category': category, 'acceptedContentLicense': true}, options: as(token));
    expect(g.statusCode, 201, reason: '${g.data}');
    return g.data as Map;
  }

  testWidgets('Luca → Enzo → Yuki : abonnement, likes, favoris, mutations, notifications, arbre, persistance', (t) async {
    expect((await dio.get('/health')).data['db'], 'ok', reason: 'API $kDefaultApiBaseUrl injoignable');
    phoneOnLinux(t);
    final catalog = [for (final g in (await dio.get('/catalog/garments', queryParameters: {'limit': 200})).data['data'] as List) g as Map];
    String byName(String n) => catalog.firstWhere((g) => g['name'] == n)['id'] as String;
    final pants = byName('Cargo beige');
    Map item(String id, int i) => {'garmentId': id, 'transform': {'x': 0.5, 'y': 0.25 + 0.25 * i, 'scale': 1.0, 'rotation': 0, 'z': i}};

    // --- Luca (API réelle) : dressing privé + G0 avec la pièce importée et le pantalon transmissible
    final luca = await register('luca');
    final piece = await importPiece(luca['token'] as String, 'Chemise importée $run', 'tshirt');
    final secret = await importPiece(luca['token'] as String, 'Veste privée $run', 'veste');
    final g0r = await dio.post('/outfits', data: {
      'items': [item(piece['id'] as String, 0), item(pants, 1), item(byName('Baskets montantes blanc et gris'), 2)],
      'caption': 'G0 Luca $run', 'canvas': {'schemaVersion': 1, 'aspectRatio': '9:16', 'background': {'kind': 'solid', 'color': '#1F1F1D'}, 'template': 'free'},
    }, options: as(luca['token'] as String));
    expect(g0r.statusCode, 201, reason: '${g0r.data}');
    final g0 = g0r.data['id'] as String;

    // --- Enzo dans l'app
    final store = TokenStore();
    Future<void> launch() async {
      await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: ProviderScope(retry: networkRetry, overrides: [tokenStoreProvider.overrideWithValue(store)], child: const MutationApp())));
    }
    await launch();
    final enzoHandle = 'enzo_$run';
    await tapKey(t, 'welcome.register');
    await typeKey(t, 'register.email', '$enzoHandle@test.invalid');
    await typeKey(t, 'register.handle', enzoHandle);
    await typeKey(t, 'register.password', 'mot-de-passe-e2e');
    await typeKey(t, 'register.birth', '2003-04-12');
    await submitText(t, TextInputAction.done);
    await tapKey(t, 'register.universe.workwear', scroll: true);
    await tapKey(t, 'register.terms', scroll: true);
    await tapKey(t, 'register.submit', scroll: true);
    await openFeed(t);
    await pumpUntil(t, find.byKey(Key('feed.like.$g0')));
    await shot(t, '01-fil-enzo');
    debugPrint('ÉTAPE 1 Enzo voit G0 $g0');
    final enzoTok = (await dio.post('/auth/login', data: {'email': '$enzoHandle@test.invalid', 'password': 'mot-de-passe-e2e'})).data['tokens']['accessToken'] as String;

    // Le dressing privé de Luca reste inaccessible ; sa veste non publiée aussi.
    expect((await dio.get('/users/${luca['id']}/wardrobe', options: as(enzoTok))).statusCode, 403);
    expect((await dio.get((secret['image']['variants']['medium'] as String).replaceFirst('/v1', ''), options: as(enzoTok))).statusCode, 404);
    expect((await dio.get((piece['image']['variants']['medium'] as String).replaceFirst('/v1', ''), options: as(enzoTok))).statusCode, 200);

    // Suivre Luca depuis son profil
    await tapInFeed(t, 'feed.author.$g0');
    await tapKey(t, 'user.follow');
    await pumpUntil(t, find.text('Abonné·e'));
    await goBack(t);
    // Aimer, enregistrer, ranger dans une collection
    await tapInFeed(t, 'feed.like.$g0');
    await tapInFeed(t, 'feed.save.$g0');
    await tapInFeed(t, 'feed.more.$g0');
    await shot(t, '02-actions');
    await tapKey(t, 'action.collection');
    await typeKey(t, 'collection.new', 'Cargo $run');
    await tapKey(t, 'collection.create');
    await t.pump(const Duration(seconds: 1));
    final g0Enzo = (await dio.get('/outfits/$g0', options: as(enzoTok))).data;
    expect(g0Enzo['viewer']['liked'], true);
    expect(g0Enzo['viewer']['saved'], true);
    final colls = (await dio.get('/me/collections', options: as(enzoTok))).data['data'] as List;
    expect(colls.single['itemsCount'], 1);
    debugPrint('ÉTAPE 2 suivi, like, favori, collection OK');

    // G1 : Enzo garde UNIQUEMENT le pantalon (on attend la fin de la SnackBar « Ajoutée à… »)
    for (var i = 0; i < 25 && find.byType(SnackBar).evaluate().isNotEmpty; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    await tapInFeed(t, 'feed.mutate.$g0');
    await pumpUntil(t, find.text('Garde une pièce'));
    await tapKey(t, 'keep.$pants', scroll: true);
    final parentIds = {piece['id'], pants, byName('Baskets montantes blanc et gris')};
    for (final fam in ['TOP', 'FOOTWEAR']) {
      await pickGarment(t, catalog.firstWhere((g) => g['family'] == fam && !parentIds.contains(g['id'])));
    }
    await shot(t, '03-fit-builder-mutation');
    await tapKey(t, 'builder.publish');
    await pumpUntil(t, find.byKey(const Key('lineage.code')));
    final g1 = ((await dio.get('/me/outfits', options: as(enzoTok))).data['data'] as List).single as Map;
    expect(g1['parentId'], g0);
    expect(g1['generation'], 1);
    expect(g1['inherited']['garment']['id'], pants);
    expect([for (final i in g1['items'] as List) if (i['isInherited'] == true) i['garment']['id']], [pants]);
    debugPrint('ÉTAPE 3 G1 publiée');

    // B-022 : de retour au fil, G1 apparaît sans « tirer pour rafraîchir »
    await goBack(t);
    await pumpUntil(t, find.byKey(Key('feed.like.${g1['id']}')));
    await shot(t, '04-fil-recharge');
    debugPrint('ÉTAPE 4 fil rechargé après publication');

    // --- Yuki (API réelle) : G2 depuis G1, même pantalon
    final yuki = await register('yuki');
    final g1Ids = {for (final i in g1['items'] as List) i['garment']['id']};
    String other(String fam) => catalog.firstWhere((g) => g['family'] == fam && !g1Ids.contains(g['id']) && !parentIds.contains(g['id']))['id'] as String;
    final yTop = other('TOP'), yShoes = other('FOOTWEAR');
    final g2r = await dio.post('/outfits/${g1['id']}/mutations', data: {
      'items': [item(yTop, 0), item(pants, 1), item(yShoes, 2)], 'inheritedGarmentId': pants,
    }, options: as(yuki['token'] as String));
    expect(g2r.statusCode, 201, reason: '${g2r.data}');
    final g2 = g2r.data['id'] as String;

    // --- Enzo se déconnecte, Luca se reconnecte dans l'app
    await logout(t);
    await tapKey(t, 'welcome.login');
    await typeKey(t, 'login.email', 'luca.$run@test.invalid');
    await typeKey(t, 'login.password', 'mot-de-passe-e2e');
    await tapKey(t, 'login.submit');
    await pumpUntil(t, find.byKey(const Key('nav.3')));
    // 4 notifications non lues : abonnement, like, mutation, et le pantalon passé en G2 chez Yuki
    await pumpUntil(t, find.descendant(of: find.byKey(const Key('nav.badge.3')), matching: find.text('4')));
    await shot(t, '05-badge-alertes');
    await tapKey(t, 'nav.3');
    final mutated = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('notif.outfit_mutated.'));
    await alertRows(t);
    await pumpUntil(t, mutated);
    expect(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('notif.new_follower.')), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('notif.likes_grouped.')), findsOneWidget);
    await shot(t, '06-alertes');
    await t.tap(mutated.first);
    await t.pump(const Duration(milliseconds: 600));
    // Arbre ouvert sur G1 : parent G0, enfant G2, pièce héritée visible
    await pumpUntil(t, find.byKey(const Key('lineage.code')));
    await pumpUntil(t, find.byKey(Key('node.$g0')));
    await pumpUntil(t, find.byKey(Key('node.$g2')));
    final tree = (await dio.get('/outfits/$g0/lineage')).data;
    expect([for (final n in tree['descendants']['nodes'] as List) [n['id'], n['parentId'], n['inheritedGarment']?['id']]], [[g1['id'], g0, pants], [g2, g1['id'], pants]]);
    await shot(t, '07-arbre-g0-g1-g2');
    await tapKey(t, 'dna.poster');
    await pumpUntil(t, find.byKey(const Key('dna.save')));
    await shot(t, '07b-poster');
    await goBack(t);
    debugPrint('ÉTAPE 5 notifications + arbre + poster OK');
    await goBack(t);

    // --- Sprint 4 : l'alerte ouvre la vie du pantalon, le relais s'ouvre avec la pièce déjà gardée
    final survived = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('notif.piece_survival.'));
    await pumpUntil(t, survived);
    expect(find.textContaining('est passée en G2, portée par @${yuki['handle']}'), findsOneWidget);
    await t.tap(survived.first);
    await pumpUntil(t, find.byKey(const Key('piece.relay')));
    expect(find.text('Introduite par @${luca['handle']} en G0'), findsOneWidget);
    expect(find.text('3 générations · 3 stylistes'), findsOneWidget);
    await shot(t, '11-vie-de-la-piece');
    for (final i in [0, 1, 2]) {
      await t.scrollUntilVisible(find.byKey(Key('piece.step.$i')), 200, scrollable: find.descendant(of: find.byKey(const Key('piece.scroll')), matching: find.byType(Scrollable)).first);
    }
    expect(find.text('Portée en dernier par @${yuki['handle']}'), findsOneWidget);
    await shot(t, '12-dernier-porteur');
    await tapKey(t, 'piece.relay');
    await pumpUntil(t, find.byKey(const Key('builder.grid')));
    expect(find.text('Garde une pièce'), findsNothing);
    final g3Ids = {...g1Ids, yTop, yShoes};
    for (final fam in ['TOP', 'FOOTWEAR']) {
      await pickGarment(t, catalog.firstWhere((g) => g['family'] == fam && !g3Ids.contains(g['id']) && !parentIds.contains(g['id'])));
    }
    await shot(t, '13-relais-studio');
    await tapKey(t, 'builder.publish');
    await pumpUntil(t, find.byKey(const Key('lineage.code')));
    final life = (await dio.get('/pieces/${(g2r.data['items'] as List).firstWhere((i) => i['isInherited'] == true)['originItemId']}')).data;
    expect([for (final s in life['steps']['nodes'] as List) s['author']['handle']], [luca['handle'], enzoHandle, yuki['handle'], luca['handle']]);
    debugPrint('ÉTAPE 5b vie de la pièce + relais publié en G3 OK');
    await goBack(t); // l'arbre se ferme ; la page Pièce, relue, montre la reprise
    await pumpUntil(t, find.byKey(const Key('piece.reason')));
    await shot(t, '14-relais-pris');
    await goBack(t);

    // --- Relance de l'application : session, notifications lues et abonnés persistés
    await launch();
    await pumpUntil(t, find.byKey(const Key('nav.3')));
    final lucaTok = (await dio.post('/auth/login', data: {'email': 'luca.$run@test.invalid', 'password': 'mot-de-passe-e2e'})).data['tokens']['accessToken'] as String;
    expect((await dio.get('/notifications/unread-count', options: as(lucaTok))).data['count'], 0, reason: 'TOUT LIRE est gardé par le serveur');
    await tapKey(t, 'nav.2');
    await pumpUntil(t, find.descendant(of: find.byKey(const Key('profile.followers')), matching: find.textContaining('1 abonné'), matchRoot: true));
    expect(find.text('@luca_$run'), findsOneWidget);
    await shot(t, '08-profil-apres-relance');
    debugPrint('ÉTAPE 6 persistance après relance OK');

    await tapKey(t, 'profile.progress');
    final progress = (await dio.get('/me/progress', options: as(lucaTok))).data;
    expect(progress['xp'], greaterThan(0));
    await pumpUntil(t, find.text("${progress['xp']} XP"));
    await shot(t, '09-progression');
    await goBack(t);
    await tapKey(t, 'nav.0');
    await feedTab(t, 'feed.mode.0');
    await tapKey(t, 'feed.drop');
    await pumpUntil(t, find.byKey(const Key('drop.enter')));
    await shot(t, '10-daily-drop');
    debugPrint('ÉTAPE 7 progression et défi du jour OK');
  });
}
