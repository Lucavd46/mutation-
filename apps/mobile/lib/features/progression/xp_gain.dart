import '../../core/api.dart';

/// Ce qu'une publication a réellement rapporté, d'après le serveur (jamais un barème recopié dans l'app).
class XpGain {
  const XpGain({required this.xp, this.level, this.badges = const []});
  final int xp;
  /// Niveau atteint, seulement s'il vient de changer.
  final int? level;
  final List<String> badges;

  /// « +160 XP · NIVEAU 2 · BADGE PREMIER LOOK » ; null si rien n'a été gagné.
  String? get label {
    final parts = [
      if (xp > 0) '+$xp XP',
      if (level != null) 'NIVEAU $level',
      if (badges.isNotEmpty) '${badges.length > 1 ? 'BADGES' : 'BADGE'} ${badges.map((b) => b.toUpperCase()).join(', ')}',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

typedef _Snapshot = ({int xp, int level, Map<String, String> badges});

/// Lecture accessoire : une erreur ou une lenteur ne doit jamais gêner la publication.
Future<_Snapshot?> _read(Api api) async {
  try {
    final p = await api.progress().timeout(const Duration(seconds: 3));
    return (
      xp: p['xp'] as int, level: p['level'] as int,
      badges: {for (final b in p['badges'] as List) (b['slug'] ?? b['label']) as String: b['label'] as String},
    );
  } catch (_) {
    return null;
  }
}

/// Exécute [publish] et mesure l'écart de progression. Le gain est null s'il n'a pas pu être mesuré ;
/// une erreur de [publish] est transmise telle quelle.
///
///     final (outfit, gain) = await withXpGain(api, () => api.publish(...));
///     message = ['Tenue publiée', ?gain?.label].join(' · ');
Future<(T, XpGain?)> withXpGain<T>(Api api, Future<T> Function() publish) async {
  final before = await _read(api);
  final result = await publish();
  final after = before == null ? null : await _read(api);
  if (before == null || after == null) return (result, null);
  return (
    result,
    XpGain(
      xp: after.xp - before.xp,
      level: after.level > before.level ? after.level : null,
      badges: [for (final b in after.badges.entries) if (!before.badges.containsKey(b.key)) b.value],
    ),
  );
}
