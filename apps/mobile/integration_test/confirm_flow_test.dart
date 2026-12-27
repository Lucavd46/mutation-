// Inscription confirmée par un code (D-061, D-062), message lu dans Mailpit : code faux, renvoi, ancien code refusé, bon code, usage unique.
// Serveur à lancer avec EMAIL_CONFIRMATION=on et SMTP_URL=smtp://127.0.0.1:1025, sur une base jetable. Jamais d'envoi réel.
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/app.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/config.dart';
import 'package:mutation/core/session.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('inscription confirmée par un code reçu dans Mailpit', timeout: Timeout.none, (t) async {
    phoneOnLinux(t);
    final dio = Dio(BaseOptions(baseUrl: '$kDefaultApiBaseUrl/v1', validateStatus: (_) => true));
    final handle = 'code_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}', email = '$handle@test.invalid';
    Finder key(String k) => find.byKey(Key(k));
    Future<void> capture(String name) async {
      await t.pump(const Duration(milliseconds: 500));
      await shot(t, name);
      debugPrint('ÉCRAN $name');
    }
    /// Le champ a perdu le curseur avec le bouton : on le touche avant d'écrire, comme une personne, et on relit ce qui s'affiche.
    Future<void> type(String code) async {
      for (var i = 0; i < 5; i++) {
        await tapKey(t, 'confirm.code');
        await typeKey(t, 'confirm.code', code);
        if (t.widget<TextField>(key('confirm.code')).controller!.text == code) return;
      }
      throw TestFailure('Le code ne s\'écrit pas dans le champ');
    }
    Future<void> submit(String code, String expected) async {
      await type(code);
      await tapKey(t, 'confirm.submit');
      await pumpUntil(t, find.textContaining(expected));
    }
    try {
      await t.pumpWidget(ProviderScope(retry: networkRetry, overrides: [tokenStoreProvider.overrideWithValue(TokenStore())], child: const MutationApp()));
      await tapKey(t, 'welcome.register');
      await typeKey(t, 'register.email', email);
      await typeKey(t, 'register.handle', handle);
      await typeKey(t, 'register.password', 'mot-de-passe-e2e');
      await typeKey(t, 'register.birth', '2003-04-12');
      await t.testTextInput.receiveAction(TextInputAction.done);
      for (final k in ['universe.workwear', 'terms', 'submit']) { await tapKey(t, 'register.$k', scroll: true); }
      await pumpUntil(t, key('confirm.code'), timeout: const Duration(minutes: 1));
      await capture('code-01-message-parti');
      expect((await dio.post('/auth/login', data: {'email': email, 'password': 'mot-de-passe-e2e'})).statusCode, 401, reason: 'aucun compte avant le code');
      const subject = 'Ton code d\'inscription MUTATION';
      final first = codeIn(await mailTo(email, subject));
      await submit(first == '2222-2222' ? '3333-3333' : '2222-2222', 'Code faux');
      await capture('code-02-code-faux');
      await pumpUntil(t, find.text('RENVOYER UN CODE'), timeout: const Duration(minutes: 2));
      await tapKey(t, 'confirm.resend');
      await pumpUntil(t, find.textContaining('Nouveau code demandé'));
      await capture('code-03-renvoye');
      var second = first;
      for (var i = 0; i < 30 && second == first; i++) { await t.pump(const Duration(seconds: 1)); second = codeIn(await mailTo(email, subject)); }
      expect(second, isNot(first));
      await submit(first, 'Code faux');
      await type(second);
      await tapKey(t, 'confirm.submit');
      await pumpUntil(t, key('nav.1'), timeout: const Duration(minutes: 1));
      await capture('code-04-compte-cree');
      final again = await dio.post('/auth/register/confirm', data: {'email': email, 'code': second, 'password': 'mot-de-passe-e2e'});
      expect(again.statusCode, inInclusiveRange(400, 499), reason: 'un code ne sert qu\'une fois');
      debugPrint('CODE : inscription confirmée, usage unique vérifié');
      await t.pumpWidget(const SizedBox());
    } catch (e) {
      debugPrint('ÉCHEC : $e');
      await shot(t, 'code-99-echec');
      rethrow;
    }
  });
}
