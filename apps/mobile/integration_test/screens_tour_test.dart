// Tournée de TOUS les écrans sur la VRAIE API et la VRAIE base (aucun mock, sauf la galerie du téléphone) :
// une capture par écran, et le relevé de toutes les FlutterError (débordements, exceptions) avec l'écran concerné.
// Le test échoue à la fin s'il y a eu une seule erreur Flutter ; toutes les captures sont prises avant.
//
// Lancer : flutter test integration_test/screens_tour_test.dart --dart-define=API_BASE_URL=http://10.0.2.2:3000
// Options : SHOTS_DIR=<dossier> ou SHOTS_ON_RUNNER=true (voir helpers.dart), SHOTS_SCALE=1.0 (défaut 0.5),
//           SCREEN_FORMAT=a56 (défaut) | petit (360 × 640 dp) | grandtexte (A56, texte × 1,3)
//             | appareil (rien de simulé sauf le clavier : taille, densité, police et barres réelles),
//           SHOTS_PREFIX=<préfixe des fichiers>.
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/app.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/config.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/features/wardrobe/wardrobe_screen.dart';

import 'helpers.dart';

const _format = String.fromEnvironment('SCREEN_FORMAT', defaultValue: 'a56');
const _scale = String.fromEnvironment('SHOTS_SCALE', defaultValue: '0.5');
const _password = 'mot-de-passe-e2e';

typedef _Format = ({Size size, double dpr, double top, double bottom, double text});

/// Formats simulés ; barres système en dp (barre d'état, barre de navigation à trois boutons de 48 dp).
const _formats = <String, _Format>{
  'a56': (size: Size(1080 / 2.625, 2340 / 2.625), dpr: 2.625, top: 34, bottom: 48, text: 1),
  'petit': (size: Size(360, 640), dpr: 2, top: 24, bottom: 48, text: 1),
  'grandtexte': (size: Size(1080 / 2.625, 2340 / 2.625), dpr: 2.625, top: 34, bottom: 48, text: 1.3),
};

/// null = appareil réel.
final _Format? _spec = _formats[_format];

void _keyboard(WidgetTester t, bool open) {
  final v = t.view;
  final dpr = v.devicePixelRatio;
  if (open) {
    // Le contenu reçoit un viewInset en bas ; la barre de navigation passe dessous.
    v.viewInsets = FakeViewPadding(bottom: 290 * dpr);
    v.padding = FakeViewPadding(top: v.viewPadding.top);
  } else {
    v.resetViewInsets();
    _spec == null ? v.resetPadding() : v.padding = FakeViewPadding(top: _spec!.top * dpr, bottom: _spec!.bottom * dpr);
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final dio = Dio(BaseOptions(baseUrl: '$kDefaultApiBaseUrl/v1', validateStatus: (_) => true));
  final run = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  Options as(String token) => Options(headers: {'authorization': 'Bearer $token'});

  testWidgets('tournée de tous les écrans ($_format)', timeout: Timeout.none, (t) async {
    expect((await dio.get('/health')).data['db'], 'ok', reason: 'API $kDefaultApiBaseUrl injoignable');

    if (_format != 'appareil') {
      final spec = _spec!; // SCREEN_FORMAT inconnu : échec immédiat
      t.view.physicalSize = spec.size * spec.dpr;
      t.view.devicePixelRatio = spec.dpr;
      t.view.viewPadding = FakeViewPadding(top: spec.top * spec.dpr, bottom: spec.bottom * spec.dpr);
      t.platformDispatcher.textScaleFactorTestValue = spec.text;
    }
    final screenH = t.view.physicalSize.height / t.view.devicePixelRatio;
    _keyboard(t, false);
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);

    // --- Relevé des erreurs Flutter : « après <dernière capture> » situe l'écran en cours.
    var screen = 'démarrage';
    final errors = <String>[];
    final details = StringBuffer();
    WidgetController.hitTestWarningShouldBeFatal = true; // un tap dans le vide est une erreur
    addTearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);
    final previous = FlutterError.onError;
    /// Défaut constaté sans FlutterError : la tournée continue, le test échouera à la fin.
    void problem(String message) {
      errors.add('$screen → $message');
      details.writeln('##### $screen → $message\n');
      debugPrint('ANOMALIE : $screen → $message');
    }

    FlutterError.onError = (d) {
      final line = '$screen → ${d.exceptionAsString().split('\n').first}';
      if (errors.contains(line)) return;
      errors.add(line);
      details.writeln('##### $line\n${d.toString()}\n');
      debugPrint('ERREUR FLUTTER : $line');
    };

    /// Attend la fin des chargements (indicateurs indéterminés et images réseau), puis capture.
    Future<void> capture(String name, {bool settle = true}) async {
      screen = 'avant $name';
      await t.pump(const Duration(milliseconds: 700));
      if (settle) {
        final busy = find.byWidgetPredicate((w) => w is ProgressIndicator && w.value == null);
        final end = DateTime.now().add(const Duration(seconds: 45));
        while (busy.evaluate().isNotEmpty || PaintingBinding.instance.imageCache.pendingImageCount > 0) {
          if (DateTime.now().isAfter(end)) throw TestFailure('$name : toujours en chargement après 45 s');
          await t.pump(const Duration(milliseconds: 100));
        }
        await t.pump(const Duration(milliseconds: 250));
      }
      screen = name;
      await shot(t, name, pixelRatio: double.parse(_scale));
      debugPrint('ÉCRAN $name');
    }

    Future<void> tap(Finder f) async {
      await pumpUntil(t, f);
      await t.tap(f.first);
      await t.pump(const Duration(milliseconds: 400));
    }

    Future<void> noSnack() async {
      for (var i = 0; i < 40 && find.byType(SnackBar).evaluate().isNotEmpty; i++) {
        await t.pump(const Duration(milliseconds: 250));
      }
    }

    /// Ferme une feuille ou une boîte de dialogue (équivalent du bouton retour d'Android).
    Future<void> closeSheet() async {
      await t.binding.handlePopRoute();
      await t.pump(const Duration(milliseconds: 500));
    }

    Future<void> open(String route) async {
      GoRouter.of(t.element(find.byType(Scaffold).last)).push(route);
      await t.pump(const Duration(milliseconds: 600));
    }

    // --- API : catalogue et second compte, qui agira sur les tenues de la testeuse.
    final catalog = [
      for (final g in (await dio.get('/catalog/garments', queryParameters: {'limit': 200})).data['data'] as List) g as Map,
    ];
    expect(catalog, isNotEmpty);
    Map firstOf(String fam, [Set<Object?> exclude = const {}]) =>
        catalog.firstWhere((g) => g['family'] == fam && !exclude.contains(g['id']));
    final tokens = <String, String>{}; // pseudo → jeton d'accès
    Future<Map> login(String who) async {
      final r = await dio.post('/auth/login', data: {'email': '$who@test.invalid', 'password': _password});
      expect(r.statusCode, 200, reason: '${r.data}');
      tokens[who] = r.data['tokens']['accessToken'] as String;
      return r.data as Map;
    }

    /// Requête au nom de [who] ; un jeton expiré (tournée lente sur émulateur) est renouvelé une fois.
    Future<Map> call(String method, String path, String who, [Object? data]) async {
      Future<Response<dynamic>> send() => dio.request(path, data: data, options: as(tokens[who]!).copyWith(method: method));
      var r = await send();
      if (r.statusCode == 401) {
        await login(who);
        r = await send();
      }
      expect(r.statusCode, inInclusiveRange(200, 299), reason: '$method $path : ${r.data}');
      return r.data is Map ? r.data as Map : const {};
    }

    /// Mutation valide de [parent] qui garde [kept] et remplace le reste par des pièces du catalogue.
    Map mutation(Map parent, Map kept) {
      final used = {for (final i in parent['items'] as List) i['garment']['id']};
      final fam = kept['family'];
      final ids = [
        kept['id'],
        if (fam != 'TOP' && fam != 'OUTERWEAR') firstOf('TOP', used)['id'],
        if (fam != 'BOTTOM') firstOf('BOTTOM', used)['id'],
        if (fam != 'FOOTWEAR') firstOf('FOOTWEAR', used)['id'],
      ];
      return {
        'inheritedGarmentId': kept['id'],
        'items': [
          for (final (i, id) in ids.indexed)
            {
              'garmentId': id,
              'transform': {'x': 0.5, 'y': 0.25 + 0.25 * i, 'scale': 1.0, 'rotation': 0, 'z': i},
            },
        ],
      };
    }

    List<Map> mains(Map outfit) => [
      for (final i in outfit['items'] as List)
        if (i['role'] == 'principal') i['garment'] as Map,
    ];
    final noxHandle = 'nox_$run';
    final registered = await dio.post(
      '/auth/register',
      data: {
        'email': '$noxHandle@test.invalid',
        'password': _password,
        'handle': noxHandle,
        'birthDate': '2002-06-01',
        'acceptedTermsVersion': '2026-12',
      },
    );
    expect(registered.statusCode, 201, reason: '${registered.data}');
    final nox = noxHandle;
    tokens[nox] = registered.data['tokens']['accessToken'] as String;
    final noxId = registered.data['me']['user']['id'] as String;

    // Photo servie par la « galerie » : une vraie image du catalogue.
    final photo = (await Dio().get<List<int>>(
      '$kDefaultApiBaseUrl${firstOf('OUTERWEAR')['image']['variants']['large']}',
      options: Options(responseType: ResponseType.bytes),
    )).data!;

    /// Fait défiler la liste visible jusqu'à [key] (listes paresseuses : hors écran, l'élément n'existe pas), puis touche.
    Future<void> scrollTo(String key) => t.scrollUntilVisible(find.byKey(Key(key)), 200, scrollable: find.byType(Scrollable).first);
    /// Attend [f] ; sur un petit écran, l'élément peut être plus bas dans l'écran courant.
    Future<void> reveal(Finder f) async {
      final end = DateTime.now().add(const Duration(seconds: 30));
      while (f.evaluate().isEmpty) {
        if (DateTime.now().isAfter(end)) throw TestFailure('Introuvable même en défilant : $f');
        await t.drag(find.byType(CustomScrollView).last, const Offset(0, -120));
        await t.pump(const Duration(milliseconds: 300));
      }
    }

    Future<void> tapScrolled(String key) async {
      await scrollTo(key);
      await tapKey(t, key);
    }

    try {
      // ============ 1. Sans compte ============
      final store = TokenStore();
      Future<void> launch() => t.pumpWidget(KeyedSubtree(
        key: UniqueKey(),
        child: ProviderScope(retry: networkRetry, 
          overrides: [
            tokenStoreProvider.overrideWithValue(store),
            wardrobePickerProvider.overrideWithValue((_) async => Uint8List.fromList(photo)),
          ],
          child: const MutationApp(),
        ),
      ));
      await launch();
      await pumpUntil(t, find.byKey(const Key('welcome.register')));
      await capture('01-bienvenue');
      await tapKey(t, 'welcome.server');
      await capture('02-bienvenue-serveur');
      await closeSheet();

      await tapKey(t, 'welcome.login');
      await capture('03-connexion-vide');
      await typeKey(t, 'login.email', 'personne.$run@test.invalid');
      await typeKey(t, 'login.password', 'mauvais-mot-de-passe');
      await tapKey(t, 'login.submit');
      await pumpUntil(t, find.text('E-mail ou mot de passe incorrect.'));
      await capture('04-connexion-erreur');
      await goBack(t);

      await tapKey(t, 'welcome.explore');
      await pumpUntil(t, find.byKey(const Key('home.title')));
      await capture('04b-accueil-invite');
      await t.drag(find.byKey(const Key('home.list')), Offset(0, -screenH * 0.7));
      await capture('04c-accueil-suite');
      await feedTab(t, 'feed.mode.0');
      await pumpUntil(t, find.byKey(const Key('feed.grid')));
      await capture('04d-fil-grille');
      await openFeed(t);

      /// Clé de la tenue affichée par le fil.
      String current() {
        final f = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('feed.mutate.'));
        return (f.evaluate().last.widget.key as ValueKey<String>).value.substring('feed.mutate.'.length);
      }

      Future<void> nextOutfit() async {
        await t.fling(find.byKey(const Key('feed.pager')), Offset(0, -screenH * 0.4), 2000);
        await t.pump(const Duration(milliseconds: 900));
        // Émulateur lent : attendre que la page soit posée, sinon deux tenues sont à l'écran.
        final pages = t.widget<PageView>(find.byKey(const Key('feed.pager'))).controller!;
        for (var i = 0; i < 50 && (pages.page! - pages.page!.round()).abs() > 0.001; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        await t.pump(const Duration(milliseconds: 300));
      }

      final demoTag = find.text('Démo');
      final mutable = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('feed.mutate.'));
      // Ni la carte du jeu, ni une carte « en attente de relais » (discovery_flow_test.dart les montre).
      Future<void> reachDemo() async {
        for (var i = 0; i < 80 && (demoTag.evaluate().isEmpty || mutable.evaluate().isEmpty); i++) {
          await nextOutfit();
        }
        expect(demoTag, findsOneWidget, reason: 'aucune tenue de démonstration dans le fil (seed manquant ?)');
      }

      await reachDemo();
      expect(find.byKey(const Key('feed.mode.1')), findsNothing, reason: 'ABONNEMENTS est réservé aux comptes');
      await capture('05-fil-invite');

      // D-022 : le compte est demandé au moment de muter.
      final wanted = current();
      await tap(find.byKey(Key('feed.mutate.$wanted')));
      await capture('06-inscription-vide');
      await tapScrolled('register.submit');
      await t.drag(find.byType(ListView).last, const Offset(0, 2000));
      await t.pump(const Duration(seconds: 1));
      if (find.text('E-mail invalide').evaluate().isEmpty) {
        problem('inscription vide envoyée sans signaler les champs : hors écran, ils ne sont plus validés');
      }
      await capture('07-inscription-erreurs');
      final handle = 'vega_$run';
      await tap(find.byKey(const Key('register.email')));
      _keyboard(t, true);
      await typeKey(t, 'register.email', '$handle@test.invalid');
      await capture('08-inscription-clavier');
      _keyboard(t, false);
      await closeSheet(); // retour Android : la saisie n'est pas perdue sans confirmation
      await pumpUntil(t, find.byKey(const Key('register.stay')));
      await capture('09-inscription-abandon');
      await tapKey(t, 'register.stay');
      await typeKey(t, 'register.handle', handle);
      await typeKey(t, 'register.password', _password);
      await typeKey(t, 'register.birth', '2003-04-12');
      await submitText(t, TextInputAction.done);
      for (final u in ['workwear', 'archive', 'y2k']) {
        await tapScrolled('register.universe.$u');
      }
      await tapScrolled('register.terms');
      await capture('10-inscription-remplie');
      await tapScrolled('register.submit');
      // L'intention de l'invité est gardée : la mutation demandée s'ouvre par-dessus le fil.
      await pumpUntil(t, find.text('Garde une pièce'));
      await capture('11-inscription-vers-mutation');
      await goBack(t);
      await feedTab(t, 'feed.mode.1');
      final vega = handle;
      final session = await login(vega);
      final vegaId = session['me']['user']['id'] as String;

      // ============ 2. Compte neuf : états vides ============
      await feedTab(t, 'feed.mode.1');
      await pumpUntil(t, find.text('Abonne-toi à des stylistes pour remplir ce fil.'));
      await capture('12-fil-abonnements-vide');
      await tapKey(t, 'nav.3');
      await pumpUntil(t, find.textContaining('Rien pour l\'instant.'));
      await capture('13-alertes-vides');
      await tapKey(t, 'nav.2');
      await pumpUntil(t, find.byKey(const Key('profile.handle')));
      await capture('14-profil-vide');
      await reveal(find.textContaining('Pas encore de tenue.'));
      await tapKey(t, 'profile.saves');
      await pumpUntil(t, find.textContaining('Touche Favori'));
      await capture('15-favoris-vides');
      await goBack(t);
      await tapKey(t, 'profile.collections');
      await pumpUntil(t, find.textContaining('Aucune collection.'));
      await capture('16-mes-collections-vides');
      await goBack(t);
      await tapKey(t, 'profile.settings');
      await pumpUntil(t, find.byKey(const Key('profile.private')));
      await pumpUntil(t, find.byWidgetPredicate((w) => w is SwitchListTile && w.key == const Key('settings.pieceSurvival') && w.value));
      await capture('17-reglages');
      for (final on in [false, true]) {
        await tapKey(t, 'settings.pieceSurvival');
        await pumpUntil(t, find.byWidgetPredicate((w) => w is SwitchListTile && w.key == const Key('settings.pieceSurvival') && w.value == on));
        expect((await call('GET', '/me/settings', vega))['notifications']['pieceSurvival'], on);
      }
      await tapKey(t, 'profile.blocked');
      await pumpUntil(t, find.textContaining('bloqué personne'));
      await capture('18-comptes-bloques-vide');
      await goBack(t);
      await tapKey(t, 'profile.wardrobe');
      await pumpUntil(t, find.byKey(const Key('wardrobe.empty')));
      await capture('19-dressing-vide');

      // ============ 3. Dressing : source, recadrage, erreurs, import réel ============
      Future<void> startImport() async {
        await noSnack(); // elle recouvre le bouton d'import pendant 4 s
        await tapKey(t, 'wardrobe.import');
        await pumpUntil(t, find.byKey(const Key('wardrobe.source.gallery')));
      }

      await startImport();
      await capture('20-dressing-source');
      await tapKey(t, 'wardrobe.source.gallery');
      await pumpUntil(t, find.byKey(const Key('crop.frame')));
      await tapKey(t, 'crop.smaller');
      await tapKey(t, 'crop.smaller');
      await capture('21-import-recadrage');
      await tapKey(t, 'import.submit');
      await scrollTo('import.licenseError');
      await capture('22-import-erreurs');
      await t.drag(find.byType(ListView).last, const Offset(0, 2000));
      await tapKey(t, 'crop.reset');
      Future<void> fillImport(String name, String category) async {
        await scrollTo('import.name');
        await typeKey(t, 'import.name', name);
        await submitText(t, TextInputAction.done);
        await tapScrolled('import.category');
        await tap(find.text(category).last);
        await tapScrolled('import.license');
        await tapKey(t, 'import.submit');
        await pumpUntil(t, find.byKey(const Key('wardrobe.grid')));
        await pumpUntil(t, find.text(name));
      }

      await fillImport('Veste de famille', 'Veste · couches');
      await startImport();
      await tapKey(t, 'wardrobe.source.gallery');
      await pumpUntil(t, find.byKey(const Key('crop.frame')));
      await fillImport('Manteau retouché par ma grand-mère', 'Manteau · couches');
      await noSnack();
      await capture('23-dressing-rempli');
      expect((await call('GET', '/me/wardrobe', vega))['data'], hasLength(2));
      await goBack(t);
      await tapKey(t, 'profile.progress');
      await capture('24-progression-debut');
      await goBack(t);

      // ============ 4. Fil connecté et actions ============
      await tapKey(t, 'nav.0');
      await feedTab(t, 'feed.home');
      await pumpUntil(t, find.byKey(const Key('home.title')));
      await capture('24b-accueil');
      await feedTab(t, 'feed.mode.0');
      await pumpUntil(t, find.byKey(const Key('feed.grid')));
      await capture('24c-fil-grille');
      await openFeed(t);
      final seen = <String>{};
      for (var i = 1; i <= 5; i++) {
        await reachDemo();
        expect(seen.add(current()), isTrue, reason: 'le fil n\'a pas avancé');
        await capture('25${'abcde'[i - 1]}-fil-connecte');
        if (i < 5) await nextOutfit();
      }
      await reachDemo();
      final target = current();
      final demo = await call('GET', '/outfits/$target', vega);
      await tap(find.byKey(Key('feed.like.$target')));
      await tap(find.byKey(Key('feed.save.$target')));
      await capture('26-fil-aimee-gardee');
      final marked = await call('GET', '/outfits/$target', vega);
      expect([marked['viewer']['liked'], marked['viewer']['saved']], [true, true]);

      Future<void> action(String key) async {
        await tap(find.byKey(Key('feed.more.$target')));
        await tapKey(t, 'action.$key');
      }

      await tap(find.byKey(Key('feed.more.$target')));
      await pumpUntil(t, find.byKey(const Key('action.block')));
      await capture('27-feuille-actions');
      await closeSheet();
      await action('react');
      await pumpUntil(t, find.byKey(const Key('react.send')));
      final tags = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key as ValueKey<String>).value.startsWith('react.') &&
            (w.key as ValueKey<String>).value != 'react.send',
      );
      await tap(tags.at(0));
      await tap(tags.at(1));
      await capture('28-reactions');
      if (find.byKey(const Key('react.send')).hitTestable().evaluate().isEmpty) {
        problem('ENVOYER est hors de l\'écran : réaction impossible');
        await closeSheet();
      } else {
        await tapKey(t, 'react.send');
        await pumpUntil(t, find.text('Réaction envoyée'));
      }
      await noSnack();
      await action('collection');
      await pumpUntil(t, find.byKey(const Key('collection.new')));
      await capture('29-collections-vides');
      _keyboard(t, true);
      await typeKey(t, 'collection.new', 'Inspirations cargo');
      await capture('30-collections-clavier');
      _keyboard(t, false);
      await tapKey(t, 'collection.create');
      await noSnack();
      await action('collection');
      await pumpUntil(t, find.text('Inspirations cargo · 1'));
      await capture('31-collections-remplies');
      await closeSheet();
      await action('report');
      await capture('32-signaler');
      await closeSheet();
      await action('block');
      await capture('33-bloquer-confirmation');
      await closeSheet();
      await noSnack();
      await tap(find.byKey(Key('feed.author.$target')));
      await pumpUntil(t, find.byKey(const Key('user.follow')));
      await capture('34-profil-autre');
      await tapKey(t, 'user.follow');
      await pumpUntil(t, find.text('Abonné·e'));
      await capture('35-profil-autre-suivi');
      await goBack(t);

      // ============ 5. Fit Builder ============
      await tapKey(t, 'nav.1');
      final top = firstOf('TOP'), bottom = firstOf('BOTTOM'), shoes = firstOf('FOOTWEAR');
      await pumpUntil(t, find.byKey(Key("garment.${top['id']}")));
      await capture('36-builder-vide');
      await pickGarment(t, top);
      await noSnack();
      await capture('37-builder-regles-non-remplies');
      await pickGarment(t, bottom);
      await pickGarment(t, shoes);
      await t.pump(const Duration(milliseconds: 500));
      // une tenue complète est publiable
      await pumpUntil(t, find.byKey(const Key('builder.publish')));
      await tapKey(t, "canvas.${shoes['id']}");
      await pumpUntil(t, find.byKey(const Key('builder.toolbar')));
      await tap(find.byKey(const Key('tool.bigger')));
      await capture('38-builder-piece-selectionnee');
      await tap(find.byKey(const Key('tool.close')));
      await capture('39-builder-composition-complete');
      await tapKey(t, 'builder.fold');
      await capture('39b-builder-panneau-replie');
      await tapKey(t, 'builder.fold');
      await tapTab(t, 'wardrobe');
      await capture('40-builder-dressing');
      await tapTab(t, 'top');
      await tapKey(t, 'builder.search');
      await pumpUntil(t, find.byKey(const Key('search.query')));
      final found = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('search.garment.'));
      await capture('41-recherche-ouverte');
      _keyboard(t, true);
      await typeKey(t, 'search.query', 'jean');
      await capture('42-recherche-resultats');
      await typeKey(t, 'search.query', '');
      await tapKey(t, 'search.filter.color');
      await capture('43-recherche-filtre-couleur');
      await tapKey(t, 'search.color.noir');
      expect(found, findsWidgets);
      await capture('44-recherche-filtre-noir');
      await tapKey(t, 'search.color.noir');
      await tapKey(t, 'search.filter.universe');
      await capture('45-recherche-filtre-univers');
      await tap(find.byKey(const Key('search.query'))); // le filtre a pris le focus
      await typeKey(t, 'search.query', 'zzzz');
      await t.pump(const Duration(milliseconds: 300));
      expect(found, findsNothing);
      await capture('46-recherche-sans-resultat');
      _keyboard(t, false);
      await tapKey(t, 'search.close');
      _keyboard(t, true);
      await typeKey(t, 'builder.caption', 'Sortie de studio, tout en matières brutes');
      await capture('47-builder-legende-clavier');
      await submitText(t, TextInputAction.done);
      _keyboard(t, false);
      await t.pump(const Duration(seconds: 3)); // sauvegarde automatique du brouillon
      await tapKey(t, 'builder.drafts');
      await pumpUntil(
        t,
        find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('draft.')),
      );
      await capture('48-brouillons');
      await closeSheet();
      await tapKey(t, 'builder.publish');
      await pumpUntil(t, find.byKey(const Key('lineage.code')));
      await capture('49-tenue-publiee');
      await noSnack();
      await capture('50-arbre-racine-seule');
      final root = ((await call('GET', '/me/outfits', vega))['data'] as List).single as Map;
      expect(root['caption'], 'Sortie de studio, tout en matières brutes');
      await goBack(t);

      // ============ 6. Mutation d'une tenue de démonstration ============
      await open('/mutate/$target');
      await pumpUntil(t, find.text('Garde une pièce'));
      await capture('51-mutation-etape-1');
      final kept = mains(demo).first;
      await tapKey(t, "keep.${kept['id']}", scroll: true);
      await pumpUntil(t, find.byKey(const Key('builder.grid')));
      await capture('52-mutation-etape-2');
      final plan = mutation(demo, kept);
      for (final item in (plan['items'] as List).skip(1)) {
        await pickGarment(t, catalog.firstWhere((g) => g['id'] == item['garmentId']));
      }
      await capture('53-mutation-prete');
      _keyboard(t, true);
      await tap(find.byKey(const Key('builder.caption')));
      await capture('54-mutation-legende-clavier');
      await submitText(t, TextInputAction.done);
      _keyboard(t, false);
      await tapKey(t, 'builder.publish');
      await pumpUntil(t, find.byKey(const Key('lineage.code')));
      await noSnack();
      await capture('55-arbre-apres-mutation');
      final child = ((await call('GET', '/me/outfits', vega))['data'] as List).firstWhere((o) => o['parentId'] == target) as Map;
      expect(child['inherited']['garment']['id'], kept['id']);
      await goBack(t);

      // ============ 7. Grande lignée de démonstration ============
      final feed = [
        for (final f in (await dio.get('/feed', queryParameters: {'limit': 50})).data['data'] as List) f['outfit'] as Map,
      ];
      final codes = {
        for (final o in feed)
          if (o['isDemo'] == true) o['lineageCode']: o['id'] as String,
      };
      Map big = const {};
      for (final id in codes.values) {
        final l = (await dio.get('/outfits/$id/lineage', queryParameters: {'depth': 12, 'limit': 30})).data as Map;
        if (big.isEmpty || (l['stats']['descendants'] as int) > (big['stats']['descendants'] as int)) big = l;
      }
      expect(big['stats']['descendants'], greaterThan(5), reason: 'grande lignée de démonstration absente');
      // Depuis la racine : le fil peut ne montrer que le bout de la lignée (« en attente de relais »), sans descendant.
      big = (await dio.get('/outfits/${big['rootId']}/lineage', queryParameters: {'depth': 12, 'limit': 30})).data as Map;
      final nodes = [for (final n in big['descendants']['nodes'] as List) n as Map];
      final deepest = nodes.reduce((a, b) => (b['generation'] as int) > (a['generation'] as int) ? b : a);
      await open('/lineage/${deepest['id']}');
      await pumpUntil(t, find.byKey(Key('node.${deepest['id']}')));
      await capture('56-grande-lignee');
      final viewer = t.widget<InteractiveViewer>(find.byKey(const Key('lineage.viewer')));
      final focused = viewer.transformationController!.value.clone();
      viewer.transformationController!.value = Matrix4.identity()..scaleByDouble(0.3, 0.3, 1, 1);
      await capture('57-grande-lignee-dezoomee');
      viewer.transformationController!.value = focused;
      await t.pump(const Duration(milliseconds: 200));
      await tap(find.byKey(Key('node.${deepest['id']}')));
      await pumpUntil(t, find.byKey(const Key('sheet.mutate')));
      await capture('58-fiche-noeud');
      await closeSheet();
      await tapKey(t, 'dna.compare');
      await pumpUntil(t, find.byKey(const Key('dna.slider')));
      await capture('59-comparaison');
      await goBack(t);
      await tapKey(t, 'dna.piece');
      await pumpUntil(t, find.byKey(const Key('piece.name')));
      await capture('60-piece');
      final fork = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('piece.fork.'));
      final life = find.descendant(of: find.byKey(const Key('piece.scroll')), matching: find.byType(Scrollable)).first;
      await t.scrollUntilVisible(fork, 200, scrollable: life);
      await tap(fork);
      await pumpUntil(t, find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('heir.')));
      await capture('60b-piece-branches');
      await closeSheet();
      await t.scrollUntilVisible(find.text('Dernier porteur'), 300, scrollable: life);
      await capture('60c-piece-dernier-porteur');
      await goBack(t);
      await tapKey(t, 'dna.replay');
      await pumpUntil(t, find.byKey(const Key('dna.play')));
      await capture('61-replay');
      await goBack(t);
      await tapKey(t, 'dna.poster');
      await pumpUntil(t, find.byKey(const Key('dna.save')));
      await capture('62-poster');
      await goBack(t);
      await goBack(t);

      // ============ 8. Daily Drop ============
      final dropResponse = await dio.get('/daily-drops/current');
      final drop = dropResponse.statusCode == 200 ? dropResponse.data as Map : null;
      final live = drop?['status'] == 'live';
      if (live) {
        final body = mutation(drop!['rootOutfit'] as Map, drop['imposedGarment'] as Map);
        await call('POST', "/outfits/${drop['rootOutfit']['id']}/mutations", nox, {
          ...body,
          'dailyDropId': drop['id'],
          'caption': 'Ma version du jour',
        });
      }
      await tapKey(t, 'nav.0');
      await tapKey(t, 'feed.drop');
      await pumpUntil(t, find.byKey(const Key('drop.chain')));
      await capture('63-daily-drop');
      if (((await dio.get('/daily-drops')).data['data'] as List).isNotEmpty) {
        await pumpUntil(t, find.byKey(const Key('drop.recap')));
        await t.ensureVisible(find.byKey(const Key('drop.recap')));
        await capture('63b-drop-hier');
        await tapKey(t, 'drop.recap.replay');
        await pumpUntil(t, find.byKey(const Key('dna.play')));
        await capture('63c-drop-hier-replay');
        await goBack(t);
        await t.drag(find.byType(SingleChildScrollView).last, Offset(0, screenH * 2));
        await t.pump(const Duration(milliseconds: 600));
      }
      await tap(find.byTooltip('Archives des Drops'));
      await pumpUntil(t, find.text('Archives'));
      await capture('64-drop-archives');
      await closeSheet();
      if (live) {
        final entries = find.text('Participations');
        await t.ensureVisible(entries.last);
        await tap(entries.last);
        await pumpUntil(t, find.byKey(const Key('feed.pager')));
        await capture('65-drop-participations');
        await goBack(t);
        // Deux départs : la racine, ou le bout de chaîne laissé par nox.
        for (final (key, name) in [('drop.enter', '66-drop-composer'), ('drop.relay', '66c-drop-relais-composer')]) {
          await tapKey(t, key);
          if (key == 'drop.relay') {
            await pumpUntil(t, find.byKey(const Key('relay.0')));
            await capture('66b-drop-relais');
            await tapKey(t, 'relay.0');
          }
          await pumpUntil(t, find.byKey(const Key('builder.grid')));
          await capture(name);
          await goBack(t);
          if (find.text('Garde une pièce').evaluate().isNotEmpty) await goBack(t); // 2/2 revient à 1/2
          await pumpUntil(t, find.byKey(const Key('drop.enter')).hitTestable());
        }
      }
      await goBack(t);

      // ============ 9. États remplis ============
      await call('PUT', '/users/$vegaId/follow', nox);
      await call('PUT', "/outfits/${root['id']}/like", nox);
      await call('PUT', "/outfits/${root['id']}/critiques", nox, {
        'tags': ['silhouette', 'audace'],
      });
      final spread = await call('POST', "/outfits/${root['id']}/mutations", nox, mutation(root, mains(root)[1]));
      // Un troisième compte garde la même pièce : « ta pièce est passée en G2 ».
      final oko = 'oko_$run';
      final third = await dio.post('/auth/register', data: {
        'email': '$oko@test.invalid', 'password': _password, 'handle': oko, 'birthDate': '2002-06-01', 'acceptedTermsVersion': '2026-12',
      });
      expect(third.statusCode, 201, reason: '${third.data}');
      tokens[oko] = third.data['tokens']['accessToken'] as String;
      await call('POST', "/outfits/${spread['id']}/mutations", oko, mutation(spread, mains(root)[1]));
      await tapKey(t, 'nav.3');
      await pumpUntil(t, find.textContaining('a été reprise dans deux styles'));
      await capture('66b-depuis-ta-derniere-visite');
      await alertRows(t);
      final news = find.textContaining('est passée en G2, portée par @$oko');
      await pumpUntil(t, news);
      await capture('67-alertes-remplies');
      await tap(news);
      await pumpUntil(t, find.text('Portée en dernier par @$oko'));
      await capture('67b-nouvelle-de-ma-piece');
      await goBack(t);
      await tapKey(t, 'nav.2');
      await capture('68-profil-rempli');
      await reveal(find.byKey(Key("profile.outfit.${root['id']}")));
      await tapKey(t, 'profile.progress');
      await capture('69-progression');
      await t.drag(find.byType(Scrollable).last, Offset(0, -screenH));
      await capture('70-progression-suite');
      await goBack(t);
      await tapKey(t, 'profile.saves');
      await pumpUntil(t, find.byKey(Key('saves.outfit.$target')));
      await capture('71-favoris-remplis');
      await goBack(t);
      await tapKey(t, 'nav.0');
      await openFeed(t, mode: 1);
      await capture('72-fil-abonnements-rempli');
      await call('PATCH', '/me/profile', nox, {'isPrivate': true});
      await open('/user/$noxId');
      await pumpUntil(t, find.textContaining('Compte privé'));
      await capture('73-profil-prive');
      await goBack(t);
      await tapKey(t, 'nav.2');
      await tapKey(t, 'profile.collections');
      await pumpUntil(t, find.text('Inspirations cargo'));
      await capture('74-mes-collections');
      await tap(find.text('Inspirations cargo'));
      await pumpUntil(t, find.byKey(Key('collection.outfit.$target')));
      await capture('75-collection-detail');
      await tapKey(t, 'collection.menu');
      await tapKey(t, 'collection.rename');
      await capture('76-collection-renommer');
      await closeSheet();
      await goBack(t);
      await goBack(t);
      await call('PUT', '/users/$noxId/block', vega);
      await tapKey(t, 'profile.settings');
      await t.pump(const Duration(milliseconds: 400));
      await tapKey(t, 'profile.blocked');
      await pumpUntil(t, find.byKey(Key('blocked.unblock.$noxId')));
      await capture('77-comptes-bloques');
      await tapKey(t, 'blocked.unblock.$noxId');
      await pumpUntil(t, find.textContaining('bloqué personne'));
      await noSnack();
      await goBack(t);
      await call('PATCH', '/me/profile', nox, {'isPrivate': false});

      // Sa propre tenue, déjà mutée : synthèse des réactions, puis suppression (elle reste un nœud anonyme de l'arbre).
      await open('/lineage/${root['id']}');
      await tap(find.byKey(Key('node.${root['id']}')));
      await pumpUntil(t, find.byKey(const Key('sheet.reactions')));
      await pumpUntil(t, find.text('1 personne a réagi · anonyme'));
      await capture('78-ma-tenue-reactions');
      await tapKey(t, 'sheet.delete');
      await pumpUntil(t, find.byKey(const Key('delete.confirm')));
      await capture('79-supprimer-confirmation');
      await tapKey(t, 'delete.confirm');
      await pumpUntil(t, find.byKey(const Key('nav.2')).hitTestable()); // l'écran de la tenue supprimée se ferme
      await capture('80-apres-suppression');
      expect([for (final o in (await call('GET', '/me/outfits', vega))['data'] as List) o['id']], isNot(contains(root['id'])));
      final ghostChild = ((await call('GET', '/me/outfits', nox))['data'] as List).firstWhere((o) => o['parentId'] == root['id']) as Map;
      await open('/lineage/${ghostChild['id']}');
      await pumpUntil(t, find.byKey(Key('node.${ghostChild['id']}')));
      await capture('81-arbre-parent-supprime');
      await noSnack(); // elle recouvre les outils de l'arbre
      await tapKey(t, 'dna.piece');
      await pumpUntil(t, find.text('Introduite en G0'));
      await t.scrollUntilVisible(find.text('Tenue supprimée').first, 200, scrollable: find.descendant(of: find.byKey(const Key('piece.scroll')), matching: find.byType(Scrollable)).first);
      await capture('81b-piece-porteur-supprime');

      // Serveur injoignable au démarrage : toujours connecté, puis reprise.
      await store.write('baseUrl', 'http://127.0.0.1:9');
      try {
        await launch();
        await pumpUntil(t, find.byKey(const Key('offline.title')));
        await capture('82-hors-ligne');
      } finally {
        await store.write('baseUrl', null);
      }
      await launch();
      await pumpUntil(t, find.byKey(const Key('feed.mode.1')));
      // Apparence sombre : mémorisée, appliquée à toute l'application, puis rendue.
      await tapKey(t, 'nav.2');
      await tapKey(t, 'profile.settings');
      await tapKey(t, 'settings.theme.dark');
      await capture('84-sombre-reglages');
      await goBack(t);
      await capture('85-sombre-profil');
      await tapKey(t, 'nav.0');
      await capture('86-sombre-accueil');
      await feedTab(t, 'feed.mode.0');
      await capture('87-sombre-fil');
      await tapKey(t, 'nav.1');
      await capture('88-sombre-studio');
      await open('/lineage/${deepest['id']}');
      await pumpUntil(t, find.byKey(Key('node.${deepest['id']}')));
      await capture('89-sombre-arbre');
      await goBack(t);
      await tapKey(t, 'nav.2');
      await tapKey(t, 'profile.settings');
      await tapKey(t, 'settings.theme.light');
      // Démonstration 3D : une vraie forme, tournée au bouton puis au doigt.
      await tapKey(t, 'settings.demo3d');
      await pumpUntil(t, find.byKey(const Key('demo.sneaker')));
      await capture('90-sneaker-3d-face');
      await tapKey(t, 'mesh.right');
      await capture('91-sneaker-3d-tournee');
      await t.drag(find.byKey(const Key('demo.sneaker')), const Offset(-120, 0));
      await capture('92-sneaker-3d-au-doigt');
      await goBack(t);
      await goBack(t);
      await tapKey(t, 'nav.2');
      await tapKey(t, 'profile.settings');
      await t.pump(const Duration(milliseconds: 400));
      await tapKey(t, 'profile.logout');
      await pumpUntil(t, find.byKey(const Key('logout.confirm')));
      await capture('83-deconnexion-confirmation');
      await tapKey(t, 'logout.confirm');
      await pumpUntil(t, find.byKey(const Key('welcome.login')));
    } finally {
      // À rendre avant toute exception : le cadre de test l'exige.
      FlutterError.onError = previous;
      const dir = String.fromEnvironment('SHOTS_DIR');
      if (dir.isNotEmpty) {
        await Directory(dir).create(recursive: true);
        await File('$dir/${const String.fromEnvironment('SHOTS_PREFIX')}erreurs-flutter.txt')
            .writeAsString(errors.isEmpty ? 'Aucune erreur Flutter.\n' : '$details');
      } else if (errors.isNotEmpty) {
        debugPrint('$details'); // SHOTS_ON_RUNNER ou aucune capture : le journal complet va dans la sortie du test
      }
    }
    expect(errors, isEmpty, reason: '${errors.length} défaut(s) pendant la tournée ($_format) :\n${errors.join('\n')}');
  });
}
