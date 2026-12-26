import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/ui.dart';

/// Chercher : une pièce à reprendre (D-069), ou l'arbre d'un code lu sur une affiche (D-058).
Future<void> showOpenCode(BuildContext context) async {
  final route = await showDialog<String>(context: context, builder: (_) => const _OpenCode());
  if (route != null && context.mounted) await context.push(route);
}

class _OpenCode extends ConsumerStatefulWidget {
  const _OpenCode();
  @override
  ConsumerState<_OpenCode> createState() => _OpenCodeState();
}

class _OpenCodeState extends ConsumerState<_OpenCode> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    // Le préfixe est déjà affiché : le retaper ou coller le code entier marche aussi.
    final typed = _code.text.trim().replaceFirst(RegExp(r'^MT[-\s]', caseSensitive: false), '');
    if (typed.length < 4) return setState(() => _problem = 'Le code compte au moins 4 caractères.');
    setState(() { _busy = true; _problem = null; });
    try {
      final outfit = await ref.read(apiProvider).openCode('MT-$typed');
      if (mounted) Navigator.pop(context, '/lineage/$outfit');
    } catch (e) {
      if (mounted) setState(() { _problem = '$e'; _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: const Text('CHERCHER', style: MuText.d3),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          MuButton('Trouver une pièce à reprendre', key: const Key('feed.relays'), primary: false, onPressed: () => Navigator.pop(context, '/relays')),
          const SizedBox(height: 20),
          const Text('OUVRIR UNE LIGNÉE', style: MuText.h2),
          const SizedBox(height: 4),
          const Text('Tape le code lu sur une affiche, un poster ou une tenue.', style: MuText.body),
          const SizedBox(height: 16),
          TextField(
            key: const Key('code.field'), controller: _code, autocorrect: false, enableSuggestions: false,
            textCapitalization: TextCapitalization.characters, textInputAction: TextInputAction.go,
            inputFormatters: [LengthLimitingTextInputFormatter(11)],
            style: MuText.h1.copyWith(fontFamily: MuFonts.mono, letterSpacing: 2),
            decoration: const InputDecoration(labelText: 'CODE', prefixText: 'MT-'), onSubmitted: (_) => _open(),
          ),
          if (_problem != null) Padding(padding: const EdgeInsets.only(top: 8), child: Semantics(liveRegion: true, child: Text(_problem!, key: const Key('code.error'), style: MuText.sm.copyWith(color: MuColors.red)))),
        ]),
        actions: [
          MuButton('Annuler', primary: false, expand: false, onPressed: () => Navigator.pop(context)),
          MuButton('Ouvrir', key: const Key('code.open'), expand: false, loading: _busy, onPressed: _open),
        ],
        actionsOverflowButtonSpacing: 8,
      );
}
