const _months = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];

/// « 24 janvier 2027 », à l'heure du téléphone.
String frenchDate(DateTime d) {
  final l = d.toLocal();
  return '${l.day == 1 ? '1er' : l.day} ${_months[l.month - 1]} ${l.year}';
}
