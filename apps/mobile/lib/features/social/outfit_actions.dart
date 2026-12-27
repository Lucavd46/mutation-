import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models.dart';
import '../../core/next_route.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../widgets/ui.dart';

/// Réactions prédéfinies (critique en 1 à 3 tags, D-006) — jamais de texte libre.
const kReactions = <(String, String)>[
  ('silhouette', 'SILHOUETTE'), ('palette', 'PALETTE'), ('audace', 'AUDACE'), ('coherence', 'COHÉRENCE'),
  ('proportions', 'PROPORTIONS'), ('textures', 'TEXTURES'), ('layering', 'LAYERING'), ('piece-forte', 'PIÈCE FORTE'),
];

const kReportReasons = <(String, String)>[
  ('spam', 'Spam'), ('harassment', 'Harcèlement'), ('hate', 'Haine'), ('nudity', 'Nudité'),
  ('ip_infringement', 'Droit d\'auteur / marque'), ('impersonation', 'Usurpation'), ('other', 'Autre'),
];

/// Bouton carré 56 dp du rail d'actions (cible tactile confortable à une main).
class RailButton extends StatelessWidget {
  const RailButton({super.key, required this.label, required this.icon, required this.onTap, this.active = false, this.semantic, this.toggle = false});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool active, toggle;
  final String? semantic;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true, toggled: toggle ? active : null, label: semantic ?? label, excludeSemantics: true, onTap: onTap,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 64,
            child: Column(children: [
              Container(
                width: 52, height: 48, alignment: Alignment.center,
                child: Icon(icon, size: 28, color: active ? MuColors.acc : MuColors.tx),
              ),
              FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: MuText.monoSm.copyWith(color: MuColors.tx))),
            ]),
          ),
        ),
      );
}

/// Like / favori optimistes : l'état revient en arrière si l'API refuse.
Future<void> toggleLike(BuildContext context, WidgetRef ref, Outfit o, VoidCallback rebuild) async {
  if (ref.read(sessionProvider).value == null) { context.push(authRoute('/register', '/lineage/${o.id}')); return; }
  final on = !o.liked;
  unawaited(HapticFeedback.lightImpact());
  o.liked = on;
  rebuild();
  try {
    await ref.read(apiProvider).setLike(o.id, on);
  } catch (e) {
    o.liked = !on;
    rebuild();
    if (context.mounted) showError(context, e.toString());
  }
}

Future<void> toggleSave(BuildContext context, WidgetRef ref, Outfit o, VoidCallback rebuild) async {
  if (ref.read(sessionProvider).value == null) { context.push(authRoute('/register', '/lineage/${o.id}')); return; }
  final on = !o.saved;
  unawaited(HapticFeedback.lightImpact());
  o.saved = on;
  rebuild();
  try {
    await ref.read(apiProvider).setSave(o.id, on);
  } catch (e) {
    o.saved = !on;
    rebuild();
    if (context.mounted) showError(context, e.toString());
  }
}

SnackBar _note(String text) => SnackBar(content: Text(text, style: MuText.sm.copyWith(color: MuColors.tx)), backgroundColor: MuColors.s2);
void _snack(BuildContext context, String text) => ScaffoldMessenger.maybeOf(context)?.showSnackBar(_note(text));

/// Feuille d'actions « … » : collection, réaction, profil, signalement, blocage.
Future<void> showOutfitActions(BuildContext context, WidgetRef ref, Outfit o, {VoidCallback? onBlocked}) async {
  final me = ref.read(sessionProvider).value;
  if (me == null) { context.push(authRoute('/register', '/lineage/${o.id}')); return; }
  final mine = o.author?.id == me.user.id;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: MuColors.s1,
    shape: const RoundedRectangleBorder(),
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), child: Text('TENUE · ${genLabel(o.generation)}', style: MuText.mono)),
        _SheetItem(key: const Key('action.collection'), icon: Icons.collections_bookmark_outlined, label: 'Ajouter à une collection', onTap: () { Navigator.pop(sheet); _pickCollection(context, ref, o); }),
        if (!mine) _SheetItem(key: const Key('action.react'), icon: Icons.local_offer_outlined, label: 'Réagir (3 tags max)', onTap: () { Navigator.pop(sheet); _react(context, ref, o); }),
        if (o.author != null && !mine) _SheetItem(key: const Key('action.profile'), icon: Icons.person_outline, label: 'Voir le profil de @${o.author!.handle}', onTap: () { Navigator.pop(sheet); context.push('/user/${o.author!.id}'); }),
        _SheetItem(key: const Key('action.lineage'), icon: Icons.account_tree_outlined, label: 'Voir la lignée', onTap: () { Navigator.pop(sheet); context.push('/lineage/${o.id}'); }),
        if (!mine) _SheetItem(key: const Key('action.report'), icon: Icons.flag_outlined, label: 'Signaler', onTap: () { Navigator.pop(sheet); _report(context, ref, 'outfit', o.id); }),
        if (!mine && o.author != null)
          _SheetItem(key: const Key('action.block'), icon: Icons.block, label: 'Bloquer @${o.author!.handle}', danger: true, onTap: () async {
            Navigator.pop(sheet);
            if (await confirmBlock(context, ref, o.author!)) onBlocked?.call();
          }),
        if (mine) _SheetItem(key: const Key('action.delete'), icon: Icons.delete_outline, label: 'Supprimer ma tenue', danger: true, onTap: () { Navigator.pop(sheet); confirmDeleteOutfit(context, ref, o); }),
        const SizedBox(height: 8),
      ])),
    ),
  );
}

/// Suppression définitive par l'auteur. Renvoie vrai si la tenue est supprimée.
Future<bool> confirmDeleteOutfit(BuildContext context, WidgetRef ref, Outfit o) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      backgroundColor: MuColors.s1,
      title: const Text('SUPPRIMER TA TENUE ?', style: MuText.d3),
      content: Text(
        // Une tenue mutée reste dans l'arbre comme nœud fantôme ; sans mutation, elle disparaît partout.
        o.children > 0
            ? 'Elle quitte le fil, ton profil, les favoris et les collections. Elle a déjà été mutée : dans l\'arbre, elle reste sans ton nom ni ta légende, pour garder les mutations des autres. Action définitive.'
            : 'Elle disparaît du fil, de ton profil, de l\'arbre, des favoris et des collections. Action définitive.',
        style: MuText.sm,
      ),
      actions: [
        TextButton(style: TextButton.styleFrom(minimumSize: const Size(48, 48)), onPressed: () => Navigator.pop(d, false), child: Text('ANNULER', style: MuText.mono.copyWith(color: MuColors.tx))),
        TextButton(key: const Key('delete.confirm'), style: TextButton.styleFrom(minimumSize: const Size(48, 48)), onPressed: () => Navigator.pop(d, true), child: Text('SUPPRIMER', style: MuText.mono.copyWith(color: MuColors.red))),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  // Lus avant l'appel : l'écran peut se fermer pendant la suppression.
  final session = ref.read(sessionProvider.notifier), deleted = ref.read(deletedOutfitProvider.notifier), messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(apiProvider).deleteOutfit(o.id);
    deleted.set(o.id);
    unawaited(session.refreshMe());
    // Après la fermeture éventuelle de l'arbre, qui efface les messages en cours.
    WidgetsBinding.instance.addPostFrameCallback((_) => messenger.showSnackBar(_note('Tenue supprimée.')));
    WidgetsBinding.instance.scheduleFrame();
    return true;
  } catch (e) {
    if (context.mounted) showError(context, e);
    return false;
  }
}

Future<bool> confirmBlock(BuildContext context, WidgetRef ref, UserSummary u) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      backgroundColor: MuColors.s1,
      title: Text('BLOQUER @${u.handle.toUpperCase()} ?', style: MuText.d3),
      content: const Text('Vous ne verrez plus vos tenues respectives et les abonnements entre vous sont supprimés.', style: MuText.sm),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('ANNULER', style: MuText.mono)),
        TextButton(key: const Key('block.confirm'), onPressed: () => Navigator.pop(d, true), child: Text('BLOQUER', style: MuText.mono.copyWith(color: MuColors.red))),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  final forget = ref.read(blockedUserProvider.notifier); // l'écran peut se fermer pendant l'envoi
  try {
    await ref.read(apiProvider).setBlock(u.id, true);
    forget.set(u.id);
    if (context.mounted) _snack(context, '@${u.handle} est bloqué.');
    return true;
  } catch (e) {
    if (context.mounted) showError(context, e.toString());
    return false;
  }
}

Future<void> _pickCollection(BuildContext context, WidgetRef ref, Outfit o) async {
  final api = ref.read(apiProvider);
  List<CollectionInfo> list;
  try { list = await api.collections(); } catch (e) { if (context.mounted) showError(context, e.toString()); return; }
  if (!context.mounted) return;
  final ctrl = TextEditingController();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: MuColors.s1,
    shape: const RoundedRectangleBorder(),
    builder: (sheet) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
      child: SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text('COLLECTIONS · PRIVÉES PAR DÉFAUT', style: MuText.mono)),
          // La liste défile ; la création reste visible au-dessus du clavier.
          Flexible(child: ListView(shrinkWrap: true, children: [for (final c in list)
            _SheetItem(key: Key('collection.${c.id}'), icon: Icons.folder_outlined, label: '${c.title} · ${c.itemsCount}', onTap: () async {
              Navigator.pop(sheet);
              try {
                await api.addToCollection(c.id, o.id);
                if (context.mounted) _snack(context, 'Ajoutée à « ${c.title} »');
              } catch (e) { if (context.mounted) showError(context, e.toString()); }
            })])),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Row(children: [
              Expanded(child: TextField(key: const Key('collection.new'), controller: ctrl, maxLength: 60, style: MuText.body, decoration: const InputDecoration(hintText: 'Nouvelle collection', counterText: ''))),
              const SizedBox(width: 8),
              SizedBox(
                height: 52,
                child: MuButton('CRÉER', key: const Key('collection.create'), expand: false, onPressed: () async {
                  final t = ctrl.text.trim();
                  if (t.isEmpty) return;
                  Navigator.pop(sheet);
                  try {
                    final c = await api.createCollection(t);
                    await api.addToCollection(c.id, o.id);
                    if (context.mounted) _snack(context, 'Ajoutée à « ${c.title} »');
                  } catch (e) { if (context.mounted) showError(context, e.toString()); }
                }),
              ),
            ]),
          ),
        ]),
      ),
    ),
  );
}

Future<void> _react(BuildContext context, WidgetRef ref, Outfit o) async {
  final api = ref.read(apiProvider);
  Set<String> picked = {};
  try {
    picked = {for (final t in ((await api.reactions(o.id))['mine'] as List? ?? const [])) t as String};
  } catch (_) {}
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: MuColors.s1,
    shape: const RoundedRectangleBorder(),
    builder: (sheet) => StatefulBuilder(
      builder: (_, set) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('RÉAGIR · 1 À 3 TAGS', style: MuText.mono),
            const SizedBox(height: 4),
            const Text('Le créateur voit une synthèse anonyme.', style: MuText.sm),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (slug, label) in kReactions)
                Semantics(
                  button: true, selected: picked.contains(slug), label: label,
                  child: InkWell(
                    key: Key('react.$slug'),
                    onTap: () => set(() => picked.contains(slug) ? picked.remove(slug) : (picked.length < 3 ? picked.add(slug) : null)),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(border: Border.all(color: picked.contains(slug) ? MuColors.acc : MuColors.line2), color: picked.contains(slug) ? MuColors.accDim : null),
                      // widthFactor : la pastille garde la largeur de son texte (un simple `alignment` l'étirait sur toute la ligne).
                      child: Center(widthFactor: 1, heightFactor: 1, child: Text(label, style: MuText.mono.copyWith(color: picked.contains(slug) ? MuColors.acc : MuColors.tx))),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 16),
            MuButton('ENVOYER', key: const Key('react.send'), onPressed: picked.isEmpty ? null : () async {
              Navigator.pop(sheet);
              try {
                await api.react(o.id, picked.toList());
                if (context.mounted) _snack(context, 'Réaction envoyée');
              } catch (e) { if (context.mounted) showError(context, e.toString()); }
            }),
          ]),
        ),
      ),
    ),
  );
}

Future<void> _report(BuildContext context, WidgetRef ref, String type, String id) async {
  final reason = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: MuColors.s1,
    shape: const RoundedRectangleBorder(),
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 8), child: Text('SIGNALER · MOTIF', style: MuText.mono)),
        for (final (code, label) in kReportReasons) _SheetItem(key: Key('report.$code'), icon: Icons.chevron_right, label: label, onTap: () => Navigator.pop(sheet, code)),
      ])),
    ),
  );
  if (reason == null) return;
  try {
    await ref.read(apiProvider).report(targetType: type, targetId: id, reason: reason);
    if (context.mounted) _snack(context, 'Merci, ton signalement est enregistré.');
  } catch (e) {
    if (context.mounted) showError(context, e.toString());
  }
}

Future<void> reportUser(BuildContext context, WidgetRef ref, String userId) => _report(context, ref, 'user', userId);

class _SheetItem extends StatelessWidget {
  const _SheetItem({super.key, required this.icon, required this.label, required this.onTap, this.danger = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Icon(icon, color: danger ? MuColors.red : MuColors.tx2),
            const SizedBox(width: 14),
            Expanded(child: Text(label, style: MuText.body.copyWith(color: danger ? MuColors.red : MuColors.tx))),
          ]),
        ),
      );
}
