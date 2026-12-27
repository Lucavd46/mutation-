// Aides partagées des tests d'intégration (pas de mock : vraie API, vraie base).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/core/config.dart';

/// Sous Linux seulement (sur Android, l'écran réel compte) : impose un téléphone, avec ses barres système,
/// pour retrouver les mêmes éléments hors écran que sur l'émulateur. SCREEN_FORMAT=petit → 360 × 640 dp.
void phoneOnLinux(WidgetTester t) {
  if (!Platform.isLinux) return;
  const small = String.fromEnvironment('SCREEN_FORMAT') == 'petit';
  const dpr = small ? 2.0 : 2.625, top = small ? 24.0 : 34.0;
  t.view.devicePixelRatio = dpr;
  t.view.physicalSize = small ? const Size(720, 1280) : const Size(1080, 2340);
  t.view.padding = t.view.viewPadding = const FakeViewPadding(top: top * dpr, bottom: 48 * dpr);
  addTearDown(t.view.reset);
}

/// Clavier à l'écran, sous Linux seulement : sur Android, le vrai s'ouvre tout seul et réduit la place de moitié.
void keyboard(WidgetTester t, bool open) {
  if (!Platform.isLinux) return;
  t.view.viewInsets = open ? FakeViewPadding(bottom: 300 * t.view.devicePixelRatio) : FakeViewPadding.zero;
}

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
  // Déjà touchable : ne rien faire défiler (dans le fil, ensureVisible changerait de tenue).
  if (f.hitTestable().evaluate().isEmpty) {
    await t.ensureVisible(f.first);
    await t.pump(const Duration(milliseconds: 100));
  }
  await t.tap(f.first);
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> typeKey(WidgetTester t, String key, String text) async {
  final f = find.byKey(Key(key));
  await pumpUntil(t, f);
  if (f.hitTestable().evaluate().isEmpty) await t.ensureVisible(f);
  await enter(t, f, text);
  await t.pump(const Duration(milliseconds: 100));
}

EditableTextState _field(WidgetTester t, Finder f) => t.state<EditableTextState>(find.descendant(of: f, matching: find.byType(EditableText), matchRoot: true));

/// Écrit dans un champ. Hors du mode debug, Flutter ignore le clavier simulé des essais : on passe par la même entrée que le vrai clavier.
Future<void> enter(WidgetTester t, Finder f, String text) async {
  if (kDebugMode) return t.enterText(f, text);
  final field = _field(t, f)..requestKeyboard();
  await t.pump(const Duration(milliseconds: 300));
  field.updateEditingValue(TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length)));
  await t.pump();
}

/// Touche d'action du clavier sur le champ en cours.
Future<void> submitText(WidgetTester t, TextInputAction action) async {
  if (kDebugMode) return t.testTextInput.receiveAction(action);
  for (final e in find.byType(EditableText).evaluate()) {
    final field = (e as StatefulElement).state as EditableTextState;
    if (field.widget.focusNode.hasFocus) { field.performAction(action); break; }
  }
  await t.pump();
}

Future<void> goBack(WidgetTester t) async {
  // l'écran le plus haut de la pile porte le dernier bouton retour
  await pumpUntil(t, find.byType(BackButton)); // la transition peut ne pas avoir commencé
  await t.tap(find.byType(BackButton).last);
  await t.pump(const Duration(milliseconds: 600));
}

/// Ouvre le fil en plein écran, tenue après tenue. L'accueil montre « À la une » ; le plein écran s'ouvre
/// en touchant une tenue de la grille [mode] (0 : Pour toi, 1 : Abonnements).
Future<void> openFeed(WidgetTester t, {int mode = 0}) async {
  if (mode == 0 && find.byKey(const Key('feed.pager')).evaluate().isNotEmpty) return;
  await feedTab(t, 'feed.mode.$mode');
  final tile = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('feed.tile.') && !(w.key as ValueKey<String>).value.startsWith('feed.tile.save.'));
  await pumpUntil(t, tile);
  await t.tap(tile.first);
  await pumpUntil(t, find.byKey(const Key('feed.pager')));
  await t.pump(const Duration(milliseconds: 300));
}

/// Touche un onglet du fil (`feed.home`, `feed.mode.0`, `feed.mode.1`), en quittant d'abord le plein écran.
Future<void> feedTab(WidgetTester t, String key) async {
  if (find.byKey(const Key('feed.back')).evaluate().isNotEmpty) await tapKey(t, 'feed.back');
  await tapKey(t, key);
}

/// Ouvre un onglet du studio, même sorti de la rangée défilante (liste paresseuse : hors écran, il n'existe pas).
Future<void> tapTab(WidgetTester t, String name) async {
  final tab = find.byKey(Key('tab.$name'));
  final any = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('tab.'));
  await pumpUntil(t, any);
  final row = find.ancestor(of: any.first, matching: find.byType(Scrollable)).first;
  if (tab.evaluate().isEmpty) {
    await t.drag(row, const Offset(1000, 0));
    await t.pump(const Duration(milliseconds: 300));
  }
  if (tab.evaluate().isEmpty) {
    await t.drag(row, const Offset(-1000, 0));
    await t.pump(const Duration(milliseconds: 300));
  }
  await tapKey(t, 'tab.$name');
}

/// Sélectionne une pièce du Fit Builder : onglet de sa famille, défilement jusqu'à la tuile, tap.
Future<void> pickGarment(WidgetTester t, Map g) async {
  await tapTab(t, (g['family'] as String).toLowerCase());
  final tile = find.byKey(Key('garment.${g['id']}'));
  await pumpUntil(t, find.byKey(const Key('builder.grid')));
  await t.scrollUntilVisible(tile, 200, scrollable: find.descendant(of: find.byKey(const Key('builder.grid')), matching: find.byType(Scrollable)));
  // centre la tuile, sinon elle peut n'être visible qu'en partie
  await Scrollable.ensureVisible(t.element(tile), alignment: 0.5);
  await t.pump(const Duration(milliseconds: 300));
  await t.tap(tile);
  await t.pump(const Duration(milliseconds: 300));
}


/// Dernier message reçu par [email] avec cet objet, lu dans Mailpit comme on ouvrirait sa boîte (à côté de l'API, port 8025).
Future<String> mailTo(String email, String subject) async {
  final box = Dio(BaseOptions(baseUrl: '${Uri.parse(kDefaultApiBaseUrl).replace(port: 8025)}/api/v1'));
  for (var i = 0; i < 60; i++) {
    final found = (await box.get('/search', queryParameters: {'query': 'to:$email subject:"$subject"'})).data['messages'] as List;
    if (found.isNotEmpty) return (await box.get('/message/${found.first['ID']}')).data['Text'] as String;
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
  throw TestFailure('Message « $subject » jamais arrivé dans Mailpit pour $email');
}

/// Le code à 8 caractères d'un message « Ton code MUTATION ».
String codeIn(String text) => RegExp(r'^[0-9A-Z]{4}-[0-9A-Z]{4}\r?$', multiLine: true).firstMatch(text)!.group(0)!.trim();

/// Inscription complète depuis l'accueil, au clavier.
Future<void> register(WidgetTester t, String handle, {String password = 'mot-de-passe-e2e'}) async {
  await tapKey(t, 'welcome.register');
  await typeKey(t, 'register.email', '$handle@test.invalid');
  await typeKey(t, 'register.handle', handle);
  await typeKey(t, 'register.password', password);
  await typeKey(t, 'register.birth', '2003-04-12');
  await submitText(t, TextInputAction.done);
  for (final k in ['universe.workwear', 'terms', 'submit']) { await tapKey(t, 'register.$k', scroll: true); }
  await pumpUntil(t, find.byKey(const Key('nav.1')), timeout: const Duration(minutes: 1));
}

/// Les nouvelles d'une pièce se lisent d'abord dans une carte (D-070). « TOUT LIRE » rend les alertes ordinaires, avec leur lien vers l'arbre.
Future<void> alertRows(WidgetTester t, {Duration timeout = const Duration(seconds: 60)}) async {
  final cards = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('changes.'));
  await pumpUntil(t, cards, timeout: timeout);
  await tapKey(t, 'notif.readAll');
  for (var i = 0; i < 100 && cards.evaluate().isNotEmpty; i++) { await t.pump(const Duration(milliseconds: 100)); }
  expect(cards, findsNothing);
}

/// Déconnexion depuis l'onglet PROFIL : réglages, puis confirmation.
Future<void> logout(WidgetTester t) async {
  await tapKey(t, 'nav.2');
  await tapKey(t, 'profile.settings');
  await t.pump(const Duration(milliseconds: 400));
  await tapKey(t, 'profile.logout');
  await tapKey(t, 'logout.confirm');
  await pumpUntil(t, find.byKey(const Key('welcome.login')));
}

/// Capture d'écran privée (si SHOTS_DIR est défini, ex. en local sous Linux) — sans effet sinon.
/// [pixelRatio] : taille du PNG par rapport aux pixels physiques (0,5 par défaut, suffisant en CI).
/// SHOTS_PREFIX : préfixe du nom de fichier (ex. `petit-`), pour enchaîner plusieurs formats sur le même collecteur.
/// SHOTS_PLEIN=true : taille réelle de l'écran, pour une galerie.
Future<void> shot(WidgetTester t, String name, {double pixelRatio = const bool.fromEnvironment('SHOTS_PLEIN') ? 1 : 0.5}) async {
  name = '${const String.fromEnvironment('SHOTS_PREFIX')}$name';
  const dir = String.fromEnvironment('SHOTS_DIR');
  const runner = bool.fromEnvironment('SHOTS_ON_RUNNER');
  if (dir.isEmpty && !runner) return;
  await t.pump(const Duration(milliseconds: 300));
  await t.runAsync(() async {
    final view = t.binding.renderViews.first;
    // `debugLayer` est nul hors du mode debug : les APK de profil servent aux émulateurs sans accélération.
    // ignore: invalid_use_of_protected_member
    final layer = view.layer! as OffsetLayer;
    // Le calque racine est en pixels physiques (après l'échelle devicePixelRatio).
    final img = await layer.toImage(Offset.zero & (view.size * t.view.devicePixelRatio), pixelRatio: pixelRatio);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    if (png == null) throw TestFailure('Capture vide pour $name');
    final bytes = png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
    if (runner) {
      // Adresse de boucle locale de la machine hôte vue par l’émulateur.
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
      try {
        final request = await client.putUrl(Uri.http('10.0.2.2:37658', '/$name.png'));
        request.contentLength = bytes.length;
        request.add(bytes);
        final response = await request.close().timeout(const Duration(seconds: 15));
        await response.drain<void>();
        expect(response.statusCode, HttpStatus.created, reason: name);
      } finally {
        client.close(force: true);
      }
    } else {
      await Directory(dir).create(recursive: true);
      await File('$dir/$name.png').writeAsBytes(bytes);
    }
  });
}
