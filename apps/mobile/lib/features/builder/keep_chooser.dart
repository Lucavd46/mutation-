import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/flat_lay.dart';
import '../../widgets/garment_layout.dart';
import '../../widgets/ui.dart';

/// Place de [g] sur la tenue d'origine si son auteur l'a déplacée, null si c'est la disposition automatique
/// (le studio refait alors la même).
Placement? movedPlacement(Outfit parent, Garment g) {
  final at = parent.placements?.where((p) => p.garment.id == g.id).firstOrNull;
  if (at == null) return null;
  final auto = autoLayout([for (final p in parent.pieces) p.garment]).firstWhere((p) => p.garment.id == g.id);
  final same = (at.x - auto.x).abs() < 0.02 && (at.y - auto.y).abs() < 0.02 && (at.scale / auto.scale - 1).abs() < 0.03 && at.rotation == 0;
  return same ? null : at;
}

/// Familles obligatoires encore à choisir quand on ne garde que [kept].
List<Family> stillNeeded(Garment kept) => [
      if (kept.family != Family.top && kept.family != Family.outerwear) Family.top,
      if (kept.family != Family.bottom) Family.bottom,
      if (kept.family != Family.footwear) Family.footwear,
    ];

String neededLabel(Family f) => switch (f) { Family.bottom => 'un bas', Family.footwear => 'des chaussures', _ => 'un haut' };

/// La tenue d'origine dans sa vraie disposition. Sans [kept] : chaque pièce qui se transmet se touche, le reste
/// est estompé. Avec [kept] : elle reste à sa place, seule en pleine lumière, et les places à remplir sont nommées.
class KeepCanvas extends ConsumerWidget {
  const KeepCanvas({super.key, required this.parent, required this.onKeep, this.kept, this.imposed});
  final Outfit parent;
  /// Pièce du Daily Drop, seule possible quand la tenue est sa racine.
  final Garment? imposed;
  final Garment? kept;
  final ValueChanged<Garment> onKeep;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(accountIdProvider);
    final all = [for (final p in parent.pieces) p.garment];
    final open = [for (final g in all) if (parent.whyNotKept(g, me: me) == null && (imposed == null || g.id == imposed!.id)) g];
    final placed = [...parent.placements ?? autoLayout(all)]..sort((a, b) => a.z.compareTo(b.z));
    return AspectRatio(
      aspectRatio: 9 / 16,
      child: LayoutBuilder(builder: (_, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        Rect seen(Placement p) {
          final b = visibleBounds(p);
          return Rect.fromLTRB(b.left * size.width, b.top * size.height, b.right * size.width, b.bottom * size.height);
        }
        return Stack(children: [
          Positioned.fill(child: ExcludeSemantics(child: FlatLay(
            pieces: [for (final p in parent.pieces) Piece(garment: p.garment, isInherited: p.garment.id == kept?.id)],
            placements: parent.placements, compact: true,
            dimmed: {for (final g in all) if (kept == null ? !open.contains(g) : g.id != kept!.id) g.id},
          ))),
          for (final p in placed)
            if (open.any((g) => g.id == p.garment.id) && p.garment.id != kept?.id)
              Positioned.fromRect(
                rect: Rect.fromCenter(center: seen(p).center, width: math.max(48, seen(p).width), height: math.max(48, seen(p).height)),
                child: Semantics(
                  button: true, label: 'Garder ${p.garment.name}', excludeSemantics: true, onTap: () => onKeep(p.garment),
                  child: GestureDetector(
                    key: Key('keepzone.${p.garment.id}'), behavior: HitTestBehavior.opaque, onTap: () => onKeep(p.garment),
                    child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: kept == null ? MuColors.tx2 : Colors.transparent), borderRadius: MuRadius.control)),
                  ),
                ),
              ),
          if (kept != null)
            for (final f in stillNeeded(kept!))
              Align(
                alignment: Alignment(0, switch (f) { Family.bottom => 0.1, Family.footwear => 0.92, _ => -0.62 }),
                child: IgnorePointer(child: ColoredBox(color: MuColors.bg, child: MuTag('${neededLabel(f)} ?'))),
              ),
        ]);
      }),
    );
  }
}

/// Étape « GARDER » : la tenue telle qu'elle est posée, puis la liste de ses pièces, avec la raison de celles
/// qui ne se transmettent pas.
class KeepChooser extends ConsumerWidget {
  const KeepChooser({super.key, required this.parent, required this.onKeep, this.imposed});
  final Outfit parent;
  final Garment? imposed;
  final ValueChanged<Garment> onKeep;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(accountIdProvider);
    final why = {for (final p in parent.pieces) p: parent.whyNotKept(p.garment, me: me)
          ?? (imposed == null || p.garment.id == imposed!.id ? null : 'Le Drop du jour impose une autre pièce.')};
    return SingleChildScrollView(padding: const EdgeInsets.fromLTRB(MuSpace.lg, MuSpace.sm, MuSpace.lg, MuSpace.xl), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Garde une pièce', style: MuText.d1),
      const SizedBox(height: 6),
      Text('Tenue de @${parent.author?.handle ?? 'anonyme'} (${genLabel(parent.generation)}, ${parent.lineageCode}). La pièce que tu gardes survit. Tu changes le reste.', style: MuText.sm),
      const SizedBox(height: 16),
      Center(child: SizedBox(height: (MediaQuery.sizeOf(context).height * 0.42).clamp(220, 380), child: KeepCanvas(parent: parent, onKeep: onKeep, imposed: imposed))),
      const SizedBox(height: 16),
      for (final MapEntry(key: p, value: reason) in [...why.entries.where((e) => e.value == null), ...why.entries.where((e) => e.value != null)])
        Padding(
          padding: const EdgeInsets.only(bottom: MuSpace.sm),
          child: reason == null ? _open(p) : _shut(p, reason),
        ),
    ]));
  }

  Widget _open(Piece p) => InkWell(
        key: Key('keep.${p.garment.id}'),
        onTap: () => onKeep(p.garment),
        child: _row(p, familyLabel(p.garment.family) + (p.survivalStreak > 0 ? ' · Survie ×${p.survivalStreak}' : ''), Text('Garder', style: MuText.label.copyWith(color: MuColors.ink))),
      );

  Widget _shut(Piece p, String reason) => Semantics(
        key: Key('kept.no.${p.garment.id}'),
        label: '${p.garment.name}. $reason', excludeSemantics: true, enabled: false,
        child: _row(p, reason, Icon(MuIcons.private, size: 20, color: MuColors.tx3), dim: true),
      );

  Widget _row(Piece p, String detail, Widget end, {bool dim = false}) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: dim ? MuColors.bg : MuColors.s1, border: Border.all(color: dim ? MuColors.line : MuColors.line2), borderRadius: MuRadius.control),
        child: Row(children: [
          Opacity(opacity: dim ? 0.35 : 1, child: SizedBox(width: 56, height: 56, child: GarmentThumb(garment: p.garment))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.garment.name, style: MuText.h2.copyWith(color: dim ? MuColors.tx2 : MuColors.tx)),
            Text(detail, style: MuText.caption),
          ])),
          const SizedBox(width: 8),
          end,
        ]),
      );
}

/// Vignette d'une pièce seule, sur le sol éclairé.
class GarmentThumb extends ConsumerWidget {
  const GarmentThumb({super.key, required this.garment});
  final Garment garment;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
        color: MuColors.support,
        padding: const EdgeInsets.all(MuSpace.xs),
        child: garment.imagePath == null
            ? const SizedBox.shrink()
            : GarmentImage(url: ref.watch(apiProvider).imageUrl(garment.imagePath!), side: 110, cacheWidth: 360),
      );
}

/// Tenue supprimée, masquée ou bloquée entre l'affichage et le choix : même réponse dans tous les cas, sans dire laquelle.
class GoneParent extends StatelessWidget {
  const GoneParent({super.key});
  @override
  Widget build(BuildContext context) => Center(child: SingleChildScrollView(
        padding: const EdgeInsets.all(MuSpace.xl),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Cette tenue n\'est plus disponible.', style: MuText.body, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          MuButton('Trouver une autre pièce', key: const Key('parent.relays'), onPressed: () => context.pushReplacement('/relays')),
        ]),
      ));
}

/// Tenue qui ne se mute pas (ou plus) : la version déjà publiée, ou une autre tenue du fil.
class ClosedParent extends StatelessWidget {
  const ClosedParent(this.parent, {super.key});
  final Outfit parent;
  @override
  Widget build(BuildContext context) {
    final mine = parent.myMutationId;
    return Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(MuSpace.xl),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(mine != null ? 'Déjà mutée' : 'Tenue fermée', style: MuText.d2, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(mine != null ? 'Tu as déjà publié ta mutation de cette tenue. Une seule est possible par tenue.' : 'Son auteur n\'accepte plus de mutation. Une autre tenue du fil t\'attend.',
            style: MuText.sm, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        mine != null
            ? MuButton('Voir ma version', key: const Key('parent.mine'), onPressed: () => context.pushReplacement('/lineage/$mine'))
            : MuButton('Trouver une autre pièce', key: const Key('parent.other'), onPressed: () => context.pushReplacement('/relays')),
      ]),
    ));
  }
}

/// Avant / après, sans animation. Vrai si la personne demande la publication.
Future<bool> showBeforeAfter(BuildContext context, {required Outfit parent, required Garment kept, required List<Placement> after}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: MuColors.s1,
      builder: (context) {
        final added = [for (final p in after) if (p.garment.id != kept.id) p.garment];
        Widget side(String key, String title, Widget look) => Expanded(child: Column(key: Key(key), crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: MuText.label.copyWith(color: MuColors.tx)),
              const SizedBox(height: 6),
              AspectRatio(aspectRatio: 9 / 16, child: look),
            ]));
        return SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(MuSpace.lg, MuSpace.lg, MuSpace.lg, MuSpace.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).height * 0.5),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  side('compare.before', 'Avant · ${genLabel(parent.generation)}', FlatLay(
                    pieces: [for (final p in parent.pieces) Piece(garment: p.garment, isInherited: p.garment.id == kept.id)], placements: parent.placements, compact: true)),
                  const SizedBox(width: 12),
                  side('compare.after', 'Après · ${genLabel(parent.generation + 1)}', FlatLay(
                    pieces: [for (final p in after) Piece(garment: p.garment, isInherited: p.garment.id == kept.id)], placements: after, compact: true)),
                ]),
              )),
              const SizedBox(height: 12),
              Text('Tu gardes ${kept.name.toLowerCase()}.', key: const Key('compare.kept'), style: MuText.h2.copyWith(color: MuColors.ink)),
              const SizedBox(height: 4),
              Text('Tu apportes ${[for (final g in added) g.name.toLowerCase()].join(', ')}.', style: MuText.sm),
            ]),
          )),
          Padding(
            padding: const EdgeInsets.fromLTRB(MuSpace.lg, MuSpace.xs, MuSpace.lg, MuSpace.md),
            child: Row(children: [
              Expanded(child: MuButton('Retoucher', key: const Key('compare.back'), primary: false, onPressed: () => Navigator.pop(context, false))),
              const SizedBox(width: 10),
              Expanded(child: MuButton('Muter', key: const Key('compare.publish'), onPressed: () => Navigator.pop(context, true))),
            ]),
          ),
        ]));
      },
    ) ?? false;
