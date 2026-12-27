// Inscription confirmée par un code (D-061), dans l'app complète avec une API en mémoire.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/app.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/core/theme.dart';
import 'package:mutation/features/auth/confirm_screen.dart';
import 'builder_screen_test.dart' show loadFonts;
import 'open_feed.dart';

Map<String, dynamic> _user(String h) => {'id': 'u-$h', 'handle': h, 'displayName': h, 'level': 1, 'rank': 'rookie'};

class _Api extends Api {
  _Api() : super(baseUrl: 'http://127.0.0.1:9', store: TokenStore());
  String? account;
  final calls = <String>[], takenHandles = <String>{};
  bool lost = false, created = false; // réponse perdue alors que le compte est créé
  @override
  Future<Me> login(String email, String password, {bool cancelDeletion = false}) async {
    calls.add('login $email');
    if (!created) throw ApiError(401, 'INVALID_CREDENTIALS', 'x');
    account = 'neo'; accessToken = 'a'; refreshToken = 'r';
    return _me();
  }
  String? refuse; // code d'erreur imposé à la confirmation
  Me _me() => Me.fromJson({'user': _user(account!)});
  @override
  Future<void> loadTokens() async {}
  @override
  Future<Me> me() async => _me();
  @override
  Future<Me?> register({required String email, required String password, required String handle, required String birthDate, required List<String> universes}) async {
    calls.add('register $email $handle $birthDate');
    return null; // 202
  }
  @override
  Future<void> resendSignupCode(String email) async => calls.add('resend $email');
  @override
  Future<Me> confirmSignup(String email, String code, String password, {String? handle}) async {
    calls.add('confirm $email $code $password${handle == null ? '' : ' $handle'}');
    if (refuse != null) throw ApiError(refuse == 'RATE_LIMITED' ? 429 : 409, refuse!, ApiError.humanize(refuse!, 'Trop de demandes. Réessaie dans un moment.'));
    if (lost) { lost = false; created = true; throw ApiError(0, 'NETWORK', 'Serveur injoignable.'); }
    if (created || code != 'AB12-CD34') throw ApiError(422, 'SIGNUP_CODE_INVALID', 'Code faux ou expiré.');
    if (takenHandles.contains(handle ?? 'neo')) throw ApiError(409, 'HANDLE_TAKEN', 'Ce pseudo est déjà pris.');
    account = handle ?? 'neo'; accessToken = 'a'; refreshToken = 'r';
    return _me();
  }
  Outfit _o(String id) => Outfit.fromJson({
        'id': id, 'rootId': id, 'lineageCode': 'MT-$id', 'author': _user('enzo'),
        'items': [for (final (i, f) in ['TOP', 'BOTTOM', 'FOOTWEAR'].indexed) {'id': '$i', 'garment': {'id': '$id-g$i', 'name': 'p$i', 'category': 'x', 'family': f, 'image': null}}],
        'counters': {'likes': 5}, 'publishedAt': '2026-12-20T10:00:00Z', 'viewer': {'liked': false, 'canMutate': account != null},
      });
  @override
  Future<(List<Outfit>, String?)> feed({String? cursor, bool following = false, bool dailyDrop = false}) async => ([_o('o1')], null);
  @override
  Future<Outfit> outfit(String id) async => _o(id);
  @override
  Future<List<Garment>> catalog() async => [];
  @override
  Future<int> unreadCount() async => 0;
  @override
  Future<Map<String, dynamic>> currentDrop() async => throw ApiError(404, 'NOT_FOUND', 'Aucun Drop');
}

Finder _k(String k) => find.byKey(Key(k));
Future<void> _settle(WidgetTester t) async { for (var i = 0; i < 8; i++) { await t.pump(const Duration(milliseconds: 200)); } }
Future<void> _tap(WidgetTester t, String k) async {
  await _settle(t); // le champ qu'on vient de remplir finit de se montrer
  final f = find.byKey(Key(k), skipOffstage: false);
  if (f.hitTestable().evaluate().isEmpty) await t.ensureVisible(f.last);
  await t.pump();
  await t.tap(_k(k).last);
  await _settle(t);
}
Future<void> _end(WidgetTester t) async { await t.pumpWidget(const SizedBox()); await t.pump(const Duration(minutes: 2)); }
Future<void> _frame(WidgetTester t, Size size, double text) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}

/// De l'accueil à l'écran du code, en passant par MUTER comme un invité.
Future<_Api> _toCode(WidgetTester t, {Size size = const Size(411, 891), double text = 1}) async {
  await _frame(t, size, text);
  final api = _Api();
  await t.pumpWidget(ProviderScope(retry: networkRetry, overrides: [apiProvider.overrideWithValue(api)], child: const MutationApp()));
  await _settle(t);
  await _tap(t, 'welcome.explore');
  await openFeed(t);
  await _tap(t, 'feed.mutate.o1');
  await t.enterText(_k('register.email'), 'neo@test.invalid');
  await t.enterText(_k('register.handle'), 'neo');
  await t.enterText(_k('register.password'), 'mot-de-passe');
  await t.enterText(_k('register.birth'), '12/04/2003');
  await _tap(t, 'register.universe.skate');
  await _tap(t, 'register.terms');
  await _tap(t, 'register.submit');
  expect(_k('confirm.code'), findsOneWidget);
  return api;
}

/// L'écran seul, avec une inscription d'un âge donné.
Future<_Api> _alone(WidgetTester t, PendingSignup s) async {
  await _frame(t, const Size(411, 891), 1);
  final api = _Api();
  await t.pumpWidget(ProviderScope(overrides: [apiProvider.overrideWithValue(api)], child: MaterialApp.router(theme: buildTheme(), routerConfig: GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => ConfirmEmailScreen(signup: s))]))));
  await _settle(t);
  return api;
}
PendingSignup _aged(Duration d) => PendingSignup(email: 'neo@test.invalid', password: 'mot-de-passe', handle: 'neo', sentAt: DateTime.now().subtract(d));
String _error(WidgetTester t) => t.widget<Text>(_k('confirm.error')).data!;
Future<void> _code(WidgetTester t, String code) async { await t.enterText(_k('confirm.code'), code); await _tap(t, 'confirm.submit'); }

void main() {
  setUpAll(loadFonts);

  testWidgets('Invité → MUTER → inscription → code → la tenue choisie s\'ouvre (B-038), retour au fil', (t) async {
    final api = await _toCode(t);
    expect(find.textContaining('neo@test.invalid'), findsOneWidget);
    expect(api.account, isNull);
    await _code(t, 'AB12');
    expect(_error(t), 'Le code compte 8 caractères.');
    expect(api.calls, ['register neo@test.invalid neo 2003-04-12']);
    await _code(t, 'AB12-CD34');
    expect(api.calls.last, 'confirm neo@test.invalid AB12-CD34 mot-de-passe');
    expect(_k('keep.o1-g0'), findsOneWidget);
    ProviderScope.containerOf(t.element(find.byType(MutationApp))).read(routerProvider).pop();
    await _settle(t);
    await openFeed(t);
    expect(_k('feed.mutate.o1'), findsOneWidget);
    expect(_k('register.email'), findsNothing);
    await _end(t);
  });

  testWidgets('Code faux : essais restants, puis trop d\'essais ; expiré : dit tel quel', (t) async {
    await _alone(t, _aged(const Duration(minutes: 2)));
    for (final left in ['encore 4 essais', 'encore 3 essais', 'encore 2 essais', 'encore 1 essai.']) {
      await _code(t, 'ZZZZ-ZZZZ');
      expect(_error(t), contains(left));
    }
    await _code(t, 'ZZZZ-ZZZZ');
    expect(_error(t), contains('Trop d\'essais'));
    await _tap(t, 'confirm.resend');
    await _code(t, 'ZZZZ-ZZZZ');
    expect(_error(t), contains('encore 4 essais')); // un nouveau code, cinq nouveaux essais
    await _end(t);
    await _alone(t, _aged(const Duration(minutes: 16)));
    await _code(t, 'ZZZZ-ZZZZ');
    expect(_error(t), 'Ce code a expiré. Demandes-en un nouveau.');
    await _end(t);
  });

  testWidgets('Réponse perdue après une confirmation réussie : le second essai ouvre le compte créé', (t) async {
    final api = await _toCode(t);
    await _code(t, 'ZZZZ-ZZZZ');
    expect(api.calls.where((c) => c.startsWith('login')), isEmpty, reason: 'un simple code faux n\'essaie pas de connexion');
    api.lost = true;
    await _code(t, 'AB12-CD34');
    expect(_error(t), contains('Serveur injoignable'));
    await _tap(t, 'confirm.submit');
    expect(api.calls.last, 'login neo@test.invalid');
    expect(_k('keep.o1-g0'), findsOneWidget);
    await _end(t);
  });

  testWidgets('Renvoi : délai affiché, bouton inactif jusqu\'au bout, puis nouveau code', (t) async {
    final api = await _alone(t, _aged(Duration.zero));
    expect(find.textContaining(RegExp(r'Renvoyer un code dans (60|5\d) s')), findsOneWidget);
    await _tap(t, 'confirm.resend');
    expect(api.calls, isEmpty);
    await _end(t);
    final ready = await _alone(t, _aged(const Duration(seconds: 61)));
    expect(find.text('Renvoyer un code'), findsOneWidget);
    await _tap(t, 'confirm.resend');
    expect(ready.calls, ['resend neo@test.invalid']);
    expect(find.textContaining('Nouveau code demandé'), findsOneWidget);
    expect(find.textContaining('Renvoyer un code dans'), findsOneWidget);
    await _end(t);
  });

  testWidgets('Pseudo pris entre-temps : on en choisit un autre avec le même code', (t) async {
    final api = await _toCode(t);
    api.takenHandles.add('neo');
    await _code(t, 'AB12-CD34');
    expect(_error(t), contains('ton code reste valable'));
    await t.enterText(_k('confirm.handle'), 'ne');
    await _tap(t, 'confirm.submit');
    expect(_error(t), startsWith('Pseudo : '));
    expect(api.calls.where((c) => c.startsWith('confirm')), hasLength(1));
    await t.enterText(_k('confirm.handle'), 'Neo.Bis');
    await _tap(t, 'confirm.submit');
    expect(api.calls.last, 'confirm neo@test.invalid AB12-CD34 mot-de-passe neo.bis');
    expect(_k('keep.o1-g0'), findsOneWidget);
    await _end(t);
  });

  testWidgets('Trop de demandes et inscription remplacée : messages du serveur, sans perdre d\'essai', (t) async {
    final api = await _alone(t, _aged(const Duration(minutes: 1)));
    api.refuse = 'RATE_LIMITED';
    await _code(t, 'AB12-CD34');
    expect(_error(t), contains('Trop de demandes'));
    api.refuse = 'SIGNUP_REPLACED';
    await _code(t, 'AB12-CD34');
    expect(_error(t), contains('valide-le de nouveau'));
    api.refuse = null;
    await _code(t, 'ZZZZ-ZZZZ');
    expect(_error(t), contains('encore 4 essais'));
    await _end(t);
  });

  testWidgets('Retour Android et « Changer d\'adresse » : formulaire encore rempli, code en attente repris', (t) async {
    final api = await _toCode(t);
    await t.binding.handlePopRoute();
    await _settle(t);
    expect(_k('confirm.code'), findsNothing);
    expect(t.widget<EditableText>(find.descendant(of: _k('register.email'), matching: find.byType(EditableText))).controller.text, 'neo@test.invalid');
    await _tap(t, 'register.code'); // revenu par erreur : pas de nouvel envoi
    expect(_k('confirm.code'), findsOneWidget);
    expect(api.calls, hasLength(1));
    await _tap(t, 'confirm.back');
    await t.ensureVisible(_k('register.email'));
    await t.enterText(_k('register.email'), 'autre@test.invalid');
    await _settle(t);
    expect(_k('register.code'), findsNothing); // ce code n'est pas pour cette adresse
    await _tap(t, 'register.submit');
    expect(api.calls.last, 'register autre@test.invalid neo 2003-04-12');
    expect(find.textContaining('autre@test.invalid'), findsOneWidget);
    await _end(t);
  });

  for (final (size, text) in [(const Size(360, 640), 1.0), (const Size(360, 640), 1.3), (const Size(320, 568), 1.0), (const Size(412, 892), 2.0)]) {
    testWidgets('${size.width.toInt()}×${size.height.toInt()} police ×$text, clavier ouvert : tout est construit et atteignable', (t) async {
      final api = await _toCode(t, size: size, text: text);
      api.takenHandles.add('neo');
      await t.tap(_k('confirm.code'));
      t.view.viewInsets = const FakeViewPadding(bottom: 300);
      await _settle(t);
      expect(t.takeException(), isNull);
      expect(t.getRect(_k('confirm.code')).bottom, lessThanOrEqualTo(size.height - 300), reason: 'champ caché par le clavier');
      for (final k in ['confirm.submit', 'confirm.resend', 'confirm.back']) { expect(_k(k), findsOneWidget, reason: k); }
      await _code(t, 'AB12-CD34');
      expect(_k('confirm.handle'), findsOneWidget);
      expect(t.getRect(_k('confirm.error')).bottom, lessThanOrEqualTo(size.height - 300 + 1), reason: 'message caché par le clavier');
      expect(t.takeException(), isNull);
      await t.enterText(_k('confirm.handle'), 'neo.bis');
      await _tap(t, 'confirm.submit');
      expect(api.account, 'neo.bis');
      t.view.viewInsets = FakeViewPadding.zero;
      await _end(t);
    });
  }

  testWidgets('/confirm sans inscription en mémoire : retour au formulaire, destination gardée', (t) async {
    await _frame(t, const Size(411, 891), 1);
    await t.pumpWidget(ProviderScope(overrides: [apiProvider.overrideWithValue(_Api())], child: const MutationApp()));
    await _settle(t);
    final router = ProviderScope.containerOf(t.element(find.byType(MutationApp))).read(routerProvider)..go('/confirm?next=/mutate/o1');
    await _settle(t);
    expect(_k('register.email'), findsOneWidget);
    expect(router.state.uri.toString(), '/register?next=%2Fmutate%2Fo1');
    await _end(t);
  });
}
