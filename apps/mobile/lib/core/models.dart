/// Modèles lus depuis l'API (docs/api/openapi.yaml). Parsing manuel : pas de codegen au sprint 1 (BUGS.md).
enum Family { top, outerwear, bottom, footwear, accessory }

Family familyOf(String s) => switch (s) {
      'TOP' => Family.top,
      'OUTERWEAR' => Family.outerwear,
      'BOTTOM' => Family.bottom,
      'FOOTWEAR' => Family.footwear,
      _ => Family.accessory,
    };

String familyCode(Family f) => switch (f) { Family.top => 'TOP', Family.outerwear => 'OUTERWEAR', Family.bottom => 'BOTTOM', Family.footwear => 'FOOTWEAR', Family.accessory => 'ACCESSORY' };

String familyLabel(Family f) => switch (f) {
      Family.top => 'HAUTS',
      Family.outerwear => 'COUCHES',
      Family.bottom => 'BAS',
      Family.footwear => 'CHAUSSURES',
      Family.accessory => 'ACCESSOIRES',
    };

double? _aspect(Map? image) {
  final w = image?['width'], h = image?['height'];
  return w is num && h is num && w > 0 && h > 0 ? w / h : null;
}

class Garment {
  Garment({required this.id, required this.name, required this.category, required this.family, required this.imagePath, this.dominant,
      this.colors = const [], this.universes = const [], this.fit, this.imageAspect});
  final String id, name, category;
  final Family family;
  final String? imagePath;
  final String? dominant, fit;
  final List<String> colors, universes;
  /// Largeur / hauteur de l'image, si l'API la donne (photos importées de toutes proportions).
  final double? imageAspect;
  bool get isPrincipal => family != Family.accessory;
  /// Photo retirée (compte supprimé, modération) : la pièce garde sa place mais ne se transmet plus.
  bool isWithdrawn = false;
  bool get canBeKept => isPrincipal && !isWithdrawn;
  bool isPrivate = false; // pièce importée du dressing (visible par son seul propriétaire)

  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'category': category,
        'family': switch (family) { Family.top => 'TOP', Family.outerwear => 'OUTERWEAR', Family.bottom => 'BOTTOM', Family.footwear => 'FOOTWEAR', Family.accessory => 'ACCESSORY' },
        'image': imagePath == null ? null : {'variants': {'medium': imagePath}, if (dominant != null) 'dominantColor': dominant, if (imageAspect != null) ...{'width': imageAspect, 'height': 1}},
        if (isPrivate) 'isPrivate': true,
        if (isWithdrawn) 'isWithdrawn': true,
      };

  factory Garment.fromJson(Map<String, dynamic> j) => Garment(
        id: j['id'] as String,
        name: j['name'] as String,
        category: j['category'] as String,
        family: familyOf(j['family'] as String),
        imagePath: (j['image'] as Map?)?['variants']?['medium'] as String?,
        dominant: (j['image'] as Map?)?['dominantColor'] as String?,
        colors: [for (final c in (j['colors'] as List? ?? const [])) c as String],
        universes: [for (final u in (j['universes'] as List? ?? const [])) u as String],
        fit: j['fit'] as String?,
        imageAspect: _aspect(j['image'] as Map?),
      )..isPrivate = j['isPrivate'] == true..isWithdrawn = j['isWithdrawn'] == true;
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
  Piece({required this.garment, required this.isInherited, this.survivalStreak = 0, this.itemId, this.originId, this.transform});
  final Garment garment;
  /// Transformation enregistrée (x, y, scale, rotation, z) — null pour les anciennes tenues.
  final Map<String, dynamic>? transform;
  final bool isInherited;
  final int survivalStreak;
  final String? itemId;
  /// Identité de la pièce dans la lignée, commune à tous ses porteurs : ouvre `/piece/{originId}` (D-050).
  final String? originId;
}

List<Placement>? _placements(bool freeLayout, List<Piece> pieces) => freeLayout
      ? [
          for (final p in pieces)
            Placement(
              garment: p.garment,
              x: (p.transform?['x'] as num? ?? 0.5).toDouble(), y: (p.transform?['y'] as num? ?? 0.5).toDouble(),
              scale: (p.transform?['scale'] as num? ?? 1).toDouble(), rotation: (p.transform?['rotation'] as num? ?? 0).toDouble(),
              z: (p.transform?['z'] as num? ?? 0).toInt(),
            ),
        ]
      : null;

class Outfit {
  Outfit({
    required this.id, required this.author, required this.caption, required this.pieces, required this.parentId,
    required this.rootId, required this.lineageCode, required this.generation, required this.children,
    required this.descendants, required this.likes, required this.canMutate, required this.myMutationId,
    required this.cannotMutateReason, required this.isDemo, required this.publishedAt, this.inheritedFrom,
    this.saves = 0, this.liked = false, this.saved = false, this.freeLayout = false, this.isPublic = true, this.isOpen = true,
  });
  /// Tenue publique ; ouverte aux mutations (réglage de son auteur).
  final bool isPublic, isOpen;
  final int saves;
  bool liked, saved;
  /// Glissée dans le fil parce que personne ne l'a encore mutée.
  bool awaitingRelay = false;
  /// Composée librement dans le Fit Builder (sprint 3) : rendu avec les transformations enregistrées.
  final bool freeLayout;
  List<Placement>? get placements => _placements(freeLayout, pieces);
  final String id, rootId;
  final String? parentId, lineageCode, caption, myMutationId, cannotMutateReason;
  final UserSummary? author;
  final List<Piece> pieces;
  final int generation, children, descendants, likes;
  final bool canMutate, isDemo;
  final DateTime publishedAt;
  final UserSummary? inheritedFrom;
  Piece? get inherited => pieces.where((p) => p.isInherited).firstOrNull;

  /// Pourquoi [g] ne peut pas être gardée par [me], ou null. Mêmes règles que le serveur, qui reste juge
  /// (D-021, D-034, D-041).
  String? whyNotKept(Garment g, {String? me}) {
    if (!g.isPrincipal) return 'Accessoire : il ne se transmet pas.';
    if (g.isWithdrawn) return 'Photo retirée : la pièce ne se transmet plus.';
    if (g.isPrivate && !isPublic && (me == null || author?.id != me)) return 'Photo protégée : elle reste entre abonnés.';
    return null;
  }
  /// La même tenue comme porteur d'une pièce, sans ses autres pièces : la pièce seule.
  LineageNode get bareNode => LineageNode(
        id: id, parentId: parentId, generation: generation, author: author, inherited: inherited?.garment, survivalStreak: inherited?.survivalStreak ?? 0,
        children: children, descendants: descendants, pieces: const []);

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
            originId: i['originItemId'] as String?,
            transform: (i['transform'] as Map?)?.cast<String, dynamic>(),
          ),
      ],
      parentId: j['parentId'] as String?,
      rootId: j['rootId'] as String,
      lineageCode: j['lineageCode'] as String?,
      generation: (j['generation'] ?? 0) as int,
      children: (counters['children'] ?? 0) as int,
      descendants: (counters['descendants'] ?? 0) as int,
      likes: (counters['likes'] ?? 0) as int,
      saves: (counters['saves'] ?? 0) as int,
      liked: viewer['liked'] == true,
      saved: viewer['saved'] == true,
      freeLayout: (j['canvas'] as Map?)?['template'] != null,
      canMutate: viewer['canMutate'] == true,
      myMutationId: viewer['myMutationId'] as String?,
      cannotMutateReason: viewer['cannotMutateReason'] as String?,
      isPublic: (j['visibility'] ?? 'public') == 'public',
      isOpen: j['mutationsEnabled'] != false && (j['status'] ?? 'published') == 'published',
      isDemo: j['isDemo'] == true,
      publishedAt: DateTime.parse(j['publishedAt'] as String),
      inheritedFrom: inh?['fromAuthor'] == null ? null : UserSummary.fromJson(inh!['fromAuthor'] as Map<String, dynamic>),
    );
  }
}

class LineageNode {
  LineageNode({required this.id, required this.parentId, required this.generation, required this.author, required this.inherited,
      required this.survivalStreak, required this.children, required this.descendants, required this.pieces, this.locked = false, this.freeLayout = false, this.ghost = false, this.isPublic = true});
  /// `ghost` : tenue supprimée par son auteur, gardée anonyme pour ne pas couper la lignée.
  final bool locked, freeLayout, ghost, isPublic;
  List<Placement>? get placements => _placements(freeLayout, pieces);
  // D-034 : une tenue publique peut contenir une pièce du dressing privé.
  // Le serveur masque les pièces des nœuds non accessibles.
  bool get visible => !locked && pieces.isNotEmpty;
  bool get exportable => visible && isPublic && !ghost && !pieces.any((p) => p.garment.isPrivate);
  final String id;
  final String? parentId;
  final int generation, survivalStreak, children, descendants;
  final UserSummary? author;
  final Garment? inherited;
  final List<Piece> pieces;

  factory LineageNode.fromJson(Map<String, dynamic> j) => LineageNode(
        freeLayout: j['freeLayout'] == true,
        // Seul `status` dit ce que ce lecteur peut voir : l'auteur et ses abonnés voient une tenue « followers ».
        locked: j['status'] == 'locked' || j['status'] == 'hidden',
        ghost: j['status'] == 'ghost',
        // `exportable` (serveur) complète la règle locale : jamais d'image d'une tenue non publique.
        isPublic: (j['visibility'] ?? 'public') == 'public' && j['exportable'] != false,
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
            Piece(garment: Garment.fromJson(p['garment'] as Map<String, dynamic>), isInherited: p['isInherited'] == true, originId: p['originItemId'] as String?, transform: (p['transform'] as Map?)?.cast<String, dynamic>()),
        ],
      );
}

class Lineage {
  Lineage({required this.code, required this.focus, required this.ancestors, required this.descendants, required this.stats, this.nextCursor});
  final String? nextCursor;
  final String? code;
  final LineageNode focus;
  final List<LineageNode> ancestors, descendants;
  final Map<String, dynamic> stats;
  List<LineageNode> get all => [...ancestors, focus, ...descendants];

  factory Lineage.fromJson(Map<String, dynamic> j) => Lineage(
        nextCursor: j['descendants']?['page']?['nextCursor'] as String?,
        code: j['lineageCode'] as String?,
        focus: LineageNode.fromJson(j['focus'] as Map<String, dynamic>),
        ancestors: [for (final a in j['ancestors'] as List) LineageNode.fromJson(a as Map<String, dynamic>)],
        descendants: [for (final d in (j['descendants'] as Map)['nodes'] as List) LineageNode.fromJson(d as Map<String, dynamic>)],
        stats: (j['stats'] as Map<String, dynamic>?) ?? const {},
      );
}

/// Un porteur de la pièce (`GET /pieces/{id}`) : `heirs` > 1 = bifurcation.
typedef PieceStep = ({LineageNode node, int heirs});
typedef PieceHeir = ({String outfitId, UserSummary? author, int generation, int reaches});
/// « Devine l'ancêtre » : une tenue lointaine et quatre racines, dont la sienne.
typedef AncestorQuestion = ({LineageNode outfit, List<LineageNode> options, bool isDemo});
typedef AncestorAnswer = ({bool correct, String rootId, String? code});
/// Exploration des pièces à reprendre (D-069) ; `alternatives` : familles qui ont une offre quand la page est vide.
typedef RelayCard = ({Outfit outfit, String garmentId});
typedef RelayPage = ({List<RelayCard> cards, String? nextCursor, List<Family> alternatives});
typedef DropRelay = ({Outfit outfit, String reason});

UserSummary? _author(Object? j) => j == null ? null : UserSummary.fromJson(j as Map<String, dynamic>);

/// Une page de la vie d'une pièce, le long d'une branche.
class PieceLife {
  PieceLife.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        garment = Garment.fromJson(j['garment'] as Map<String, dynamic>),
        introducedBy = _author(j['introducedBy']['author']),
        introducedIn = j['introducedBy']['generation'] as int,
        generations = j['stats']['generations'] as int,
        stylists = j['stats']['stylists'] as int,
        branches = j['stats']['branches'] as int,
        steps = [for (final n in j['steps']['nodes'] as List) (node: LineageNode.fromJson(n as Map<String, dynamic>), heirs: n['heirsCount'] as int)],
        nextCursor = j['steps']['page']['nextCursor'] as String?,
        endOutfitId = j['end']['outfitId'] as String,
        endAuthor = _author(j['end']['author']),
        canRelay = j['end']['canRelay'] == true,
        relayReason = j['end']['reason'] as String?,
        lineageCode = j['lineageCode'] as String?,
        exportable = j['exportable'] == true,
        myMutationId = j['end']['myMutationId'] as String?;
  final String id, endOutfitId;
  final Garment garment;
  /// Nul si la tenue d'introduction est masquée pour ce lecteur, ou supprimée.
  final UserSummary? introducedBy, endAuthor;
  final int introducedIn, generations, stylists, branches;
  final List<PieceStep> steps;
  final String? nextCursor, relayReason, myMutationId, lineageCode;
  /// `exportable` : l'affiche de la pièce est possible (ni photo de dressing, ni pièce retirée).
  final bool canRelay, exportable;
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

/// Pièce posée sur le canvas du Fit Builder (repère 9:16 normalisé, contrat `Transform`).
/// x, y = centre en fraction de la largeur/hauteur ; scale 1 = 50 % de la largeur ; rotation en degrés.
class Placement {
  Placement({required this.garment, this.x = 0.5, this.y = 0.5, this.scale = 1, this.rotation = 0, this.z = 0, this.locked = false});
  final Garment garment;
  double x, y, scale, rotation;
  int z;
  bool locked;

  Placement copy() => Placement(garment: garment, x: x, y: y, scale: scale, rotation: rotation, z: z, locked: locked);

  Map<String, dynamic> toItemJson() => {
        'garmentId': garment.id,
        'locked': locked,
        'transform': {
          'x': x.clamp(-0.5, 1.5), 'y': y.clamp(-0.5, 1.5), 'scale': scale.clamp(0.1, 4.0),
          'rotation': ((rotation + 180) % 360) - 180, 'z': z,
        },
      };

  Map<String, dynamic> toDraftJson() => {...toItemJson(), 'garment': garment.toJson()};

  factory Placement.fromDraftJson(Map<String, dynamic> j) {
    final t = (j['transform'] as Map?) ?? const {};
    return Placement(
      garment: Garment.fromJson(j['garment'] as Map<String, dynamic>),
      x: (t['x'] as num? ?? 0.5).toDouble(), y: (t['y'] as num? ?? 0.5).toDouble(),
      scale: (t['scale'] as num? ?? 1).toDouble(), rotation: (t['rotation'] as num? ?? 0).toDouble(),
      z: (t['z'] as num? ?? 0).toInt(), locked: j['locked'] == true,
    );
  }
}

/// Brouillon serveur (`/me/drafts`) : `payload` = état complet du canvas, format libre côté app.
class Draft {
  Draft({required this.id, required this.parentOutfitId, required this.payload, required this.updatedAt});
  final String id;
  final String? parentOutfitId;
  final Map<String, dynamic> payload;
  final DateTime updatedAt;
  factory Draft.fromJson(Map<String, dynamic> j) => Draft(
        id: j['id'] as String, parentOutfitId: j['parentOutfitId'] as String?,
        payload: (j['payload'] as Map).cast<String, dynamic>(), updatedAt: DateTime.parse(j['updatedAt'] as String),
      );
}


/// Profil public (`GET /users/{id}`).
class PublicProfile {
  PublicProfile({required this.user, required this.bio, required this.followers, required this.following, required this.outfits,
      required this.rootsStarted, required this.isPrivate, required this.isSelf, required this.follow, required this.canSeeContent, required this.dna});
  final UserSummary user;
  final String? bio;
  final int followers, following, outfits, rootsStarted;
  final bool isPrivate, isSelf, canSeeContent;
  final String follow; // none | pending | accepted
  final List<(String, int)> dna; // (univers, %)
  factory PublicProfile.fromJson(Map<String, dynamic> j) {
    final s = (j['stats'] as Map?) ?? const {};
    final v = (j['viewer'] as Map?) ?? const {};
    return PublicProfile(
      user: UserSummary.fromJson(j['user'] as Map<String, dynamic>), bio: j['profile']?['bio'] as String?,
      followers: (s['followers'] ?? 0) as int, following: (s['following'] ?? 0) as int, outfits: (s['outfits'] ?? 0) as int,
      rootsStarted: (s['rootsStarted'] ?? 0) as int, isPrivate: j['isPrivate'] == true, isSelf: v['isSelf'] == true,
      follow: (v['follow'] ?? 'none') as String, canSeeContent: v['canSeeContent'] != false,
      dna: [for (final d in (j['profile']?['styleDna'] as List? ?? const [])) ((d['name'] ?? d['universe']) as String, (d['percent'] ?? 0) as int)],
    );
  }
}

/// Notification interne persistante (`GET /notifications`).
class AppNotification {
  AppNotification({required this.id, required this.type, required this.read, required this.groupCount, required this.actor, required this.outfitId, required this.data, required this.createdAt, this.thumbnail});
  final String id, type;
  bool read;
  final int groupCount;
  final UserSummary? actor;
  final String? outfitId, thumbnail;
  final Map<String, dynamic> data;
  /// Pièce dont on ouvre la vie (alerte `piece_survival`).
  String? get pieceId => data['originItemId'] as String?;
  final DateTime createdAt;
  /// Tenue dont on ouvre la lignée (null pour un abonnement).
  String? get lineageOutfitId => (data['lineageOutfitId'] as String?) ?? outfitId;
  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: j['id'] as String, type: j['type'] as String, read: j['read'] == true, groupCount: (j['groupCount'] ?? 1) as int,
        actor: (j['actors'] as List? ?? const []).isEmpty ? null : UserSummary.fromJson((j['actors'] as List).first as Map<String, dynamic>),
        outfitId: j['outfitId'] as String?, data: ((j['data'] as Map?) ?? const {}).cast<String, dynamic>(),
        createdAt: DateTime.parse(j['createdAt'] as String),
        thumbnail: (j['thumbnail'] as Map?)?['variants']?['medium'] as String?,
      );
}

/// « Depuis ta dernière visite » (D-070) : une pièce, ses branches inédites. Tout ce qui arrive ici est consultable par le lecteur.
class PieceChange {
  PieceChange({required this.originId, required this.name, required this.alertIds, required this.branches});
  final String originId, name;
  final Set<String> alertIds;
  final List<ChangeBranch> branches;
  /// Compté sur ce qui est réellement affichable, jamais sur un total annoncé.
  int get styles => branches.fold(0, (n, b) => n + b.steps.length);
  factory PieceChange.fromJson(Map<String, dynamic> j) => PieceChange(
        originId: j['originItemId'] as String, name: j['garment']['name'] as String, alertIds: {...(j['alertIds'] as List).cast<String>()},
        branches: [for (final b in j['branches'] as List) (
          before: b['lastSeen'] == null ? null : Outfit.fromJson(b['lastSeen'] as Map<String, dynamic>),
          latest: Outfit.fromJson(b['latest'] as Map<String, dynamic>), stopped: b['stopped'] == true,
          steps: [for (final s in b['steps'] as List) (outfitId: s['outfitId'] as String, generation: s['generation'] as int, handle: s['author']['handle'] as String)],
        )],
      );
}
typedef ChangeStep = ({String outfitId, int generation, String handle});
typedef ChangeBranch = ({Outfit? before, Outfit latest, bool stopped, List<ChangeStep> steps});

class CollectionInfo {
  CollectionInfo({required this.id, required this.title, required this.itemsCount, required this.isPublic});
  final String id, title;
  final int itemsCount;
  final bool isPublic;
  factory CollectionInfo.fromJson(Map<String, dynamic> j) =>
      CollectionInfo(id: j['id'] as String, title: j['title'] as String, itemsCount: (j['itemsCount'] ?? 0) as int, isPublic: j['visibility'] == 'public');
}
