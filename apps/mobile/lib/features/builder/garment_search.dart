import '../../core/models.dart';

/// Recherche locale : la requête est découpée en mots, tous requis, chacun comparé au DÉBUT des mots de la
/// pièce (nom, catégorie, famille, couleurs, univers, coupe), sans accent, au singulier, avec synonymes.

/// Teintes proposées en filtre : (code, libellé, valeur ARGB).
const colorFilters = [
  ('noir', 'Noir', 0xFF111111), ('blanc', 'Blanc', 0xFFF5F5F0), ('gris', 'Gris', 0xFF8A8A8A), ('beige', 'Beige', 0xFFD8C7A3),
  ('marron', 'Marron', 0xFF7A5134), ('rouge', 'Rouge', 0xFFC62F2F), ('rose', 'Rose', 0xFFE59AB5), ('orange', 'Orange', 0xFFE8792B),
  ('jaune', 'Jaune', 0xFFE8C93A), ('vert', 'Vert', 0xFF4F8A4B), ('bleu', 'Bleu', 0xFF3B6FB5), ('violet', 'Violet', 0xFF7D5BA6),
  ('argent', 'Argent', 0xFFC0C4C8),
];

const universeLabels = {
  'streetwear': 'Streetwear', 'y2k': 'Y2K', 'archive': 'Archive', 'opium': 'Opium', 'skate': 'Skate', 'workwear': 'Workwear',
  'gorpcore': 'Gorpcore', 'minimal': 'Minimaliste', 'techwear': 'Techwear', 'luxe': 'Luxe', 'oldschool': 'Old school',
  'football': 'Football', 'japan': 'Japon',
};

/// Mot d'une couleur → teinte.
const _shades = {
  'noir': 'noir', 'blanc': 'blanc', 'ivoire': 'blanc', 'gris': 'gris', 'anthracite': 'gris',
  'beige': 'beige', 'ecru': 'beige', 'creme': 'beige', 'sable': 'beige', 'marron': 'marron', 'brun': 'marron',
  'rouge': 'rouge', 'bordeaux': 'rouge', 'rose': 'rose', 'orange': 'orange', 'jaune': 'jaune', 'dore': 'jaune',
  'vert': 'vert', 'kaki': 'vert', 'olive': 'vert', 'bleu': 'bleu', 'marine': 'bleu', 'indigo': 'bleu', 'violet': 'violet', 'argent': 'argent',
};

/// Féminins, et couleurs du dressing (enregistrées en anglais) → mot de l'index.
const _aliases = {
  'noire': 'noir', 'blanche': 'blanc', 'grise': 'gris', 'verte': 'vert', 'bleue': 'bleu', 'violette': 'violet', 'ecrue': 'ecru',
  'brune': 'brun', 'argentee': 'argent', 'argente': 'argent', 'doree': 'dore',
  'black': 'noir', 'white': 'blanc', 'grey': 'gris', 'brown': 'marron', 'red': 'rouge', 'yellow': 'jaune', 'green': 'vert',
  'khaki': 'kaki', 'blue': 'bleu', 'navy': 'marine', 'purple': 'violet', 'pink': 'rose', 'silver': 'argent', 'gold': 'dore',
};

const _stopWords = {'a', 'au', 'aux', 'avec', 'd', 'de', 'des', 'du', 'en', 'et', 'l', 'la', 'le', 'les', 'un', 'une'};

/// Mots ajoutés à toutes les pièces d'une catégorie.
const _categoryWords = {
  'tshirt': ['tshirt', 'tee'],
  'maillot': ['maillot', 'jersey'],
  'hoodie': ['hoodie', 'sweat', 'capuche'],
  'pull': ['pull', 'tricot', 'maille'],
  'veste': ['veste', 'jacket', 'blouson'],
  'manteau': ['manteau', 'coat'],
  'jean': ['jean', 'denim', 'pantalon'],
  'baggy': ['baggy', 'pantalon'],
  'cargo': ['cargo', 'pantalon'],
  'jogging': ['jogging', 'jogger', 'survetement', 'pantalon'],
  'short': ['short', 'bermuda'],
  'chaussures': ['chaussure', 'shoe'],
  'casquette': ['casquette', 'cap'],
  'bonnet': ['bonnet', 'beanie'],
  'lunettes': ['lunette'],
  'sac': ['sac', 'bag'],
  'bijoux': ['bijou', 'collier'],
  'accessoire': ['accessoire'],
};

String _plain(String text) => text.toLowerCase()
    .replaceAll(RegExp(r'[àáâäãå]'), 'a')
    .replaceAll(RegExp(r'[éèêë]'), 'e')
    .replaceAll(RegExp(r'[íîïì]'), 'i')
    .replaceAll(RegExp(r'[òóôöõ]'), 'o')
    .replaceAll(RegExp(r'[úùûü]'), 'u')
    .replaceAll('ç', 'c').replaceAll('œ', 'oe').replaceAll('æ', 'ae').replaceAll('ÿ', 'y')
    .replaceAll(RegExp(r'[\u0300-\u036f]'), '')
    .replaceAll(RegExp(r'\bt(ee)?[\s\-_]?shirt'), 'tshirt');

/// Singulier et masculin des couleurs. « gris » et « bas » ne sont pas des pluriels.
String _stem(String word) {
  final w = word.length > 3 && word != 'gris' && (word.endsWith('s') || word.endsWith('x')) ? word.substring(0, word.length - 1) : word;
  return _aliases[w] ?? w;
}

List<String> _words(String text) => [for (final w in _plain(text).split(RegExp(r'[^a-z0-9]+'))) if (w.isNotEmpty) _stem(w)];

/// Teintes d'une pièce (couleurs déclarées par l'API).
Set<String> garmentShades(Garment g) => {for (final c in g.colors) for (final w in _words(c)) ?_shades[w]};

/// Index d'une pièce, construit une fois à l'ouverture de la recherche.
class GarmentIndex {
  GarmentIndex(this.garment)
      : shades = garmentShades(garment),
        _tokens = _tokensOf(garment);
  final Garment garment;
  final Set<String> shades;
  final Set<String> _tokens;

  static Set<String> _tokensOf(Garment g) {
    final name = _words(g.name);
    final category = _words(g.category).join();
    return {
      ...name,
      // « slip-on » se trouve aussi en un seul mot.
      for (final m in RegExp(r'\w+(-\w+)+').allMatches(_plain(g.name))) m[0]!.replaceAll('-', ''),
      category,
      ...?_categoryWords[category] ?? _categoryWords[g.category],
      ..._words(familyLabel(g.family)),
      for (final c in g.colors) ..._words(c),
      ...garmentShades(g),
      for (final u in g.universes) ...[u, ..._words(universeLabels[u] ?? u)],
      if (g.fit != null) ..._words(g.fit!),
      if (g.family == Family.footwear && name.any(const {'basket', 'runner', 'running', 'shoe', 'sneaker'}.contains)) ...['sneaker', 'basket'],
      if (name.contains('bottine') || name.contains('boot')) ...['boot', 'bottine'],
    };
  }

  bool matches(List<String> query) => query.every((q) => _tokens.any((t) => t.startsWith(q)));
}

/// Mots de la requête. Les mots vides (« à », « de »…) sont ignorés dès qu'il y a autre chose à chercher.
List<String> searchTerms(String query) {
  final all = _words(query);
  final useful = [for (final w in all) if (!_stopWords.contains(w)) w];
  return useful.isEmpty ? all : useful;
}
