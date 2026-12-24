import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/ui.dart';
import 'welcome_screen.dart';

/// Serveur injoignable au démarrage alors qu'une session existe : l'utilisateur reste connecté,
/// l'app réessaie toute seule et au retour au premier plan.
class OfflineScreen extends ConsumerStatefulWidget {
  const OfflineScreen({super.key});
  @override
  ConsumerState<OfflineScreen> createState() => _OfflineState();
}

class _OfflineState extends ConsumerState<OfflineScreen> with WidgetsBindingObserver {
  late final Timer _auto;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _auto = Timer.periodic(const Duration(seconds: 15), (_) => _retry());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _retry();
  }

  @override
  void dispose() {
    _auto.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _retry() async {
    if (_busy) return;
    setState(() => _busy = true);
    await ref.read(sessionProvider.notifier).retry(); // succès : le routeur quitte cet écran
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                const Text('HORS LIGNE', key: Key('offline.title'), style: MuText.d1),
                const SizedBox(height: 12),
                const Text('Le serveur ne répond pas. Tu restes connecté : on réessaie automatiquement.', style: MuText.body),
                const SizedBox(height: 24),
                MuButton('Réessayer', key: const Key('offline.retry'), loading: _busy, onPressed: _retry),
                const SizedBox(height: 12),
                TextButton(
                  key: const Key('offline.server'),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () async {
                    await showServerDialog(context, ref);
                    if (mounted) _retry();
                  },
                  child: Text('SERVEUR : ${ref.watch(apiProvider).baseUrl}', style: MuText.monoSm),
                ),
              ]),
            ),
          ),
        ),
      );
}
