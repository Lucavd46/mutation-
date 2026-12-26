import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/api.dart';
import '../../core/next_route.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/date.dart';
import '../../widgets/ui.dart';
import 'confirm_screen.dart';
import 'register_fields.dart';

const kUniverses = <(String, String)>[
  ('streetwear', 'Streetwear'), ('y2k', 'Y2K'), ('archive', 'Archive'), ('opium', 'Opium'), ('skate', 'Skate'),
  ('workwear', 'Workwear'), ('gorpcore', 'Gorpcore'), ('minimal', 'Minimaliste'), ('techwear', 'Techwear'),
  ('luxe', 'Luxury streetwear'), ('oldschool', 'Old school'), ('football', 'Football culture'), ('japan', 'Japanese streetwear'),
];

class AuthHeader extends StatelessWidget {
  const AuthHeader(this.kicker, this.title, {super.key});
  final String kicker, title;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(kicker, style: MuText.mono.copyWith(color: MuColors.acc)),
        const SizedBox(height: 6),
        Text(title, style: MuText.d1),
      ]);
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key, this.next});
  /// Écran demandé par l'invité, rouvert après l'inscription.
  final String? next;
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterState();
}

class _RegisterState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController(), _handle = TextEditingController(), _pwd = TextEditingController(), _birth = TextEditingController();
  final _universes = <String>[];
  bool _terms = false, _busy = false, _showPwd = false, _tried = false, _termsMissing = false;
  String? _universeError;
  /// Inscription envoyée, code pas encore saisi : revenir ici par erreur n'oblige pas à en demander un autre.
  PendingSignup? _pending;
  bool get _codeWaits => _pending != null && !_pending!.expired && _pending!.email == _email.text.trim();

  bool get _typed => [_email, _handle, _pwd, _birth].any((c) => c.text.isNotEmpty) || _universes.isNotEmpty;

  Future<void> _leave() async {
    final quit = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('ABANDONNER L\'INSCRIPTION ?', style: MuText.d3),
        content: const Text('Ce que tu as saisi sera perdu.', style: MuText.body),
        actions: [
          MuButton('Continuer', key: const Key('register.stay'), expand: false, onPressed: () => Navigator.pop(d, false)),
          MuButton('Abandonner', key: const Key('register.leave'), primary: false, expand: false, onPressed: () => Navigator.pop(d, true)),
        ],
        actionsOverflowButtonSpacing: 8,
      ),
    );
    if (quit == true && mounted) context.canPop() ? context.pop() : context.go('/welcome');
  }

  void _accept(bool v) => setState(() { _terms = v; if (v) _termsMissing = false; });

  Future<void> _enterCode() async {
    await context.push(authRoute('/confirm', widget.next), extra: _pending);
    if (mounted) setState(() {}); // le bouton du code dépend du temps restant
  }

  Future<void> _submit() async {
    final valid = _form.currentState!.validate();
    setState(() {
      _tried = true;
      _universeError = _universes.isEmpty ? 'Choisis au moins un univers.' : null;
      _termsMissing = !_terms;
    });
    if (!valid || _universes.isEmpty || !_terms) return;
    setState(() => _busy = true);
    final router = GoRouter.of(context), api = ref.read(apiProvider), next = widget.next; // l'écran peut être remplacé dès que la session s'ouvre
    try {
      final opened = await ref.read(sessionProvider.notifier).register(
            email: _email.text.trim(), password: _pwd.text, handle: _handle.text.trim().toLowerCase(),
            birthDate: readBirthDate(_birth.text).iso!, universes: _universes,
          );
      if (!opened) {
        _pending = PendingSignup(email: _email.text.trim(), password: _pwd.text, handle: _handle.text.trim().toLowerCase());
        if (mounted) _enterCode();
        return;
      }
      TextInput.finishAutofillContext();
      await openAfterAuth(router, api, next);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(canPop: !_typed && !_busy, onPopInvokedWithResult: (didPop, _) { if (!didPop && !_busy) _leave(); }, child: Scaffold(
      appBar: AppBar(backgroundColor: MuColors.bg, elevation: 0, scrolledUnderElevation: 0),
      body: SafeArea(
        child: Form(
          key: _form,
          onChanged: () => setState(() {}), // la demande de confirmation dépend de la saisie
          // Avant le premier envoi, un champ n'est signalé que lorsqu'on le quitte ; ensuite, à chaque frappe.
          autovalidateMode: _tried ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
          // Champs gardés montés hors écran : sinon `Form` ne valide pas ceux du haut.
          child: AutofillGroup(child: ListView(scrollCacheExtent: const ScrollCacheExtent.pixels(2000), padding: const EdgeInsets.fromLTRB(24, 0, 24, 32), children: [
            const AuthHeader('NOUVEAU COMPTE', 'REJOINS\nLE LAB'),
            const SizedBox(height: 16),
            // En tête du formulaire : visible sans défiler pour qui arrive ici depuis le fil.
            MuButton('J\'ai déjà un compte', key: const Key('register.login'), primary: false, onPressed: _busy ? null : () => context.pushReplacement(authRoute('/login', widget.next))),
            const SizedBox(height: 20),
            TextFormField(
              key: const Key('register.email'), autovalidateMode: AutovalidateMode.onUnfocus, controller: _email, keyboardType: TextInputType.emailAddress, autocorrect: false,
              textInputAction: TextInputAction.next, autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: 'E-MAIL'), style: MuText.body,
              validator: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim() ?? '') ? null : 'E-mail invalide',
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('register.handle'), autovalidateMode: AutovalidateMode.onUnfocus, controller: _handle, autocorrect: false,
              textInputAction: TextInputAction.next, autofillHints: const [AutofillHints.newUsername],
              decoration: const InputDecoration(labelText: 'PSEUDO', prefixText: '@', errorMaxLines: 3), style: MuText.body,
              validator: (v) => handleProblem(v ?? ''),
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('register.password'), autovalidateMode: AutovalidateMode.onUnfocus, controller: _pwd, obscureText: !_showPwd,
              textInputAction: TextInputAction.next, autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(labelText: 'MOT DE PASSE (10 CARACTÈRES MIN.)', suffixIcon: PwdEye(_showPwd, () => setState(() => _showPwd = !_showPwd))), style: MuText.body,
              validator: (v) => (v ?? '').length >= 10 ? null : '10 caractères minimum',
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('register.birth'), autovalidateMode: AutovalidateMode.onUnfocus, controller: _birth, keyboardType: TextInputType.datetime, textInputAction: TextInputAction.done, inputFormatters: const [BirthDateFormatter()],
              decoration: const InputDecoration(labelText: 'DATE DE NAISSANCE (JJ/MM/AAAA)', helperText: 'Contrôle d\'âge uniquement (15 ans min.). Seuls l\'année et le mois sont gardés.', helperMaxLines: 2, errorMaxLines: 3),
              style: MuText.body,
              validator: (v) => readBirthDate(v ?? '').problem,
            ),
            const SizedBox(height: 24),
            Text('TES UNIVERS · ${_universes.length}/3', key: const Key('register.universes'), style: MuText.mono),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (slug, label) in kUniverses)
                _Chip(
                  key: Key('register.universe.$slug'), label: label, selected: _universes.contains(slug),
                  onTap: () => setState(() {
                    _universeError = null;
                    if (_universes.contains(slug)) {
                      _universes.remove(slug);
                    } else if (_universes.length < 3) {
                      _universes.add(slug);
                    } else {
                      _universeError = 'Trois univers au maximum : retires-en un pour changer.';
                    }
                  }),
                ),
            ]),
            if (_universeError != null)
              Padding(padding: const EdgeInsets.only(top: 8), child: Semantics(liveRegion: true, child: Text(_universeError!, key: const Key('register.universeError'), style: MuText.sm.copyWith(color: MuColors.red)))),
            const SizedBox(height: 20),
            MergeSemantics(child: InkWell(
              key: const Key('register.terms'),
              onTap: () => _accept(!_terms),
              child: Row(children: [
                Checkbox(value: _terms, onChanged: (v) => _accept(v ?? false), isError: _termsMissing, activeColor: MuColors.acc, checkColor: MuColors.onAcc, shape: const RoundedRectangleBorder()),
                const Expanded(child: Text('J\'accepte les conditions d\'utilisation (version 2026-12).', style: MuText.sm)),
              ]),
            )),
            if (_termsMissing)
              Padding(padding: const EdgeInsets.only(top: 4), child: Semantics(liveRegion: true, child: Text('Accepte les conditions pour continuer.', key: const Key('register.termsError'), style: MuText.sm.copyWith(color: MuColors.red)))),
            const SizedBox(height: 24),
            MuButton('Créer mon compte', key: const Key('register.submit'), loading: _busy, onPressed: _submit),
            if (_codeWaits) ...[
              const SizedBox(height: 12),
              MuButton('Saisir le code reçu', key: const Key('register.code'), primary: false, onPressed: _busy ? null : _enterCode),
            ],
          ])),
        ),
      ),
    ));
  }
}

/// Afficher ou masquer le mot de passe saisi.
class PwdEye extends StatelessWidget {
  const PwdEye(this.shown, this.onTap, {super.key});
  final bool shown;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: shown ? 'Masquer le mot de passe' : 'Afficher le mot de passe',
        icon: Icon(shown ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: MuColors.tx2),
        onPressed: onTap,
      );
}

class _Chip extends StatelessWidget {
  const _Chip({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: selected ? MuColors.acc : MuColors.s1, border: Border.all(color: selected ? MuColors.acc : MuColors.line2)),
            child: Center(widthFactor: 1, heightFactor: 1, child: Text(label.toUpperCase(), style: MuText.mono.copyWith(color: selected ? MuColors.onAcc : MuColors.tx))),
          ),
        ),
      );
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.next});
  final String? next;
  @override
  ConsumerState<LoginScreen> createState() => _LoginState();
}

class _LoginState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController(), _pwd = TextEditingController();
  bool _busy = false, _showPwd = false;
  String? _error;

  /// Suppression demandée il y a moins de 30 jours : le compte se rétablit d'ici (D-054).
  Future<bool> _askRestore(DateTime? at) async => await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('RÉTABLIR TON COMPTE ?', style: MuText.d3),
          content: Text('Tu as demandé sa suppression.${at == null ? '' : ' Il sera effacé le ${frenchDate(at)}.'} Le rétablir annule la demande et rend tes tenues visibles.', style: MuText.body),
          actions: [
            MuButton('Laisser supprimer', key: const Key('restore.no'), primary: false, expand: false, onPressed: () => Navigator.pop(d, false)),
            MuButton('Rétablir mon compte', key: const Key('restore.yes'), expand: false, onPressed: () => Navigator.pop(d, true)),
          ],
          actionsOverflowButtonSpacing: 8,
        ),
      ) ?? false;

  Future<void> _submit({bool restore = false}) async {
    if (_email.text.trim().isEmpty || _pwd.text.isEmpty) {
      setState(() => _error = 'Saisis ton e-mail et ton mot de passe.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    final router = GoRouter.of(context), api = ref.read(apiProvider), next = widget.next;
    try {
      await ref.read(sessionProvider.notifier).login(_email.text.trim(), _pwd.text, cancelDeletion: restore);
      TextInput.finishAutofillContext();
      await openAfterAuth(router, api, next);
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.code == 'ACCOUNT_PENDING_DELETION' && !restore) {
        if (await _askRestore(e.scheduledFor) && mounted) return _submit(restore: true);
      } else {
        setState(() => _error = '$e');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: MuColors.bg, elevation: 0, scrolledUnderElevation: 0),
        body: SafeArea(
          child: AutofillGroup(child: ListView(padding: const EdgeInsets.fromLTRB(24, 0, 24, 32), children: [
            const AuthHeader('RETOUR AU LAB', 'CONNEXION'),
            const SizedBox(height: 24),
            TextField(key: const Key('login.email'), textInputAction: TextInputAction.next, autofillHints: const [AutofillHints.email], controller: _email, keyboardType: TextInputType.emailAddress, autocorrect: false, style: MuText.body, decoration: const InputDecoration(labelText: 'E-MAIL')),
            const SizedBox(height: 12),
            TextField(key: const Key('login.password'), controller: _pwd, obscureText: !_showPwd, textInputAction: TextInputAction.done, autofillHints: const [AutofillHints.password], style: MuText.body,
                decoration: InputDecoration(labelText: 'MOT DE PASSE', suffixIcon: PwdEye(_showPwd, () => setState(() => _showPwd = !_showPwd))), onSubmitted: (_) => _submit()),
            if (_error != null)
              Padding(padding: const EdgeInsets.only(top: 10), child: Semantics(liveRegion: true, child: Text(_error!, key: const Key('login.error'), style: MuText.sm.copyWith(color: MuColors.red)))),
            Align(alignment: Alignment.centerRight, child: TextButton(
              key: const Key('login.forgot'),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: _busy ? null : () => context.push(authRoute('/forgot', widget.next), extra: _email.text.trim()),
              child: Text('MOT DE PASSE OUBLIÉ ?', style: MuText.mono.copyWith(color: MuColors.tx)),
            )),
            const SizedBox(height: 12),
            MuButton('Se connecter', key: const Key('login.submit'), loading: _busy, onPressed: _submit),
            const SizedBox(height: 12),
            MuButton('Créer un compte', key: const Key('login.register'), primary: false, onPressed: _busy ? null : () => context.pushReplacement(authRoute('/register', widget.next))),
          ])),
        ),
      );
}
