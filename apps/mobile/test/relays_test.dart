// Lot 06 : « Trouver une pièce à reprendre », ouvert exprès, sans nouvel onglet.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'builder_screen_test.dart' show loadFonts;
import 'first_try_test.dart' show boot, end, k, settle, tap;


void main() {
  setUpAll(loadFonts);

  for (final (size, text) in [(const Size(360, 616), 1.0), (const Size(360, 640), 1.3), (const Size(411, 891), 1.0)]) {
    testWidgets('Depuis le fil : catégorie, pièce dans sa tenue, conséquence, puis GARDER → studio · ${size.width}×${size.height} ×$text', (t) async {
      final handle = t.ensureSemantics();
      await boot(t, me: 'neo', size: size, text: text);
      await tap(t, 'feed.code');
      await tap(t, 'feed.relays');
      expect(find.text('Bas'), findsWidgets);
      expect(find.textContaining('Tu gardes jean'), findsOneWidget);
      expect(find.textContaining('un haut et des chaussures'), findsOneWidget);
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await tap(t, 'relay.o1');
      expect(find.text('Mutation · 2/2 composer'), findsOneWidget);
      expect(k('canvas.jean'), findsOneWidget);
      handle.dispose();
      await end(t);
    });
  }

  testWidgets('Une seule lecture par page, aucune par carte ; la catégorie choisie est relue', (t) async {
    final a = await boot(t, me: 'neo');
    await tap(t, 'feed.code');
    await tap(t, 'feed.relays');
    final outfits = a.reads;
    expect(a.explored, ['bottom ']);
    await tap(t, 'relays.top');
    expect(a.explored, ['bottom ', 'top ']);
    expect(a.reads, outfits, reason: 'la liste suffit à dessiner les cartes');
    expect(find.textContaining('Tu gardes tee'), findsOneWidget);
    await end(t);
  });

  testWidgets('Offre insuffisante : le Drop ou une famille où il y en a', (t) async {
    await boot(t, me: 'neo');
    await tap(t, 'feed.code');
    await tap(t, 'feed.relays');
    await tap(t, 'relays.outerwear');
    expect(k('relays.empty'), findsOneWidget);
    expect(k('relays.drop'), findsOneWidget);
    await tap(t, 'relays.alt.bottom');
    expect(find.textContaining('Tu gardes jean'), findsOneWidget);
    await end(t);
  });

  testWidgets('Hors ligne puis réseau revenu ; tenue disparue au moment du choix', (t) async {
    final a = await boot(t, me: 'neo', setup: (a) => a.exploreFails = true);
    await tap(t, 'feed.code');
    await tap(t, 'feed.relays');
    await t.pump(const Duration(seconds: 3));
    await settle(t);
    a.exploreFails = false;
    await tap(t, 'relays.retry');
    a.gone = true;
    await tap(t, 'relay.o1');
    expect(find.textContaining('n\'est plus disponible'), findsOneWidget);
    await tap(t, 'parent.relays');
    expect(k('relays.bottom'), findsOneWidget);
    await end(t);
  });

  testWidgets('Invité : la carte se lit, GARDER mène à l\'inscription', (t) async {
    await boot(t);
    await tap(t, 'feed.code');
    await tap(t, 'feed.relays');
    await tap(t, 'relay.o1');
    expect(k('register.login'), findsOneWidget);
    await end(t);
  });
}
