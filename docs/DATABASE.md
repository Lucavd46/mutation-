# MUTATION — Base de données

> Agent 09 · Database Engineer · vague 2 · 18/12/2026
> Sources de vérité : `apps/api/prisma/schema.prisma` (modèle Prisma ≥ 7) et
> `apps/api/prisma/migrations-notes/integrity.sql` (tout ce que Prisma ne sait pas exprimer :
> CHECK, triggers, index partiels, HNSW, fonctions). Décisions appliquées : **D-002** (règle de
> mutation), **D-003** (Daily Drop), **D-006** (mineurs, critique en 3 tags), **D-008** (Influence).
> Les deux fichiers ont été **exécutés et testés** sur PostgreSQL 16.15 (voir §13).

Sommaire : 1 Principes · 2 Modèle (ER) · 3 Arbre de mutation · 4 Intégrité · 5 Requêtes clés ·
6 Compteurs · 7 Suppression, RGPD, fantômes · 8 Seed de démo · 9 Recommandation (pgvector) ·
10 Cache Redis · 11 Volumétrie · 12 Migrations · 13 Résultats de vérification · 14 Points à aligner avec 05

---

## 1. Principes

| Sujet | Choix |
|---|---|
| SGBD | PostgreSQL ≥ 16 (testé en 16.15), extension **pgvector** (testée en 0.6.0). Pas d'autre extension. |
| ORM | Prisma 7 (`prisma-client` générateur, URL dans `prisma.config.ts`, driver adapter `@prisma/adapter-pg`). **Épingler `prisma@7.10.x`** : le tag npm `latest` pointe aujourd'hui sur `8.0.0-rc.45`, qui n'a plus de commande `validate` (§13). |
| Nommage | Modèles PascalCase, tables/colonnes snake_case via `@@map`/`@map`. Enums PostgreSQL natifs. |
| Clés | UUID v7 générés **par Prisma Client** (`@default(uuid(7))`, ordre ≈ chronologique → index B-tree compacts, curseurs triables). ⚠ Pas de défaut côté base : un `INSERT` SQL brut (seed, scripts) doit fournir l'`id`. Petits référentiels (catégories, tags) en `smallint`. |
| Dates | `timestamptz(3)` partout ; `date` pour les jours métier (plafond d'XP quotidien). |
| Règles métier | **En base** quand une violation corromprait l'arbre (règle D-002, immuabilité, cycles, compteurs structurels). **En API** pour le reste (plafonds d'XP, quotas de vote, modération). Les deux couches vérifient D-002 ; la base est le dernier rempart. |
| Données de démo | Colonne `is_demo` sur `users`, `garments`, `outfits`, `lineages`, `challenges` : exclues des stats produit, de la North Star (D-010) et de l'Influence ; purgeables d'un `DELETE … WHERE is_demo`. |

---

## 2. Modèle (entités principales)

46 modèles au total. Le diagramme montre le cœur ; les domaines secondaires sont listés dessous.

```mermaid
erDiagram
  USER ||--|| PROFILE : "1:1"
  USER ||--o{ AUTH_IDENTITY : ""
  USER ||--o{ SESSION : ""
  USER ||--o{ UPLOAD : "possède"
  USER ||--o{ GARMENT : "uploads détourés (owner_id)"
  USER ||--o{ WARDROBE_ITEM : "dressing"
  USER ||--o{ OUTFIT : "auteur (NULL si fantôme)"
  USER ||--o{ FOLLOW : ""
  USER ||--o{ BLOCK : ""
  USER ||--o{ LIKE : ""
  USER ||--o{ SAVE : ""
  USER ||--o{ CRITIQUE : "3 tags (D-006)"
  USER ||--o{ XP_EVENT : "grand livre"
  USER ||--o{ INFLUENCE_SNAPSHOT : "D-008"
  USER ||--o| USER_TASTE : "vector(13)"
  CATEGORY ||--o{ GARMENT : "18 catégories → famille"
  GARMENT ||--o{ OUTFIT_ITEM : "posée dans"
  OUTFIT ||--o{ OUTFIT : "parent_id (arbre)"
  OUTFIT ||--o{ OUTFIT_ITEM : "3–6 principales + 0–4 secondaires"
  OUTFIT_ITEM ||--o{ OUTFIT_ITEM : "inherited_from_item_id"
  OUTFIT ||--o| LINEAGE : "racine → code MT-XXXX + stats"
  OUTFIT ||--o| OUTFIT_FEATURES : "vector(13)"
  OUTFIT ||--o{ LIKE : ""
  OUTFIT ||--o{ SAVE : ""
  OUTFIT ||--o{ CRITIQUE : ""
  OUTFIT ||--o{ HERITAGE_THANKS : ""
  CHALLENGE }o--|| OUTFIT : "racine du Daily Drop"
  CHALLENGE }o--|| OUTFIT_ITEM : "pièce imposée"
  CHALLENGE ||--o{ CHALLENGE_ENTRY : "participations = mutations de la racine"
  BATTLE ||--o{ BATTLE_ENTRY : "V1"
  BATTLE ||--o{ VOTE : "duels en paires (V1)"

  OUTFIT {
    uuid id PK
    uuid author_id FK "NULL = fantôme"
    uuid parent_id FK "NULL = racine G0, immuable"
    uuid root_id FK "trigger, immuable"
    int generation "trigger, Gn affiché"
    int eff_generation "trigger, anti ping-pong"
    uuid_array path "trigger, racine→soi inclus"
    enum status "PUBLISHED|HIDDEN|GHOST"
    int children_count "trigger"
    int descendants_count "worker"
    bigint created_txid "verrou de composition"
  }
  OUTFIT_ITEM {
    uuid id PK
    uuid outfit_id FK
    uuid garment_id FK
    enum family "trigger, instantané"
    bool is_main "trigger"
    uuid inherited_from_item_id FK "≤1 par tenue"
    uuid origin_item_id FK "trigger"
    smallint survival_generations "trigger"
  }
  LINEAGE {
    uuid root_outfit_id PK
    text code UK "MT-7K2Q"
    int node_count
    int stylist_count
    int country_count
    uuid top_survivor_item_id
  }
```

Domaines secondaires : `brands`, `style_tags` (+ tables de liaison), `outfit_drafts` (brouillons
du Fit Builder), `comments` (V1, D-006), `collections`/`collection_items`, `reports`
(modération), `notifications`/`notification_preferences`, `push_devices`, `seasons`,
`player_ratings` (Glicko-2), `rankings` (instantanés), `mission_definitions`/`user_missions`,
`achievements`/`user_achievements`. Battle/Vote/Season sont créés dès le MVP (coût nul) mais ne
sont alimentés qu'en V1 (D-004).

Choix structurants :
- **Pas de table `Mutation` séparée** : une mutation EST une tenue avec `parent_id`. Une tenue a au plus 1 parent, fixé à la création. (GAME_DESIGN Q1 « arbre ou DAG » : arbre strict. Si la Fusion arrive, on ajoutera `outfit_parents(child, parent, rank)` ; `parent_id` restera le parent principal — coût de migration faible.)
- **`family` copiée dans `outfit_items`** : la famille d'une catégorie peut être revue ; une tenue publiée ne doit pas devenir invalide rétroactivement.
- **`Profile` séparé de `User`** : `users` = légal/auth (email, date de naissance, statut de suppression), `profiles` = public. Facilite l'export RGPD et la purge.

---

## 3. Arbre de mutation : modélisation

### 3.1 Options comparées

| Critère (charge réelle de MUTATION) | Adjacence seule | **Adjacence + root_id + generation + path uuid[]** (retenu) | `ltree` | Table de fermeture |
|---|---|---|---|---|
| Insertion d'une mutation | 1 ligne | 1 ligne (+ calcul O(profondeur) en trigger) | 1 ligne | 1 + profondeur lignes |
| Lignée ascendante (G0 → Gn, écran ADN, export SURVIVOR) | CTE récursive, n allers | **1 lecture** (`path`) + jointure PK | 1 lecture | jointure indexée |
| Enfants directs | index `parent_id` | idem | idem | `depth = 1` |
| Sous-arbre paginé par génération | CTE récursive complète puis tri | **`root_id, generation` + filtre `path[g+1] = X`** (§5.2) | `<@` + GiST | `ancestor = X` |
| Stats d'arbre (descendants, pays, stylistes) | CTE | `WHERE root_id = …` (index) | idem | idem |
| Profondeur effective / Influence (paires ancêtre-descendant) | CTE coûteuse | `unnest(path)` → **vue `outfit_closure`** | possible | natif |
| Intégrité (pas de cycle, cohérence) | FK + trigger | FK + trigger + CHECK sur `path` | labels texte (UUID → 36 car. par niveau, pas de FK) | 2 structures à garder synchrones |
| Stockage | minimal | +16 o × (profondeur+1) par tenue | ~37 o × profondeur | ~40 o × profondeur **lignes** + index |
| Extension requise | non | non | oui | non |

### 3.2 Décision

**Liste d'adjacence (`parent_id`) + `root_id` + `generation` + chemin matérialisé `path uuid[]`**,
les trois derniers calculés par trigger `BEFORE INSERT` et **immuables**.

- `ltree` est écarté : labels texte sans FK, UUID trop longs, extension en plus, et rien qu'il
  fasse que `uuid[]` ne fasse aussi bien ici (l'arbre ne se réorganise jamais).
- La **table de fermeture demandée par 10** (RECOMMENDATION §5.2) n'est **pas** stockée : chaque
  `path` contient déjà tous les ancêtres. Elle est fournie par la **vue `outfit_closure
  (ancestor_id, descendant_id, depth ≥ 1)`** (integrity.sql §9), qui donne exactement le contrat
  attendu par les requêtes Influence de 10. Si le batch quotidien devient lent (> ~1 M tenues),
  on la matérialise (`CREATE MATERIALIZED VIEW … ; REFRESH CONCURRENTLY` nocturne) sans changer
  les requêtes.
- **`eff_generation`** (demandé par 10) est une colonne calculée par le même trigger :
  `parent.eff_generation + 1` si l'auteur n'a signé **aucun des 3 ancêtres directs** (parent inclus),
  `+ 0` sinon ; `0` pour une racine. Testé : A→B→A donne G2 mais `eff_generation = 1` (§13).
- Pas d'index GIN sur `path` : mesuré 70× plus lent que le filtre `path[g+1]` sur l'index
  `(root_id, generation)` (§5.2), et son coût d'écriture croît avec la profondeur.

### 3.3 Pourquoi aucun cycle n'est possible

1. `parent_id` est fixé à l'`INSERT` et ne peut plus changer (trigger `outfits_immutable_bu`, code `MU031`),
   pas plus que `root_id`, `generation`, `eff_generation`, `path`, `published_at`.
2. La FK `parent_id → outfits(id)` impose que le parent existe **avant** l'enfant.
3. `generation(enfant) = generation(parent) + 1` (trigger + CHECK `outfits_path_chk`).
   Un cycle x₀ → … → xₖ = x₀ impliquerait `generation(x₀) = generation(x₀) + k`, k ≥ 1. ∎

Garde-fous redondants : CHECK `parent_id <> id`, refus si `NEW.id` est déjà dans `parent.path`
(`MU099`), suppression d'un parent interdite tant qu'il a des enfants (`ON DELETE RESTRICT`,
la suppression passe par `outfit_delete()` qui crée un fantôme). Les quatre tentatives de cycle
testées sont rejetées (§13).

### 3.4 Pièces et survie

`outfit_items.inherited_from_item_id` pointe vers la **ligne** de la pièce dans le parent (et pas
seulement vers le vêtement) : la chaîne de transmission est donc exacte même si le même vêtement
réapparaît ailleurs dans l'arbre. Le trigger calcule `origin_item_id` (où la pièce est entrée
dans la lignée) et `survival_generations` (cargo G2 → G3 = 2, cf. DEMO_CONTENT : « survit depuis
2 générations »). « Pièce la plus durable » = `max(survival_generations)` par `origin_item_id`.

---

## 4. Intégrité

### 4.1 Flux d'écriture d'une mutation (API)

Une seule transaction : `INSERT outfits` puis `INSERT outfit_items` (create imbriqué Prisma, ou
`$transaction` interactive). La règle D-002 ne peut se vérifier qu'une fois **toutes** les pièces
posées : elle est portée par une **CONSTRAINT TRIGGER `DEFERRABLE INITIALLY DEFERRED`**, exécutée
au `COMMIT`. Un rejet annule tout ; aucune tenue invalide n'est jamais visible.

### 4.2 Garanties en base

| Garantie | Mécanisme |
|---|---|
| 3–6 principales, 0–4 secondaires, ≥ 1 haut (ou couche ext.), ≥ 1 bas, ≥ 1 chaussure | `mutation_validate()` au COMMIT (MU010–MU012) |
| Racine : aucune pièce héritée | idem (MU020) |
| Mutation : **exactement 1** pièce héritée | index unique partiel `outfit_items_one_inherited_uq` (≤ 1, immédiat, 23505) + COMMIT (≠ 0 → MU021) |
| La pièce héritée est une pièce **principale du parent**, même vêtement | COMMIT (MU022, MU023) |
| **Aucune autre** pièce principale du parent, même ré-ajoutée depuis le catalogue | COMMIT (MU024) |
| 1 mutation par utilisateur et par parent | index unique partiel `(parent_id, author_id)` (le fantôme libère la place) |
| Parent mutable (publié, non fantôme, politique OPEN / abonnés), pas de blocage | trigger `BEFORE INSERT` (MU001–MU003) |
| Chronologie | MU004 |
| Composition figée après publication | `created_txid = txid_current()` sinon MU030 (ajout, modification, suppression) |
| Champs d'arbre et auteur immuables ; fantôme définitif | MU031 |
| Pas de cycle | §3.3 (MU031, MU099, FK) |
| Daily Drop : participation = mutation **directe** de la racine qui garde la pièce imposée, dans la fenêtre | MU040, MU041 |
| Divers | CHECK : handle `[a-z0-9._]{3,24}`, pays ISO-2, 1–3 tags distincts par critique, licence des visuels, code `MT-` en base32 Crockford, vecteurs de style valides, compteurs ≥ 0 |

### 4.3 Ce qui reste à l'API

Âge ≥ 15 ans à l'inscription (D-006), plafond 400 XP/jour (D-007), quotas de vote, anti-fraude
(multi-comptes, anneaux), modération, et une **pré-validation D-002 identique** pour répondre
avec un message précis avant d'écrire.

### 4.4 Codes d'erreur

SQLSTATE personnalisés `MU0xx` (liste en tête d'integrity.sql). Comment les lire côté Prisma 7
(vérifié, §13) :
- create imbriqué : `PrismaClientKnownRequestError` (`code = 'P2039'` observé) avec
  `meta.driverAdapterError.cause.originalCode = 'MU021'` ;
- `$transaction` interactive : l'erreur du COMMIT remonte en `DriverAdapterError` brute,
  `cause.originalCode = 'MU024'`.
→ L'API doit lire `originalCode` dans les deux formes et le mapper vers un message utilisateur
(table `MU0xx → i18n` à écrire par 05/backend). `23505` sur `outfits_one_mutation_per_parent_uq`
= « tu as déjà muté cette tenue » ; sur `outfit_items_one_inherited_uq` = « une seule pièce peut
être gardée ».

---

## 5. Requêtes clés

### 5.1 Lignée ascendante (écran ADN, export SURVIVOR)

```sql
SELECT a.id, a.generation, a.author_id, a.status
FROM outfits d
CROSS JOIN LATERAL unnest(d.path) WITH ORDINALITY AS p(id, ord)
JOIN outfits a ON a.id = p.id
WHERE d.id = $1
ORDER BY p.ord;
-- index : outfits_pkey uniquement. Mesuré : 10 ms pour 2 137 ancêtres (cas extrême).
```

Pièce héritée le long de la lignée : `outfit_items WHERE outfit_id = ANY($path) AND inherited_from_item_id IS NOT NULL`.

### 5.2 Sous-arbre paginé par fenêtre de générations

Un nœud X de génération g est ancêtre de Y **ssi** `Y.root_id = X.root_id AND Y.path[g+1] = X`.

```sql
-- Page de 50 descendants de X, générations g+1 … g+3, curseur (generation, id)
SELECT id, parent_id, generation, author_id, children_count, descendants_count
FROM outfits
WHERE root_id = $root AND generation BETWEEN $g + 1 AND $g + 3
  AND path[$g + 1] = $x
  AND (generation, id) > ($cursor_gen, $cursor_id)
ORDER BY generation, id
LIMIT 50;
-- index : outfits_root_id_generation_idx (root_id, generation) + filtre.
-- Mesuré (arbre de 10 000 nœuds, sous-arbre de 6 193) : 1,1–1,7 ms,
-- contre 117 ms avec path @> ARRAY[x] (seq scan, GIN mal estimé).
```

Vue ADN « branches principales d'abord » (enfants directs) : `WHERE parent_id = $x ORDER BY
descendants_count DESC, id` sur l'index partiel `outfits_children_rank_idx`.
⚠ Le front ne doit **jamais** charger un arbre entier : fenêtre de 3 générations + « voir plus ».
Les vues larges (arbre de 10 000 nœuds) utilisent un rendu agrégé précalculé (§10).

### 5.3 Statistiques d'arbre (Fashion DNA)

Stockées dans `lineages`, recalculées par `lineage_refresh_stats(root)` (worker, débounce §6) :

```sql
-- descendants de chaque nœud, en une passe :
SELECT lineage_refresh_descendants($root);   -- 0,6 s pour 10 000 nœuds de profondeur moy. 80
-- stats de l'arbre :
SELECT lineage_refresh_stats($root);          -- 52 ms pour 10 000 nœuds
--   node_count, max_generation, stylist_count (auteurs distincts),
--   country_count (pays figés à la publication), leaf_count (« branches »),
--   mutations_24h (« arbres en éruption »), top_survivor_item_id / top_survivor_gens.
```

Stats d'un **sous-arbre** (« ta tenue a inspiré … ») :

```sql
SELECT count(*) - 1                     AS descendants,
       count(DISTINCT author_id)        AS stylistes,     -- fantômes exclus (NULL)
       count(DISTINCT country_code)     AS pays
FROM outfits
WHERE root_id = $root AND generation >= $g AND path[$g + 1] = $x;  -- count(*) seul mesuré : 12 ms / 6 193 nœuds
```

Pièce la plus durable d'un arbre :

```sql
SELECT i.origin_item_id, max(i.survival_generations) AS gens
FROM outfit_items i JOIN outfits o ON o.id = i.outfit_id
WHERE o.root_id = $root AND i.is_main
GROUP BY i.origin_item_id ORDER BY gens DESC LIMIT 1;
-- index : outfit_items (origin_item_id, survival_generations DESC) pour « où est allé mon cargo ».
```

Le compteur de l'écran (« 128 mutations ») = `lineages.node_count − 1`.

### 5.4 Autres requêtes indexées

| Usage | Index |
|---|---|
| Feed « récents publics », curseur | partiel `outfits_feed_public_idx (published_at DESC, id DESC) WHERE PUBLISHED AND PUBLIC` |
| « Sois le premier à muter » | partiel `outfits_unmutated_idx WHERE PUBLISHED AND children_count = 0` |
| Profil (tenues d'un auteur) | `(author_id, published_at DESC)` |
| Anti « supprimer puis republier » pour l'XP | `(author_id, garment_set_hash)` |
| Explore « arbres en éruption » / « plus grands arbres » | `lineages (mutations_24h DESC)`, `(node_count DESC)` |
| Catalogue par catégorie / couleur / popularité | `garments (category_id, status, color_primary)`, GIN `colors`, `(status, uses_count DESC)` |
| Notifications non lues, signalements ouverts, purge RGPD | index partiels dédiés |

Bonne pratique API : **ne jamais sélectionner `path` dans les listes** (feed, profil) — utiliser
`omit: { path: true }` global dans Prisma Client. Le chemin n'est utile qu'à l'écran ADN.

---

## 6. Compteurs dénormalisés et recalcul

| Compteur | Mise à jour | Source de vérité / réparation |
|---|---|---|
| `outfits.children_count`, `last_mutated_at` | trigger synchrone (insert/delete de tenue) | `count(*) … parent_id` |
| `outfits.likes/saves/critiques_count`, `collection` | trigger synchrone `social_counters_aid` | tables `likes`, `saves`, `critiques` |
| `profiles.followers/following_count` | trigger sur `follows` (ACCEPTED seulement) | `follows` |
| `profiles.outfits_count`, `mutations_count` | triggers tenue + `outfit_delete` | `outfits` |
| `garments.uses_count`, `inherited_count` | trigger sur `outfit_items` | `outfit_items` |
| `challenges.participants_count` | trigger | `challenge_entries` |
| `outfits.descendants_count` | **worker** (`lineage_refresh_descendants`) | `path` |
| `lineages.*` (stats d'arbre) | **worker** (`lineage_refresh_stats`) | `outfits`, `outfit_items` |
| `profiles.inspired_count`, `influence_score`, `xp_total`, `level` | worker | `outfit_closure`, `influence_snapshots`, `xp_events` |

**Pourquoi `descendants_count` n'est pas synchrone** : une mutation en G40 mettrait à jour 40
lignes ancêtres, toutes dans le même arbre viral → contention de verrous sur la racine. Le worker
reçoit l'événement `outfit.published{root_id}` (BullMQ), **débounce 30 s par `root_id`** (job id
= root), puis recalcule l'arbre en une passe ensembliste. Les paliers de notification (10, 50,
100, 500 descendants) sont détectés à ce moment (comparaison avant/après).

**Bascule prévue** si un compteur social devient chaud (> ~50 likes/s sur une tenue) : `HINCRBY`
Redis `cnt:outfit:{id}` + flush toutes les 10 s (`UPDATE … SET likes_count = likes_count + Δ`),
les triggers concernés étant alors retirés. Pas avant d'avoir mesuré.

**Réparation** : job nocturne qui recalcule tous les compteurs synchrones sur les lignes modifiées
dans les 48 h et journalise les écarts (un écart ≠ 0 = bug à corriger, pas un état normal).

---

## 7. Suppression, soft delete, RGPD, nœuds fantômes

### 7.1 Tenue supprimée par son auteur ou par la modération — `outfit_delete(id, reason)`

- **Feuille** (aucun enfant) → suppression **physique** (pièces, likes, critiques… en cascade),
  puis **ramassage** des ancêtres fantômes devenus feuilles (un fantôme n'existe que pour garder
  l'arbre connexe).
- **Nœud interne** → **nœud fantôme** (GAME_DESIGN §1) : `status = GHOST`, `author_id`, légende,
  rendu, pays effacés, `mutation_policy = CLOSED` ; on garde id, parent, racine, génération,
  chemin et **pièces** (pour que la pièce héritée par les enfants reste traçable). Likes, saves,
  critiques, commentaires, remerciements et tags du nœud sont supprimés. Les enfants gardent leur lien.
- Une racine de Daily Drop n'est jamais supprimée physiquement (raison forcée à `MODERATED`).
- La fonction **renvoie les clés S3** à effacer ; l'API les supprime après le COMMIT.

### 7.2 Compte supprimé — `user_purge(user, withdraw_visuals)`

> **Fait en 0.7.0 (D-054), autrement que ci-dessous** : l'API (`apps/api/src/auth/account.ts`) efface tenue par tenue dans l'ordre de
> verrous commun, une transaction à la fois, toutes les heures ; elle
> retire toujours les visuels importés, puis appelle `user_purge(user, true)` pour effacer le compte lui-même.
> Table ajoutée : `password_resets` (une ligne par compte, code haché, essais restants, expiration), vidée par le même passage.
> D-061 ajoute `pending_signups` : inscriptions qui attendent leur code (une par adresse, mot de passe haché, naissance ramenée au 1er
> du mois). Effacée à la confirmation, sinon après 24 h par ce même passage.

1. Demande → `users.status = PENDING_DELETION`, `deletion_scheduled_for = now() + 30 j`
   (CHECK de cohérence) ; compte invisible immédiatement (filtre API), réactivable pendant 30 j.
2. Job quotidien (index partiel `users_pending_deletion_idx`) → `user_purge` : chaque tenue passe
   par `outfit_delete` (feuilles d'abord), avatars/bannières/exports supprimés, puis
   `DELETE users` → cascade (profil, sessions, likes, follows, dressing, missions, XP, goût).
3. Pièces **uploadées** par l'utilisateur : `owner_id → NULL`. Si `withdraw_visuals`, statut
   `VISUAL_WITHDRAWN` → silhouette grise de la catégorie dans **toutes** les tenues descendantes
   (GAME_DESIGN Q3), et clés S3 renvoyées pour effacement.
4. Ce qui reste : squelette anonyme (ids, liens, pièces catalogue). **Validation juridique requise**
   (GAME_DESIGN Q2, agent 12) ; l'alternative (casser les arbres) est techniquement possible mais
   détruit la valeur des autres.

Les **votes** (V1) gardent `voter_id → NULL` (`SetNull`) pour ne pas fausser les résultats clos.
Les **critiques** et commentaires d'un compte supprimé sont **anonymisés** (`author_id → NULL`,
`SetNull`) : les compteurs et la critique des autres restent justes, sans donnée nominative. Les
likes, saves et follows sont supprimés (cascade).

### 7.3 Soft delete : où, et où pas

| Table | Stratégie |
|---|---|
| `users` | statut `PENDING_DELETION` (30 j) puis purge physique |
| `outfits` | `deleted_at` **uniquement** pour les fantômes ; sinon physique |
| `comments` (V1) | `deleted_at` + statut (fil de réponses préservé) |
| `garments` | statut (`HIDDEN`, `VISUAL_WITHDRAWN`, `MODERATED`) : jamais supprimés tant qu'une tenue les utilise (`RESTRICT`) |
| likes, saves, follows, critiques | suppression physique (pas d'historique utile) |
| `xp_events`, `influence_snapshots`, `votes` | append-only, jamais modifiés |

Prisma ne filtre rien automatiquement : toute lecture publique de tenues filtre
`status = 'PUBLISHED'` (ou affiche les fantômes en silhouette dans la vue ADN uniquement).
Recommandation : une extension Prisma Client `publicOutfits` qui ajoute ce filtre.

**Export RGPD** (droit d'accès) : requête par `user_id` sur `users`, `profiles`, `outfits`,
`likes`, `saves`, `critiques`, `follows`, `xp_events`, `influence_snapshots`, `uploads` → JSON +
archive des médias. Mineurs anonymisés dans les exports d'autrui (D-006).

---

## 8. Plan de seed de démonstration

Script `apps/api/prisma/seed.ts` (à écrire), **déterministe** (graine RNG fixe), idempotent
(`DELETE … WHERE is_demo` puis réinsertion), toutes les lignes `is_demo = true`.

**Catégories (18, D-002)** : TOP = T-shirts, Maillots, Hoodies, Pulls ; OUTERWEAR = Vestes,
Manteaux ; BOTTOM = Jeans, Baggys, Cargos, Joggings, Shorts ; FOOTWEAR = Sneakers ;
ACCESSORY = Casquettes, Bonnets, Lunettes, Sacs, Bijoux, Accessoires.

**Pièces (~60)** : 3 à 4 par catégorie, `source = CATALOG`, `license_source = IN_HOUSE`,
illustrations SVG maison, **aucune marque** (D-005), nom descriptif. Doivent exister toutes les
pièces de DEMO_CONTENT : veste workwear bleue, baggy noir, baskets montantes blanc/gris, maillot
de foot vintage vert, baskets basses blanches, cargo beige, sabots/derbies marron (voir §14),
hoodie gris délavé, runners argent, casquette 5-panel noire, baby tee argenté, jean taille basse,
plateformes blanches, lunettes ovales, bombers orange, t-shirt imprimé blanc, jean brut, skate
shoes noires, bonnet rouge, coupe-vent noir, cargo gris technique, trail shoes kaki, sac bandoulière.

**Utilisateurs (20 nommés)** : `@kofi.fit`, `@lea.archv`, `@tomo.kyoto`, `@nadia.wav`, `@ines.k`,
`@yanis.skt`, `@mika.tech`, `@daily.drop` (`role = OFFICIAL`) + 12 autres, répartis sur ≥ 9 pays,
tous majeurs, `is_demo`.

**Arbres** (insérés via les vraies fonctions, donc soumis à toutes les contraintes) :

| Arbre | Contenu | Points imposés |
|---|---|---|
| **MT-7K2Q** (vedette) | ~128 mutations générées procéduralement | Lignée exacte G0 `@kofi.fit` → G1 `@lea.archv` (garde le baggy noir) → G2 `@tomo.kyoto` (garde le maillot vert) → G3 `@nadia.wav` (garde le cargo beige, `survival_generations = 2`) ; une autre branche où le maillot vert survit **5 générations** ; 4 feuilles « branches » principales ; 9 pays |
| **MT-2B9F** | ~25 nœuds | `@yanis.skt` en G5, pièce héritée = jean baggy brut |
| **Daily Drop du jour** | racine `@daily.drop`, pièce imposée = bombers orange, ~40 participations | `challenges` avec fenêtre de 24 h centrée sur l'heure du seed |
| Hors arbres | `@ines.k` G0 sans enfant (CTA « Sois le premier à muter ») ; `@mika.tech` G1 d'une petite racine (coupe-vent gardé) | |

Le code de lignée est aléatoire à la création : le seed fait ensuite
`UPDATE lineages SET code = 'MT-7K2Q' WHERE root_outfit_id = …` (format valide en base32 Crockford).
Les `published_at` sont échelonnés (parent < enfant, MU004) sur 30 jours ; le seed insère avec
`published_at` explicite dans l'ordre des générations. En fin de seed : `lineage_refresh_descendants`
et `lineage_refresh_stats` sur chaque racine. Likes/saves : générés à partir des 20 comptes
(ordre de grandeur réel, voir §14 pour l'écart avec les chiffres affichés par les prototypes).

---

## 9. Recommandation (demandes de 10)

| Demande (RECOMMENDATION.md) | Réponse dans le schéma |
|---|---|
| pgvector | `extensions = [vector]` (preview `postgresqlExtensions`), testé avec pgvector 0.6.0 |
| `outfit_features(outfit_id, style vector(13), dominant, palette, updated_at)` | modèle `OutfitFeatures` ; CHECK `mu_style_vec_ok` (13 composantes ≥ 0, somme 1 ± 1e-3) ; index **HNSW cosinus** `outfit_features_style_hnsw` (plan vérifié : `Index Scan … Order By style <=> …`) |
| `user_taste(user_id, vec, mass, updated_at)` | modèle `UserTaste` (cascade à la purge) |
| `outfit_closure(ancestor_id, descendant_id, depth)` | **vue** dérivée de `path` (§3.2), matérialisable plus tard |
| `outfit.eff_generation` | colonne calculée par trigger, immuable, CHECK `0 ≤ eff_generation ≤ generation` |
| `influence_snapshot` | modèle `InfluenceSnapshot` (I, M, P, C, O, D bruts + composantes JSON + version de formule) |

Écarts à corriger dans les requêtes de 10 : la table s'appelle `outfits` (pas `outfit`), la date
est `published_at` (pas `created_at`), il n'y a pas de `author_trust_level` sur `outfits`
(le niveau de confiance vit dans `user_trust`, non encore modélisé). Tables proposées par 10 et
**non créées** (en attente de 05) : `impression` (partitionnée), `garment_assoc`,
`similarity_flag`, `user_trust`, `user_device_cluster`, `user_community`, `user_dna_public`.

---

## 10. Cache Redis

Postgres reste la vérité ; Redis ne contient que du recalculable. Préfixe `mu:` ; clés avec
hash-tag `{…}` pour rester compatibles Redis Cluster.

| Clé | Type | TTL | Écriture / invalidation |
|---|---|---|---|
| `mu:lin:code:{MT-7K2Q}` → root_id | string | 7 j | immuable ; supprimée si l'arbre disparaît |
| `mu:lin:{root}:stats` | hash | 10 min | réécrite par le worker après `lineage_refresh_stats` |
| `mu:lin:{root}:view:{node}:{g0}-{g1}` | JSON (fenêtre ADN) | 2 min | `DEL` par motif via un **numéro de version** : `mu:lin:{root}:ver` incrémenté à chaque mutation ; la clé de fenêtre inclut la version (pas de `SCAN`/`KEYS`) |
| `mu:outfit:{id}:card` | JSON | 5 min | invalidée sur fantôme / modération / changement de visibilité |
| `mu:outfit:{id}:cnt` | hash (likes, saves…) | 10 min | lu en priorité pour l'affichage ; write-behind si bascule §6 |
| `mu:feed:fresh` | **sorted set** (score = published_at) | — | `ZADD` à la publication, `ZREMRANGEBYRANK` pour garder 5 000 ; retrait sur fantôme |
| `mu:feed:u:{user}` | list (ids classés par 10) | 15 min | recalcul à la demande |
| `mu:trees:erupting` | **sorted set** (score = mutations 24 h) | — | `ZINCRBY` à chaque mutation + recalcul horaire exact depuis `lineages` |
| `mu:lb:{board}:{period}` | **sorted set** (classements V1) | fin de période + 7 j | `ZINCRBY` ; instantané figé dans `rankings` à la clôture |
| `mu:dd:{challenge}:n` | compteur | fin du drop + 1 j | `INCR` à la participation (affichage) ; vérité = `participants_count` |
| `mu:xp:{user}:{day}` | compteur | 48 h | plafond 400 XP/jour (D-007), vérité = `xp_events` |
| `mu:rl:{user}:{action}` | compteur fenêtre fixe | 60 s | rate limiting (publication, like, signalement) |
| `mu:idem:{key}` | string | 24 h | idempotence des POST (double tap sur « Publier ») |

Règles : jamais de données personnelles sensibles (date de naissance, email) en cache ; purge
des clés `mu:*:{user}*` dans `user_purge` côté API ; en cas de panne Redis, l'API lit Postgres
(dégradé mais correct).

---

## 11. Volumétrie

Hypothèses : bêta 1 500 utilisateurs (D-012) ; cible 12 mois ≈ 100 k MAU, 1 M de tenues,
profondeur moyenne 15, 6 pièces par tenue, 50 likes par tenue.

| Table | Lignes (1 M tenues) | Taille estimée (tables + index) |
|---|---|---|
| `outfits` | 1 M | ~0,6 Go (≈ 350 o/ligne + `path` 16 o × 16) |
| `outfit_items` | 6 M | ~1,2 Go |
| `likes` | 50 M | ~4–5 Go (PK composite + index inverse) |
| `outfit_closure` (vue) | Σ profondeurs ≈ 15 M (virtuel) | 0 (≈ 0,9 Go si matérialisée) |
| `outfit_features` | 1 M | ~0,15 Go + HNSW ~0,2 Go |
| `xp_events`, `notifications` | 20–50 M | partitionner par mois au-delà de 50 M (V1) |

Mesures sur la base de test (§13) : 40 201 tenues / 120 600 pièces générées avec la règle D-002
réelle ; générateur volontairement profond (profondeur max 2 136, moyenne 80) → `outfits` 199 Mo,
car le `path` est en TOAST. **Le coût du chemin est linéaire en profondeur** : 1,6 Ko à G100.
Les arbres réels seront bien moins profonds (G5 dans la démo), mais une chaîne pathologique
(deux comptes qui se mutent en boucle) est possible : surveiller `max(generation)` et, si besoin,
plafonner la profondeur (le CHECK actuel autorise 9 999).

Un seul serveur Postgres managé (2 vCPU, 8 Go) tient largement la bêta et le premier million
de tenues ; réplica en lecture pour le feed et les batchs (Influence, recommandations) dès que
le batch nocturne dépasse 15 min.

---

## 12. Migrations

1. `prisma migrate dev --create-only --name init` → génère le SQL des 46 modèles
   (+ `CREATE EXTENSION vector`).
2. **Coller `migrations-notes/integrity.sql` à la fin** de `migrations/<ts>_init/migration.sql`,
   puis `prisma migrate dev`.
3. Vérifié : après application, `prisma migrate diff --from-config-datasource --to-schema …`
   ne propose **qu'une** suppression : l'index HNSW `outfit_features_style_hnsw` (Prisma ne sait
   pas exprimer HNSW). Les CHECK, triggers, fonctions, la vue et les index **partiels** sont
   ignorés par Prisma (non supprimés). → **Retirer la ligne `DROP INDEX
   "outfit_features_style_hnsw"`** de chaque migration générée ; un test CI le garantit :
   `prisma migrate diff --from-migrations … --to-schema … --exit-code` doit rester vide
   et `SELECT to_regclass('outfit_features_style_hnsw')` non NULL après migration.
4. Règle : **tout index plein (B-tree, GIN) va dans `schema.prisma`** (sinon Prisma le supprime) ;
   integrity.sql ne garde que partiels, HNSW, CHECK, triggers, fonctions, vues.
5. Toute migration qui touche `outfits`, `outfit_items`, `challenges` relit integrity.sql
   (les triggers lisent des colonnes par nom). Les modifications de fonctions se font par
   `CREATE OR REPLACE FUNCTION` dans une migration dédiée.
6. Migrations destructives en deux temps (expand → backfill → contract) ; pas de verrou long
   sur `outfits` (`CREATE INDEX CONCURRENTLY` dans une migration à part, hors transaction).

---

## 13. Résultats de vérification (18/12/2026)

Environnement : PostgreSQL 16.15 local, pgvector 0.6.0, Prisma CLI 7.10.1, Node 22.
Tout a été exécuté hors dépôt (`/tmp`), aucun `node_modules` dans le dépôt.

| Étape | Résultat |
|---|---|
| `npm i prisma@latest` | installe **8.0.0-rc.45** (tag `latest`) : `prisma validate` n'existe plus (« Prisma 7 command »). Vérification refaite avec **prisma@7.10.1**, la version ciblée par le schéma |
| `prisma validate` (7.10.1) | ✅ valide |
| `prisma format` | ✅ aucun changement (déjà formaté) |
| `prisma migrate diff --from-empty --to-schema --script` | ✅ ~1 300 lignes SQL (exige un `prisma.config.ts`) |
| Application du SQL Prisma + integrity.sql | ✅ sans erreur (après 2 corrections, ci-dessous) |
| Diff Prisma après integrity.sql | ✅ seul `DROP INDEX outfit_features_style_hnsw` proposé (§12) — avant correction, Prisma supprimait aussi les 2 index GIN : déplacés dans le schéma |
| Prisma Client 7 (adapter-pg) : create imbriqué valide | ✅ `generation 1`, `root_id` = racine, `path` de 2, pièce héritée `survival 2`, familles calculées |
| Prisma Client : create imbriqué sans pièce héritée | ✅ rejeté `MU021` |
| Prisma Client : `$transaction` avec 2 pièces du parent | ✅ rejeté `MU024` |

Tests SQL (fichiers de test hors dépôt) :

| # | Cas | Attendu | Obtenu |
|---|---|---|---|
| T1 | Mutation valide : garde **exactement 1** pièce principale (jean), 3 nouvelles | accepté | ✅ G1, eff 1, survie 2, `children_count` parent = 1, lignée `MT-…` créée, `outfit_closure` = 1 ligne depth 1 |
| T2 | **0 pièce héritée** | refus | ✅ `MU021` au COMMIT |
| T3a | **2 pièces héritées** | refus | ✅ `23505 outfit_items_one_inherited_uq` (immédiat) |
| T3b | 1 héritée + 2e pièce principale du parent ré-ajoutée du catalogue | refus | ✅ `MU024` |
| T3c | Pièce héritée = accessoire | refus | ✅ `MU022` |
| T3d | 2 pièces principales | refus | ✅ `MU010` |
| T4a | **Cycle** : racine rattachée à son enfant (`UPDATE parent_id`) | refus | ✅ `MU031` |
| T4b | Cycle par réécriture de `path` | refus | ✅ `MU031` |
| T4c | Cycle par INSERT d'un id déjà ancêtre | refus | ✅ `MU099` |
| T4d | Auto-parenté | refus | ✅ `23503` |
| T4e | `DELETE` SQL brut d'un parent | refus | ✅ `23503` (RESTRICT) |
| T5a/b | Ajout / suppression de pièce après publication | refus | ✅ `MU030` ×2 |
| — | Aucune tenue invalide persistée | 2 tenues | ✅ |
| T6a | Ping-pong A→B→A | G2, eff 1 | ✅ |
| T6b | Pièce gardée 3 générations | survie 3, eff 2 | ✅ |
| T6c | 2e mutation du même parent par le même compte | refus | ✅ `23505` |
| T7 | `lineage_refresh_descendants` / `_stats` | 3/2/1/0 ; 4 nœuds, 3 stylistes, 2 pays, top survivor 3 | ✅ |
| T8 | Suppression d'un nœud interne | fantôme, pièces gardées | ✅ ; muter un fantôme → `MU001` |
| T9 | `user_purge` de 2 comptes | feuille supprimée, fantômes ramassés, arbre vidé, lignée supprimée | ✅ |
| pgvector | CHECK du vecteur / plan HNSW | refus somme ≠ 1 ; Index Scan HNSW | ✅ |
| Bench | 40 201 tenues générées sous la vraie règle D-002 | aucune violation | ✅ (§5, §11 pour les temps) |

**Corrections apportées pendant la vérification** :
1. `lineage_new_code()` : référence `lineage_new_code.code` invalide en PL/pgSQL (une variable
   locale n'est pas qualifiable par le nom de fonction) → **toute création de racine échouait**.
   Corrigé (`v_code`).
2. Parent inexistant : le CHECK `outfits_path_chk` masquait l'erreur de FK → le trigger lève
   désormais `23503` explicitement.
3. Index GIN `garments.colors` : déplacé dans le schéma (sinon supprimé par Prisma). Index GIN
   `outfits.path` : **supprimé** après bench (§5.2).
4. Ajouts demandés par 10 : `eff_generation`, vue `outfit_closure`, pgvector, `OutfitFeatures`,
   `UserTaste`, index HNSW.

Non testé : charge concurrente (deux mutations simultanées du même parent — l'index unique et
le `FOR SHARE` sur le parent couvrent le cas, mais pas de test multi-session), Daily Drop
(`challenges` / `challenge_entries`), Battle/Vote (V1), la purge avec `withdraw_visuals`.

---

## 14. Points à aligner avec l'Architecte (05) et les autres agents

1. **Version de Prisma** : épingler 7.10.x ; ne pas suivre `latest` (8.0 RC, CLI différent). Prisma 7 impose `prisma.config.ts` et un driver adapter (`@prisma/adapter-pg`) — à refléter dans ARCHITECTURE.md.
2. **UUID v7 côté client** : aucun défaut SQL. Tout script SQL/seed fournit les ids. Si 05 préfère des défauts en base, il faut PostgreSQL 18 (`uuidv7()`) ou une fonction maison.
3. **Erreurs `MU0xx`** : mapping API à partir de `originalCode` (deux formes d'erreur selon create imbriqué ou `$transaction`, §4.4).
4. **Hébergement** : pgvector requis (disponible chez la plupart des Postgres managés) ; PostgreSQL ≥ 16.
5. **Workers** (BullMQ) attendus par la base : débounce `descendants`/stats par `root_id` (§6), purge RGPD quotidienne, réparation des compteurs, Influence (vue `outfit_closure`), suppression S3 des clés renvoyées par `outfit_delete`/`user_purge`.
6. **`path` hors des listes** (`omit` global Prisma) et fenêtres de 3 générations max dans l'API ADN.
7. **Démo vs données réelles** : DEMO_CONTENT annonce 41 stylistes, 2,4 k likes, 1 284 participations au Daily Drop, alors que le seed prévoit 20 comptes. `stylist_count` est recalculé par le worker (≤ 20). Choix à faire : (a) 45 comptes de démo, (b) chiffres d'affichage figés sur les lignes `is_demo` et exclues du recalcul, ou (c) chiffres réels plus petits. Je recommande (a) pour les stylistes/pays et (c) pour les likes.
8. **Catégorie chaussures** : D-002 ne liste que « Sneakers » comme pièce principale chaussure ; DEMO_CONTENT G2 porte des « sabots/derbies ». Soit la catégorie devient « Chaussures » (famille FOOTWEAR), soit la pièce de démo change. À trancher par 01/02.
9. **Tags de critique** : 4 tags viennent de GAME_DESIGN, 8 sont provisoires (enum `critique_tag`) — à valider par 02 (D-006).
10. **Tables proposées par 10 non créées** (`impression` partitionnée, `user_trust`, `user_device_cluster`, `user_community`, `garment_assoc`, `similarity_flag`, `user_dna_public`) : décision 05 sur le périmètre MVP ; je les ajoute au schéma dès validation.
11. **RGPD fantômes** : avis juridique (12) sur la conservation du squelette anonyme.
12. **Fusion / DAG** : hors MVP ; voie de migration décrite §2.
