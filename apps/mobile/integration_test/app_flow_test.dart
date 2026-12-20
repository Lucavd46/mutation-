// Parcours de bout en bout sur un vrai appareil (émulateur Android en CI) contre l'API NestJS + PostgreSQL :
// création de compte → publication d'une tenue → mutation de la tenue d'un AUTRE utilisateur → arbre généalogique.
// Lancer : flutter test integration_test --dart-define=API_BASE_URL=http://10.0.2.2:3000
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/app.dart';
import 'package:mutation/core/config.dart';

Future<void> pumpUntil(WidgetTester t, Finder f, {Duration timeout = const Duration(seconds: 30)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 200));
    if (f.evaluate().isNotEmpty) return;
  }
  throw TestFailure('Introuvable après ${timeout.inSeconds} s : $f');
}

Future<void> tapKey(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await pumpUntil(t, f);
  await t.ensureVisible(f.first);
  await t.pump(const Duration(milliseconds: 100));
  await t.tap(f.first);
  await t.pump(const Duration(milliseconds: 300));
}

/// Sélectionne une pièce du Fit Builder : onglet de sa famille, défilement jusqu'à la tuile, tap.
Future<void> pickGarment(WidgetTester t, Map g) async {
  await tapKey(t, 'tab.${(g['family'] as String).toLowerCase()}');
  final tile = find.byKey(Key('garment.${g['id']}'));
  await t.scrollUntilVisible(tile, 200, scrollable: find.descendant(of: find.byKey(const Key('builder.grid')), matching: find.byType(Scrollable)));
  await t.tap(tile);
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final api = Dio(BaseOptions(baseUrl: '$kDefaultApiBaseUrl/v1'));
  final run = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  final handle = 'e2e_$run';

  testWidgets('compte → publication → mutation entre utilisateurs → arbre', (t) async {
    expect((await api.get('/health')).data['db'], 'ok', reason: 'API $kDefaultApiBaseUrl injoignable');
    final catalog = [for (final g in (await api.get('/catalog/garments', queryParameters: {'limit': 200})).data['data'] as List) g as Map];
    Map firstOf(String fam, [Set<String> exclude = const {}]) => catalog.firstWhere((g) => g['family'] == fam && !exclude.contains(g['id']));

    await t.pumpWidget(const ProviderScope(child: MutationApp()));

    // 1. Création de compte
    await tapKey(t, 'welcome.register');
    await t.enterText(find.byKey(const Key('register.email')), '$handle@test.invalid');
    await t.enterText(find.byKey(const Key('register.handle')), handle);
    await t.enterText(find.byKey(const Key('register.password')), 'mot-de-passe-e2e');
    await t.enterText(find.byKey(const Key('register.birth')), '2003-04-12');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await tapKey(t, 'register.universe.workwear');
    await tapKey(t, 'register.universe.archive');
    await tapKey(t, 'register.terms');
    await tapKey(t, 'register.submit');
    await pumpUntil(t, find.byKey(const Key('nav.1')));

    // 2. Publication d'une tenue racine depuis le Fit Builder
    await tapKey(t, 'nav.1');
    for (final fam in ['TOP', 'BOTTOM', 'FOOTWEAR']) {
      await pickGarment(t, firstOf(fam));
    }
    await t.enterText(find.byKey(const Key('builder.caption')), 'Racine e2e $run');
    await tapKey(t, 'builder.publish');
    await pumpUntil(t, find.byKey(const Key('lineage.code')));
    final login = await api.post('/auth/login', data: {'email': '$handle@test.invalid', 'password': 'mot-de-passe-e2e'});
    final token = login.data['tokens']['accessToken'] as String;
    final auth = Options(headers: {'authorization': 'Bearer $token'});
    final mine = (await api.get('/me/outfits', options: auth)).data['data'] as List;
    expect(mine, hasLength(1));
    expect(mine.first['generation'], 0);
    expect(mine.first['caption'], 'Racine e2e $run');
    await t.pageBack();
    await t.pump(const Duration(milliseconds: 500));

    // 3. Mutation de la tenue d'un autre utilisateur, depuis le fil
    await tapKey(t, 'nav.0');
    final feed = (await api.get('/feed', queryParameters: {'limit': 50}, options: auth)).data['data'] as List;
    final idx = feed.indexWhere((f) => f['outfit']['author']?['handle'] != handle && f['outfit']['viewer']['canMutate'] == true);
    expect(idx, greaterThanOrEqualTo(0), reason: 'aucune tenue d\'un autre utilisateur à muter');
    final target = feed[idx]['outfit'] as Map;
    // le fil de l'app a été chargé avant la publication : on le rafraîchit en tirant vers le bas
    await pumpUntil(t, find.byKey(const Key('feed.pager')));
    await t.fling(find.byKey(const Key('feed.pager')), const Offset(0, 600), 1500);
    await t.pump(const Duration(seconds: 2));
    final mutateBtn = find.byKey(Key('feed.mutate.${target['id']}'));
    for (var i = 0; i < 50 && mutateBtn.evaluate().isEmpty; i++) {
      await t.drag(find.byKey(const Key('feed.pager')), const Offset(0, -700));
      await t.pump(const Duration(milliseconds: 600));
    }
    await pumpUntil(t, mutateBtn);
    await t.tap(mutateBtn);
    await t.pump(const Duration(milliseconds: 500));

    final parentMains = [for (final i in target['items'] as List) if (i['role'] == 'principal') i['garment'] as Map];
    final kept = parentMains.first;
    await tapKey(t, 'keep.${kept['id']}');
    final forbidden = {for (final g in parentMains) g['id'] as String};
    final keptFam = kept['family'] as String;
    final need = [
      if (keptFam != 'TOP' && keptFam != 'OUTERWEAR') 'TOP',
      if (keptFam != 'BOTTOM') 'BOTTOM',
      if (keptFam != 'FOOTWEAR') 'FOOTWEAR',
    ];
    for (final fam in need) {
      await pickGarment(t, firstOf(fam, forbidden));
    }
    await tapKey(t, 'builder.publish');
    await pumpUntil(t, find.byKey(const Key('lineage.code')));
    expect(find.text(target['lineageCode'] as String), findsWidgets);

    // 4. Vérification côté serveur : l'enfant est bien dans la lignée de l'autre utilisateur
    final after = (await api.get('/me/outfits', options: auth)).data['data'] as List;
    final child = after.firstWhere((o) => o['parentId'] == target['id']) as Map;
    expect(child['generation'], (target['generation'] as int) + 1);
    expect(child['inherited']['garment']['id'], kept['id']);
    expect(child['inherited']['fromAuthor']['handle'], target['author']['handle']);
    final lineage = (await api.get('/outfits/${target['id']}/lineage')).data as Map;
    expect([for (final n in lineage['descendants']['nodes'] as List) n['id']], contains(child['id']));
    expect(find.byKey(Key('node.${child['id']}')), findsOneWidget);
    // 5. Profil
    await t.pageBack();
    await t.pump(const Duration(milliseconds: 500));
    await tapKey(t, 'nav.2');
    await pumpUntil(t, find.byKey(const Key('profile.handle')));
    expect(find.text('@$handle'.toUpperCase()), findsOneWidget);
  });
}
