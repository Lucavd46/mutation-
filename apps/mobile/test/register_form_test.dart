// Formulaire d'inscription : erreurs au bon moment, au bon endroit (audit UX F3, F4, F9, F10).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/core/theme.dart';
import 'package:mutation/features/auth/auth_screens.dart';
import 'builder_screen_test.dart' show FakeApi, loadFonts;

class _Api extends FakeApi {
  final sent = <String>[];
  @override
  Future<Me> register({required String email, required String password, required String handle, required String birthDate, required List<String> universes}) async {
    sent.add('$handle $birthDate');
    throw ApiError(409, 'HANDLE_TAKEN', 'Ce pseudo est déjà pris.');
  }
}

Finder _k(String k) => find.byKey(Key(k), skipOffstage: false);
/// Les fautes affichées, tous champs confondus.
List<String> _errors(WidgetTester t) => [
      for (final d in t.widgetList<InputDecorator>(find.byType(InputDecorator, skipOffstage: false))) ?d.decoration.errorText,
    ];

Future<_Api> _open(WidgetTester t, {Size size = const Size(412, 2000), double text = 1}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  final api = _Api();
  await t.pumpWidget(ProviderScope(
    overrides: [apiProvider.overrideWithValue(api)],
    child: MaterialApp.router(theme: buildTheme(), routerConfig: GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => const RegisterScreen())])),
  ));
  await t.pumpAndSettle();
  return api;
}

Future<void> _tap(WidgetTester t, String k) async {
  await t.pumpAndSettle(); // le champ qu'on vient de remplir finit de se montrer
  await t.ensureVisible(_k(k));
  await t.pumpAndSettle();
  await t.tap(_k(k));
  await t.pumpAndSettle();
}

Future<void> _fill(WidgetTester t, {String birth = '12/04/2003', String handle = 'neo'}) async {
  await t.enterText(_k('register.email'), 'neo@test.invalid');
  await t.enterText(_k('register.handle'), handle);
  await t.enterText(_k('register.password'), 'mot-de-passe');
  await t.enterText(_k('register.birth'), birth);
  await _tap(t, 'register.universe.skate');
}

void main() {
  setUpAll(loadFonts);

  testWidgets('F3 : la première lettre ne met rien en rouge ; un champ quitté ne signale que lui ; tout l\'est après l\'envoi', (t) async {
    await _open(t);
    await t.showKeyboard(_k('register.email'));
    await t.enterText(_k('register.email'), 'a');
    await t.pumpAndSettle();
    expect(_errors(t), isEmpty);
    await t.testTextInput.receiveAction(TextInputAction.next);
    await t.pumpAndSettle();
    expect(_errors(t), ['E-mail invalide']);
    await _tap(t, 'register.submit');
    expect(_errors(t), hasLength(4));
    // Après l'envoi, une faute corrigée disparaît tout de suite, sans perdre le clavier.
    await t.showKeyboard(_k('register.email'));
    await t.enterText(_k('register.email'), 'neo@test.invalid');
    await t.pumpAndSettle();
    expect(_errors(t), hasLength(3));
    expect(t.testTextInput.isVisible, isTrue);
  });

  testWidgets('F4 : JJ/MM/AAAA, barres ajoutées pendant la frappe, ancien format encore accepté', (t) async {
    final api = await _open(t);
    await _fill(t, birth: '');
    await _tap(t, 'register.terms');
    String shown() => t.widget<EditableText>(find.descendant(of: _k('register.birth'), matching: find.byType(EditableText))).controller.text;
    var typed = '';
    Future<void> type(String c) async {
      await t.enterText(_k('register.birth'), typed + c);
      typed = shown();
    }
    for (final c in '12042003'.split('')) { await type(c); }
    expect(typed, '12/04/2003');
    // Effacer reste possible jusqu'au bout, et une barre tapée à la main ne se double pas.
    await t.enterText(_k('register.birth'), '12/04');
    expect(shown(), '12/04');
    typed = '';
    await t.enterText(_k('register.birth'), '');
    for (final c in '12/04/2003'.split('')) { await type(c); }
    expect(typed, '12/04/2003');
    for (final ok in ['12/04/2003', '12042003', '12-04-2003', '12.04.2003', '2003-04-12']) {
      await t.enterText(_k('register.birth'), '');
      await t.enterText(_k('register.birth'), ok);
      await _tap(t, 'register.submit');
      expect(_errors(t), isEmpty, reason: ok);
      expect(api.sent.last, 'neo 2003-04-12', reason: ok); // le contrat ne change pas
    }
    expect(api.sent, hasLength(5));
  });

  testWidgets('F4 : date impossible ou moins de 15 ans signalées sous le champ, rien n\'est envoyé', (t) async {
    final api = await _open(t);
    await _fill(t);
    await _tap(t, 'register.terms');
    final now = DateTime.now().toUtc();
    String two(int v) => v.toString().padLeft(2, '0');
    final young = DateTime.utc(now.year - 15, now.month, now.day + 1), just = DateTime.utc(now.year - 15, now.month, now.day);
    for (final (typed, error) in [
      ('2003-02-31', 'Cette date n\'existe pas.'), ('31/02/2003', 'Cette date n\'existe pas.'), ('29/02/2003', 'Cette date n\'existe pas.'), ('12/13/2003', 'Cette date n\'existe pas.'), ('01/01/2999', 'Cette date n\'existe pas.'), ('01/01/1850', 'Cette date n\'existe pas.'),
      ('12/04/03', 'Écris JJ/MM/AAAA, par exemple 12/04/2003.'), ('avril', 'Écris JJ/MM/AAAA, par exemple 12/04/2003.'),
      ('${two(young.day)}/${two(young.month)}/${young.year}', 'MUTATION est ouvert à partir de 15 ans.'),
    ]) {
      await t.enterText(_k('register.birth'), '');
      await t.enterText(_k('register.birth'), typed);
      await _tap(t, 'register.submit');
      expect(_errors(t), [error], reason: typed);
    }
    expect(api.sent, isEmpty);
    await t.enterText(_k('register.birth'), '${two(just.day)}/${two(just.month)}/${just.year}'); // 15 ans aujourd'hui
    await _tap(t, 'register.submit');
    expect(api.sent, hasLength(1));
  });

  testWidgets('F9 : conditions oubliées, signalées sous la case sans couvrir le bouton', (t) async {
    final api = await _open(t, size: const Size(360, 640));
    await _fill(t);
    await _tap(t, 'register.submit');
    expect(api.sent, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
    final error = t.getRect(_k('register.termsError'));
    expect(error.top, greaterThanOrEqualTo(t.getRect(_k('register.terms')).bottom));
    expect(error.bottom, lessThanOrEqualTo(t.getRect(_k('register.submit')).top));
    expect(_k('register.submit').hitTestable(), findsOneWidget);
    await _tap(t, 'register.terms');
    expect(_k('register.termsError'), findsNothing);
    await _tap(t, 'register.submit');
    expect(api.sent, hasLength(1));
  });

  testWidgets('F10 : le pseudo refusé dit pourquoi, sans déborder (360×640, police ×1,3)', (t) async {
    final api = await _open(t, size: const Size(360, 640), text: 1.3);
    await _fill(t);
    await _tap(t, 'register.terms');
    for (final (typed, why) in [
      ('Léa', 'Sans accent ni espace'), ('le a', 'Sans accent ni espace'), ('lea_', 'Commence et finit par une lettre ou un chiffre'), ('.lea', 'Commence et finit par une lettre ou un chiffre'), ('ab', 'De 3 à 24 caractères'), ('le..a', 'Pas deux points de suite'),
    ]) {
      await t.enterText(_k('register.handle'), typed);
      await _tap(t, 'register.submit');
      expect(_errors(t), [contains(why)], reason: typed);
      expect(t.takeException(), isNull);
    }
    expect(api.sent, isEmpty);
    await t.enterText(_k('register.handle'), ' Lea.B_1 ');
    await _tap(t, 'register.submit');
    expect(api.sent, ['lea.b_1 2003-04-12']);
  });
}
