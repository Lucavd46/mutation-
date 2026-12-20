/// Modèles lus depuis l'API (docs/api/openapi.yaml). Parsing manuel : pas de codegen au sprint 1 (BUGS.md).
enum Family { top, outerwear, bottom, footwear, accessory }

Family familyOf(String s) => switch (s) {
      'TOP' => Family.top,
      'OUTERWEAR' => Family.outerwear,
      'BOTTOM' => Family.bottom,
      'FOOTWEAR' => Family.footwear,
      _ => Family.accessory,
    };

String familyLabel(Family f) => switch (f) {
      Family.top => 'HAUTS',
      Family.outerwear => 'COUCHES',
      Family.bottom => 'BAS',
      Family.footwear => 'CHAUSSURES',
      Family.accessory => 'ACCESSOIRES',
    };

class Garment {
  Garment({required this.id, required this.name, required this.category, required this.family, required this.imagePath, this.dominant});
  final String id, name, category;
  final Family family;
  final String? imagePath;
  final String? dominant;
  bool get isPrincipal => family != Family.accessory;

  factory Garment.fromJson(Map<String, dynamic> j) => Garment(
        id: j['id'] as String,
        name: j['name'] as String,
        category: j['category'] as String,
        family: familyOf(j['family'] as String),
        imagePath: (j['image'] as Map?)?['variants']?['medium'] as String?,
        dominant: (j['image'] as Map?)?['dominantColor'] as String?,
      );
}

class UserSummary {
  UserSummary({required this.id, required this.handle, required this.displayName, required this.level, required this.rank});
  final String id, handle, displayName, rank;
  final int level;
  factory UserSummary.fromJson(Map<String, dynamic> j) => UserSummary(
        id: j['id'] as String, handle: j['handle'] as String, displayName: (j['displayName'] ?? j['handle']) as String,
        level: (j['level'] ?? 1) as int, rank: (j['rank'] ?? 'rookie') as String,
      );
}

class Piece {
  Piece({required this.garment, required this.isInherited, this.survivalStreak = 0, this.itemId});
  final Garment garment;
  final bool isInherited;
  final int survivalStreak;
  final String? itemId;
}

class Outfit {
  Outfit({
    required this.id, required this.author, required this.caption, required this.pieces, required this.parentId,
    required this.rootId, required this.lineageCode, required this.generation, required this.children,
    required this.descendants, required this.likes, required this.canMutate, required this.myMutationId,
    required this.cannotMutateReason, required this.isDemo, required this.publishedAt, this.inheritedFrom,
  });
  final String id, rootId;
  final String? parentId, lineageCode, caption, myMutationId, cannotMutateReason;
  final UserSummary? author;
  final List<Piece> pieces;
  final int generation, children, descendants, likes;
  final bool canMutate, isDemo;
  final DateTime publishedAt;
  final UserSummary? inheritedFrom;
  Piece? get inherited => pieces.where((p) => p.isInherited).firstOrNull;

  factory Outfit.fromJson(Map<String, dynamic> j) {
    final counters = (j['counters'] as Map?) ?? const {};
    final viewer = (j['viewer'] as Map?) ?? const {};
    final inh = j['inherited'] as Map<String, dynamic>?;
    return Outfit(
      id: j['id'] as String,
      author: j['author'] == null ? null : UserSummary.fromJson(j['author'] as Map<String, dynamic>),
      caption: j['caption'] as String?,
      pieces: [
        for (final i in (j['items'] as List))
          Piece(
            garment: Garment.fromJson(i['garment'] as Map<String, dynamic>),
            isInherited: i['isInherited'] == true,
            survivalStreak: (i['survivalStreak'] ?? 0) as int,
            itemId: i['id'] as String?,
          ),
      ],
      parentId: j['parentId'] as String?,
      rootId: j['rootId'] as String,
      lineageCode: j['lineageCode'] as String?,
      generation: (j['generation'] ?? 0) as int,
      children: (counters['children'] ?? 0) as int,
      descendants: (counters['descendants'] ?? 0) as int,
      likes: (counters['likes'] ?? 0) as int,
      canMutate: viewer['canMutate'] == true,
      myMutationId: viewer['myMutationId'] as String?,
      cannotMutateReason: viewer['cannotMutateReason'] as String?,
      isDemo: j['isDemo'] == true,
      publishedAt: DateTime.parse(j['publishedAt'] as String),
      inheritedFrom: inh?['fromAuthor'] == null ? null : UserSummary.fromJson(inh!['fromAuthor'] as Map<String, dynamic>),
    );
  }
}

class LineageNode {
  LineageNode({required this.id, required this.parentId, required this.generation, required this.author, required this.inherited,
      required this.survivalStreak, required this.children, required this.descendants, required this.pieces});
  final String id;
  final String? parentId;
  final int generation, survivalStreak, children, descendants;
  final UserSummary? author;
  final Garment? inherited;
  final List<Piece> pieces;

  factory LineageNode.fromJson(Map<String, dynamic> j) => LineageNode(
        id: j['id'] as String,
        parentId: j['parentId'] as String?,
        generation: j['generation'] as int,
        author: j['author'] == null ? null : UserSummary.fromJson(j['author'] as Map<String, dynamic>),
        inherited: j['inheritedGarment'] == null ? null : Garment.fromJson(j['inheritedGarment'] as Map<String, dynamic>),
        survivalStreak: (j['survivalStreak'] ?? 0) as int,
        children: (j['childrenCount'] ?? 0) as int,
        descendants: (j['descendantsCount'] ?? 0) as int,
        pieces: [
          for (final p in (j['pieces'] as List? ?? const []))
            Piece(garment: Garment.fromJson(p['garment'] as Map<String, dynamic>), isInherited: p['isInherited'] == true),
        ],
      );
}

class Lineage {
  Lineage({required this.code, required this.focus, required this.ancestors, required this.descendants, required this.stats});
  final String? code;
  final LineageNode focus;
  final List<LineageNode> ancestors, descendants;
  final Map<String, dynamic> stats;
  List<LineageNode> get all => [...ancestors, focus, ...descendants];

  factory Lineage.fromJson(Map<String, dynamic> j) => Lineage(
        code: j['lineageCode'] as String?,
        focus: LineageNode.fromJson(j['focus'] as Map<String, dynamic>),
        ancestors: [for (final a in j['ancestors'] as List) LineageNode.fromJson(a as Map<String, dynamic>)],
        descendants: [for (final d in (j['descendants'] as Map)['nodes'] as List) LineageNode.fromJson(d as Map<String, dynamic>)],
        stats: (j['stats'] as Map<String, dynamic>?) ?? const {},
      );
}

class Me {
  Me({required this.user, required this.universes, required this.outfits, required this.mutations});
  final UserSummary user;
  final List<String> universes;
  final int outfits, mutations;
  factory Me.fromJson(Map<String, dynamic> j) => Me(
        user: UserSummary.fromJson(j['user'] as Map<String, dynamic>),
        universes: [for (final u in (j['profile']?['universes'] as List? ?? const [])) u as String],
        outfits: (j['stats']?['outfits'] ?? 0) as int,
        mutations: (j['stats']?['mutations'] ?? 0) as int,
      );
}
