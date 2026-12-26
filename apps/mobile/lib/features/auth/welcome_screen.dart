import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/session.dart';
import '../../core/config.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../widgets/date.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/garment_layout.dart';
import '../../widgets/ui.dart';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        child: Stack(children: [
          const Positioned.fill(child: RegistrationMarks()),
          // Défile si la hauteur manque (petit écran, grande police) ; sinon le texte reste calé en bas.
          CustomScrollView(slivers: [SliverFillRemaining(hasScrollBody: false, child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('MUTATION', style: TextStyle(fontFamily: MuFonts.display, fontSize: 20, letterSpacing: 2, color: MuColors.tx)),
                const SizedBox(width: 12),
                const Expanded(child: Align(alignment: Alignment.centerRight, child: FittedBox(fit: BoxFit.scaleDown, child: MuTag('LAB · v$kAppVersion')))),
              ]),
              if (ref.watch(sessionExpiredProvider))
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Semantics(
                    liveRegion: true,
                    child: Text('Session expirée. Reconnecte-toi pour retrouver ton compte.', key: const Key('welcome.expired'), style: MuText.body.copyWith(color: MuColors.acc)),
                  ),
                ),
              if (ref.watch(deletionDateProvider) case final at?)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Semantics(
                    liveRegion: true,
                    child: Text('Suppression demandée. Ton compte sera effacé le ${frenchDate(at)}. Tu changes d\'avis ? Reconnecte-toi avant.', key: const Key('welcome.deleted'), style: MuText.body.copyWith(color: MuColors.acc)),
                  ),
                ),
              const Expanded(child: _WelcomeOutfit()),
              const SizedBox(height: 12),
              const Text('CREATE.', style: MuText.hero),
              const Text('MUTATE.', style: TextStyle(fontFamily: MuFonts.display, fontSize: 64, height: 0.95, color: MuColors.acc)),
              const Text('INFLUENCE.', style: MuText.hero),
              const SizedBox(height: 20),
              const Text('Publie une tenue. Les autres la mutent en gardant une seule de tes pièces. Ton style se transmet de génération en génération.', style: MuText.sm),
              const SizedBox(height: 32),
              MuButton('Créer un compte', key: const Key('welcome.register'), onPressed: () => context.push('/register')),
              const SizedBox(height: 12),
              MuButton('J\'ai déjà un compte', key: const Key('welcome.login'), primary: false, onPressed: () => context.push('/login')),
              const SizedBox(height: 4),
              Center(
                child: TextButton(
                  key: const Key('welcome.explore'),
                  onPressed: () => context.go('/'),
                  child: Text('EXPLORER LE FIL SANS COMPTE →', style: MuText.mono.copyWith(color: MuColors.tx)),
                ),
              ),
              Center(
                child: TextButton(
                  key: const Key('welcome.server'),
                  onPressed: () => showServerDialog(context, ref),
                  child: Text('SERVEUR : ${ref.watch(apiProvider).baseUrl}', style: MuText.monoSm),
                ),
              ),
            ]),
          ))]),
        ]),
      ),
    );
  }
}

/// Une tenue du catalogue, embarquée dans l'application (visible sans serveur). Masquée si la hauteur manque.
class _WelcomeOutfit extends StatelessWidget {
  const _WelcomeOutfit();
  static final _pieces = [
    for (final (file, category, family) in const [('cargo_beige_v2', 'cargo', Family.bottom), ('hoodie_grey', 'hoodie', Family.top), ('runner_silver_v2', 'sneakers', Family.footwear)])
      Garment(id: file, name: file, category: category, family: family, imagePath: '/static/garments/$file.webp'),
  ];
  static final _layout = autoLayout(_pieces);

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(
            // Le cadre 9:16 a du vide en haut et en bas : on l'agrandit pour que la tenue remplisse la place.
            child: LayoutBuilder(builder: (_, c) {
              if (c.maxHeight < 180) return const SizedBox.shrink();
              final h = c.maxHeight * 1.12, size = Size(h * 9 / 16, h);
              return Center(
                child: OverflowBox(
                  maxWidth: size.width, maxHeight: size.height,
                  child: SizedBox.fromSize(size: size, child: Stack(clipBehavior: Clip.none, children: [
                    for (final p in _layout)
                      Positioned.fromRect(
                        rect: FlatLay.rectFor(p, size),
                        child: GarmentImage(url: null, asset: 'assets/welcome/${p.garment.id}.webp', side: p.scale * size.width / 2, shadow: true),
                      ),
                  ])),
                ),
              );
            }),
          ),
        ]),
      );
}

Future<void> showServerDialog(BuildContext context, WidgetRef ref) async {
  final api = ref.read(apiProvider);
  final ctrl = TextEditingController(text: api.baseUrl);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: MuColors.s1,
      shape: const RoundedRectangleBorder(side: BorderSide(color: MuColors.line2)),
      title: const Text('ADRESSE DU SERVEUR', style: MuText.d3),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Émulateur : http://10.0.2.2:3000\nTéléphone : http://<IP du PC>:3000 (même Wi-Fi)', style: MuText.sm),
        const SizedBox(height: 12),
        TextField(controller: ctrl, keyboardType: TextInputType.url, style: MuText.body, decoration: const InputDecoration(labelText: 'URL')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('ANNULER', style: MuText.mono)),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('TESTER ET ENREGISTRER', style: MuText.mono.copyWith(color: MuColors.acc))),
      ],
    ),
  );
  if (ok != true) return;
  await ref.read(sessionProvider.notifier).setServer(ctrl.text);
  final alive = await api.health();
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(alive ? 'Serveur joignable ✓' : 'Serveur injoignable : vérifie l\'adresse.')));
  }
  ref.invalidate(catalogProvider);
  (context as Element).markNeedsBuild();
}
