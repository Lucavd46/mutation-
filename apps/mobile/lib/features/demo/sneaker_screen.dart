import 'package:material_ui/material_ui.dart';
import '../../core/theme.dart';
import '../../widgets/mesh3d.dart';
import '../../widgets/ui.dart';

/// Fiche de démonstration : une sneaker générique, modélisée pour MUTATION. Elle n'existe pas au catalogue.
class SneakerDemoScreen extends StatelessWidget {
  const SneakerDemoScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Fiche de démonstration', style: MuText.h2)),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(MuSpace.lg), children: [
            Container(
              decoration: BoxDecoration(color: MuColors.support, borderRadius: MuRadius.card),
              padding: const EdgeInsets.fromLTRB(MuSpace.md, MuSpace.lg, MuSpace.md, MuSpace.md),
              child: const Mesh3D(Model3D.sneaker, key: Key('demo.sneaker'), label: 'Sneaker basse en 3D, écrue et vert forêt', buttons: true, shadow: true),
            ),
            const SizedBox(height: MuSpace.lg),
            Semantics(header: true, child: Text('Sneaker basse, modèle 3D', style: MuText.d2)),
            const SizedBox(height: MuSpace.sm),
            Text('Glisse le doigt pour la tourner, ou utilise les deux boutons.', style: MuText.body),
            const SizedBox(height: MuSpace.lg),
            const Wrap(spacing: 6, runSpacing: 6, children: [MuTag('Démonstration', filled: true), MuTag('Vraie 3D interactive'), MuTag('Forme originale, sans marque')]),
            const SizedBox(height: MuSpace.lg),
            Text('Cette paire est un objet modélisé pour montrer la 3D. Elle ne se porte pas dans le Studio. Les vêtements du catalogue sont des photos : ils ne tournent pas.', style: MuText.sm),
          ]),
        ),
      );
}
