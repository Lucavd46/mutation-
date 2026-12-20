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

Future<void> tapKey(WidgetTester t, String key, {bool scroll = false}) async {
  final f = find.byKey(Key(key));
  if (scroll) {
    await pumpUntil(t, find.byType(Scrollable));
    await t.scrollUntilVisible(f, 150, scrollable: find.byType(Scrollable).first);
  }
  await pumpUntil(t, f);
  await t.ensureVisible(f.first);
  await t.pump(const Duration(milliseconds: 100));
  await t.tap(f.first);
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> typeKey(WidgetTester t, String key, String text) async {
  final f = find.byKey(Key(key));
  await pumpUntil(t, f);
  await t.ensureVisible(f);
  await t.enterText(f, text);
  await t.pump(const Duration(milliseconds: 100));
}

Future<void> goBack(WidgetTester t) async {
  // l'écran le plus haut de la pile porte le dernier bouton retour
  await t.tap(find.byType(BackButton).last);
  await t.pump(const Duration(milliseconds: 600));
}

/// Sélectionne une pièce du Fit Builder : onglet de sa famille, défilement jusqu'à la tuile, tap.
Future<void> pickGarment(WidgetTester t, Map g) async {
  await tapKey(t, 'tab.${(g['family'] as String).toLowerCase()}');
  final tile = find.byKey(Key('garment.${g['id']}'));
  await t.scrollUntilVisible(tile, 200, scrollable: find.descendant(of: find.byKey(const Key('builder.grid')), matching: find.byType(Scrollable)));
  // centre la tuile (sinon elle peut rester sous la barre « Publier »)
  await Scrollable.ensureVisible(t.element(tile), alignment: 0.5);
  await t.pump(const Duration(milliseconds: 300));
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
    await typeKey(t, 'register.email', '$handle@test.invalid');
    await typeKey(t, 'register.handle', handle);
    await typeKey(t, 'register.password', 'mot-de-passe-e2e');
    await typeKey(t, 'register.birth', '2003-04-12');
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
    await typeKey(t, 'builder.caption', 'Racine e2e $run');
    await tapKey(t, 'builder.publish');
    await pumpUntil(t, find.byKey(const Key('lineage.code')));
    final login = await api.post('/auth/login', data: {'email': '$handle@test.invalid', 'password': 'mot-de-passe-e2e'});
    final token = login.data['tokens']['accessToken'] as String;
    final auth = Options(headers: {'authorization': 'Bearer $token'});
    final mine = (await api.get('/me/outfits', options: auth)).data['data'] as List;
    expect(mine, hasLength(1));
    expect(mine.first['generation'], 0);
    expect(mine.first['caption'], 'Racine e2e $run');
    await goBack(t);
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
    // le rafraîchissement est terminé quand ma propre tenue est en tête du fil
    await pumpUntil(t, find.byKey(Key('feed.mutate.${mine.first['id']}')));
    final mutateBtn = find.byKey(Key('feed.mutate.${target['id']}'));
    for (var i = 0; i < 50 && mutateBtn.evaluate().isEmpty; i++) {
      final visible = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('feed.mutate.')).evaluate().map((e) => (e.widget.key as ValueKey<String>).value).toList();
      debugPrint('fil, page $i : $visible (cible ${target['id']}, index API $idx)');
      await t.fling(find.byKey(const Key('feed.pager')), const Offset(0, -500), 2000);
      await t.pump(const Duration(milliseconds: 900));
    }
    await pumpUntil(t, mutateBtn);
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
