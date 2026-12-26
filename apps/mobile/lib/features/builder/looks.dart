import '../../core/models.dart';
import 'garment_search.dart' show garmentShades, universeLabels;
import 'rules.dart';

/// « Trois looks » : calcul local sur le catalogue déjà chargé, sans réseau ni donnée personnelle.
/// Même graine, mêmes pièces : même résultat. Les pièces impossibles sont écartées avant tout classement.

/// Teintes qui vont « ton sur ton » avec la clé.
const closeShades = {
  'noir': {'noir', 'gris'}, 'gris': {'gris', 'noir', 'argent'}, 'argent': {'argent', 'gris'}, 'blanc': {'blanc', 'beige'},
  'beige': {'beige', 'blanc', 'marron'}, 'marron': {'marron', 'beige'}, 'rouge': {'rouge', 'rose'}, 'rose': {'rose', 'rouge', 'violet'},
  'orange': {'orange', 'marron'}, 'jaune': {'jaune', 'beige'}, 'vert': {'vert', 'marron'}, 'bleu': {'bleu', 'gris'}, 'violet': {'violet', 'rose'},
};

/// Teintes qui tranchent avec la clé.
const contrastShades = {
  'noir': {'blanc', 'beige', 'rouge', 'jaune', 'orange', 'rose'}, 'gris': {'blanc', 'rouge', 'orange', 'jaune'}, 'argent': {'noir', 'rouge'},
  'blanc': {'noir', 'marron', 'bleu', 'rouge', 'vert'}, 'beige': {'noir', 'bleu', 'vert', 'rouge'}, 'marron': {'blanc', 'bleu'},
  'rouge': {'blanc', 'noir', 'gris', 'beige'}, 'rose': {'noir', 'vert', 'gris'}, 'orange': {'bleu', 'noir', 'gris'}, 'jaune': {'noir', 'violet', 'bleu'},
  'vert': {'blanc', 'beige', 'rose', 'orange'}, 'bleu': {'blanc', 'beige', 'orange', 'marron', 'jaune'}, 'violet': {'jaune', 'blanc', 'noir'},
};

/// Teinte principale : la première couleur déclarée.
String? mainShade(Garment g) => garmentShades(g).firstOrNull;

enum _Way {
  tone('Ton sur ton'), contrast('Contraste'), universe('Autre univers'), cut('Autre silhouette');
  const _Way(this.title);
  final String title;
}

/// Un look complet : pièces gardées ou verrouillées, plus celles proposées ([fresh]).
class Look {
  Look._(this._way, this.pieces, this.fresh, this.reason, this._key);
  final _Way _way;
  final List<Garment> pieces;
  final Set<String> fresh;
  final String reason;
  final String? _key; // teinte ou univers de référence
  String get title => _way.title;
  /// Familles que l'on peut relancer seules.
  List<Family> get rerollable => [for (final g in pieces) if (fresh.contains(g.id)) g.family];
}

typedef LooksResult = ({List<Look> looks, String? obstacle});

int _hash(int seed, String text) {
  var h = 0x811c9dc5 ^ seed;
  for (final c in text.codeUnits) { h = ((h ^ c) * 0x01000193) & 0x7fffffff; }
  h ^= h >> 15;
  return (h * 0x2c1b3c6d) & 0x7fffffff;
}

const _slotName = {Family.top: 'haut', Family.outerwear: 'couche', Family.bottom: 'bas', Family.footwear: 'chaussures'};

/// Jusqu'à trois looks distincts autour de [kept], des pièces verrouillées et des accessoires déjà posés.
LooksResult proposeLooks({
  required List<Garment> catalog, required List<Garment> current, Garment? kept, Outfit? parent, Set<String> locked = const {}, required int seed,
}) {
  final rules = RuleCheck(const [], parent: parent, kept: kept);
  final fixed = [for (final g in current) if (!g.isPrincipal || g.id == kept?.id || locked.contains(g.id)) g];
  final mains = [for (final g in fixed) if (g.isPrincipal) g];

  // Un verrou facultatif contredit la règle : on le nomme.
  final banned = mains.where((g) => rules.forbidden.contains(g.id)).firstOrNull;
  if (banned != null) return (looks: const [], obstacle: 'Déverrouille ${banned.name} : une seule pièce de la tenue d\'origine peut rester.');
  final held = fixed.where((g) => !g.isPrincipal).length;
  if (held > 4) return (looks: const [], obstacle: 'Retire un accessoire : quatre au plus.');

  bool has(Family f) => mains.any((g) => g.family == f);
  bool any(Family f) => catalog.any((g) => _allowed(g, f, rules.forbidden, fixed));
  final slots = [
    if (!has(Family.top) && (any(Family.top) || !has(Family.outerwear))) Family.top,
    if (!has(Family.bottom)) Family.bottom,
    if (!has(Family.footwear)) Family.footwear,
    if (!has(Family.outerwear) && current.any((g) => g.family == Family.outerwear) && any(Family.outerwear)) Family.outerwear,
  ];
  final optional = [for (final g in mains) if (g.id != kept?.id) g];
  if (slots.isEmpty) {
    return (looks: const [], obstacle: 'Tout est verrouillé. Déverrouille ${optional.isEmpty ? 'une pièce' : optional.last.name} pour voir d\'autres looks.');
  }
  if (mains.length + slots.length > 6) {
    return (looks: const [], obstacle: 'Déverrouille ${optional.last.name} : il ne reste pas la place d\'ajouter ${slots.map((f) => _slotName[f]).join(' et ')}.');
  }
  for (final f in slots) {
    if (!any(f)) return (looks: const [], obstacle: 'Le catalogue n\'a pas d\'autre pièce pour « ${_slotName[f]} ». Ajoute-la toi-même, ou garde une autre pièce.');
  }

  final looks = <Look>[];
  for (final way in _Way.values) {
    // « Autre silhouette » complète quand les teintes ou les univers ne suffisent pas.
    for (var turn = 0; looks.length < 3 && turn < (way == _Way.cut ? 3 : 1); turn++) {
      final look = _build(way, slots, fixed, mains, catalog, rules, seed + turn, looks, current);
      if (look != null && RuleCheck(look.pieces, parent: parent, kept: kept).ok) looks.add(look);
    }
  }
  return (looks: looks, obstacle: looks.isEmpty ? 'Aucune autre tenue complète avec ces choix. ${optional.isEmpty ? 'Compose toi-même.' : 'Déverrouille ${optional.last.name}.'}' : null);
}

bool _allowed(Garment g, Family f, Set<String> forbidden, List<Garment> fixed) =>
    g.family == f && !g.isPrivate && !g.isWithdrawn && !forbidden.contains(g.id) && !fixed.any((x) => x.id == g.id);

/// Note d'une pièce pour une direction, ou null si elle la contredit.
double? _score(_Way way, Garment g, String? key) => switch (way) {
      _Way.tone => closeShades[key]!.contains(mainShade(g)) ? (mainShade(g) == key ? 3 : 2) : null,
      _Way.contrast => contrastShades[key]!.contains(mainShade(g)) ? 3 : mainShade(g) == key || closeShades[key]!.contains(mainShade(g)) ? 1 : null,
      _Way.universe => g.universes.contains(key) ? 3 : null,
      _Way.cut => 1,
    };

/// Candidates d'une famille, de la meilleure à la moins bonne ; l'ordre du catalogue ne compte pas.
List<Garment> _ranked(_Way way, String? key, Family f, List<Garment> catalog, Set<String> forbidden, List<Garment> fixed, int seed, {Iterable<Garment> seen = const [], Set<String> shared = const {}}) {
  final scored = <(double, int, Garment)>[];
  for (final g in catalog) {
    if (!_allowed(g, f, forbidden, fixed)) continue;
    var s = _score(way, g, key);
    if (s == null) continue;
    // Varier d'un look à l'autre : ni la même pièce, ni deux fois la même silhouette.
    if (seen.any((x) => x.id == g.id)) s -= 4;
    if (seen.any((x) => x.family == f && x.category == g.category && x.fit == g.fit)) s -= 0.75;
    if (way != _Way.universe && g.universes.any(shared.contains)) s += 0.5;
    scored.add((s, _hash(seed, '${way.name}.${g.id}'), g));
  }
  scored.sort((a, b) => a.$1 != b.$1 ? b.$1.compareTo(a.$1) : a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$3.id.compareTo(b.$3.id));
  return [for (final (_, _, g) in scored) g];
}

Look? _build(_Way way, List<Family> slots, List<Garment> fixed, List<Garment> mains, List<Garment> catalog, RuleCheck rules, int seed, List<Look> before, List<Garment> current) {
  List<Garment> open(Family f) => [for (final g in catalog) if (_allowed(g, f, rules.forbidden, fixed)) g];
  final shared = {for (final g in mains) ...g.universes};
  Iterable<String> keys;
  switch (way) {
    case _Way.tone || _Way.contrast:
      final anchor = mains.map(mainShade).nonNulls.firstOrNull;
      // Rien de gardé : la teinte de départ est tirée avec la graine.
      final all = {for (final g in open(slots.first)) ?mainShade(g)}.toList()..sort((a, b) => _hash(seed, a).compareTo(_hash(seed, b)));
      keys = anchor != null ? [anchor] : all;
    case _Way.universe:
      keys = {for (final f in slots) for (final g in open(f)) ...g.universes}.where((u) => !shared.contains(u)).toList()
        ..sort((a, b) => _hash(seed, a).compareTo(_hash(seed, b)));
    case _Way.cut:
      keys = const [''];
  }
  final seen = [for (final l in before) for (final g in l.pieces) if (l.fresh.contains(g.id)) g];
  for (final key in keys) {
    final ranks = [for (final f in slots) _ranked(way, key, f, catalog, rules.forbidden, fixed, seed, seen: seen, shared: shared)];
    if (ranks.any((r) => r.isEmpty)) continue;
    // Premier choix de chaque famille ; s'il retombe sur un look déjà montré, on avance dans une famille.
    for (var step = 0; step < 6; step++) {
      final fresh = [for (final (i, r) in ranks.indexed) r[(step == 0 ? 0 : (step + i) % 3 == 0 ? 0 : step).clamp(0, r.length - 1)]];
      if (way == _Way.contrast && !fresh.any((g) => contrastShades[key]!.contains(mainShade(g)))) continue;
      final names = {for (final g in fresh) g.id};
      final far = slots.length < 2 ? 1 : 2;
      if (before.any((l) => names.difference(l.fresh).length < far) || names.every((id) => current.any((g) => g.id == id))) continue;
      return _look(way, key, [...mains, ...fresh, ...fixed.where((g) => !g.isPrincipal)], names, mains);
    }
  }
  return null;
}

Look _look(_Way way, String? key, List<Garment> pieces, Set<String> fresh, List<Garment> mains) =>
    Look._(way, pieces, fresh, _reason(way, key, pieces, fresh, mains), key);

/// Une phrase vérifiable sur les pièces affichées.
String _reason(_Way way, String? key, List<Garment> pieces, Set<String> fresh, List<Garment> mains) {
  final added = [for (final g in pieces) if (fresh.contains(g.id)) g];
  final anchor = mains.where((g) => mainShade(g) == key).firstOrNull;
  switch (way) {
    case _Way.tone:
      final shades = {for (final g in added) mainShade(g)!}.toList();
      return anchor == null ? 'Une seule gamme : ${shades.join(' et ')}.' : 'Reste près du $key de ${anchor.name} : ${shades.join(' et ')}.';
    case _Way.contrast:
      final sharp = added.firstWhere((g) => contrastShades[key]!.contains(mainShade(g)));
      return '${sharp.name} en ${mainShade(sharp)}, contre ${anchor == null ? 'le $key' : 'le $key de ${anchor.name}'}.';
    case _Way.universe:
      final label = universeLabels[key] ?? key!, from = {for (final g in mains) ...g.universes}.map((u) => universeLabels[u] ?? u).firstOrNull;
      return from == null ? 'Tout vient de l\'univers $label.' : 'Emmène une base $from vers $label.';
    case _Way.cut:
      final cuts = [for (final g in added) if (g.fit != null) '${_slotName[g.family]} ${g.fit}'];
      return cuts.isEmpty ? 'Associe ${added.map((g) => g.name).join(' et ')}.' : 'Change les coupes : ${cuts.join(', ')}.';
  }
}

/// Une autre pièce pour une seule famille du look, dans la même direction. Null s'il n'y en a pas.
Look? reroll(Look look, Family family, {required List<Garment> catalog, Garment? kept, Outfit? parent, required int seed}) {
  final i = look.pieces.indexWhere((g) => g.family == family && look.fresh.contains(g.id));
  if (i < 0) return null;
  final rules = RuleCheck(const [], parent: parent, kept: kept), others = [...look.pieces]..removeAt(i);
  final mains = [for (final g in look.pieces) if (g.isPrincipal && !look.fresh.contains(g.id)) g];
  // Ordre fixe : relancer plusieurs fois fait le tour des pièces possibles.
  final ranks = _ranked(look._way, look._key, family, catalog, rules.forbidden, others, seed);
  final at = ranks.indexWhere((g) => g.id == look.pieces[i].id);
  for (var n = 1; n < ranks.length; n++) {
    final g = ranks[(at + n) % ranks.length];
    final pieces = [...look.pieces]..[i] = g;
    final fresh = {...look.fresh}..remove(look.pieces[i].id)..add(g.id);
    if (look._way == _Way.contrast && !pieces.any((x) => fresh.contains(x.id) && contrastShades[look._key]!.contains(mainShade(x)))) continue;
    if (RuleCheck(pieces, parent: parent, kept: kept).ok) return _look(look._way, look._key, pieces, fresh, mains);
  }
  return null;
}
