// Première vague jouable (D-065 à D-071), sur la VRAIE API et la VRAIE base.
//  1. invité : aide du fil, pièce choisie, inscription, même pièce, composition sans glisser, avant / après,
//     une seule publication, arbre centré sur la mutation. Le temps jusqu'au premier choix est écrit dans le journal.
// Lancer : flutter test integration_test/first_wave_test.dart --dart-define=API_BASE_URL=http://10.0.2.2:3000
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/app.dart';
import 'package:mutation/core/config.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final dio = Dio(BaseOptions(baseUrl: '$kDefaultApiBaseUrl/v1', validateStatus: (_) => true));
  final run = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  Finder key(String k) => find.byKey(Key(k));
  Finder starts(String prefix) => find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith(prefix));
  String idOf(Finder f, String prefix) => (f.evaluate().first.widget.key! as ValueKey<String>).value.substring(prefix.length);

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 200)); }
    for (var i = 0; i < 100 && PaintingBinding.instance.imageCache.pendingImageCount > 0; i++) { await t.pump(const Duration(milliseconds: 100)); }
  }
  Future<void> capture(WidgetTester t, String name) async {
    await settle(t);
    await shot(t, 'v1-$name');
    debugPrint('ÉCRAN v1-$name');
  }
  Future<void> freshInstall() async {
    if (Platform.isAndroid) await const FlutterSecureStorage().deleteAll();
  }

  testWidgets('Invité → premier essai guidé → G1, sans glisser', (t) async {
    phoneOnLinux(t);
    await freshInstall();
    await t.pumpWidget(const ProviderScope(child: MutationApp()));
    await tapKey(t, 'welcome.explore');
    await pumpUntil(t, key('feed.guide'));
    await capture(t, '01-fil-aide');
    final clock = Stopwatch()..start();
    await tapKey(t, 'feed.guide');
    await pumpUntil(t, starts('keep.'));
    await capture(t, '02-choisir');
    final kept = idOf(starts('keep.'), 'keep.');
    final zone = key('keepzone.$kept');
    await t.tap(zone);
    await pumpUntil(t, key('try.compose'));
    debugPrint('MESURE premier choix : ${clock.elapsedMilliseconds} ms, 2 touches (scénario piloté, pas un essai de compréhension)');
    await capture(t, '03-choisie');
    await tapKey(t, 'try.compose');
    final handle = 'guide_$run';
    await typeKey(t, 'register.email', '$handle@test.invalid');
    await typeKey(t, 'register.handle', handle);
    await typeKey(t, 'register.password', 'mot-de-passe-e2e');
    await typeKey(t, 'register.birth', '2002-06-01');
    await t.testTextInput.receiveAction(TextInputAction.done);
    for (final k in ['universe.streetwear', 'terms', 'submit']) { await tapKey(t, 'register.$k', scroll: true); }
    await pumpUntil(t, key('canvas.$kept'));
    await capture(t, '04-studio-piece-gardee');
    while (key('builder.missing').evaluate().isNotEmpty) {
      await tapKey(t, 'builder.missing');
      await pumpUntil(t, starts('garment.'));
      final before = idOf(starts('canvas.').last, 'canvas.');
      final n = starts('canvas.').evaluate().length;
      for (final e in starts('garment.').evaluate().toList()) {
        await t.ensureVisible(find.byWidget(e.widget));
        await t.pump(const Duration(milliseconds: 200));
        await t.tap(find.byWidget(e.widget), warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 400));
        if (starts('canvas.').evaluate().length > n) break;
      }
      expect(starts('canvas.').evaluate().length, greaterThan(n), reason: 'après $before');
    }
    final mine = [for (final e in starts('canvas.').evaluate()) (e.widget.key! as ValueKey<String>).value.substring(7)].firstWhere((id) => id != kept);
    await t.ensureVisible(key('builder.undo'));
    await t.pump(const Duration(milliseconds: 300));
    t.widget<Semantics>(key('canvas.$mine')).properties.onTap!();
    await pumpUntil(t, key('builder.toolbar'));
    await capture(t, '05-studio-un-doigt');
    for (final c in ['left', 'down', 'bigger', 'rotR']) { await tapKey(t, 'tool.$c'); }
    await tapKey(t, 'tool.expand');
    await capture(t, '06-studio-agrandi');
    await tapKey(t, 'tool.close');
    await tapKey(t, 'builder.preview');
    await pumpUntil(t, key('compare.after'));
    await capture(t, '07-avant-apres');
    await tapKey(t, 'compare.publish');
    await pumpUntil(t, key('lineage.code'));
    await capture(t, '08-arbre-g1');
    final token = (await dio.post('/auth/login', data: {'email': '$handle@test.invalid', 'password': 'mot-de-passe-e2e'})).data['tokens']['accessToken'];
    final auth = Options(headers: {'authorization': 'Bearer $token'});
    final mineOutfits = (await dio.get('/me/outfits', options: auth)).data['data'] as List;
    expect(mineOutfits, hasLength(1));
    expect(mineOutfits.first['inherited']['garment']['id'], kept);
    expect(key('node.${mineOutfits.first['id']}'), findsOneWidget);
    expect(key('node.${mineOutfits.first['parentId']}'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
