// Récit A → B → A, puis une branche sœur (D-069, D-070), un joueur par appareil, même serveur, mêmes DUO.
//  JOUEUR=1 (A) publie G0, voit la reprise de B dans « Depuis ta dernière visite », garde le haut de B (G2), voit la branche de C, puis bloque C.
//  JOUEUR=2 (B) trouve le jean de A par « Trouver une pièce à reprendre » et le garde (G1).
//  JOUEUR=3 (C) garde le même jean (G1, branche sœur), puis perd tout accès une fois bloqué. À lancer quand B a fini.
// Tout passe par l'application ; l'API ne sert qu'à attendre l'autre et à vérifier. Lancé par scripts/ci/recit_local.sh.
import 'package:dio/dio.dart';
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/app.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/config.dart';
import 'package:mutation/core/session.dart';

import 'helpers.dart';

const _me = int.fromEnvironment('JOUEUR'), _duo = String.fromEnvironment('DUO');
const _patience = Duration(minutes: 25); // un émulateur sans accélération démarre en plusieurs minutes

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final dio = Dio(BaseOptions(baseUrl: '$kDefaultApiBaseUrl/v1', validateStatus: (_) => true));
  Finder key(String k) => find.byKey(Key(k));
  String handle(int n) => 'recit${n}_$_duo';
  late Options auth;
  var screens = 0;

  Future<void> body(WidgetTester t) async {
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 200)); }
      for (var i = 0; i < 100 && PaintingBinding.instance.imageCache.pendingImageCount > 0; i++) { await t.pump(const Duration(milliseconds: 100)); }
    }
    Future<void> capture(String label) async {
      await settle();
      final name = 'recit$_me-${'${++screens}'.padLeft(2, '0')}-$label';
      await shot(t, name);
      debugPrint('ÉCRAN $name');
    }
    void go(String route) => ProviderScope.containerOf(t.element(find.byType(MutationApp))).read(routerProvider).push(route);
    final catalog = [for (final g in (await dio.get('/catalog/garments', queryParameters: {'limit': 200})).data['data'] as List) g as Map]
      ..sort((a, b) => (a['id'] as String).compareTo(b['id'] as String));
    Map piece(String family, int i) => catalog.where((g) => g['family'] == family).elementAt(i);
    final jean = piece('BOTTOM', 1), topB = piece('TOP', 2);

    Future<T> waitFor<T>(String what, Future<T?> Function() read) async {
      final end = DateTime.now().add(_patience);
      while (DateTime.now().isBefore(end)) {
        final v = await read();
        if (v != null) return v;
        await t.pump(const Duration(seconds: 1));
      }
      throw TestFailure('Jamais arrivé : $what');
    }
    Future<String?> idOf(int n) async {
      final r = await dio.get('/handles/${handle(n)}', options: auth);
      return r.statusCode == 200 ? (r.data['userId'] ?? r.data['id'] ?? r.data['user']?['id']) as String? : null;
    }
    Future<Map> published(int author, int generation) => waitFor('G$generation du joueur $author', () async {
          final id = await idOf(author);
          if (id == null) return null;
          return ((await dio.get('/users/$id/outfits', options: auth)).data['data'] as List).cast<Map>().where((o) => o['generation'] == generation).firstOrNull;
        });
    Future<void> compose(List<Map> added) async {
      for (final g in added) { await pickGarment(t, g); }
      await capture('studio');
      await tapKey(t, 'builder.publish');
      await pumpUntil(t, key('lineage.code'), timeout: const Duration(minutes: 1));
      await capture('arbre-apres-publication');
    }
    Future<void> alerts() async {
      for (var i = 0; i < 4 && key('nav.3').hitTestable().evaluate().isEmpty; i++) { await goBack(t); }
      await tapKey(t, 'nav.0');
      await tapKey(t, 'nav.3');
      await settle();
    }

    await t.pumpWidget(ProviderScope(retry: networkRetry, overrides: [tokenStoreProvider.overrideWithValue(TokenStore())], child: const MutationApp()));
    await register(t, handle(_me));
    final login = await dio.post('/auth/login', data: {'email': '${handle(_me)}@test.invalid', 'password': 'mot-de-passe-e2e'});
    auth = Options(headers: {'authorization': 'Bearer ${login.data['tokens']['accessToken']}'});

    if (_me == 1) {
      await tapKey(t, 'nav.1');
      await pumpUntil(t, key('builder.grid'));
      await compose([piece('TOP', 0), jean, piece('FOOTWEAR', 0)]);
      final g0 = await published(1, 0);
      debugPrint('RÉCIT 1 : G0 publiée');
      final g1 = await published(2, 1);
      await alerts();
      final origin = (g0['items'] as List).firstWhere((i) => i['garment']['id'] == jean['id'])['originItemId'] as String;
      await pumpUntil(t, key('changes.$origin.open'));
      expect(find.textContaining('a été reprise par @${handle(2)}'), findsOneWidget);
      await capture('depuis-ta-derniere-visite');
      await tapKey(t, 'changes.$origin.open');
      await capture('ce-qui-a-change');
      await tapKey(t, 'changes.step.${g1['id']}');
      await pumpUntil(t, key('piece.name'));
      await capture('vie-du-jean');
      await goBack(t);
      go('/mutate/${g1['id']}?keep=${topB['id']}');
      await pumpUntil(t, key('canvas.${topB['id']}'));
      await compose([piece('BOTTOM', 4), piece('FOOTWEAR', 5)]);
      final g2 = await published(1, 2);
      for (final o in [g1, g2]) { await pumpUntil(t, key('node.${o['id']}')); }
      debugPrint('RÉCIT 1 : G2 publiée');

      // Branche sœur : C garde le même jean. Seule cette nouveauté est annoncée, à partir de G0.
      final c1 = await published(3, 1);
      await alerts();
      await pumpUntil(t, key('changes.$origin.open'));
      expect(find.textContaining('a été reprise par @${handle(3)}'), findsOneWidget);
      await tapKey(t, 'changes.$origin.open');
      await capture('branche-soeur');
      expect(key('changes.step.${g1['id']}'), findsNothing);
      go('/lineage/${g0['id']}');
      for (final o in [g0, g1, c1]) { await pumpUntil(t, key('node.${o['id']}')); }
      await capture('arbre-deux-branches');
      await goBack(t);
      go('/user/${await idOf(3)}');
      await tapKey(t, 'user.menu');
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.text('Bloquer').last);
      await t.pump(const Duration(milliseconds: 500));
      await capture('bloquer');
      await tapKey(t, 'block.confirm');
      await settle();
      debugPrint('RÉCIT 1 : joueur 3 bloqué');
      await alerts();
      expect(find.textContaining(handle(3)), findsNothing);
      await capture('alertes-apres-blocage');
      go('/lineage/${g0['id']}');
      await pumpUntil(t, key('node.${g1['id']}'));
      expect(find.textContaining(handle(3)), findsNothing);
      await capture('arbre-apres-blocage');
      expect((await dio.get('/outfits/${c1['id']}', options: auth)).statusCode, 404);
      expect(((await dio.get('/notifications/changes', options: auth)).data['data'] as List), isEmpty);
    } else {
      final g0 = await published(1, 0);
      await tapKey(t, 'nav.0');
      await tapKey(t, 'feed.code');
      await capture('chercher');
      await tapKey(t, 'feed.relays');
      if (_me == 2) {
        await pumpUntil(t, find.textContaining('Tu gardes'));
        final card = key('relay.${g0['id']}');
        // Ordre tiré au jour : la tenue de A peut être plus bas, ou sur la page suivante.
        for (var i = 0; i < 80 && card.evaluate().isEmpty; i++) { await t.drag(find.byType(Scrollable).last, const Offset(0, -260)); await t.pump(const Duration(milliseconds: 400)); }
        await t.ensureVisible(card);
        await capture('piece-a-reprendre');
        await tapKey(t, 'relay.${g0['id']}');
      } else {
        await pumpUntil(t, find.textContaining('Tu gardes'));
        await capture('piece-a-reprendre');
        go('/mutate/${g0['id']}?keep=${jean['id']}'); // déjà mutée par B : plus « à reprendre », mais toujours ouverte
      }
      await pumpUntil(t, key('canvas.${jean['id']}'));
      await compose(_me == 2 ? [topB, piece('FOOTWEAR', 3)] : [piece('TOP', 6), piece('FOOTWEAR', 7)]);
      final g1 = await published(_me, 1);
      debugPrint('RÉCIT $_me : G1 publiée');
      if (_me == 2) {
        final g2 = await published(1, 2);
        await alerts();
        final origin = (g1['items'] as List).firstWhere((i) => i['garment']['id'] == topB['id'])['originItemId'] as String;
        await pumpUntil(t, key('changes.$origin.open'));
        await tapKey(t, 'changes.$origin.open');
        await capture('ton-haut-a-ete-repris');
        go('/lineage/${g2['id']}');
        for (final o in [g0, g1, g2]) { await pumpUntil(t, key('node.${o['id']}')); }
        await capture('arbre-g0-g1-g2');
        go('/piece/$origin');
        await pumpUntil(t, find.text('2 GÉNÉRATIONS · 2 STYLISTES'));
        await capture('vie-de-mon-haut');
        // Le jean s'est arrêté chez B : A a gardé le haut.
        final jeanOrigin = (g0['items'] as List).firstWhere((i) => i['garment']['id'] == jean['id'])['originItemId'];
        final life = (await dio.get('/pieces/$jeanOrigin', options: auth)).data as Map;
        expect([for (final s in life['steps']['nodes'] as List) s['author']['handle']], [handle(1), handle(2)]);
      } else {
        await waitFor('blocage par A', () async => (await dio.get('/outfits/${g0['id']}', options: auth)).statusCode == 404 ? true : null);
        go('/mutate/${g0['id']}');
        await pumpUntil(t, key('parent.relays'));
        await capture('tenue-plus-disponible');
        await goBack(t);
        go('/user/${(g0['author'] as Map)['id']}');
        await settle();
        expect(find.textContaining('@${handle(1)}'), findsNothing);
        await capture('profil-inaccessible');
        final feed = (await dio.get('/feed', queryParameters: {'limit': 50}, options: auth)).data['data'] as List;
        expect([for (final f in feed) f['outfit']['author']['handle']], isNot(contains(handle(1))));
      }
    }
    await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    debugPrint('RÉCIT $_me : vérifié');
  }

  testWidgets('récit A → B → A et branche sœur (joueur $_me)', timeout: Timeout.none, (t) async {
    expect(_me, inInclusiveRange(1, 3), reason: '--dart-define=JOUEUR=1, 2 ou 3');
    expect(_duo, isNotEmpty, reason: '--dart-define=DUO=…');
    phoneOnLinux(t);
    final errors = <String>[], previous = FlutterError.onError;
    FlutterError.onError = (d) { errors.add(d.toString()); debugPrint('ERREUR FLUTTER : ${d.exceptionAsString()}'); };
    try {
      await body(t);
      await t.pumpWidget(const SizedBox());
    } catch (e) {
      debugPrint('ÉCHEC : $e');
      await shot(t, 'recit$_me-99-echec');
      rethrow;
    } finally {
      FlutterError.onError = previous;
    }
    expect(errors, isEmpty, reason: errors.join('\n'));
  });
}
