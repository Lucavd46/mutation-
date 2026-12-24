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
import 'package:mutation/core/session.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final api = Dio(BaseOptions(baseUrl: '$kDefaultApiBaseUrl/v1'));
  final run = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  final handle = 'e2e_$run';

  testWidgets('compte → publication → mutation entre utilisateurs → arbre', (t) async {
    phoneOnLinux(t);
    expect((await api.get('/health')).data['db'], 'ok', reason: 'API $kDefaultApiBaseUrl injoignable');
    final catalog = [for (final g in (await api.get('/catalog/garments', queryParameters: {'limit': 200})).data['data'] as List) g as Map];
    expect(catalog, hasLength(200));
    expect(catalog.map((g) => g['id']).toSet(), hasLength(200));
    final searched = catalog.singleWhere((g) => g['name'] == 'Pull côtelé caramel');
    Map firstOf(String fam, [Set<String> exclude = const {}]) => catalog.firstWhere((g) => g['family'] == fam && !exclude.contains(g['id']));

    await t.pumpWidget(const ProviderScope(retry: networkRetry, child: MutationApp()));

    // 1. Création de compte
    await tapKey(t, 'welcome.register');
    await typeKey(t, 'register.email', '$handle@test.invalid');
    await typeKey(t, 'register.handle', handle);
    await typeKey(t, 'register.password', 'mot-de-passe-e2e');
    await typeKey(t, 'register.birth', '2003-04-12');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await tapKey(t, 'register.universe.workwear', scroll: true);
    await tapKey(t, 'register.universe.archive', scroll: true);
    await tapKey(t, 'register.terms', scroll: true);
    await tapKey(t, 'register.submit', scroll: true);
    await pumpUntil(t, find.byKey(const Key('nav.1')));

    // 2. Publication d'une tenue racine depuis le Fit Builder
    await tapKey(t, 'nav.1');
    await pumpUntil(t, find.byKey(Key("garment.${firstOf('TOP')['id']}")));
    await tapKey(t, 'builder.search');
    await typeKey(t, 'search.query', 'cotele caramel');
    await tapKey(t, "search.garment.${searched['id']}");
    await pumpUntil(t, find.byKey(Key("canvas.${searched['id']}")));
    for (final fam in ['BOTTOM', 'FOOTWEAR']) {
      await pickGarment(t, firstOf(fam));
    }
    await typeKey(t, 'builder.caption', 'Racine e2e $run');
    await tapKey(t, 'builder.publish');
    await pumpUntil(t, find.byKey(const Key('lineage.code')));
    final login = await api.post('/auth/login', data: {'email': '$handle@test.invalid', 'password': 'mot-de-passe-e2e'});
    final token = login.data['tokens']['accessToken'] as String;
    final auth = Options(headers: {'authorization': 'Bearer $token'});
    final mine = (await api.get('/me/outfits', options: auth)).data['data'] as List;
    expect(mine, hasLength(1));
    expect(mine.first['generation'], 0);
    expect([for (final item in mine.first['items'] as List) item['garment']['id']], contains(searched['id']));
    debugPrint('Catalogue : 200 pièces distinctes, recherche sans accents et publication du pull vérifiées.');
    expect(mine.first['caption'], 'Racine e2e $run');
    await goBack(t);
    await t.pump(const Duration(milliseconds: 500));

    // 3. Mutation de la tenue d'un autre utilisateur, depuis le fil
    await tapKey(t, 'nav.0');
    final feed = (await api.get('/feed', queryParameters: {'limit': 50}, options: auth)).data['data'] as List;
    final candidates = {
      for (final f in feed)
        if (f['outfit']['author']?['handle'] != handle && f['outfit']['viewer']['canMutate'] == true) f['outfit']['id'] as String: f['outfit'] as Map,
    };
    expect(candidates, isNotEmpty, reason: 'aucune tenue d\'un autre utilisateur à muter');
    // le fil de l'app a été chargé avant la publication : on le rafraîchit en tirant vers le bas
    await pumpUntil(t, find.byKey(const Key('feed.pager')));
    await t.fling(find.byKey(const Key('feed.pager')), const Offset(0, 600), 1500);
    // le rafraîchissement est terminé quand ma propre tenue est en tête du fil
    await pumpUntil(t, find.byKey(Key('feed.mutate.${mine.first['id']}')));
    // Première tenue mutable rencontrée : l'ordre du fil varie d'un appel à l'autre, viser une tenue précise le rendait instable.
    final buttons = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('feed.mutate.'));
    String shown() => buttons.evaluate().isEmpty ? '' : (buttons.evaluate().last.widget.key as ValueKey<String>).value.substring('feed.mutate.'.length);
    final height = t.view.physicalSize.height / t.view.devicePixelRatio;
    for (var i = 0; i < 50 && !candidates.containsKey(shown()); i++) {
      await t.fling(find.byKey(const Key('feed.pager')), Offset(0, -height * 0.4), 2000);
      await t.pump(const Duration(milliseconds: 900));
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(candidates.keys, contains(shown()));
    final target = candidates[shown()]!;
    final mutateBtn = find.byKey(Key('feed.mutate.${target['id']}'));
    await t.pump(const Duration(seconds: 1)); // fin de l'animation de page
    await t.tap(mutateBtn);
    await t.pump(const Duration(milliseconds: 500));
    if (find.text('GARDE UNE PIÈCE').evaluate().isEmpty) {
      debugPrint('après tap MUTATE : snack=${find.byType(SnackBar).evaluate().map((e) => (e.widget as SnackBar).content).toList()}');
    }

    final parentMains = [for (final i in target['items'] as List) if (i['role'] == 'principal') i['garment'] as Map];
    final kept = parentMains.first;
    await pumpUntil(t, find.text('GARDE UNE PIÈCE'));
    await tapKey(t, 'keep.${kept['id']}', scroll: true);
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
    debugPrint('ÉTAPE 3b publication mutation');
    await tapKey(t, 'builder.publish');
    await pumpUntil(t, find.byKey(const Key('lineage.code')));
    debugPrint('ÉTAPE 3c arbre affiché');
    expect(find.text(target['lineageCode'] as String), findsWidgets);

    debugPrint('ÉTAPE 4');
    // 4. Vérification côté serveur : l'enfant est bien dans la lignée de l'autre utilisateur
    final after = (await api.get('/me/outfits', options: auth)).data['data'] as List;
    final child = after.firstWhere((o) => o['parentId'] == target['id']) as Map;
    expect(child['generation'], (target['generation'] as int) + 1);
    expect(child['inherited']['garment']['id'], kept['id']);
    expect(child['inherited']['fromAuthor']['handle'], target['author']['handle']);
    final lineage = (await api.get('/outfits/${target['id']}/lineage')).data as Map;
    expect([for (final n in lineage['descendants']['nodes'] as List) n['id']], contains(child['id']));
    expect(find.byKey(Key('node.${child['id']}')), findsOneWidget);
    debugPrint('ÉTAPE 5');
    // 5. Profil
    await goBack(t);
    await t.pump(const Duration(milliseconds: 500));
    await tapKey(t, 'nav.2');
    await pumpUntil(t, find.byKey(const Key('profile.handle')));
    expect(find.text('@$handle'.toUpperCase()), findsOneWidget);
  });
}
