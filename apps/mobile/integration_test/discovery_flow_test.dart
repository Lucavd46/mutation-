// Sprint 5 sur la VRAIE API et la VRAIE base : le fil qui suit une pièce, l'attente de relais, le jeu, le code MT-,
// l'affiche, le mot de passe oublié, puis la suppression et le rétablissement d'un compte. Une capture par écran.
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/app.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/config.dart';
import 'package:mutation/core/session.dart';
import 'helpers.dart';

const _password = 'mot-de-passe-e2e';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final dio = Dio(BaseOptions(baseUrl: '$kDefaultApiBaseUrl/v1', validateStatus: (_) => true));
  final run = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  Finder key(String k) => find.byKey(Key(k));

  Future<String> register(String handle) async {
    final r = await dio.post('/auth/register', data: {'email': '$handle@test.invalid', 'password': _password, 'handle': handle, 'birthDate': '2002-06-01', 'acceptedTermsVersion': '2026-12'});
    expect(r.statusCode, 201, reason: '${r.data}');
    return r.data['tokens']['accessToken'] as String;
  }

  Future<void> body(WidgetTester t) async {
    // Une chaîne de six générations : la même pièce passe d'un compte à l'autre.
    final catalog = [for (final g in (await dio.get('/catalog/garments', queryParameters: {'limit': 200})).data['data'] as List) g as Map];
    Map of(String family, int i) => catalog.where((g) => g['family'] == family).elementAt(i);
    List<Map> look(int i, Map? kept) => [
          for (final (z, g) in [of('TOP', i), kept ?? of('BOTTOM', 3), of('FOOTWEAR', i)].indexed)
            {'garmentId': g['id'], 'transform': {'x': 0.5, 'y': 0.2 + 0.3 * z, 'scale': 1.0, 'rotation': 0, 'z': z}},
        ];
    final kept = of('BOTTOM', 3);
    final chain = <Map>[];
    late String owner;
    for (var i = 0; i < 6; i++) {
      final token = await register('c${i}_$run');
      if (i == 0) owner = token;
      final body = {'items': look(i, kept), if (i > 0) 'inheritedGarmentId': kept['id']};
      final r = await dio.post(i == 0 ? '/outfits' : '/outfits/${chain.last['id']}/mutations', data: body, options: Options(headers: {'authorization': 'Bearer $token'}));
      expect(r.statusCode, 201, reason: '${r.data}');
      chain.add(r.data as Map);
    }
    final code = chain.last['lineageCode'] as String;
    final piece = (chain.last['items'] as List).firstWhere((i) => i['isInherited'] == true)['originItemId'] as String;

    Future<void> settle() async {
      for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 200)); }
      for (var i = 0; i < 100 && PaintingBinding.instance.imageCache.pendingImageCount > 0; i++) { await t.pump(const Duration(milliseconds: 100)); }
    }
    Future<void> capture(String name) async { await settle(); await shot(t, 's5-$name'); debugPrint('ÉCRAN $name'); }
    final height = t.view.physicalSize.height / t.view.devicePixelRatio;
    Future<void> down() async { await t.fling(key('feed.pager'), Offset(0, -height * 0.4), 2000); await settle(); }
    Future<void> until(Finder f, {int max = 80}) async {
      for (var i = 0; i < max && f.evaluate().isEmpty; i++) { await down(); }
      expect(f, findsWidgets);
    }

    // ============ Le fil, sans compte ============
    await t.pumpWidget(ProviderScope(retry: networkRetry, overrides: [tokenStoreProvider.overrideWithValue(TokenStore())], child: const MutationApp()));
    await tapKey(t, 'welcome.explore');
    await pumpUntil(t, key('feed.pager'));
    await pumpUntil(t, key('feed.mutate.${chain.last['id']}'));
    await pumpUntil(t, key('ribbon.previous'));
    await capture('01-fil-ruban');
    await t.fling(key('feed.pager'), const Offset(250, 0), 1500);
    await pumpUntil(t, find.text('@c4_$run'));
    await capture('02-fil-generation-precedente');
    for (var i = 0; i < 4; i++) { await tapKey(t, 'ribbon.previous'); }
    await pumpUntil(t, find.text('@c0_$run'));
    await capture('03-fil-origine');
    await tapKey(t, 'feed.travel.back');
    await pumpUntil(t, key('feed.like.${chain.last['id']}'));
    await until(key('feed.awaiting'));
    await capture('04-attente-de-relais');
    await until(key('feed.quiz.play'), max: 12);
    await capture('05-carte-du-jeu');
    await tapKey(t, 'feed.quiz.play');
    await pumpUntil(t, key('guess.title'));
    await capture('06-jeu-question');
    await tapKey(t, 'guess.option.0', scroll: true);
    await pumpUntil(t, key('guess.next'));
    await t.drag(find.byType(ListView).first, const Offset(0, 2000));
    await pumpUntil(t, key('guess.path'));
    await capture('07-jeu-reponse');
    await tapKey(t, 'guess.next', scroll: true);
    await settle();
    await goBack(t);

    // ============ Code de lignée et affiche ============
    await tapKey(t, 'feed.code');
    await typeKey(t, 'code.field', 'zzzz');
    await tapKey(t, 'code.open');
    await pumpUntil(t, key('code.error'));
    await capture('08-code-inconnu');
    await tapKey(t, 'code.field'); // le bouton a pris le focus
    await typeKey(t, 'code.field', code);
    await tapKey(t, 'code.open');
    await pumpUntil(t, key('lineage.code'));
    expect(find.textContaining(code), findsWidgets);
    await capture('09-code-ouvre-la-lignee');
    ProviderScope.containerOf(t.element(find.byType(MutationApp))).read(routerProvider).push('/piece/$piece');
    await pumpUntil(t, key('piece.poster'));
    await capture('10-page-piece');
    await tapKey(t, 'piece.poster');
    await pumpUntil(t, key('poster.stats'));
    await capture('11-affiche');
    for (var i = 0; i < 3; i++) { await goBack(t); }

    // ============ Mot de passe oublié ============
    await tapKey(t, 'nav.2');
    await tapKey(t, 'register.login', scroll: true);
    keyboard(t, true);
    await tapKey(t, 'login.forgot');
    await typeKey(t, 'forgot.email', 'c5_$run@test.invalid');
    await tapKey(t, 'forgot.send');
    await pumpUntil(t, key('forgot.sent'));
    final email = 'c5_$run@test.invalid';
    const chosen = 'un-nouveau-mot-de-passe';
    Future<void> tryCode(String code) async {
      await typeKey(t, 'forgot.code', code);
      await typeKey(t, 'forgot.password', chosen);
      await tapKey(t, 'forgot.reset');
    }
    await capture('12-code-envoye');
    final first = codeIn(await mailTo(email, 'Ton code MUTATION'));
    await tryCode(first.startsWith('0') ? 'ZZZZ-ZZZZ' : '0000-0000');
    await pumpUntil(t, key('forgot.error'));
    await capture('12b-code-faux');
    // Un nouveau code remplace le premier, qui ne sert plus.
    await tapKey(t, 'forgot.resend');
    String second = first;
    for (var i = 0; i < 40 && second == first; i++) {
      await t.pump(const Duration(milliseconds: 500));
      second = codeIn(await mailTo(email, 'Ton code MUTATION'));
    }
    expect(second, isNot(first));
    for (var i = 0; i < 30 && find.byType(SnackBar).evaluate().isNotEmpty; i++) { await t.pump(const Duration(milliseconds: 300)); }
    await tryCode(first);
    await pumpUntil(t, key('forgot.error'));
    // Saisi en minuscules et sans tiret, le bon code passe, et la connexion suit.
    await tryCode(second.toLowerCase().replaceAll('-', ''));
    await pumpUntil(t, key('feed.mode.1'));
    keyboard(t, false);
    await capture('12c-mot-de-passe-change');
    await mailTo(email, 'Ton mot de passe MUTATION a changé');
    Future<int?> enter(String password) async => (await dio.post('/auth/login', data: {'email': email, 'password': password})).statusCode;
    expect([await enter(_password), await enter(chosen)], [401, 200]);
    expect((await dio.post('/auth/password/reset', data: {'email': email, 'code': second, 'newPassword': 'encore-un-autre'})).statusCode, 422, reason: 'usage unique');
    await logout(t);
    // Un e-mail sans compte : même écran, mais aucun message.
    await tapKey(t, 'welcome.login');
    await tapKey(t, 'login.forgot');
    await typeKey(t, 'forgot.email', 'absent_$run@test.invalid');
    await tapKey(t, 'forgot.send');
    await pumpUntil(t, key('forgot.sent'));
    await goBack(t);

    // ============ Suppression, puis rétablissement ============
    Future<void> login() async {
      await typeKey(t, 'login.email', email);
      await typeKey(t, 'login.password', chosen);
      await tapKey(t, 'login.submit');
    }
    await login();
    await pumpUntil(t, key('feed.mode.1'));
    await tapKey(t, 'nav.2');
    await tapKey(t, 'profile.settings');
    await tapKey(t, 'settings.delete');
    await capture('13-suppression');
    await typeKey(t, 'delete.password', chosen);
    await tapKey(t, 'delete.confirm');
    await pumpUntil(t, key('welcome.deleted'));
    await capture('14-suppression-demandee');
    expect(await mailTo(email, 'Suppression de ton compte MUTATION'), contains('Rétablir mon compte'));
    Future<Map> tree() async => (await dio.get('/outfits/${chain.last['id']}', options: Options(headers: {'authorization': 'Bearer $owner'}))).data as Map;
    expect((await tree())['code'], 'OUTFIT_NOT_FOUND', reason: 'invisible dès la demande');
    await tapKey(t, 'welcome.login');
    await login();
    await pumpUntil(t, key('restore.yes'));
    await capture('15-retablir');
    await tapKey(t, 'restore.yes');
    await pumpUntil(t, key('feed.mode.1'));
    expect((await tree())['id'], chain.last['id']);
    await mailTo(email, 'Ton compte MUTATION est rétabli');
  }

  testWidgets('fil de la pièce, relais, jeu, code, affiche, compte', timeout: Timeout.none, (t) async {
    phoneOnLinux(t);
    final errors = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (d) { errors.add(d.toString()); debugPrint('ERREUR FLUTTER : ${d.exceptionAsString()}'); };
    try {
      await body(t);
      await t.pumpWidget(const SizedBox());
    } catch (e) {
      debugPrint('ÉCHEC : $e');
      await shot(t, 's5-99-echec');
      rethrow;
    } finally {
      FlutterError.onError = previous;
    }
    expect(errors, isEmpty, reason: errors.join('\n'));
  });
}
