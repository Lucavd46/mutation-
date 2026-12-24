// Robustesse sur la VRAIE API et la VRAIE base, à travers un petit relais local (dans le test) qui peut couper,
// ralentir ou faire échouer le réseau :
// trois comptes et trois générations dans l'app, double tap sur PUBLIER / MUTER, changement de compte sans fuite,
// API coupée puis relancée, réponses 500, retour pendant un chargement, rotation, relance hors ligne.
// Lancer : flutter test integration_test/resilience_test.dart --dart-define=API_BASE_URL=http://10.0.2.2:3000
import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/app.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/config.dart';
import 'package:mutation/core/session.dart';

import 'helpers.dart';

enum _Net { up, slow, error500, down }

/// Relais HTTP vers l'API. `down` coupe la connexion sans répondre, comme un serveur arrêté.
class _Relay {
  _Relay(this._server, this._target);
  final HttpServer _server;
  final Uri _target;
  final _client = HttpClient();
  _Net net = _Net.up;
  final seen = <String>[]; // « MÉTHODE /chemin » transmis à l'API

  static Future<_Relay> start(String target) async {
    final relay = _Relay(await HttpServer.bind(InternetAddress.loopbackIPv4, 0), Uri.parse(target));
    relay._server.listen((r) => unawaited(relay._forward(r).catchError((Object _) {})));
    return relay;
  }

  String get url => 'http://127.0.0.1:${_server.port}';
  Future<void> stop() async {
    _client.close(force: true);
    await _server.close(force: true);
  }

  Future<void> _forward(HttpRequest q) async {
    if (net == _Net.down) {
      (await q.response.detachSocket(writeHeaders: false)).destroy();
      return;
    }
    if (net == _Net.error500) {
      q.response.statusCode = 500;
      q.response.headers.contentType = ContentType('application', 'problem+json');
      q.response.write('{"status":500,"code":"INTERNAL","title":"Erreur interne."}');
      await q.response.close();
      return;
    }
    if (net == _Net.slow) await Future<void>.delayed(const Duration(milliseconds: 1200));
    seen.add('${q.method} ${q.uri.path}');
    final out = await _client.openUrl(q.method, _target.replace(path: q.uri.path, query: q.uri.hasQuery ? q.uri.query : null));
    out.followRedirects = false;
    q.headers.forEach((k, v) {
      if (!const {'host', 'connection', 'transfer-encoding', 'content-length', 'accept-encoding'}.contains(k)) out.headers.set(k, v);
    });
    if (q.contentLength >= 0) out.contentLength = q.contentLength;
    await out.addStream(q);
    final back = await out.close();
    q.response.statusCode = back.statusCode;
    back.headers.forEach((k, v) {
      if (!const {'connection', 'transfer-encoding', 'content-length', 'content-encoding'}.contains(k)) q.response.headers.set(k, v);
    });
    await q.response.addStream(back);
    await q.response.close();
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final dio = Dio(BaseOptions(baseUrl: '$kDefaultApiBaseUrl/v1', validateStatus: (_) => true));
  final run = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  const password = 'mot-de-passe-e2e';

  testWidgets('trois comptes, trois générations, réseau instable', timeout: Timeout.none, (t) async {
    expect((await dio.get('/health')).data['db'], 'ok', reason: 'API $kDefaultApiBaseUrl injoignable');
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final relay = await _Relay.start(kDefaultApiBaseUrl);
    addTearDown(relay.stop);
    final store = TokenStore();
    await store.write('baseUrl', relay.url);
    addTearDown(() => store.write('baseUrl', null));
    Future<void> launch() => t.pumpWidget(KeyedSubtree(
      key: UniqueKey(),
      child: ProviderScope(overrides: [tokenStoreProvider.overrideWithValue(store)], child: const MutationApp()),
    ));

    final catalog = [for (final g in (await dio.get('/catalog/garments', queryParameters: {'limit': 200})).data['data'] as List) g as Map];
    final used = <Object?>{};
    Map fresh(String fam) => catalog.firstWhere((g) => g['family'] == fam && used.add(g['id']));

    Future<List<Map>> outfitsOf(String handle) async {
      final login = await dio.post('/auth/login', data: {'email': '$handle@test.invalid', 'password': password});
      expect(login.statusCode, 200, reason: '${login.data}');
      final r = await dio.get('/me/outfits', options: Options(headers: {'authorization': "Bearer ${login.data['tokens']['accessToken']}"}));
      return [for (final o in r.data['data'] as List) o as Map];
    }

    Future<void> register(String handle) async {
      await tapKey(t, 'welcome.register');
      await typeKey(t, 'register.email', '$handle@test.invalid');
      await typeKey(t, 'register.handle', handle);
      await typeKey(t, 'register.password', password);
      await typeKey(t, 'register.birth', '2002-06-01');
      await t.testTextInput.receiveAction(TextInputAction.done);
      for (final k in ['register.universe.workwear', 'register.terms', 'register.submit']) {
        await t.scrollUntilVisible(find.byKey(Key(k)), 200, scrollable: find.byType(Scrollable).first);
        await tapKey(t, k);
      }
      await pumpUntil(t, find.byKey(const Key('feed.pager')));
    }

    Future<void> noSnack() async {
      for (var i = 0; i < 40 && find.byType(SnackBar).evaluate().isNotEmpty; i++) {
        await t.pump(const Duration(milliseconds: 250));
      }
    }

    Future<void> open(String route) async {
      unawaited(GoRouter.of(t.element(find.byType(Scaffold).last)).push(route));
      await t.pump(const Duration(milliseconds: 600));
    }

    /// Deux taps rapprochés pendant que l'API est lente : une seule tenue doit être créée.
    Future<void> publishTwice() async {
      final button = find.byKey(const Key('builder.publish'));
      await pumpUntil(t, button);
      relay.net = _Net.slow;
      final at = t.getCenter(button);
      await t.tapAt(at);
      await t.pump(const Duration(milliseconds: 40));
      await t.tapAt(at);
      await pumpUntil(t, find.byKey(const Key('lineage.code')));
      relay.net = _Net.up;
      await t.pump(const Duration(milliseconds: 500));
    }

    // ============ Alba publie G0 ============
    final alba = 'alba_$run', bruno = 'bruno_$run', chloe = 'chloe_$run';
    await launch();
    await register(alba);
    await tapKey(t, 'nav.1');
    final shared = fresh('BOTTOM');
    await pickGarment(t, fresh('TOP'));
    await pickGarment(t, shared);
    await pickGarment(t, fresh('FOOTWEAR'));
    await publishTwice();
    final g0 = (await outfitsOf(alba)).single;
    expect(g0['generation'], 0);
    debugPrint('ÉTAPE 1 G0 unique malgré le double tap');
    await goBack(t);
    // une composition commencée et non publiée ne doit pas passer au compte suivant
    await tapKey(t, 'nav.1');
    final leftover = fresh('TOP');
    await pickGarment(t, leftover);
    await pumpUntil(t, find.byKey(Key("canvas.${leftover['id']}")));
    await logout(t);

    // ============ Bruno mute G0, Chloé mute G1 ============
    Future<Map> mutate(String handle, Map parent) async {
      await register(handle);
      await tapKey(t, 'nav.1');
      expect(find.byKey(Key("canvas.${leftover['id']}")), findsNothing, reason: 'le canvas du compte précédent est visible');
      await tapKey(t, 'nav.2');
      await pumpUntil(t, find.text('@$handle'.toUpperCase()));
      expect(find.byKey(Key("profile.outfit.${parent['id']}")), findsNothing, reason: 'tenue du compte précédent dans le profil');
      await open("/mutate/${parent['id']}");
      await pumpUntil(t, find.text('GARDE UNE PIÈCE'));
      await tapKey(t, "keep.${shared['id']}", scroll: true);
      await pickGarment(t, fresh('TOP'));
      await pickGarment(t, fresh('FOOTWEAR'));
      await publishTwice();
      final child = (await outfitsOf(handle)).single;
      expect(child['parentId'], parent['id']);
      expect(child['inherited']['garment']['id'], shared['id']);
      return child;
    }

    final g1 = await mutate(bruno, g0);
    await goBack(t);
    await logout(t);
    final g2 = await mutate(chloe, g1);
    final tree = (await dio.get("/outfits/${g0['id']}/lineage")).data as Map;
    expect([for (final n in tree['descendants']['nodes'] as List) [n['id'], n['generation'], n['author']['handle']]], [
      [g1['id'], 1, bruno],
      [g2['id'], 2, chloe],
    ]);
    for (final o in [g0, g1, g2]) {
      expect(find.byKey(Key("node.${o['id']}")), findsOneWidget);
    }
    await shot(t, '90-arbre-trois-comptes');
    await goBack(t);
    debugPrint('ÉTAPE 2 trois générations, trois comptes, une tenue par compte');

    // ============ API coupée pendant l'utilisation ============
    await tapKey(t, 'nav.1');
    await pickGarment(t, fresh('TOP'));
    relay.net = _Net.down;
    await pickGarment(t, fresh('BOTTOM'));
    final shoes = fresh('FOOTWEAR');
    await pickGarment(t, shoes);
    await tapKey(t, 'builder.publish');
    await pumpUntil(t, find.byType(SnackBar));
    await shot(t, '91-publication-hors-ligne');
    expect(find.byKey(Key("canvas.${shoes['id']}")), findsOneWidget, reason: 'la composition doit survivre à l\'échec');
    await noSnack();
    await tapKey(t, 'nav.0');
    final like = find.byKey(Key("feed.like.${g2['id']}"));
    if (like.hitTestable().evaluate().isNotEmpty) {
      await t.tap(like);
      await pumpUntil(t, find.byType(SnackBar));
      await noSnack();
      expect(find.descendant(of: like, matching: find.byIcon(Icons.favorite)), findsNothing, reason: 'le cœur doit revenir en arrière');
    }
    await open("/lineage/${g0['id']}");
    await pumpUntil(t, find.textContaining('Serveur injoignable'));
    await shot(t, '92-lignee-hors-ligne');
    await goBack(t);

    // ============ API relancée ============
    relay.net = _Net.up;
    await tapKey(t, 'nav.1');
    await tapKey(t, 'builder.publish');
    await pumpUntil(t, find.byKey(const Key('lineage.code')));
    expect(await outfitsOf(chloe), hasLength(2));
    await noSnack();
    await goBack(t);
    debugPrint('ÉTAPE 3 publication refusée hors ligne, composition gardée, reprise réussie');

    // ============ Réponses 500, puis retour pendant un chargement ============
    relay.net = _Net.error500;
    await open('/saves');
    await pumpUntil(t, find.text('RÉESSAYER'));
    await shot(t, '93-favoris-erreur-500');
    relay.net = _Net.up;
    await t.tap(find.text('RÉESSAYER').last);
    await pumpUntil(t, find.textContaining('Touche GARDER'));
    await goBack(t);
    relay.net = _Net.slow;
    for (final route in ["/lineage/${g0['id']}", "/mutate/${g0['id']}", '/drop', '/progress', '/wardrobe']) {
      await open(route);
      await goBack(t); // la réponse arrive après la fermeture de l'écran
    }
    await t.pump(const Duration(seconds: 3));
    relay.net = _Net.up;
    expect(find.byKey(const Key('nav.0')).hitTestable(), findsOneWidget);
    debugPrint('ÉTAPE 4 erreurs 500 et retours pendant un chargement');

    // ============ Relance hors ligne : toujours connectée, puis reprise ============
    relay.net = _Net.down;
    await launch();
    await pumpUntil(t, find.byKey(const Key('offline.title')));
    relay.net = _Net.up;
    await tapKey(t, 'offline.retry');
    await pumpUntil(t, find.byKey(const Key('feed.pager')));
    await tapKey(t, 'nav.2');
    await pumpUntil(t, find.text('@$chloe'.toUpperCase()));
    debugPrint('ÉTAPE 5 relance hors ligne, session conservée');

    // ============ Rotation : aucun débordement sur les onglets ============
    t.view.physicalSize = const Size(2340, 1080);
    for (final tab in ['nav.0', 'nav.1', 'nav.3', 'nav.2']) {
      await tapKey(t, tab);
      await t.pump(const Duration(milliseconds: 600));
      final e = t.takeException();
      debugPrint(e == null ? 'PAYSAGE $tab : aucune erreur' : 'PAYSAGE $tab : ${'$e'.split('\n').first}');
      await shot(t, "9${{'nav.0': 4, 'nav.1': 5, 'nav.3': 6, 'nav.2': 7}[tab]}-paysage-${tab.replaceAll('.', '-')}");
    }
    t.view.physicalSize = const Size(1080, 2340);
    await t.pump(const Duration(milliseconds: 500));
    expect(relay.seen.where((s) => s == 'POST /v1/outfits').length, 2, reason: 'une requête par publication acceptée');
  });
}
