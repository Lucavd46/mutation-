import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/api.dart';
import '../../core/next_route.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/ui.dart';
import 'auth_screens.dart' show AuthHeader, PwdEye;

Widget _error(String? text, String key) => text == null
    ? const SizedBox.shrink()
    : Padding(padding: const EdgeInsets.only(top: 10), child: Semantics(liveRegion: true, child: Text(text, key: Key(key), style: MuText.sm.copyWith(color: MuColors.red))));

/// Mot de passe oublié : l'adresse, puis le code reçu et le nouveau mot de passe (D-055).
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.next, this.email = ''});
  final String? next;
  final String email;
  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotState();
}

class _ForgotState extends ConsumerState<ForgotPasswordScreen> {
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController(), _pwd = TextEditingController();
  bool _sent = false, _busy = false, _showPwd = false;
  String? _problem;

  @override
  void dispose() {
    for (final c in [_email, _code, _pwd]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() { _busy = true; _problem = null; });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _problem = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _send() {
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim())) return setState(() => _problem = 'E-mail invalide.');
    _run(() async {
      await ref.read(apiProvider).forgotPassword(_email.text.trim());
      if (!mounted) return;
      if (_sent) showNote(context, 'Nouveau code demandé. L\'ancien ne marche plus.');
      setState(() { _sent = true; _code.clear(); });
    });
  }

  void _reset() {
    if (_code.text.replaceAll(RegExp(r'[^0-9A-Za-z]'), '').length != 8) return setState(() => _problem = 'Le code compte 8 caractères.');
    if (_pwd.text.length < 10) return setState(() => _problem = 'Mot de passe : 10 caractères minimum.');
    final router = GoRouter.of(context), api = ref.read(apiProvider), session = ref.read(sessionProvider.notifier);
    final email = _email.text.trim(), password = _pwd.text;
    _run(() async {
      await api.resetPassword(email, _code.text.trim(), password);
      TextInput.finishAutofillContext();
      try {
        await session.login(email, password);
      } on ApiError {
        // Mot de passe changé, mais connexion à finir à la main (réseau, suppression demandée…).
        router.pushReplacement(authRoute('/login', widget.next));
        rethrow;
      }
      await openAfterAuth(router, api, widget.next);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: SafeArea(
          // Pas de ListView : clavier ouvert, les boutons sous le bord ne seraient pas construits (TalkBack, tests).
          child: AutofillGroup(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(MuSpace.xl, 0, MuSpace.xl, MuSpace.xxl), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const AuthHeader('Mot de passe oublié', 'Nouveau\ndépart'),
            const SizedBox(height: 16),
            if (!_sent) ...[
              Text('Donne l\'e-mail de ton compte. Tu recevras un code, valable 15 minutes.', style: MuText.body),
              const SizedBox(height: 20),
              TextField(key: const Key('forgot.email'), controller: _email, keyboardType: TextInputType.emailAddress, autocorrect: false, textInputAction: TextInputAction.done, autofillHints: const [AutofillHints.email], style: MuText.body, decoration: const InputDecoration(labelText: 'E-mail'), onSubmitted: (_) => _send()),
              _error(_problem, 'forgot.error'),
              const SizedBox(height: 24),
              MuButton('Recevoir un code', key: const Key('forgot.send'), loading: _busy, onPressed: _send),
            ] else ...[
              // Même message que le compte existe ou non.
              Semantics(liveRegion: true, child: Text('Si un compte existe avec ${_email.text.trim()}, un code vient de partir. Regarde aussi dans les indésirables.', key: const Key('forgot.sent'), style: MuText.body)),
              const SizedBox(height: 20),
              TextField(key: const Key('forgot.code'), controller: _code, autocorrect: false, enableSuggestions: false, textCapitalization: TextCapitalization.characters, textInputAction: TextInputAction.next, autofillHints: const [AutofillHints.oneTimeCode], style: MuText.h1.copyWith(fontFeatures: MuFonts.figures, letterSpacing: 3), decoration: const InputDecoration(labelText: 'Code reçu')),
              const SizedBox(height: 12),
              TextField(key: const Key('forgot.password'), controller: _pwd, obscureText: !_showPwd, textInputAction: TextInputAction.done, autofillHints: const [AutofillHints.newPassword], style: MuText.body,
                  decoration: InputDecoration(labelText: 'Nouveau mot de passe (10 caractères min.)', suffixIcon: PwdEye(_showPwd, () => setState(() => _showPwd = !_showPwd))), onSubmitted: (_) => _reset()),
              _error(_problem, 'forgot.error'),
              const SizedBox(height: 12),
              Text('Tes autres appareils seront déconnectés.', style: MuText.sm),
              const SizedBox(height: 20),
              MuButton('Changer le mot de passe', key: const Key('forgot.reset'), loading: _busy, onPressed: _reset),
              const SizedBox(height: 12),
              MuButton('Renvoyer un code', key: const Key('forgot.resend'), primary: false, onPressed: _busy ? null : _send),
              const SizedBox(height: 12),
              MuButton('Changer d\'adresse', key: const Key('forgot.back'), primary: false, onPressed: _busy ? null : () => setState(() { _sent = false; _problem = null; })),
            ],
          ]))),
        ),
      );
}

/// Suppression du compte : ce qui part, ce qui reste, puis le mot de passe (D-054).
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});
  @override
  ConsumerState<DeleteAccountScreen> createState() => _DeleteAccountState();
}

class _DeleteAccountState extends ConsumerState<DeleteAccountScreen> {
  final _pwd = TextEditingController();
  bool _busy = false, _showPwd = false;
  String? _problem;

  @override
  void dispose() {
    _pwd.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_pwd.text.isEmpty) return setState(() => _problem = 'Saisis ton mot de passe pour confirmer.');
    setState(() { _busy = true; _problem = null; });
    final router = GoRouter.of(context);
    try {
      await ref.read(sessionProvider.notifier).deleteAccount(_pwd.text);
      router.go('/welcome');
    } catch (e) {
      if (mounted) setState(() => _problem = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static const _facts = [
    (MuIcons.hide, 'Tout de suite', 'Ton profil et tes tenues disparaissent pour les autres, et toutes tes sessions se ferment.'),
    (MuIcons.history, 'Pendant 30 jours', 'Tu peux tout récupérer : reconnecte-toi et choisis « Rétablir mon compte ».'),
    (MuIcons.delete, 'Ensuite, sans retour', 'Compte, tenues, photos du dressing, favoris, collections et progression sont effacés.'),
    (MuIcons.tree, 'Ce qui reste', 'Si d\'autres stylistes ont muté tes tenues, leur place dans la lignée reste, anonyme et sans ta photo.'),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: SafeArea(
          // Pas de ListView : sur un petit écran, le champ sous le bord ne serait pas encore construit (TalkBack, tests).
          child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(MuSpace.xl, 0, MuSpace.xl, MuSpace.xxl), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const AuthHeader('Réglages', 'Supprimer\nton compte'),
            const SizedBox(height: 20),
            for (final (icon, title, text) in _facts)
              Padding(
                padding: const EdgeInsets.only(bottom: MuSpace.lg),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(icon, size: 22, color: MuColors.tx2),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: MuText.h2), const SizedBox(height: 2), Text(text, style: MuText.body.copyWith(color: MuColors.tx2))])),
                ]),
              ),
            const SizedBox(height: 4),
            TextField(key: const Key('delete.password'), controller: _pwd, obscureText: !_showPwd, textInputAction: TextInputAction.done, autofillHints: const [AutofillHints.password], style: MuText.body,
                decoration: InputDecoration(labelText: 'Ton mot de passe', suffixIcon: PwdEye(_showPwd, () => setState(() => _showPwd = !_showPwd)))),
            _error(_problem, 'delete.error'),
            const SizedBox(height: 20),
            MuButton('Garder mon compte', key: const Key('delete.keep'), onPressed: _busy ? null : () => context.canPop() ? context.pop() : context.go('/')),
            const SizedBox(height: 12),
            MuButton('Supprimer mon compte', key: const Key('delete.confirm'), primary: false, loading: _busy, onPressed: _submit),
          ])),
        ),
      );
}
