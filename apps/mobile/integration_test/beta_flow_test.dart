// Parcours de la bêta privée, sur la VRAIE API et la VRAIE base (seule la galerie du téléphone est remplacée) :
// ce que les autres parcours ne prouvaient pas ou ne prouvaient qu'à moitié.
//  1. les 200 pièces du catalogue se trouvent toutes par leur nom ; dressing importé, porté, publié, vu par un autre compte ;
//     réponse perdue en plein envoi : une seule tenue ; Daily Drop joué jusqu'au bout, puis relayé par un second compte ;
//     « Devine l'ancêtre » : mauvaise puis bonne réponse, vérifiées sur la lignée ; reconnexion.
//  2. une pièce suit le doigt sur le canvas, à la largeur de l'appareil puis en 360 dp de large.
//  3. écrans principaux avec le texte agrandi à 1,3 : aucun débordement.
// Lancer : flutter test integration_test/beta_flow_test.dart --dart-define=API_BASE_URL=http://10.0.2.2:3000
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/app.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/config.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/features/guess/guess_screen.dart';
import 'package:mutation/features/wardrobe/wardrobe_screen.dart';

import 'helpers.dart';
import 'relay.dart';

const _password = 'mot-de-passe-e2e';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final dio = Dio(BaseOptions(baseUrl: '$kDefaultApiBaseUrl/v1', validateStatus: (_) => true));
  final run = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  Finder key(String k) => find.byKey(Key(k));
  Finder starts(String prefix) => find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith(prefix));
  Options as(String? token) => Options(headers: {if (token != null) 'authorization': 'Bearer $token'});

  Future<Map> get(String path, [String? token]) async {
    final r = await dio.get(path, options: as(token));
    expect(r.statusCode, 200, reason: 'GET $path : ${r.data}');
    return r.data as Map;
  }

  Future<String> signUp(String handle) async {
    final r = await dio.post('/auth/register', data: {'email': '$handle@test.invalid', 'password': _password, 'handle': handle, 'birthDate': '2002-06-01', 'acceptedTermsVersion': '2026-12'});
    expect(r.statusCode, 201, reason: '${r.data}');
    return r.data['tokens']['accessToken'] as String;
  }

  Future<String> tokenOf(String handle) async {
    final r = await dio.post('/auth/login', data: {'email': '$handle@test.invalid', 'password': _password});
    expect(r.statusCode, 200, reason: '${r.data}');
    return r.data['tokens']['accessToken'] as String;
  }

  Set<Object?> idsOf(Map outfit) => {for (final i in outfit['items'] as List) i['garment']['id']};

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 200)); }
    for (var i = 0; i < 100 && PaintingBinding.instance.imageCache.pendingImageCount > 0; i++) { await t.pump(const Duration(milliseconds: 100)); }
  }

  Future<void> capture(WidgetTester t, String name) async {
    await settle(t);
    await shot(t, 'b8-$name');
    debugPrint('ÉCRAN b8-$name');
  }

  Future<void> noSnack(WidgetTester t) async {
    for (var i = 0; i < 40 && find.byType(SnackBar).evaluate().isNotEmpty; i++) { await t.pump(const Duration(milliseconds: 250)); }
  }

  Future<void> login(WidgetTester t, String handle) async {
    await tapKey(t, 'welcome.login');
    await typeKey(t, 'login.email', '$handle@test.invalid');
    await typeKey(t, 'login.password', _password);
    await tapKey(t, 'login.submit');
    await openFeed(t); // les onglets s'affichent avant les tenues
  }

  /// Aucune session ni réglage gardé : sur Android, le stockage sécurisé survit d'un essai à l'autre (sous Linux, non).
  Future<void> freshInstall() async {
    if (Platform.isAndroid) await const FlutterSecureStorage().deleteAll();
  }

  void go(WidgetTester t, String route) => ProviderScope.containerOf(t.element(find.byType(MutationApp))).read(routerProvider).push(route);

  /// Relève toutes les FlutterError de [body], avec l'écran en cours, et les rend à la fin.
  Future<List<String>> watched(WidgetTester t, String Function() where, Future<void> Function() body) async {
    final errors = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (d) {
      final line = '${where()} → ${d.exceptionAsString().split('\n').first}';
      if (errors.contains(line)) return;
      errors.add(line);
      debugPrint('ERREUR FLUTTER : $line\n${d.toString().split('\n').take(40).join('\n')}');
    };
    try {
      await body();
      await t.pumpWidget(const SizedBox());
    } catch (e) {
      debugPrint('ÉCHEC (${where()}) : $e');
      await shot(t, 'b8-99-echec');
      rethrow;
    } finally {
      FlutterError.onError = previous;
    }
    return errors;
  }

  testWidgets('dressing, recherche, réponse perdue, Drop joué et relayé, jeu, reconnexion', timeout: Timeout.none, (t) async {
    phoneOnLinux(t);
    expect((await get('/health'))['db'], 'ok');
    await freshInstall();
    final relay = await Relay.start(kDefaultApiBaseUrl);
    addTearDown(relay.stop);
    final store = TokenStore();
    await store.write('baseUrl', relay.url);
    addTearDown(() => store.write('baseUrl', null));

    final catalog = [for (final g in (await get('/catalog/garments?limit=200'))['data'] as List) g as Map];
    expect({for (final g in catalog) g['id']}, hasLength(200));
    Map piece(String family, Set<Object?> not) => catalog.firstWhere((g) => g['family'] == family && !not.contains(g['id']));
    final photo = (await Dio().get<List<int>>('$kDefaultApiBaseUrl${piece('OUTERWEAR', {})['image']['variants']['large']}', options: Options(responseType: ResponseType.bytes))).data!;
    final nina = 'nina_$run', theo = 'theo_$run';
    await signUp(theo);

    final errors = await watched(t, () => 'parcours', () async {
      await t.pumpWidget(ProviderScope(
        retry: networkRetry,
        overrides: [tokenStoreProvider.overrideWithValue(store), wardrobePickerProvider.overrideWithValue((_) async => Uint8List.fromList(photo))],
        child: const MutationApp(),
      ));
      await tapKey(t, 'welcome.register');
      await typeKey(t, 'register.email', '$nina@test.invalid');
      await typeKey(t, 'register.handle', nina);
      await typeKey(t, 'register.password', _password);
      await typeKey(t, 'register.birth', '2003-04-12');
      await submitText(t, TextInputAction.done);
      for (final k in ['register.universe.workwear', 'register.terms', 'register.submit']) { await tapKey(t, k, scroll: true); }
      await pumpUntil(t, key('feed.mode.1'));

      // ============ Recherche : chacune des 200 pièces, par son nom ============
      await tapKey(t, 'nav.1');
      await pumpUntil(t, key('builder.grid'));
      await tapKey(t, 'builder.search');
      final lost = <String>[];
      for (final g in catalog) {
        await enter(t, key('search.query'), g['name'] as String);
        await t.pump();
        final hit = key('search.garment.${g['id']}');
        // La bonne pièce peut être sous d'autres aux mots voisins.
        for (var i = 0; i < 6 && hit.evaluate().isEmpty && starts('search.garment.').evaluate().isNotEmpty; i++) {
          await t.drag(starts('search.garment.').last, const Offset(0, -200));
          await t.pump();
        }
        if (hit.evaluate().isEmpty) lost.add('${g['name']}');
      }
      expect(lost, isEmpty, reason: 'pièces introuvables par leur nom');
      await enter(t, key('search.query'), 'BLOUSON orange');
      await t.pump();
      expect(find.text('Blouson zippé orange'), findsOneWidget);
      await capture(t, '01-recherche-blouson');
      debugPrint('ÉTAPE 1 les 200 pièces trouvées par leur nom');
      await tapKey(t, 'search.close');

      // ============ Vêtement personnel : importé, porté, publié malgré une réponse perdue, vu par un autre ============
      await tapKey(t, 'nav.2');
      await tapKey(t, 'profile.wardrobe');
      await tapKey(t, 'wardrobe.import');
      await tapKey(t, 'wardrobe.source.gallery');
      await pumpUntil(t, key('crop.frame'));
      await tapKey(t, 'crop.smaller');
      final list = find.byType(Scrollable).first;
      await t.scrollUntilVisible(key('import.name'), 200, scrollable: list);
      await typeKey(t, 'import.name', 'Veste de Nina');
      await submitText(t, TextInputAction.done);
      await tapKey(t, 'import.category', scroll: true);
      await pumpUntil(t, find.text('Veste · couches'));
      await t.tap(find.text('Veste · couches').last);
      await t.pump(const Duration(milliseconds: 500));
      await tapKey(t, 'import.license', scroll: true);
      await tapKey(t, 'import.submit');
      await pumpUntil(t, key('wardrobe.grid'));
      await pumpUntil(t, find.text('Veste de Nina'));
      final ninaToken = await tokenOf(nina), theoToken = await tokenOf(theo);
      final mine = ((await get('/me/wardrobe', ninaToken))['data'] as List).single as Map;
      expect([mine['name'], mine['family']], ['Veste de Nina', 'OUTERWEAR']);
      final photoUrl = '$kDefaultApiBaseUrl${mine['image']['variants']['medium']}';
      Future<Response<List<int>>> photoFor(String? token) => Dio(BaseOptions(validateStatus: (_) => true)).get<List<int>>(photoUrl, options: as(token).copyWith(responseType: ResponseType.bytes));
      expect((await photoFor(ninaToken)).statusCode, 200);
      expect((await photoFor(theoToken)).statusCode, 404, reason: 'une pièce non publiée reste privée');
      await capture(t, '02-dressing-importe');
      await goBack(t);
      await noSnack(t);

      await tapKey(t, 'nav.1');
      await tapTab(t, 'wardrobe');
      await tapKey(t, 'garment.${mine['id']}');
      final top = piece('TOP', {}), bottom = piece('BOTTOM', {}), shoes = piece('FOOTWEAR', {});
      for (final g in [top, bottom, shoes]) { await pickGarment(t, g); }
      await capture(t, '03-studio-piece-importee');
      relay.net = Net.lostReply; // l'API publie, le téléphone n'en sait rien
      await tapKey(t, 'builder.publish');
      await pumpUntil(t, find.byType(SnackBar));
      relay.net = Net.up;
      expect((await get('/me/outfits', ninaToken))['data'], hasLength(1), reason: 'la tenue était bien arrivée');
      expect(key('canvas.${mine['id']}'), findsOneWidget, reason: 'la composition reste à l\'écran');
      await capture(t, '04-reponse-perdue');
      await noSnack(t);
      await tapKey(t, 'builder.publish');
      await pumpUntil(t, key('lineage.code'));
      final g0 = ((await get('/me/outfits', ninaToken))['data'] as List).single as Map;
      expect(idsOf(g0), {mine['id'], top['id'], bottom['id'], shoes['id']});
      final seen = await photoFor(theoToken);
      expect(seen.statusCode, 200, reason: 'publiée, la pièce se voit');
      final image = (await (await ui.instantiateImageCodec(Uint8List.fromList(seen.data!))).getNextFrame()).image;
      expect(image.width, greaterThan(100));
      image.dispose();
      expect((await dio.get('/users/${g0['author']['id']}/wardrobe', options: as(theoToken))).statusCode, 403, reason: 'le dressing reste privé');
      debugPrint('ÉTAPE 2 vêtement importé, publié une seule fois malgré la réponse perdue');
      await noSnack(t);
      await goBack(t);

      // ============ Daily Drop : participation complète, puis relais par un second compte ============
      Future<Map> drop(String token) => get('/daily-drops/current', token);
      final day = await drop(ninaToken);
      expect(day['status'], 'live', reason: 'aucun Drop en cours : relancer après 19 h, heure de Paris');
      final imposed = day['imposedGarment'] as Map;

      Future<Map> play(String handle, String token, Map parent) async {
        await pumpUntil(t, key('builder.grid'));
        expect(key('canvas.${imposed['id']}'), findsOneWidget, reason: 'la pièce imposée est déjà gardée');
        final families = {for (final f in ['TOP', 'BOTTOM', 'FOOTWEAR']) if (f != imposed['family'] && !(f == 'TOP' && imposed['family'] == 'OUTERWEAR')) f};
        for (final f in families) { await pickGarment(t, piece(f, {...idsOf(parent), imposed['id']})); }
        await tapKey(t, 'builder.publish');
        await pumpUntil(t, key('lineage.code'));
        final after = await drop(token);
        final outfit = await get('/outfits/${after['myParticipationOutfitId']}', token);
        expect([outfit['author']['handle'], outfit['parentId'], outfit['generation']], [handle, parent['id'], (parent['generation'] as int) + 1]);
        expect(idsOf(outfit).intersection(idsOf(parent)), {imposed['id']}, reason: 'une mutation garde EXACTEMENT une pièce');
        await goBack(t);
        await pumpUntil(t, key('drop.mine'));
        expect(key('drop.enter'), findsNothing);
        expect(key('drop.relay'), findsNothing, reason: 'une participation par personne');
        await noSnack(t);
        return outfit;
      }

      final root = day['rootOutfit'] as Map;
      await tapKey(t, 'nav.0');
      await feedTab(t, 'feed.mode.0');
      await tapKey(t, 'feed.drop');
      await tapKey(t, 'drop.enter');
      final first = await play(nina, ninaToken, root);
      await capture(t, '05-drop-joue');
      await goBack(t);
      await pumpUntil(t, find.text('Drop · joué ✓'));
      debugPrint('ÉTAPE 3 Daily Drop joué dans l\'application');

      await logout(t);
      await login(t, theo);
      await pumpUntil(t, find.textContaining('Drop · '));
      expect(find.text('Drop · joué ✓'), findsNothing, reason: 'l\'état du compte précédent ne passe pas');
      await feedTab(t, 'feed.mode.0');
      await tapKey(t, 'feed.drop');
      await tapKey(t, 'drop.relay');
      await pumpUntil(t, key('relay.0'));
      // Première proposition : la chaîne de nina sur une base neuve, celle d'un autre parcours sinon.
      final relays = (await get('/daily-drops/${day['id']}/relays', theoToken))['data'] as List;
      final offered = await get('/outfits/${relays.first['outfit']['id']}', theoToken);
      expect(find.descendant(of: key('relay.0'), matching: find.text('@${offered['author']['handle']}')), findsOneWidget);
      await capture(t, '06-drop-relais');
      await tapKey(t, 'relay.0');
      final second = await play(theo, theoToken, offered);
      expect(second['inherited']['fromAuthor']['handle'], offered['author']['handle']);
      expect(second['generation'], greaterThan(1));
      await capture(t, '07-drop-relaye');
      await goBack(t);
      debugPrint('ÉTAPE 4 Drop relayé par un second compte (G${second['generation']})');

      // ============ Devine l'ancêtre : une erreur, puis la bonne réponse ============
      await logout(t);
      await login(t, nina);
      final pager = key('feed.pager');
      final height = t.view.physicalSize.height / t.view.devicePixelRatio;
      for (var i = 0; i < 80 && key('feed.quiz.play').evaluate().isEmpty; i++) {
        await t.fling(pager, Offset(0, -height * 0.4), 2000);
        await settle(t);
      }
      final question = t.widget<GuessTeaser>(key('feed.quiz')).question;
      final lineage = await get('/outfits/${question.outfit.id}/lineage');
      final answer = question.options.indexWhere((o) => o.id == lineage['rootId']);
      expect(answer, isNonNegative, reason: 'l\'origine est l\'une des quatre propositions');
      expect({for (final o in question.options) o.id}, hasLength(4));
      const letters = ['A', 'B', 'C', 'D'];
      for (final (choice, title, name) in [
        ((answer + 1) % 4, 'Non, c\'était la ${letters[answer]}.', '08-jeu-rate'),
        (answer, 'Oui, c\'est la ${letters[answer]}.', '09-jeu-gagne'),
      ]) {
        await tapKey(t, 'feed.quiz.play');
        await pumpUntil(t, find.text('Laquelle est son origine ?'));
        await tapKey(t, 'guess.option.$choice', scroll: true);
        await pumpUntil(t, key('guess.next'));
        await t.drag(find.byType(ListView).first, const Offset(0, 2000));
        await pumpUntil(t, find.text(title));
        await pumpUntil(t, key('guess.path'));
        await capture(t, name);
        await goBack(t);
      }
      debugPrint('ÉTAPE 5 jeu : mauvaise et bonne réponses vérifiées');

      // ============ Après deux reconnexions : tout est encore là ============
      await tapKey(t, 'nav.2');
      await pumpUntil(t, find.text('@$nina'));
      await tapKey(t, 'profile.wardrobe');
      await pumpUntil(t, find.text('Veste de Nina'));
      await goBack(t);
      for (final id in [g0['id'], first['id']]) {
        await t.scrollUntilVisible(key('profile.outfit.$id'), 200, scrollable: find.descendant(of: find.byType(CustomScrollView).last, matching: find.byType(Scrollable)).first);
      }
      await capture(t, '10-profil-retrouve');
      debugPrint('ÉTAPE 6 reconnexion : dressing et tenues retrouvés');
    });
    expect(errors, isEmpty, reason: errors.join('\n'));
  });

  // En 360 dp de large, la page du studio dépasse l'écran : son défilement ne doit pas prendre le geste de la pièce.
  for (final width in [null, 360.0]) {
    testWidgets('studio : la pièce suit le doigt (${width == null ? 'largeur de l\'appareil' : '${width.round()} dp'})', timeout: Timeout.none, (t) async {
      phoneOnLinux(t);
      if (width != null) {
        // Seule la densité change : l'écran de 1080 × 2340 devient 360 × 780 dp, sur l'émulateur comme sous Linux.
        final before = t.view.devicePixelRatio, padding = t.view.padding;
        final dpr = t.view.physicalSize.width / width;
        t.view.devicePixelRatio = dpr;
        t.view.padding = t.view.viewPadding = FakeViewPadding(top: padding.top * dpr / before, bottom: padding.bottom * dpr / before);
        addTearDown(t.view.reset);
      }
      await freshInstall();
      final name = width == null ? '11-glisser' : '12-glisser-360';
      final handle = 'ugo${width == null ? '' : '360'}_$run';
      await signUp(handle);
      final catalog = [for (final g in (await get('/catalog/garments?limit=200'))['data'] as List) g as Map];
      final errors = await watched(t, () => name, () async {
        await t.pumpWidget(ProviderScope(retry: networkRetry, overrides: [tokenStoreProvider.overrideWithValue(TokenStore())], child: const MutationApp()));
        await login(t, handle);
        await tapKey(t, 'nav.1');
        await pumpUntil(t, starts('garment.'));
        final look = [for (final f in ['TOP', 'BOTTOM', 'FOOTWEAR']) catalog.firstWhere((g) => g['family'] == f)];
        for (final g in look) { await pickGarment(t, g); }
        await settle(t);
        debugPrint('FORMAT ${t.view.physicalSize / t.view.devicePixelRatio}');
        final moving = key("canvas.${look.first['id']}"), still = key("canvas.${look.last['id']}");
        // Par rapport aux chaussures, immobiles : un défilement de la page déplace les deux et ne compte pas.
        Offset place() => t.getCenter(moving) - t.getCenter(still);
        final start = place();
        Future<Offset> drag(Offset by) async {
          final from = place();
          final finger = await t.startGesture(t.getCenter(moving));
          for (var i = 0; i < 16; i++) {
            await finger.moveBy(by / 16);
            await t.pump(const Duration(milliseconds: 16));
          }
          await finger.up();
          await t.pump(const Duration(milliseconds: 300));
          return place() - from;
        }

        final down = await drag(const Offset(0, 80));
        debugPrint('GLISSER vertical de 80 dp : pièce déplacée de ${down.dy.toStringAsFixed(1)} dp');
        await capture(t, name);
        expect(down.dy, inInclusiveRange(40, 81), reason: 'glisser de 80 dp vers le bas');
        expect(down.dx.abs(), lessThan(2));
        final side = await drag(const Offset(60, 0));
        debugPrint('GLISSER horizontal de 60 dp : pièce déplacée de ${side.dx.toStringAsFixed(1)} dp');
        expect(side.dx, inInclusiveRange(25, 61), reason: 'glisser de 60 dp vers la droite');
        for (var i = 0; i < 2; i++) { await tapKey(t, 'builder.undo'); }
        await t.pump(const Duration(milliseconds: 300));
        expect((place() - start).distance, lessThan(1), reason: 'deux annulations rendent la place de départ');
      });
      expect(errors, isEmpty, reason: errors.join('\n'));
    });
  }

  testWidgets('écrans principaux, texte agrandi à 1,3 : aucun débordement', timeout: Timeout.none, (t) async {
    phoneOnLinux(t);
    await freshInstall();
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final lea = 'lea_$run';
    final token = await signUp(lea), other = await signUp('max_$run');
    final catalog = [for (final g in (await get('/catalog/garments?limit=200'))['data'] as List) g as Map];
    List<Map> look(int i, Map? kept) => [
      for (final (z, g) in [catalog.where((g) => g['family'] == 'TOP').elementAt(i), kept ?? catalog.firstWhere((g) => g['family'] == 'BOTTOM'), catalog.where((g) => g['family'] == 'FOOTWEAR').elementAt(i)].indexed)
        {'garmentId': g['id'], 'transform': {'x': 0.5, 'y': 0.2 + 0.3 * z, 'scale': 1.0, 'rotation': 0, 'z': z}},
    ];
    final g0 = await dio.post('/outfits', data: {'items': look(0, null), 'caption': 'Une légende assez longue pour passer sur deux lignes'}, options: as(token));
    expect(g0.statusCode, 201, reason: '${g0.data}');
    final kept = (look(0, null)[1])['garmentId'];
    final g1 = await dio.post('/outfits/${g0.data['id']}/mutations', data: {'items': look(1, null), 'inheritedGarmentId': kept}, options: as(other));
    expect(g1.statusCode, 201, reason: '${g1.data}');
    final piece = (g1.data['items'] as List).firstWhere((i) => i['isInherited'] == true)['originItemId'];
    final otherId = g1.data['author']['id'];

    var screen = 'démarrage';
    final cut = <String>{};
    final errors = await watched(t, () => screen, () async {
      Future<void> see(String name) async {
        screen = name;
        await capture(t, name);
        // Information, pas un échec : textes écourtés par « … », à relire sur la capture.
        for (final e in find.byType(RichText).evaluate()) {
          final r = e.renderObject;
          if (r is RenderParagraph && r.hasSize && r.didExceedMaxLines) cut.add('$name : ${r.text.toPlainText()}');
        }
      }

      Future<void> visit(String route, Finder ready, String name) async {
        screen = 'avant $name';
        go(t, route);
        await pumpUntil(t, ready);
        await see(name);
        await t.binding.handlePopRoute();
        await t.pump(const Duration(milliseconds: 600));
      }

      await t.pumpWidget(ProviderScope(retry: networkRetry, overrides: [tokenStoreProvider.overrideWithValue(TokenStore())], child: const MutationApp()));
      await pumpUntil(t, key('welcome.login'));
      await see('20-texte-bienvenue');
      await visit('/register', key('register.email'), '21-texte-inscription');
      await visit('/forgot', key('forgot.send'), '22-texte-mot-de-passe-oublie');
      await login(t, lea);
      await see('23-texte-fil');
      await tapKey(t, 'nav.1');
      await pumpUntil(t, starts('garment.'));
      await see('24-texte-studio-vide');
      for (final f in ['TOP', 'BOTTOM', 'FOOTWEAR']) { await pickGarment(t, catalog.firstWhere((g) => g['family'] == f)); }
      await tapKey(t, 'canvas.$kept');
      await pumpUntil(t, key('builder.toolbar'));
      await see('25-texte-studio-piece');
      expect(key('builder.publish').hitTestable(), findsOneWidget, reason: 'PUBLIER reste touchable');
      await tapKey(t, 'builder.tab.catalog'); // la recherche appartient au catalogue
      await tapKey(t, 'builder.search');
      await see('26-texte-recherche');
      await tapKey(t, 'search.close');
      await tapKey(t, 'nav.3');
      await pumpUntil(t, starts('changes.'));
      await see('27-texte-alertes');
      await t.tap(starts('changes.'));
      await see('27b-texte-ce-qui-a-change');
      await tapKey(t, 'nav.2');
      await pumpUntil(t, key('profile.handle'));
      await see('28-texte-profil');
      await tapKey(t, 'profile.settings');
      await pumpUntil(t, key('settings.delete'));
      await see('29-texte-reglages');
      await t.binding.handlePopRoute();
      await t.pump(const Duration(milliseconds: 500));
      await visit('/drop', key('drop.chain'), '30-texte-drop');
      await visit('/guess', key('guess.title'), '31-texte-jeu');
      await visit('/lineage/${g0.data['id']}', key('lineage.code'), '32-texte-arbre');
      await visit('/mutate/${g1.data['id']}', find.text('Garde une pièce'), '33-texte-garder');
      await visit('/piece/$piece', key('piece.name'), '34-texte-piece');
      await visit('/piece/$piece/poster', key('poster.stats'), '35-texte-affiche');
      await visit('/wardrobe', key('wardrobe.empty'), '36-texte-dressing');
      await visit('/progress', find.text('Missions'), '37-texte-progression');
      await visit('/user/$otherId', key('user.follow'), '38-texte-profil-autre');
      await visit('/account/delete', key('delete.confirm'), '39-texte-suppression');
    });
    for (final c in cut) { debugPrint('TEXTE ÉCOURTÉ $c'); }
    expect(errors, isEmpty, reason: '${errors.length} défaut(s) avec le texte à 1,3 :\n${errors.join('\n')}');
  });
}
