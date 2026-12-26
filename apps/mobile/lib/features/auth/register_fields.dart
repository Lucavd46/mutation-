import 'package:flutter/services.dart';

/// Contrôles de l'inscription faits sur l'écran : mêmes règles que le serveur, qui reste seul juge.
final _handleRe = RegExp(r'^[a-z0-9](?:[a-z0-9._]{1,22}[a-z0-9])$');

/// Ce qui ne va pas dans ce pseudo, ou null.
String? handleProblem(String raw) {
  final v = raw.trim().toLowerCase();
  if (v.length < 3 || v.length > 24) return 'De 3 à 24 caractères.';
  if (v.contains('..')) return 'Pas deux points de suite.';
  if (_handleRe.hasMatch(v)) return null;
  if (RegExp(r'^[a-z0-9._]+$').hasMatch(v)) return 'Commence et finit par une lettre ou un chiffre.';
  return 'Sans accent ni espace : lettres, chiffres, . et _ seulement.';
}

const _format = 'Écris JJ/MM/AAAA, par exemple 12/04/2003.', _impossible = 'Cette date n\'existe pas.';

/// Date saisie en JJ/MM/AAAA (barre, tiret, point ou espace) ou en AAAA-MM-JJ, rendue au format du serveur.
({String? iso, String? problem}) readBirthDate(String raw, {DateTime? today}) {
  final v = raw.trim();
  final fr = RegExp(r'^(\d{1,2})[/\-. ](\d{1,2})[/\-. ](\d{4})$').firstMatch(v);
  final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(v);
  if (fr == null && iso == null) return (iso: null, problem: _format);
  int part(int f, int i) => int.parse((fr?.group(f) ?? iso?.group(i))!);
  final y = part(3, 1), m = part(2, 2), d = part(1, 3);
  final date = DateTime.utc(y, m, d), now = (today ?? DateTime.now()).toUtc();
  // DateTime reporte le 31 février au 3 mars : la date doit revenir telle quelle.
  if (date.month != m || date.day != d || y < 1900 || date.isAfter(now)) return (iso: null, problem: _impossible);
  final birthday = now.month > m || (now.month == m && now.day >= d);
  if (now.year - y - (birthday ? 0 : 1) < 15) return (iso: null, problem: 'MUTATION est ouvert à partir de 15 ans.');
  String two(int n) => n.toString().padLeft(2, '0');
  return (iso: '$y-${two(m)}-${two(d)}', problem: null);
}

/// Ajoute les barres de JJ/MM/AAAA pendant la frappe. N'intervient ni quand on efface, ni au milieu du texte, ni sur un autre format.
class BirthDateFormatter extends TextInputFormatter {
  const BirthDateFormatter();
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue now) {
    var t = now.text;
    if (t.length <= old.text.length || now.selection.end != t.length || !RegExp(r'^[\d/]+$').hasMatch(t)) return now;
    t = t.replaceAll('//', '/');
    if (RegExp(r'^\d{3,8}$').hasMatch(t)) t = '${t.substring(0, 2)}/${t.substring(2)}';
    final m = RegExp(r'^(\d{1,2})/(\d{2})(\d{1,4})$').firstMatch(t);
    if (m != null) {
      t = '${m[1]}/${m[2]}/${m[3]}';
    } else if (RegExp(r'^(\d{2}|\d{1,2}/\d{2})$').hasMatch(t)) {
      t = '$t/';
    }
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}
