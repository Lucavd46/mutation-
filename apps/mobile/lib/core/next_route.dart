import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'api.dart';

/// Écrans sur lesquels un invité peut atterrir après son inscription ou sa connexion.
const _allowed = {'mutate', 'try', 'relays', 'lineage', 'piece', 'user', 'drop', 'saves', 'wardrobe', 'progress', 'collections', 'blocked'};

/// Destination `next` seulement si elle est interne et connue : jamais d'adresse externe ni de boucle vers l'authentification.
String? safeNext(String? raw) {
  if (raw == null || !raw.startsWith('/') || raw.startsWith('//') || raw.contains(r'\')) return null;
  final uri = Uri.tryParse(raw);
  if (uri == null || uri.hasScheme || uri.hasAuthority || uri.pathSegments.isEmpty) return null;
  if (uri.pathSegments.any((s) => s == '..' || s == '.')) return null;
  return _allowed.contains(uri.pathSegments.first) ? raw : null;
}

/// `/register` ou `/login`, en gardant l'intention de l'invité (D-022).
String authRoute(String path, [String? next]) {
  final safe = safeNext(next);
  return safe == null ? path : Uri(path: path, queryParameters: {'next': safe}).toString();
}

/// Après connexion : le fil, puis l'écran demandé par-dessus (le retour ramène au fil).
Future<void> openAfterAuth(GoRouter router, Api api, String? next) async {
  router.go('/');
  var safe = safeNext(next);
  if (safe == null) return;
  final path = Uri.parse(safe).pathSegments;
  if (path.length == 2 && path.first == 'mutate') {
    // L'invité ne pouvait pas le savoir : c'est peut-être sa propre tenue, ou il l'a déjà mutée.
    try {
      final o = await api.outfit(path.last);
      if (!o.canMutate) safe = '/lineage/${o.myMutationId ?? o.id}';
    } catch (_) {} // l'écran demandé affichera lui-même l'erreur
  }
  await WidgetsBinding.instance.endOfFrame;
  router.push(safe!);
}
