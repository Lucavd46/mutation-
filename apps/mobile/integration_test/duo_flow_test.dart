// Deux joueurs, deux appareils, un seul serveur (D-060). Chaque appareil lance ce parcours avec son JOUEUR (1 ou 2) et le même DUO.
// Joueur 1 publie G0 → joueur 2 le suit et mute en gardant son pantalon (G1) → joueur 1 reçoit l'alerte et mute à son tour en
// gardant le haut de joueur 2 (G2) → joueur 2 reçoit l'alerte et suit la vie de son haut. Tout passe par l'application ;
// l'API ne sert qu'à attendre l'autre et à vérifier. Lancé par scripts/ci/duo_e2e.sh.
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

const _me = int.fromEnvironment('JOUEUR'), _duo = String.fromEnvironment('DUO');
const _password = 'mot-de-passe-e2e';
/// L'autre joueur peut être en plein démarrage à froid.
const _patience = Duration(minutes: 6);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final dio = Dio(BaseOptions(baseUrl: '$kDefaultApiBaseUrl/v1', validateStatus: (_) => true));
  Finder key(String k) => find.byKey(Key(k));
  Finder starts(String prefix) => find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith(prefix));
  String handle(int n) => 'joueur${n}_$_duo';
  late Options auth;

  Future<void> body(WidgetTester t) async {
    var screens = 0;
    Future<void> capture(String label) async {
      final name = '${'${++screens}'.padLeft(2, '0')}-$label';
      for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 200)); }
      for (var i = 0; i < 100 && PaintingBinding.instance.imageCache.pendingImageCount > 0; i++) { await t.pump(const Duration(milliseconds: 100)); }
      await shot(t, 'joueur$_me-$name');
      debugPrint('ÉCRAN joueur$_me-$name');
    }
    final catalog = [for (final g in (await dio.get('/catalog/garments', queryParameters: {'limit': 200})).data['data'] as List) g as Map]
      // Le serveur trie par nombre d'usages : la publication de l'autre joueur change les rangs. Les deux appareils doivent viser les mêmes pièces.
      ..sort((a, b) => (a['id'] as String).compareTo(b['id'] as String));
    Map piece(String family, int i) => catalog.where((g) => g['family'] == family).elementAt(i);
    final pants = piece('BOTTOM', 1), relayTop = piece('TOP', 2);

    /// Tenue de la génération voulue, dès que son auteur l'a publiée. L'application continue de tourner pendant l'attente.
    Future<Map> published(int author, int generation) async {
      final end = DateTime.now().add(_patience);
      while (DateTime.now().isBefore(end)) {
        final user = await dio.get('/handles/${handle(author)}', options: auth);
        final id = user.statusCode == 200 ? (user.data['userId'] ?? user.data['id'] ?? user.data['user']?['id']) : null;
        if (id != null) {
          final list = (await dio.get('/users/$id/outfits', options: auth)).data['data'] as List;
          for (final o in list) { if (o['generation'] == generation) return o as Map; }
        }
        await t.pump(const Duration(seconds: 1));
      }
      throw TestFailure('Le joueur $author n\'a pas publié sa tenue G$generation');
    }

    /// Tire le fil vers le bas, puis fait défiler jusqu'à la tenue.
    Future<void> findInFeed(String id) async {
      await tapKey(t, 'nav.0');
      final pager = key('feed.pager');
      await pumpUntil(t, pager);
      final height = t.view.physicalSize.height / t.view.devicePixelRatio;
      Future<void> fling(double dy, double speed) async {
        await t.fling(pager, Offset(0, dy), speed);
        for (var i = 0; i < 8; i++) { await t.pump(const Duration(milliseconds: 200)); }
      }
      // La tête du fil d'abord : le geste de rafraîchissement n'existe que là.
      for (var i = 0; i < 3; i++) { await fling(600, 1500); }
      for (var i = 0; i < 60 && key('feed.mutate.$id').hitTestable().evaluate().isEmpty; i++) { await fling(-height * 0.4, 2000); }
      expect(key('feed.mutate.$id').hitTestable(), findsOneWidget);
    }

    Future<void> mutate(String id, Map kept, List<Map> added) async {
      await tapKey(t, 'feed.mutate.$id');
      await pumpUntil(t, find.text('GARDE UNE PIÈCE'));
      await capture('garde-une-piece');
      await tapKey(t, 'keep.${kept['id']}', scroll: true);
      for (final g in added) { await pickGarment(t, g); }
      await capture('studio');
      await tapKey(t, 'builder.publish');
      await pumpUntil(t, key('lineage.code'));
    }

    /// L'alerte arrive seule : pastille sur l'onglet, puis ligne à ouvrir.
    Future<void> openAlert() async {
      await pumpUntil(t, find.descendant(of: key('nav.badge.3'), matching: find.byType(Text)), timeout: const Duration(seconds: 100));
      await tapKey(t, 'nav.3');
      await pumpUntil(t, starts('notif.outfit_mutated.'), timeout: const Duration(seconds: 60));
      await capture('alerte');
      await t.tap(starts('notif.outfit_mutated.').first);
      await pumpUntil(t, key('lineage.code'));
    }

    await t.pumpWidget(ProviderScope(retry: networkRetry, overrides: [tokenStoreProvider.overrideWithValue(TokenStore())], child: const MutationApp()));
    await tapKey(t, 'welcome.register');
    await typeKey(t, 'register.email', '${handle(_me)}@test.invalid');
    await typeKey(t, 'register.handle', handle(_me));
    await typeKey(t, 'register.password', _password);
    await typeKey(t, 'register.birth', '2003-04-12');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await tapKey(t, 'register.universe.workwear', scroll: true);
    await tapKey(t, 'register.terms', scroll: true);
    await tapKey(t, 'register.submit', scroll: true);
    await pumpUntil(t, key('nav.1'));
    final login = await dio.post('/auth/login', data: {'email': '${handle(_me)}@test.invalid', 'password': _password});
    auth = Options(headers: {'authorization': 'Bearer ${login.data['tokens']['accessToken']}'});

    late Map g0, g1, g2;
    if (_me == 1) {
      await tapKey(t, 'nav.1');
      await pumpUntil(t, key('builder.grid'));
      for (final g in [piece('TOP', 0), pants, piece('FOOTWEAR', 0)]) { await pickGarment(t, g); }
      await capture('studio-g0');
      await tapKey(t, 'builder.publish');
      await pumpUntil(t, key('lineage.code'));
      await capture('g0-publiee');
      g0 = await published(1, 0);
      await goBack(t);
      debugPrint('JOUEUR 1 : G0 publiée, attente de joueur 2');
      g1 = await published(2, 1);
      await openAlert();
      await pumpUntil(t, key('node.${g1['id']}'));
      await capture('arbre-g1');
      await goBack(t);
      await findInFeed(g1['id'] as String);
      await capture('fil-g1');
      await mutate(g1['id'] as String, relayTop, [piece('BOTTOM', 4), piece('FOOTWEAR', 5)]);
      g2 = await published(1, 2);
      await pumpUntil(t, key('node.${g2['id']}'));
      await capture('arbre-g2');
      debugPrint('JOUEUR 1 : G2 publiée avec le haut de joueur 2');
    } else {
      debugPrint('JOUEUR 2 : attente de G0');
      g0 = await published(1, 0);
      await findInFeed(g0['id'] as String);
      await capture('fil-g0');
      await tapKey(t, 'feed.author.${g0['id']}');
      await tapKey(t, 'user.follow');
      await pumpUntil(t, find.text('ABONNÉ·E'));
      await capture('profil-joueur1');
      await goBack(t);
      await mutate(g0['id'] as String, pants, [relayTop, piece('FOOTWEAR', 3)]);
      g1 = await published(2, 1);
      await capture('arbre-g1');
      await goBack(t);
      debugPrint('JOUEUR 2 : G1 publiée, attente de joueur 1');
      g2 = await published(1, 2);
      await openAlert();
      for (final o in [g0, g1, g2]) { await pumpUntil(t, key('node.${o['id']}')); }
      await capture('arbre-g0-g1-g2');
      await goBack(t);
    }

    // Les deux appareils lisent la même histoire : deux pièces transmises, chacune portée par les deux joueurs.
    Future<Map> life(Map outfit, Map garment) async {
      final item = (outfit['items'] as List).firstWhere((i) => i['garment']['id'] == garment['id']) as Map;
      return (await dio.get('/pieces/${item['originItemId'] ?? item['id']}', options: auth)).data as Map;
    }
    List<String> wearers(Map life) => [for (final s in life['steps']['nodes'] as List) s['author']['handle'] as String];
    final full = [for (final o in [g0, g1, g2]) (await dio.get('/outfits/${o['id']}', options: auth)).data as Map];
    expect([full[1]['parentId'], full[2]['parentId']], [g0['id'], g1['id']]);
    expect([full[1]['inherited']['garment']['id'], full[2]['inherited']['garment']['id']], [pants['id'], relayTop['id']]);
    expect([full[1]['inherited']['fromAuthor']['handle'], full[2]['inherited']['fromAuthor']['handle']], [handle(1), handle(2)]);
    expect(wearers(await life(full[1], pants)), [handle(1), handle(2)]);
    expect(wearers(await life(full[2], relayTop)), [handle(2), handle(1)]);

    // La pièce de l'autre, vue dans l'application : vie du pantalon chez joueur 1, du haut chez joueur 2.
    final kept = _me == 1 ? await life(full[1], pants) : await life(full[2], relayTop);
    ProviderScope.containerOf(t.element(find.byType(MutationApp))).read(routerProvider).push('/piece/${kept['id'] ?? kept['pieceId']}');
    await pumpUntil(t, key('piece.name'));
    await pumpUntil(t, find.text('2 GÉNÉRATIONS · 2 STYLISTES'));
    await capture('vie-de-ma-piece');
    debugPrint('JOUEUR $_me : échange vérifié');
  }

  testWidgets('deux joueurs se transmettent leurs pièces (joueur $_me)', timeout: Timeout.none, (t) async {
    expect(_me, anyOf(1, 2), reason: '--dart-define=JOUEUR=1 ou 2');
    expect(_duo, isNotEmpty, reason: '--dart-define=DUO=…');
    phoneOnLinux(t);
    final errors = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (d) { errors.add(d.toString()); debugPrint('ERREUR FLUTTER : ${d.exceptionAsString()}'); };
    try {
      await body(t);
      await t.pumpWidget(const SizedBox());
    } catch (e) {
      debugPrint('ÉCHEC : $e');
      await shot(t, 'joueur$_me-99-echec');
      rethrow;
    } finally {
      FlutterError.onError = previous;
    }
    expect(errors, isEmpty, reason: errors.join('\n'));
  });
}
