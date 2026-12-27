import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/mesh3d.dart';
import '../../widgets/ui.dart';
import '../drop/drop_screen.dart';
import '../social/outfit_actions.dart';

/// « Le baggy », « La veste », « Les chaussures » : le nom court d'une pièce, pour une phrase.
(String, bool) shortName(Garment g) => switch (g.category) {
      'tshirt' => ('Le t-shirt', false), 'maillot' => ('Le maillot', false), 'hoodie' => ('Le hoodie', false), 'pull' => ('Le pull', false),
      'veste' => ('La veste', false), 'manteau' => ('Le manteau', false), 'jean' => ('Le jean', false), 'baggy' => ('Le baggy', false),
      'cargo' => ('Le cargo', false), 'jogging' => ('Le jogging', false), 'short' => ('Le short', false), 'chaussures' => ('Les chaussures', true),
      _ => switch (g.family) {
          Family.top => ('Le haut', false), Family.outerwear => ('La couche', false), Family.bottom => ('Le bas', false),
          Family.footwear => ('Les chaussures', true), Family.accessory => ('L\'accessoire', false),
        },
    };

/// Titre de une : ce qui est arrivé à la pièce, jamais une promesse.
String coverTitle(Outfit o) {
  final kept = o.inherited, from = o.inheritedFrom, who = o.author?.handle;
  if (kept == null || from == null) return who == null ? 'Une tenue attend sa suite' : 'La tenue de $who attend sa suite';
  final (name, plural) = shortName(kept.garment);
  return '$name de ${from.handle} continue${plural ? 'nt' : ''} chez ${who ?? 'un styliste'}';
}

/// Support d'une tenue : le fond de page en clair, un gris moyen en sombre, où une pièce noire reste lisible.
class OutfitStage extends StatelessWidget {
  const OutfitStage({super.key, required this.child, this.always = false});
  final Widget child;
  final bool always;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(color: always || MuColors.isDark ? MuColors.support : null, borderRadius: MuRadius.card),
        child: child,
      );
}

/// Ce qu'une carte propose selon la tenue et le compte : garder une pièce, ou revoir sa propre mutation.
class KeepAction {
  const KeepAction(this.label, this.semantic, this.enabled);
  final String label, semantic;
  final bool enabled;
  static KeepAction of(Outfit o, {required bool guest}) => o.myMutationId != null
      ? const KeepAction('Ma mutation', 'Voir ma mutation', true)
      : KeepAction('Garder', 'Garder une pièce de cette tenue', guest || o.canMutate);
}

/// « À la une » : une tenue racontée en grand, le Drop du jour, deux tenues du fil et le monogramme en 3D.
class HomeView extends ConsumerWidget {
  const HomeView({super.key, required this.items, required this.onOpen, required this.onKeep, required this.onFeed, required this.rebuild});
  final List<Outfit> items;
  final ValueChanged<Outfit> onOpen, onKeep;
  final VoidCallback onFeed, rebuild;

  Outfit get cover => items.where((o) => o.inherited != null && o.inheritedFrom != null && o.author != null).firstOrNull ?? items.first;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guest = ref.watch(sessionProvider).value == null;
    final lead = cover;
    final others = [for (final o in items) if (o.id != lead.id) o].take(2).toList();
    return ListView(
      key: const Key('home.list'),
      padding: const EdgeInsets.only(bottom: MuSpace.xl),
      children: [
        _Cover(lead, guest: guest, onOpen: () => onOpen(lead), onKeep: () => onKeep(lead)),
        const SizedBox(height: MuSpace.xl),
        const Padding(padding: EdgeInsets.symmetric(horizontal: MuSpace.lg), child: DropEntryButton(key: Key('feed.drop'), block: true)),
        if (others.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(MuSpace.lg, MuSpace.xl, MuSpace.sm, MuSpace.xs),
            child: Row(children: [
              Expanded(child: Semantics(header: true, child: Text('Dans le fil', style: MuText.d3))),
              TextButton(key: const Key('home.feed'), style: TextButton.styleFrom(minimumSize: const Size(48, 48)), onPressed: onFeed, child: Text('Tout voir', style: MuText.label.copyWith(color: MuColors.tx))),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: MuSpace.lg),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, o) in others.indexed) ...[
                if (i > 0) const SizedBox(width: MuSpace.md),
                Expanded(child: OutfitTile(o, ratio: 1.3, guest: guest, onOpen: () => onOpen(o), onKeep: () => onKeep(o), rebuild: rebuild)),
              ],
              if (others.length == 1) const Expanded(child: SizedBox.shrink()),
            ]),
          ),
        ],
        const _Ribbon(),
      ],
    );
  }
}

class _Cover extends ConsumerWidget {
  const _Cover(this.o, {required this.guest, required this.onOpen, required this.onKeep});
  final Outfit o;
  final bool guest;
  final VoidCallback onOpen, onKeep;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width, big = MediaQuery.textScalerOf(context).scale(10) > 12;
    final detail = (o.inherited ?? o.pieces.first).garment;
    final keep = KeepAction.of(o, guest: guest);
    final story = (o.caption ?? '').isNotEmpty ? o.caption! : o.inherited == null ? 'Garde une pièce, change le reste.' : '${detail.name}. Le reste a changé.';
    final note = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(story, style: MuText.sm.copyWith(color: MuColors.tx), maxLines: 5, overflow: TextOverflow.ellipsis),
      if (o.isDemo) const Padding(padding: EdgeInsets.only(top: MuSpace.sm), child: DemoTag()),
    ]);
    return Padding(
      padding: const EdgeInsets.fromLTRB(MuSpace.lg, MuSpace.lg, MuSpace.lg, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(header: true, child: Text(coverTitle(o), key: const Key('home.title'), style: width < 380 ? MuText.d1.copyWith(fontSize: 30) : MuText.d1)),
        const SizedBox(height: MuSpace.sm),
        SizedBox(
          height: (width * 1.18).clamp(300, 620),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(flex: 36, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              // Détail de matière : un agrandissement de la photo, rien d'inventé.
              AspectRatio(aspectRatio: 0.84, child: ExcludeSemantics(child: GarmentDetail(garment: detail))),
              if (!big) ...[const SizedBox(height: MuSpace.md), note],
            ])),
            const SizedBox(width: MuSpace.md),
            Expanded(flex: 64, child: SizedBox.expand(child: Semantics(
              button: true, label: 'Ouvrir la tenue de @${o.author?.handle ?? 'un styliste anonyme'} : ${o.pieces.map((p) => p.garment.name).join(', ')}', excludeSemantics: true, onTap: onOpen,
              child: GestureDetector(
                key: Key('home.open.${o.id}'), behavior: HitTestBehavior.opaque, onTap: onOpen,
                child: OutfitStage(child: FlatLay(pieces: o.pieces, placements: o.placements, background: false, highlightInherited: false)),
              ),
            ))),
          ]),
        ),
        if (big) Padding(padding: const EdgeInsets.only(top: MuSpace.md), child: note),
        const SizedBox(height: MuSpace.lg),
        if (keep.enabled) MuButton(o.myMutationId != null ? 'Voir ma mutation' : 'Garder une pièce', key: Key('home.keep.${o.id}'), expand: false, onPressed: onKeep),
      ]),
    );
  }
}

class DemoTag extends StatelessWidget {
  const DemoTag({super.key});
  @override
  Widget build(BuildContext context) => Semantics(label: 'Données de démonstration', excludeSemantics: true, child: const MuTag('Démo'));
}

/// Gros plan sur la matière d'un vêtement, pris dans sa photo.
class GarmentDetail extends ConsumerWidget {
  const GarmentDetail({super.key, required this.garment});
  final Garment garment;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ClipRRect(
        borderRadius: MuRadius.tag,
        child: ColoredBox(
          color: MuColors.support,
          child: garment.imagePath == null ? const SizedBox.expand() : LayoutBuilder(builder: (_, c) {
            final side = c.maxWidth * 2.6;
            return Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned(
                left: c.maxWidth * 0.5 - side * 0.46, top: -side * 0.1, width: side, height: side,
                child: GarmentImage(url: ref.watch(apiProvider).imageUrl(garment.imagePath!), side: side),
              ),
            ]);
          }),
        ),
      );
}

/// Carte du fil : la tenue sur son support, l'auteur, garder une pièce, mettre en favori.
class OutfitTile extends ConsumerWidget {
  const OutfitTile(this.o, {super.key, required this.ratio, required this.guest, required this.onOpen, required this.onKeep, required this.rebuild});
  final Outfit o;
  /// Hauteur de l'image pour une largeur de 1.
  final double ratio;
  final bool guest;
  final VoidCallback onOpen, onKeep, rebuild;

  /// Hauteur fixe sous l'image : auteur, puis actions de 48.
  static double metaHeight(BuildContext context) => 24 + MediaQuery.textScalerOf(context).scale(18) * 2 + 48;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keep = KeepAction.of(o, guest: guest), who = o.author?.handle;
    final kept = o.awaitingRelay && o.myMutationId == null ? 'Attend un relais' : o.inherited != null ? 'Garde ${shortName(o.inherited!.garment).$1.toLowerCase()}' : 'Première tenue';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AspectRatio(
        aspectRatio: 1 / ratio,
        child: Semantics(
          button: true, label: 'Tenue de @${who ?? 'styliste anonyme'}, ouvrir', excludeSemantics: true, onTap: onOpen,
          child: InkWell(
            key: Key('feed.tile.${o.id}'), onTap: onOpen, borderRadius: MuRadius.card,
            child: OutfitStage(always: true, child: Stack(children: [
              Positioned.fill(child: Padding(padding: const EdgeInsets.all(6), child: FlatLay(pieces: o.pieces, placements: o.placements, background: false, highlightInherited: false, compact: true))),
              if (o.isDemo) const Positioned(left: MuSpace.sm, top: MuSpace.sm, child: DemoTag()),
            ])),
          ),
        ),
      ),
      SizedBox(
        height: metaHeight(context),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 6),
          Text(who == null ? 'Styliste anonyme' : '@$who', maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.label.copyWith(color: MuColors.tx)),
          Text(kept, maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.caption),
          const Spacer(),
          Row(children: [
            Expanded(child: !keep.enabled ? const SizedBox(height: 48) : Align(alignment: Alignment.centerLeft, child: Semantics(
              button: true, label: keep.semantic, excludeSemantics: true, onTap: onKeep,
              child: InkWell(
                key: Key('feed.keep.${o.id}'), onTap: onKeep, borderRadius: MuRadius.control,
                child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(MuIcons.garment, size: 20, color: MuColors.tx),
                  const SizedBox(width: 6),
                  Flexible(child: Text(keep.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.label.copyWith(color: MuColors.tx))),
                ])),
              ),
            ))),
            Semantics(
              button: true, toggled: o.saved, label: 'Favori', excludeSemantics: true, onTap: () => toggleSave(context, ref, o, rebuild),
              child: IconButton(
                key: Key('feed.tile.save.${o.id}'), constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Icon(o.saved ? MuIcons.saved : MuIcons.save, size: 22, color: MuColors.tx), onPressed: () => toggleSave(context, ref, o, rebuild),
              ),
            ),
          ]),
        ]),
      ),
      const SizedBox(height: MuSpace.md),
    ]);
  }
}

/// Le monogramme : rendu pré-calculé, puis maillage éclairé sur l'appareil dès qu'on le tourne.
class _Ribbon extends StatelessWidget {
  const _Ribbon();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(MuSpace.lg, MuSpace.xl, MuSpace.lg, 0),
        child: Container(
          decoration: BoxDecoration(color: MuColors.isDark ? MuColors.support : MuColors.s3, borderRadius: MuRadius.card),
          padding: const EdgeInsets.fromLTRB(MuSpace.lg, MuSpace.lg, MuSpace.lg, MuSpace.sm),
          child: Column(children: [
            const FractionallySizedBox(widthFactor: 0.62, child: Mesh3D(Model3D.monogram, key: Key('home.ribbon'), label: 'Monogramme M en ruban, objet 3D à tourner')),
            const SizedBox(height: MuSpace.sm),
            Text('Deux bandes se croisent, une pièce passe.', textAlign: TextAlign.center, style: MuText.h2.copyWith(color: MuColors.onSupport)),
            const SizedBox(height: 2),
            Text('Objet 3D : glisse le doigt pour le tourner.', textAlign: TextAlign.center, style: MuText.label.copyWith(color: MuColors.onSupport)),
            TextButton(
              key: const Key('home.sneaker'), style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => context.push('/demo/sneaker'),
              child: Text('Voir la sneaker 3D de démonstration', textAlign: TextAlign.center, style: MuText.label.copyWith(color: MuColors.onSupport, decoration: TextDecoration.underline, decorationColor: MuColors.onSupport)),
            ),
          ]),
        ),
      );
}
