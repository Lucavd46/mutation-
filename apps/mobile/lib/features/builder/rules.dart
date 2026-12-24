import '../../core/models.dart';

/// Règle D-002 / D-021 côté client (retour immédiat) — la base reste juge (triggers MU0xx).
class RuleCheck {
  RuleCheck(this.pieces, {this.parent, this.kept});
  final List<Garment> pieces;
  final Outfit? parent;
  final Garment? kept;

  int get mains => pieces.where((g) => g.isPrincipal).length;
  int get accessories => pieces.where((g) => !g.isPrincipal).length;
  bool get hasTop => pieces.any((g) => g.family == Family.top || g.family == Family.outerwear);
  bool get hasBottom => pieces.any((g) => g.family == Family.bottom);
  bool get hasShoes => pieces.any((g) => g.family == Family.footwear);

  /// Première famille obligatoire qui manque (haut, bas, chaussures), ou null.
  Family? get missingFamily => !hasTop ? Family.top : !hasBottom ? Family.bottom : !hasShoes ? Family.footwear : null;

  /// Pièces principales du parent interdites (toutes sauf celle gardée).
  Set<String> get forbidden => parent == null
      ? const {}
      : {for (final p in parent!.pieces) if (p.garment.isPrincipal && p.garment.id != kept?.id) p.garment.id};

  List<(String, bool)> get lines => [
        ('3 à 6 pièces principales ($mains)', mains >= 3 && mains <= 6),
        ('Un haut ou une couche', hasTop),
        ('Un bas', hasBottom),
        ('Une paire de chaussures', hasShoes),
        ('4 accessoires max. ($accessories)', accessories <= 4),
        if (parent != null) ('Exactement 1 pièce du parent gardée', kept != null && pieces.any((g) => g.id == kept!.id) && !pieces.any((g) => forbidden.contains(g.id))),
      ];

  bool get ok => lines.every((l) => l.$2);
}
