import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/next_route.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/ui.dart';

const kUniverses = <(String, String)>[
  ('streetwear', 'Streetwear'), ('y2k', 'Y2K'), ('archive', 'Archive'), ('opium', 'Opium'), ('skate', 'Skate'),
  ('workwear', 'Workwear'), ('gorpcore', 'Gorpcore'), ('minimal', 'Minimaliste'), ('techwear', 'Techwear'),
  ('luxe', 'Luxury streetwear'), ('oldschool', 'Old school'), ('football', 'Football culture'), ('japan', 'Japanese streetwear'),
];

class _Header extends StatelessWidget {
  const _Header(this.kicker, this.title);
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
  bool _terms = false, _busy = false;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_universes.isEmpty) return showError(context, 'Choisis au moins un univers.');
    if (!_terms) return showError(context, 'Accepte les conditions pour continuer.');
    setState(() => _busy = true);
    final router = GoRouter.of(context), api = ref.read(apiProvider), next = widget.next; // l'écran peut être remplacé dès que la session s'ouvre
    try {
      await ref.read(sessionProvider.notifier).register(
            email: _email.text.trim(), password: _pwd.text, handle: _handle.text.trim().toLowerCase(),
            birthDate: _birth.text.trim(), universes: _universes,
          );
      await openAfterAuth(router, api, next);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: MuColors.bg, elevation: 0, scrolledUnderElevation: 0),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.fromLTRB(24, 0, 24, 32), children: [
            const _Header('ÉTAPE 1/1 · IDENTITÉ', 'REJOINS\nLE LAB'),
            const SizedBox(height: 16),
            // En tête du formulaire : visible sans défiler pour qui arrive ici depuis le fil.
            MuButton('J\'ai déjà un compte', key: const Key('register.login'), primary: false, onPressed: _busy ? null : () => context.pushReplacement(authRoute('/login', widget.next))),
            const SizedBox(height: 20),
            TextFormField(
              key: const Key('register.email'), controller: _email, keyboardType: TextInputType.emailAddress, autocorrect: false,
              decoration: const InputDecoration(labelText: 'E-MAIL'), style: MuText.body,
              validator: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim() ?? '') ? null : 'E-mail invalide',
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('register.handle'), controller: _handle, autocorrect: false,
              decoration: const InputDecoration(labelText: 'PSEUDO', prefixText: '@'), style: MuText.body,
              validator: (v) => RegExp(r'^[a-z0-9](?:[a-z0-9._]{1,22}[a-z0-9])$').hasMatch(v?.trim().toLowerCase() ?? '')
                  ? null : '3 à 24 caractères : lettres, chiffres, . et _',
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('register.password'), controller: _pwd, obscureText: true,
              decoration: const InputDecoration(labelText: 'MOT DE PASSE (10 CARACTÈRES MIN.)'), style: MuText.body,
              validator: (v) => (v ?? '').length >= 10 ? null : '10 caractères minimum',
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('register.birth'), controller: _birth, keyboardType: TextInputType.datetime,
              decoration: const InputDecoration(labelText: 'DATE DE NAISSANCE (AAAA-MM-JJ)', helperText: 'Contrôle d\'âge uniquement (15 ans min.). Seuls l\'année et le mois sont gardés.', helperMaxLines: 2),
              style: MuText.body,
              validator: (v) => RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v?.trim() ?? '') && DateTime.tryParse(v!.trim()) != null ? null : 'Format AAAA-MM-JJ',
            ),
            const SizedBox(height: 24),
            Text('TES UNIVERS (3 MAX.)', style: MuText.mono),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (slug, label) in kUniverses)
                _Chip(
                  key: Key('register.universe.$slug'), label: label, selected: _universes.contains(slug),
                  onTap: () => setState(() {
                    if (_universes.contains(slug)) {
                      _universes.remove(slug);
                    } else if (_universes.length < 3) {
                      _universes.add(slug);
                    }
                  }),
                ),
            ]),
            const SizedBox(height: 20),
            InkWell(
              key: const Key('register.terms'),
              onTap: () => setState(() => _terms = !_terms),
              child: Row(children: [
                Checkbox(value: _terms, onChanged: (v) => setState(() => _terms = v ?? false), activeColor: MuColors.acc, checkColor: MuColors.onAcc, shape: const RoundedRectangleBorder()),
                const Expanded(child: Text('J\'accepte les conditions d\'utilisation (version 2026-12).', style: MuText.sm)),
              ]),
            ),
            const SizedBox(height: 24),
            MuButton('Créer mon compte', key: const Key('register.submit'), loading: _busy, onPressed: _submit),
          ]),
        ),
      ),
    );
  }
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: selected ? MuColors.acc : MuColors.s1, border: Border.all(color: selected ? MuColors.acc : MuColors.line2)),
            child: Text(label.toUpperCase(), style: MuText.mono.copyWith(color: selected ? MuColors.onAcc : MuColors.tx)),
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
  bool _busy = false;

  Future<void> _submit() async {
    setState(() => _busy = true);
    final router = GoRouter.of(context), api = ref.read(apiProvider), next = widget.next;
    try {
      await ref.read(sessionProvider.notifier).login(_email.text.trim(), _pwd.text);
      await openAfterAuth(router, api, next);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: MuColors.bg, elevation: 0, scrolledUnderElevation: 0),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(24, 0, 24, 32), children: [
            const _Header('RETOUR AU LAB', 'CONNEXION'),
            const SizedBox(height: 24),
            TextField(key: const Key('login.email'), controller: _email, keyboardType: TextInputType.emailAddress, autocorrect: false, style: MuText.body, decoration: const InputDecoration(labelText: 'E-MAIL')),
            const SizedBox(height: 12),
            TextField(key: const Key('login.password'), controller: _pwd, obscureText: true, style: MuText.body, decoration: const InputDecoration(labelText: 'MOT DE PASSE'), onSubmitted: (_) => _submit()),
            const SizedBox(height: 24),
            MuButton('Se connecter', key: const Key('login.submit'), loading: _busy, onPressed: _submit),
            const SizedBox(height: 12),
            MuButton('Créer un compte', key: const Key('login.register'), primary: false, onPressed: _busy ? null : () => context.pushReplacement(authRoute('/register', widget.next))),
          ]),
        ),
      );
}
