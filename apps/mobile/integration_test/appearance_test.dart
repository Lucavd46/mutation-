// Apparence et 3D sur la VRAIE API : thème sombre mémorisé après relance, monogramme et sneaker tournés au bouton puis
// au doigt, mouvement réduit, et mesure des images (à lire en mode profil, sur Android).
// Lancer : flutter test integration_test/appearance_test.dart --dart-define=API_BASE_URL=http://10.0.2.2:3000
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:dio/dio.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/app.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/config.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/core/theme.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final dio = Dio(BaseOptions(baseUrl: '$kDefaultApiBaseUrl/v1', validateStatus: (_) => true));
  final run = DateTime.now().millisecondsSinceEpoch.toRadixString(36);

  testWidgets('sombre, 3D et fluidité', timeout: Timeout.none, (t) async {
    expect((await dio.get('/health')).data['db'], 'ok', reason: 'API $kDefaultApiBaseUrl injoignable');
    phoneOnLinux(t);
    final store = TokenStore();
    Future<void> launch() => t.pumpWidget(KeyedSubtree(
          key: UniqueKey(),
          child: ProviderScope(retry: networkRetry, overrides: [tokenStoreProvider.overrideWithValue(store)], child: const MutationApp()),
        ));
    Future<void> capture(String name) async {
      await t.pump(const Duration(milliseconds: 600));
      for (var i = 0; i < 100 && PaintingBinding.instance.imageCache.pendingImageCount > 0; i++) { await t.pump(const Duration(milliseconds: 100)); }
      await t.pump(const Duration(milliseconds: 250));
      await shot(t, name);
      debugPrint('ÉCRAN $name');
    }

    /// Durées réelles des images pendant [act] : construction, puis dessin.
    Future<void> measure(String what, Future<void> Function() act) async {
      await t.pump(const Duration(seconds: 1));
      final frames = <FrameTiming>[];
      void add(List<FrameTiming> f) => frames.addAll(f);
      SchedulerBinding.instance.addTimingsCallback(add);
      await act();
      await t.pump(const Duration(milliseconds: 1500)); // les mesures arrivent par lots
      SchedulerBinding.instance.removeTimingsCallback(add);
      String stat(List<int> us) { us.sort(); double at(double q) => us[(us.length * q).floor().clamp(0, us.length - 1)] / 1000; return 'médiane ${at(.5).toStringAsFixed(1)} ms, 90 % ${at(.9).toStringAsFixed(1)} ms, max ${at(1).toStringAsFixed(1)} ms'; }
      if (frames.isEmpty) return debugPrint('MESURE $what : aucune image');
      debugPrint('MESURE $what : ${frames.length} images, construction ${stat([for (final f in frames) f.buildDuration.inMicroseconds])} ; dessin ${stat([for (final f in frames) f.rasterDuration.inMicroseconds])} ; durée ${(frames.last.timestampInMicroseconds(FramePhase.rasterFinish) - frames.first.timestampInMicroseconds(FramePhase.buildStart)) ~/ 1000} ms');
    }

    await launch();
    await pumpUntil(t, find.byKey(const Key('welcome.register')));
    await register(t, 'teo_$run');
    await tapKey(t, 'nav.0');
    await feedTab(t, 'feed.home');

    // Accueil : le monogramme est d'abord une image. Le maillage n'est lu qu'au premier geste.
    final ribbon = find.byKey(const Key('home.ribbon'));
    await t.scrollUntilVisible(ribbon, 200, scrollable: find.descendant(of: find.byKey(const Key('home.list')), matching: find.byType(Scrollable)).first);
    await t.ensureVisible(ribbon);
    await capture('90-monogramme-rendu-fixe');
    await t.drag(ribbon, const Offset(70, 0));
    await capture('91-monogramme-3d-au-doigt');
    await measure('monogramme au doigt', () => t.timedDrag(ribbon, const Offset(140, 0), const Duration(milliseconds: 1500)));
    await measure('accueil qui défile', () => t.timedDrag(find.byKey(const Key('home.list')), const Offset(0, 500), const Duration(milliseconds: 1200)));

    // Fiche de démonstration.
    await tapKey(t, 'nav.2');
    await tapKey(t, 'profile.settings');
    await tapKey(t, 'settings.demo3d');
    final sneaker = find.byKey(const Key('demo.sneaker'));
    await pumpUntil(t, sneaker);
    await capture('92-sneaker-rendu-fixe');
    await tapKey(t, 'mesh.right');
    await capture('93-sneaker-3d-au-bouton');
    final shoe = t.getTopLeft(sneaker) + Offset(t.getSize(sneaker).width / 2 - 60, 70); // sur la forme, au-dessus des boutons
    await t.timedDragFrom(shoe, const Offset(150, 0), const Duration(milliseconds: 600));
    await capture('94-sneaker-3d-au-doigt');
    await measure('sneaker au doigt', () => t.timedDragFrom(shoe, const Offset(180, 0), const Duration(milliseconds: 1500)));
    await goBack(t);

    // Fil en plein écran, d'une tenue à l'autre.
    await tapKey(t, 'nav.0');
    await openFeed(t);
    await t.pump(const Duration(seconds: 2));
    await measure('fil, trois tenues', () async {
      for (var i = 0; i < 3; i++) {
        await t.fling(find.byKey(const Key('feed.pager')), const Offset(0, -300), 1500);
        for (var k = 0; k < 40; k++) { await t.pump(const Duration(milliseconds: 16)); }
      }
    });

    // Sombre : appliqué partout, sans inverser les photos, et retrouvé après une relance.
    await tapKey(t, 'nav.2');
    await tapKey(t, 'profile.settings');
    await tapKey(t, 'settings.theme.dark');
    await capture('84-sombre-reglages');
    expect(MuColors.isDark, isTrue);
    await launch();
    await pumpUntil(t, find.byKey(const Key('feed.mode.0')));
    expect(MuColors.isDark, isTrue, reason: 'le choix doit survivre à une relance');
    await feedTab(t, 'feed.home');
    await capture('85-sombre-accueil');
    await feedTab(t, 'feed.mode.0');
    await capture('86-sombre-grille');
    await openFeed(t);
    await capture('87-sombre-fil');
    await tapKey(t, 'nav.1');
    await capture('88-sombre-studio-vide');
    final catalog = [for (final g in (await dio.get('/catalog/garments', queryParameters: {'limit': 200})).data['data'] as List) g as Map];
    for (final fam in ['TOP', 'BOTTOM', 'FOOTWEAR']) { await pickGarment(t, catalog.firstWhere((g) => g['family'] == fam)); }
    await capture('88b-sombre-studio');
    final g5 = ((await dio.get('/feed')).data['data'] as List).map((e) => e['outfit'] as Map).reduce((a, b) => (b['generation'] as int) > (a['generation'] as int) ? b : a);
    GoRouter.of(t.element(find.byType(Scaffold).last)).push('/lineage/${g5['id']}');
    await pumpUntil(t, find.byKey(Key('node.${g5['id']}')));
    await capture('89-sombre-arbre');
    await goBack(t);
    await tapKey(t, 'nav.2');
    await tapKey(t, 'profile.settings');
    await tapKey(t, 'settings.theme.light');
    expect(MuColors.isDark, isFalse);
  });
}
