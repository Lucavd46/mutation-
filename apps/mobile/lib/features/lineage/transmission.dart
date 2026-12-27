import '../../core/models.dart';

/// Cursors apply to the requested focus. The same node can also occur on
/// the selected path or on two pages when the tree changes between reads.
Lineage mergeLineage(Lineage first, Lineage page, {bool keepCursor = false}) {
  final ids = {first.focus.id, for (final n in first.ancestors) n.id};
  final merged = {
    for (final n in [...first.descendants, ...page.all])
      if (!ids.contains(n.id)) n.id: n,
  };
  return Lineage(
    code: first.code,
    focus: keepCursor ? first.focus : page.focus,
    ancestors: keepCursor ? first.ancestors : page.ancestors,
    descendants: merged.values.toList(),
    stats: page.stats,
    nextCursor: keepCursor ? first.nextCursor : page.nextCursor,
  );
}

class Transmission {
  const Transmission(this.garment, this.steps);
  final Garment garment;
  final List<LineageNode> steps;
  /// Identité de la pièce transmise ; nulle avec un ancien serveur.
  String? get originId => steps.last.pieces.where((p) => p.garment.id == garment.id).firstOrNull?.originId;
  /// « Introduite par @lou, gardée par @eden et @noa. »
  String get story {
    String who(LineageNode n) => n.author == null ? 'un styliste masqué' : '@${n.author!.handle}';
    final keepers = [for (final n in steps.skip(1)) who(n)];
    final list = keepers.length > 3 ? '${keepers.take(2).join(', ')} et ${keepers.length - 2} autres'
        : keepers.length > 1 ? '${keepers.take(keepers.length - 1).join(', ')} et ${keepers.last}' : keepers.firstOrNull ?? '';
    return 'Introduite par ${who(steps.first)}, gardée par $list.';
  }
  String get span => 'G${steps.first.generation} → G${steps.last.generation}';
}

/// A repeated garment is not necessarily inherited. Require a real parent
/// link and stop at any gap, including locked outfits and collapsed ranges.
List<Transmission> transmissions(List<LineageNode> nodes) {
  final byId = {
    for (final n in nodes)
      if (n.visible) n.id: n,
  };
  final previous = <String, LineageNode>{};
  final continued = <(String, String)>{};
  for (final n in byId.values) {
    final parent = byId[n.parentId];
    final item = n.inherited;
    if (item == null ||
        item.isPrivate ||
        !item.isPrincipal ||
        parent == null ||
        n.generation != parent.generation + 1 ||
        !parent.pieces.any((p) => p.garment.id == item.id) ||
        !n.pieces.any((p) => p.garment.id == item.id && p.isInherited)) {
      continue;
    }
    previous[n.id] = parent;
    continued.add((parent.id, item.id));
  }
  final paths = <Transmission>[];
  for (final last in byId.values) {
    final item = last.inherited;
    if (item == null ||
        !previous.containsKey(last.id) ||
        continued.contains((last.id, item.id))) {
      continue;
    }
    var current = last;
    final chain = [last];
    while (current.inherited?.id == item.id &&
        previous.containsKey(current.id)) {
      current = previous[current.id]!;
      chain.add(current);
    }
    paths.add(Transmission(item, chain.reversed.toList()));
  }
  return paths..sort((a, b) => b.steps.length.compareTo(a.steps.length));
}
