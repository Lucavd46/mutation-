import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/api.dart';
import '../../core/next_route.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/ui.dart';
import 'auth_screens.dart' show AuthHeader;
import 'register_fields.dart';

/// Inscription qui attend son code. En mémoire seulement : le mot de passe ne va ni dans une adresse d'écran ni sur le disque.
class PendingSignup {
  PendingSignup({required this.email, required this.password, required this.handle, DateTime? sentAt}) : sentAt = sentAt ?? DateTime.now();
  static const resendAfter = Duration(seconds: 60), codeLife = Duration(minutes: 15), tries = 5;
  final String email, password, handle;
  DateTime sentAt;
  int triesLeft = tries;

  void renewed() {
    sentAt = DateTime.now();
    triesLeft = tries;
  }

  Duration get _age => DateTime.now().difference(sentAt);
  bool get expired => _age >= codeLife;
  int get wait => (resendAfter - _age).inSeconds.clamp(0, resendAfter.inSeconds);
}

/// Dernière étape de l'inscription : le code reçu par e-mail crée le compte (D-061).
class ConfirmEmailScreen extends ConsumerStatefulWidget {
  const ConfirmEmailScreen({super.key, required this.signup, this.next});
  final PendingSignup signup;
  /// Écran demandé par l'invité avant de s'inscrire (B-038).
  final String? next;
  @override
  ConsumerState<ConfirmEmailScreen> createState() => _ConfirmState();
}

class _ConfirmState extends ConsumerState<ConfirmEmailScreen> {
  final _code = TextEditingController();
  late final _handle = TextEditingController(text: _s.handle);
  final _errorBox = GlobalKey();
  Timer? _tick;
  bool _busy = false, _askHandle = false;
  /// Réseau coupé pendant une confirmation : le compte existe peut-être déjà, le même code serait alors refusé.
  bool _maybeDone = false;
  String? _problem;

  PendingSignup get _s => widget.signup;

  @override
  void initState() {
    super.initState();
    _countDown();
  }

  void _countDown() {
    _tick?.cancel();
    if (_s.wait == 0) return;
    _tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_s.wait == 0) t.cancel();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _code.dispose();
    _handle.dispose();
    super.dispose();
  }

  /// Le serveur donne une seule réponse, pour ne rien dire d'une adresse ; l'app sait, elle, ce que cette personne a fait.
  String _refused() {
    if (_s.expired) return 'Ce code a expiré. Demandes-en un nouveau.';
    if (_s.triesLeft > 0) _s.triesLeft--;
    if (_s.triesLeft == 0) return 'Trop d\'essais : ce code ne marche plus. Demandes-en un nouveau.';
    return 'Code faux. Vérifie-le : encore ${_s.triesLeft} essai${_s.triesLeft > 1 ? 's' : ''}.';
  }

  /// Clavier ouvert sur un petit écran, le message naît sous le bord : on y défile.
  void _fail(String text) {
    setState(() => _problem = text);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _errorBox.currentContext;
      if (box != null) Scrollable.ensureVisible(box, alignment: 1, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() { _busy = true; _problem = null; });
    try {
      await action();
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.code == 'HANDLE_TAKEN') _askHandle = true;
      _fail(switch (e.code) {
        'SIGNUP_CODE_INVALID' => _refused(),
        'HANDLE_TAKEN' => 'Ce pseudo vient d\'être pris. Choisis-en un autre : ton code reste valable.',
        _ => '$e',
      });
    } catch (e) {
      if (mounted) _fail('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _confirm() {
    if (_busy) return;
    if (_code.text.replaceAll(RegExp(r'[^0-9A-Za-z]'), '').length != 8) return _fail('Le code compte 8 caractères.');
    final handle = _handle.text.trim().toLowerCase();
    if (_askHandle && handleProblem(handle) != null) return _fail('Pseudo : ${handleProblem(handle)}');
    final router = GoRouter.of(context), api = ref.read(apiProvider), session = ref.read(sessionProvider.notifier), next = widget.next;
    _run(() async {
      try {
        await session.confirmSignup(_s.email, _code.text.trim(), _s.password, handle: _askHandle ? handle : null);
      } on ApiError catch (e) {
        if (e.code == 'NETWORK') _maybeDone = true;
        if (e.code != 'SIGNUP_CODE_INVALID' || !_maybeDone) rethrow;
        try {
          await session.login(_s.email, _s.password);
        } catch (_) {
          throw e; // pas de compte : c'est bien le code qui est faux
        }
      }
      TextInput.finishAutofillContext();
      await openAfterAuth(router, api, next);
    });
  }

  void _resend() => _run(() async {
        await ref.read(apiProvider).resendSignupCode(_s.email);
        _s.renewed();
        if (!mounted) return;
        _code.clear();
        _countDown();
        showNote(context, 'Nouveau code demandé. L\'ancien ne marche plus.');
      });

  @override
  Widget build(BuildContext context) {
    final wait = _s.wait;
    return PopScope(canPop: !_busy, child: Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        // Pas de ListView : clavier ouvert, les boutons sous le bord ne seraient pas construits (B-066).
        child: AutofillGroup(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(MuSpace.xl, 0, MuSpace.xl, MuSpace.xxl), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const AuthHeader('Nouveau compte', 'Confirme\nton e-mail'),
          const SizedBox(height: 16),
          // Même message que l'adresse ait déjà un compte ou non : seul l'e-mail le dit.
          Semantics(liveRegion: true, child: Text('Un message vient de partir à ${_s.email}. Saisis le code qu\'il contient, valable 15 minutes. Regarde aussi dans les indésirables.', key: const Key('confirm.sent'), style: MuText.body)),
          const SizedBox(height: 20),
          TextField(key: const Key('confirm.code'), controller: _code, autocorrect: false, enableSuggestions: false, textCapitalization: TextCapitalization.characters, textInputAction: _askHandle ? TextInputAction.next : TextInputAction.done, autofillHints: const [AutofillHints.oneTimeCode], style: MuText.h1.copyWith(fontFeatures: MuFonts.figures, letterSpacing: 3), decoration: const InputDecoration(labelText: 'Code reçu'), onSubmitted: _askHandle ? null : (_) => _confirm()),
          if (_askHandle) ...[
            const SizedBox(height: 12),
            TextField(key: const Key('confirm.handle'), controller: _handle, autocorrect: false, textInputAction: TextInputAction.done, style: MuText.body, decoration: const InputDecoration(labelText: 'Nouveau pseudo', prefixText: '@'), onSubmitted: (_) => _confirm()),
          ],
          if (_problem != null)
            Padding(key: _errorBox, padding: const EdgeInsets.only(top: 10), child: Semantics(liveRegion: true, child: Text(_problem!, key: const Key('confirm.error'), style: MuText.sm.copyWith(color: MuColors.red)))),
          const SizedBox(height: 20),
          MuButton('Créer mon compte', key: const Key('confirm.submit'), loading: _busy, onPressed: _confirm),
          const SizedBox(height: 12),
          MuButton(wait > 0 ? 'Renvoyer un code dans $wait s' : 'Renvoyer un code', key: const Key('confirm.resend'), primary: false, onPressed: _busy || wait > 0 ? null : _resend),
          const SizedBox(height: 12),
          // Le formulaire est resté dessous, déjà rempli.
          MuButton('Changer d\'adresse', key: const Key('confirm.back'), primary: false, onPressed: _busy ? null : () => context.pop()),
        ]))),
      ),
    ));
  }
}
