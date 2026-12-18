# MUTATION — IA & Recommandation

> Agent 10 · IA & Recommandation · Vague 2 (conception) · 18/12/2026 · Statut : **proposition, à arbitrer par le CTO**
> Sources internes : `BRIEF.md` (§ Feed, Gamification, Profil), `DECISIONS.md` (D-002, D-005, D-007, D-008, D-010 font foi), `GAME_DESIGN.md` (§ 1, 2, 4.4, 6, 10), `PRODUCT.md` (§ 6–7).
> Le code viendra en vague 3 dans `apps/api/src/recommendation/`. **Tous les poids, seuils et demi-vies ci-dessous sont des valeurs de départ** : aucune n'a été mesurée. Ils vivent dans un fichier de constantes serveur, jamais en dur (demande de 02, § 12.10).

---

## 0. Résumé des choix

1. **MVP = règles + SQL + Redis, sur un seul serveur.** Pas d'API payante, pas de GPU, pas de deep learning. Un seul ajout à PostgreSQL : l'extension **pgvector** (vecteurs de style à 13 dimensions dès le MVP, embeddings visuels en V1).
2. **Une tenue = un vecteur de style à 13 univers + des attributs** (catégorie, couleurs Lab, coupe, saison, gamme de prix). Tout est explicable : chaque recommandation peut citer sa raison.
3. **Le feed sert la North Star (D-010)** : boost explicite des tenues jamais mutées, **plancher d'exposition** pour chaque nouvelle tenue, plafond d'exposition par créateur, part de découverte garantie.
4. **Influence = implémentation littérale de D-008**, en batch quotidien. C = 0 au MVP, poids redistribués.
5. **Pas de punition automatique** : ni pour la similarité (déclassement + revue), ni pour la fraude (réponses graduées, revue humaine avant toute sanction visible).
6. **Détourage : on-device d'abord** (iOS Vision, ML Kit sur Android), repli serveur **rembg + BiRefNet/IS-Net (licences permissives)**. **Attention : le modèle par défaut de rembg (BRIA RMBG-2.0) est sous licence non commerciale.**

---

## 1. Contraintes de conception

| Contrainte | Conséquence |
|---|---|
| Aucune API payante en V1 | Modèles open-source auto-hébergés uniquement, licence vérifiée (§ 9). |
| Un seul serveur PostgreSQL + Redis | Tout le calcul lourd est en **batch** (BullMQ sur Redis) ; la requête de feed se limite à quelques requêtes SQL indexées et un tri en mémoire sur ~500 candidats. |
| Explicable | Formules linéaires, composantes stockées, codes de raison par post (« Pourquoi je vois ça »). Conforme à l'esprit de l'article 27 du DSA (paramètres principaux des systèmes de recommandation exposés dans les CGU). |
| Petite base au lancement (500–1 500 bêta-testeurs, D-012) | Aucun modèle appris ne convergerait. Les règles sont **plus fiables** que du filtrage collaboratif à cette échelle, et c'est le cold start qu'il faut traiter d'abord. |
| Public dès 15 ans (D-006) | Aucune donnée sensible en entrée (pas de ville, d'âge ou de genre dans le scoring au MVP). Pas d'optimisation du temps passé. |

Volumétrie de travail : 1 500 utilisateurs × ~200 impressions/jour ≈ 300 000 lignes d'impression/jour → table partitionnée par jour, rétention 90 jours, sans difficulté pour PostgreSQL.

---

## 2. Représentation des pièces et des tenues

### 2.1 Pièce (`Garment` catalogue ou `WardrobeItem` uploadé)

| Attribut | Type | Source au MVP |
|---|---|---|
| `category` | enum des 18 catégories du brief + famille (Haut / Couche / Bas / Chaussure / Secondaire, D-002) | catalogue : saisie ; upload : choix utilisateur obligatoire |
| `styleVec` | `vector(13)` ≥ 0, somme = 1, ordre fixe : Streetwear, Y2K, Archive, Opium, Skate, Workwear, Gorpcore, Minimaliste, Techwear, Luxury streetwear, Old school, Football culture, Japanese streetwear | catalogue : 1 à 3 univers étiquetés par la DA avec poids (ex. 0,6 / 0,4) ; upload : voir § 2.3 |
| `colors` | jusqu'à 3 couleurs dominantes `{L, a, b, part}` en CIELAB (D65) | calculées automatiquement (k-means, k = 3, sur les pixels opaques du PNG détouré, après conversion sRGB → Lab) |
| `isNeutral` | booléen dérivé : chroma `C* = √(a²+b²) < 12` pour la couleur principale | dérivé |
| `fit` | enum `SLIM · REGULAR · RELAXED · OVERSIZED · BAGGY · CROPPED` | catalogue : saisie ; upload : optionnel |
| `seasons` | masque de bits (printemps, été, automne, hiver) | saisie |
| `priceTier` | 1 à 4 (indicatif, **jamais affiché comme un prix**, BUDGET BATTLE est hors périmètre) | saisie catalogue, null pour les uploads |
| `pHash` | empreinte perceptuelle 64 bits de l'image détourée | calculée à l'ingestion (§ 7) |
| `embedding` | `halfvec(768)`, **V1 seulement** | § 2.4 |

Remarque : le MVP prévoit 5 univers actifs (PRODUCT § 6). Le vecteur garde ses 13 dimensions dès le départ, les 8 autres restant à 0, pour ne pas migrer le schéma.

### 2.2 Tenue

- `pieceSet` : ensemble des ids de pièces (principales et secondaires séparées), indexé en **index inversé** (`outfit_piece(garment_id, outfit_id)`, déjà nécessaire à la validation D-002).
- `styleVec(tenue) = normalise( Σ_i w_i · styleVec(pièce_i) )`, avec `w = 1,0` pour une principale et `w = 0,4` pour une secondaire. La pièce héritée compte comme les autres (elle fait partie du look).
- `palette` : union pondérée des couleurs des pièces (sert aux règles d'harmonie et à la diversité du feed).
- `dominantUniverse` = argmax de `styleVec` (sert aux quotas de diversité).
- Colonnes de lignée utilisées ici : `parentId`, `rootId`, `generation`, et une nouvelle colonne **`effGeneration`** (profondeur effective, calculée à l'insertion, § 5.2).

Stockage : `outfit_features(outfit_id PK, style vector(13), dominant smallint, palette jsonb, updated_at)`, recalculé à la publication (synchrone, < 5 ms).

### 2.3 Pièces uploadées sans univers

L'utilisateur choisit la catégorie. Pour le style, ordre de repli :
1. univers choisis par l'utilisateur (optionnel, 1 à 2 tags) ;
2. sinon **propagation** : moyenne des `styleVec` des autres pièces des tenues où la pièce apparaît (recalcul hebdomadaire) ;
3. sinon le vecteur de goût de son auteur (§ 3), avec une confiance faible (le poids de la pièce dans `styleVec(tenue)` passe à 0,5).

### 2.4 Embeddings visuels (V1) : coût et calendrier

**Modèle conseillé : Marqo-FashionSigLIP** (Apache-2.0, ~0,2 milliard de paramètres, ViT-B/16 SigLIP affiné sur la mode ; l'éditeur annonce +57 % de MRR/rappel face à FashionCLIP). Alternative généraliste : un SigLIP ou un CLIP OpenCLIP de taille B/16. Aucun appel externe : export ONNX, inférence CPU dans un worker.

| Poste | Estimation (à mesurer, non testé) |
|---|---|
| Inférence CPU ONNX, 1 image 224 px | ~100–300 ms sur un cœur x86 récent |
| Catalogue de 600 pièces | quelques minutes de batch, une seule fois |
| Uploads (ex. 5 000/jour en V1) | < 30 min CPU/jour, file d'attente asynchrone |
| Stockage | 768 × 2 octets (`halfvec`) ≈ 1,5 Ko/pièce, soit 1,5 Go pour 1 M de pièces |
| Index | HNSW pgvector, distance cosinus |

Usages en V1 : (a) style zéro-shot des uploads (similarité avec 13 prompts textuels « a Y2K streetwear outfit… », qui remplace § 2.3 étape 2) ; (b) « pièces proches » dans le catalogue ; (c) détection de photos volées ou quasi identiques (§ 7) ; (d) diversité visuelle dans le re-ranking.

**Date d'arrivée raisonnable : V1, pas avant la fin de la bêta.** Déclencheurs : > 2 000 uploads/semaine **ou** taux de pièces uploadées sans univers > 40 % **ou** signal que la diversité de style du feed est jugée pauvre. Au MVP, le catalogue curé de 400 à 600 pièces étiquetées à la main est plus fiable qu'un modèle, et coûte quelques jours de DA.

---

## 3. Fashion DNA de l'utilisateur

Deux vecteurs distincts, à ne pas confondre :

| Vecteur | Contenu | Visibilité | Usage |
|---|---|---|---|
| **ADN public** (`dnaPublic`) | ce que l'utilisateur **crée** (G0 et mutations) | profil (« 45 % Y2K / 25 % Archive… ») | identité, magazine personnel |
| **Goût privé** (`taste`) | créations + likes + sauvegardes + onboarding | jamais affiché tel quel ; résumé dans « Pourquoi je vois ça » | feed, suggestions |

Raison : un profil ne doit pas révéler ce qu'on a liké (vie privée, et un public jeune). L'ADN affiché, c'est ce qu'on a signé.

### 3.1 Formule exacte

Pour chaque événement `e` portant sur une tenue `o_e` :

```
d(e)  = 2^(−âge_jours(e) / H)            H = 60 j pour le goût, 120 j pour l'ADN public
v(e)  = styleVec(o_e) pour une création G0 ;
        pour une mutation : styleVec calculé SANS la pièce héritée (on mesure ce que l'auteur a choisi)

        α·prior + Σ_e  w(e)·d(e)·v(e)
DNA = ─────────────────────────────────
         α     + Σ_e  w(e)·d(e)
```

| Événement | w (taste) | w (dnaPublic) |
|---|---|---|
| Tenue G0 publiée | 5 | 5 |
| Mutation publiée | 4 | 4 |
| Participation au Daily Drop | 3 | 3 (la racine imposée n'est pas comptée, la pièce imposée étant exclue de `v`) |
| Sauvegarde | 2 | 0 |
| Like | 1 | 0 |
| « Pas intéressé » | −1,5, appliqué ensuite comme pénalité par univers, borné à 0 par composante | 0 |
| Suppression d'une tenue | l'événement disparaît | idem |

- **Prior et démarrage à froid** : à l'onboarding, l'utilisateur choisit 3 univers (PRODUCT § 6). `prior` = 1/3 sur chacun, 0 ailleurs. `α = 6` pour le goût (environ une création et un like suffisent à commencer à décaler le prior), `α = 0` pour l'ADN public. S'il saute l'étape, `prior` est uniforme sur les 5 univers actifs.
- **Seuil d'affichage public** : l'ADN n'est affiché qu'à partir de **3 créations** (sinon « ADN en formation · 1/3 »). Affichage : les 4 premiers univers, le reste regroupé dans « Autres », arrondi au multiple de 5 % par la **méthode du plus fort reste** (la somme fait toujours 100).
- **Recalcul** : incrémental à chaque événement d'écriture (création, mutation), batch nocturne pour appliquer la décroissance. Stockage : `user_taste(user_id, vec vector(13), mass real, updated_at)` et `user_dna_public(...)`.
- **Désaccord avec PRODUCT § 6** : l'ADN en % est classé « V1 » faute d'étiquetage fiable. Je propose de **le calculer dès le MVP** (le feed en a besoin) et de **ne l'afficher qu'en V1**, ou au MVP si l'étiquetage du catalogue couvre ≥ 95 % des pièces avec un accord ≥ 80 % entre deux annotateurs de la DA. → arbitrage CTO.

---

## 4. Feed personnalisé

### 4.1 Pipeline

```
[Sources de candidats]  ~500 ids          (SQL indexé + listes Redis précalculées)
        ↓  exclusions dures               (bloqués ↔, signalés, modérés, privés inaccessibles, déjà vus 72 h)
[Scoring]               score linéaire    (en mémoire, Node)
        ↓
[Re-ranking]            MMR + quotas + plafonds
        ↓
[Page de 20]            stockée dans Redis feed:{user}:{session} (TTL 30 min) avec les codes de raison
```

Pagination par curseur sur la liste Redis. Préchargement : le client demande la page N+1 au 10e post (PRODUCT : préchargement de 3 posts côté images).

### 4.2 Sources de candidats

| Source | Requête | Quota max | Code de raison |
|---|---|---|---|
| `FOLLOWING` | tenues des comptes suivis, < 72 h | 150 | « Tu suis @x » |
| `STYLE` | tenues < 7 j, `ORDER BY style <=> :taste` (pgvector, cosinus) | 150 | « Proche de ton ADN : Y2K » |
| `HOT_LINEAGE` | feuilles et nœuds récents des arbres dont la vitesse (mutations 24 h) est dans le top 50 (liste Redis, rafraîchie toutes les 10 min) | 60 | « Lignée en éruption · G12 » |
| `DAILY_DROP` | racine du jour + 30 meilleures descendantes | 31 | « Daily Drop » |
| `NEW_CREATORS` | auteurs ayant < 30 jours **ou** < 5 tenues, tenues < 48 h | 80 | « Nouveau styliste » |
| `NEVER_MUTATED` | tenues < 72 h, `mutationCount = 0`, mutation autorisée | 80 | « Jamais mutée — sois le premier » |
| `EXPLORE` | tirage aléatoire parmi les tenues < 7 j hors univers dominants de l'utilisateur, pondéré par la qualité | 40 | « Exploration » |

Une tenue présente dans plusieurs sources garde **toutes** ses raisons ; la raison affichée est celle de plus forte contribution au score.

### 4.3 Formule de score

```
score(u, o) = T_a · F_exp(a) · F_sim(o) · [ 0,30·Pert + 0,20·Qual + 0,15·Fresh + 0,20·Mut + 0,10·Soc + 0,05·Expl ]
```

| Terme | Définition (toutes les composantes sont dans [0, 1]) |
|---|---|
| `Pert` | `cos(taste_u, style_o)` (vecteurs positifs, donc ≥ 0) |
| `Qual` | engagement lissé bayésien : `q = (3·mut + 2·saves + likes + k·q̄) / (imp + k)`, `k = 20`, `q̄` = moyenne globale ; puis `min(1, q / q_p90)`. **Seules** les interactions de comptes de confiance comptent (§ 8) |
| `Fresh` | `2^(−âge_h / 24)` ; demi-vie de 12 h pour les descendantes du Daily Drop pendant la fenêtre de 24 h |
| `Mut` | **boost North Star** : `max(B_tenue, B_créateur)` avec `B_tenue = 1 − âge_h/72` si `mutationCount = 0` et mutation autorisée (sinon 0), et `B_créateur = 0,6` si l'auteur n'a été muté par aucun compte authentique depuis 7 jours |
| `Soc` | 1 si `u` suit l'auteur ; 0,5 si `u` a déjà muté ou sauvegardé l'auteur ; 0 sinon |
| `Expl` | 1 si la source est `EXPLORE` ou `NEW_CREATORS`, sinon 0 |
| `T_a` | confiance de l'auteur ∈ [0,3 ; 1] (§ 8) |
| `F_exp(a)` | plafond d'exposition du créateur (§ 4.4) |
| `F_sim(o)` | 0,5 si la tenue est marquée « quasi-copie » (§ 7), sinon 1 |

Le boost `Mut` est la traduction directe de D-010 : une tenue jamais mutée est d'autant plus poussée qu'elle est jeune, et un créateur pas encore muté cette semaine est remonté. **Garde-fou Goodhart** : le boost ne s'applique qu'aux tenues de **qualité plancher** (`q ≥ 0,5·q̄` après 30 impressions) ; en dessous, il est ramené à 0,3.

### 4.4 Plafonds, planchers et anti-monopolisation

1. **Plancher d'exposition par tenue** : chaque nouvelle tenue publique reçoit au moins **40 impressions en 24 h** auprès d'utilisateurs dont `cos(taste, style) ≥ 0,5` (compteur Redis `imp:outfit:{id}` ; tant que le plancher n'est pas atteint, la tenue reçoit `+0,25` au score). C'est la meilleure assurance contre « mon post n'a été vu par personne ».
2. **Plafond d'exposition par créateur** : compteur Redis `exp:author:{id}:{jour}`. Avec `cap = max(300, 1,5 % des impressions totales de la veille)` :
   `F_exp = 1 / (1 + max(0, imp_24h / cap − 1))`. Au-delà du plafond, le créateur continue d'apparaître chez ses abonnés, mais plus en découverte.
3. **Par page** (critère PRODUCT US 7) : **1 post maximum par créateur sur 10 posts consécutifs**, **2 maximum de la même lignée** (`rootId`) sur 10, et pas plus de 3 posts consécutifs du même univers dominant.
4. **Part garantie de découverte** : ≥ **20 %** des positions (positions 3, 8, 13, 18 d'une page de 20) sont réservées aux sources `NEW_CREATORS` ou `NEVER_MUTATED` d'auteurs que `u` ne suit pas ; et ≥ 1 position `EXPLORE` par page.
5. **Daily Drop** : en position 1 à la première ouverture du jour tant que l'utilisateur n'a pas participé, puis traité comme une source normale.

### 4.5 Re-ranking (MMR glouton)

Similarité entre deux posts, avec un poids de 1 si l'auteur est le même :

```
sim(o1, o2) = 1                                     si même auteur
            = 0,6·cos(style1, style2) + 0,4·Jaccard(pieces1, pieces2)   sinon
MMR(o) = λ·scoreNormalisé(o) − (1−λ)·max_{p ∈ page} sim(o, p)     λ = 0,7
```

### 4.6 Exclusions dures

Blocage dans les deux sens ; tenues que `u` a signalées ; auteurs mis en sourdine ; contenus modérés ou en cours de revue avec retrait préventif ; tenues de comptes privés non accessibles (GAME_DESIGN § 1.5) ; tenues que `u` a déjà mutées ; impressions de moins de 72 h (sauf `FOLLOWING`, autorisé après 24 h) ; « Pas intéressé » sur la tenue.

### 4.7 Pseudo-code TypeScript

```ts
// apps/api/src/recommendation/feed/feed.service.ts (esquisse)
export async function buildFeedPage(userId: string, cursor?: string): Promise<FeedPage> {
  const cached = cursor && await redis.getPage(userId, cursor);
  if (cached) return cached;

  const ctx = await loadContext(userId);           // taste, follows, blocks (2 sens), mutes, seen72h, isNewToday
  const raw = await Promise.all(SOURCES.map(s => s.fetch(ctx)));  // chaque source : {outfitId, source}[]
  const candidates = mergeBySource(raw)            // Map<outfitId, Candidate{sources: Set}>
    .filter(c => !ctx.excluded(c));                // § 4.6
  await hydrate(candidates);                       // features, stats, trust auteur, exposition (1 SQL + 1 MGET Redis)

  for (const c of candidates) {
    const parts = {
      pert:  cosine(ctx.taste, c.style),
      qual:  bayesQuality(c.stats, GLOBAL.qMean, GLOBAL.qP90),
      fresh: Math.pow(2, -c.ageHours / (c.isDailyDropChild ? 12 : 24)),
      mut:   northStarBoost(c),                    // § 4.3, avec plancher de qualité
      soc:   ctx.follows.has(c.authorId) ? 1 : ctx.affinity.has(c.authorId) ? 0.5 : 0,
      expl:  c.sources.has('EXPLORE') || c.sources.has('NEW_CREATORS') ? 1 : 0,
    };
    const base = dot(W, parts) + (c.impressions24h < FLOOR_IMPRESSIONS ? 0.25 : 0);
    c.score   = c.authorTrust * exposureFactor(c.authorImp24h, CAP) * (c.copyFlag ? 0.5 : 1) * base;
    c.reason  = topReason(c, parts);               // code de raison pour « Pourquoi je vois ça »
  }

  const page = rerank(candidates, {
    size: 20, lambda: 0.7,
    maxPerAuthorPer10: 1, maxPerRootPer10: 2, maxSameUniverseRun: 3,
    discoverySlots: [3, 8, 13, 18], exploreSlots: 1,
    dailyDropFirst: ctx.isNewToday && !ctx.joinedDailyDrop,
  });
  await redis.storePage(userId, page);             // ids + raisons, TTL 30 min
  await impressions.enqueue(userId, page);         // écrit à l'affichage réel (événement client), pas ici
  return page;
}

function rerank(cands: Candidate[], o: RerankOpts): Candidate[] {
  const pool = [...cands].sort((a, b) => b.score - a.score).slice(0, 200);
  const out: Candidate[] = [];
  while (out.length < o.size && pool.length) {
    const slotNeedsDiscovery = o.discoverySlots.includes(out.length + 1);
    let best: Candidate | null = null, bestVal = -Infinity;
    for (const c of pool) {
      if (!respectsCaps(c, out, o)) continue;               // auteur, lignée, univers
      if (slotNeedsDiscovery && !isDiscovery(c)) continue;
      const maxSim = out.length ? Math.max(...out.map(p => sim(c, p))) : 0;
      const val = o.lambda * c.scoreNorm - (1 - o.lambda) * maxSim;
      if (val > bestVal) { bestVal = val; best = c; }
    }
    if (!best) { if (slotNeedsDiscovery) { o.discoverySlots = o.discoverySlots.filter(s => s !== out.length + 1); continue; } break; }
    out.push(best); pool.splice(pool.indexOf(best), 1);
  }
  return out;
}
```

Coût : 7 requêtes SQL indexées (parallèles) + 1 hydratation + ~200 × 20 calculs de similarité en mémoire. Cible p95 < 150 ms côté serveur, sans GPU.

### 4.8 « Pourquoi je vois ça »

Chaque post porte `reason: { code, params }` (ex. `STYLE {universe: 'Y2K', match: 0.82}`). La feuille « Pourquoi je vois ça » affiche la raison principale, les 2 facteurs suivants en langage clair, et deux actions : « Moins de ce style » (pénalité sur l'univers dans `taste`) et « Pas intéressé ». Une page publique « Comment fonctionne le feed » décrit les sources, les plafonds et le boost des tenues jamais mutées (DSA art. 27). Un **feed chronologique « Abonnements »** est proposé en option : il ne coûte rien et constitue une alternative non profilée.

---

## 5. Score d'Influence (D-008)

### 5.1 Formule appliquée au MVP

```
INFLUENCE = round( 1000 · D · [ 0,375·N(I) + 0,3125·N(M) + 0,125·N(P) + 0,1875·O ] )
N(x) = min(1, ln(1+x) / ln(1+x_ref))      x_ref : I = 500, M = 2 000, P = 20 (publics, recalibrés par saison)
D    = 0,6 + 0,4·div
```

Les poids sont ceux de D-008 (0,30 / 0,25 / 0,10 / 0,15) divisés par 0,80, puisque C (0,20) vaut 0 au MVP. En V1, avec BATTLE, on revient aux poids d'origine : **à annoncer** comme un changement de formule (règle de 02 : pas de changement silencieux).

### 5.2 Données préalables

- `outfit_closure(ancestor_id, descendant_id, depth)` : table de fermeture remplie à l'insertion (`depth ≥ 1`). C'est l'option « closure table » de GAME_DESIGN § 12.1.
- `outfit.eff_generation` calculé à l'insertion : `parent.eff_generation + (auteur ∉ auteurs des 3 ancêtres directs ? 1 : 0)`. Cette règle neutralise l'auto-mutation et le ping-pong A→B→A.
- `user_device_cluster(user_id, cluster_id)` : comptes partageant un appareil ou une empreinte (§ 8) → `r = 0`.
- `user_community(user_id, community_id)` : Louvain hebdomadaire sur le graphe non orienté « mutations + follows mutuels » des 90 derniers jours. Réponse à GAME_DESIGN Q4 : **en Node** avec `graphology-communities-louvain`, pas de service Python. C'est largement suffisant jusqu'à quelques millions d'arêtes.

### 5.3 Batch quotidien (04:00, BullMQ)

```sql
-- influence_daily.sql : composantes I, M, P par créateur
WITH contrib AS (
  SELECT a.author_id                                   AS creator,
         d.author_id                                   AS source,
         c.depth                                       AS k,
         d.created_at,
         power(2, -extract(epoch FROM now() - d.created_at) / 86400.0 / 90) AS decay,
         floor(extract(epoch FROM d.created_at) / (30*86400))               AS bucket30
  FROM outfit_closure c
  JOIN outfit a ON a.id = c.ancestor_id
  JOIN outfit d ON d.id = c.descendant_id
  WHERE c.depth BETWEEN 1 AND 10                      -- 0,5^10 ≈ 0 : borne le coût
    AND d.status = 'PUBLISHED' AND d.author_trust_level < 3
    AND d.author_id <> a.author_id                    -- auto-mutation : r = 0
    AND d.created_at > now() - interval '730 days'    -- 8 demi-vies
    AND NOT EXISTS (SELECT 1 FROM user_device_cluster x JOIN user_device_cluster y USING (cluster_id)
                    WHERE x.user_id = a.author_id AND y.user_id = d.author_id)   -- multi-comptes : r = 0
),
recip AS (            -- m_u : nb de fois où le créateur a lui-même muté u sur 30 j
  SELECT p.author_id AS source, ch.author_id AS creator, count(*) AS m
  FROM outfit ch JOIN outfit p ON p.id = ch.parent_id
  WHERE ch.created_at > now() - interval '30 days'
  GROUP BY 1, 2
),
capped AS (           -- plafond : 3 contributions max par (créateur, source) et par fenêtre de 30 j
  SELECT c.*, 1.0 / (1 + coalesce(r.m, 0)) AS rel,
         row_number() OVER (PARTITION BY c.creator, c.source, c.bucket30 ORDER BY c.created_at) AS rn
  FROM contrib c LEFT JOIN recip r ON r.source = c.source AND r.creator = c.creator
)
SELECT creator,
  -- I : comptes uniques ayant muté directement (k = 1), meilleure contribution par compte
  (SELECT coalesce(sum(best), 0) FROM (
      SELECT max(decay * rel) AS best FROM capped c2
      WHERE c2.creator = c1.creator AND c2.k = 1 AND c2.rn <= 3 GROUP BY c2.source) s) AS i_raw,
  sum(power(0.5, k - 1) * decay * rel) FILTER (WHERE rn <= 3)                         AS m_raw
FROM capped c1
GROUP BY creator;

-- P : profondeur effective max des lignées actives (descendant publié < 90 j)
SELECT a.author_id AS creator, max(d.eff_generation - a.eff_generation) AS p_raw
FROM outfit_closure c
JOIN outfit a ON a.id = c.ancestor_id
JOIN outfit d ON d.id = c.descendant_id
WHERE d.created_at > now() - interval '90 days' AND d.status = 'PUBLISHED'
GROUP BY a.author_id;
```

Remarque : « 3 contributions max par compte source sur 30 j » (GAME_DESIGN § 6.2) est implémenté par **fenêtres fixes de 30 jours**, plus simples et déterministes qu'une fenêtre glissante. Écart négligeable, à valider avec 02.

**O (originalité)**, calculé à chaque publication puis agrégé chaque jour :
- `original(o) = 1` si `max Jaccard(pieces(o), pieces(x)) < 0,5` pour toute tenue `x` publiée avant `o`. **Optimisation exacte** : pour des ensembles d'au moins 3 pièces, `J ≥ 0,5` impose au moins 2 pièces communes. Il suffit donc de comparer `o` aux tenues qui partagent ≥ 2 pièces avec elle (index inversé), ce qui remplace « les 10 000 tenues les plus proches » sans approximation.
- `O = min(1, 0,8 · part_originales_décroissante + 0,2 · min(1, k/5))`, où `k` = nombre de pièces **introduites** par l'utilisateur (absentes de ses ancêtres) qui ont été héritées par un autre compte authentique. La répartition 0,8 / 0,2 est ma proposition, à valider avec 02.

**div** : `exp(H) / n`, où `H` est l'entropie de Shannon de la répartition des inspirés (pondérés `decay·rel`) entre communautés Louvain et `n` le nombre d'inspirés. **Lissage proposé** : `div = (exp(H) + 1,5) / (n + 3)`, car avec n = 1 la formule brute donne div = 1 et récompenserait le fait d'avoir un seul inspiré. À valider avec 02.

Le reste se calcule en TypeScript (`influence.job.ts`). Le résultat est écrit dans `influence_snapshot(user_id, day, i_raw, m_raw, p_raw, o, div, d, score, weakest, top_contributors jsonb, neutralized jsonb)` : historique conservé pour les courbes et les audits.

Coût : la fermeture fait `Σ profondeurs` lignes. À 1 M de tenues et une profondeur moyenne de 15, cela fait 15 M de lignes : supportable. Au-delà, on passera à des agrégats incrémentaux, mis à jour à chaque mutation sur les ancêtres de profondeur ≤ 10.

### 5.4 Transparence : « Pourquoi mon score »

- Les 4 jauges (5 en V1), avec la valeur brute, la référence publique et la formule en mono.
- **Composante la plus faible** et conseil concret (« P faible : tes lignées s'arrêtent vite. Les Daily Drop ont des arbres plus profonds »).
- **Ce qui a compté** : les 5 tenues qui contribuent le plus (via `top_contributors`).
- **Ce qui n'a pas compté** : un compteur agrégé (« 7 contributions neutralisées : auto-mutations, mutations réciproques, plafond par compte »), **sans désigner de compte**, pour ne pas exposer de suspicions ni de relations.
- Le delta sur 7 jours, avec la part due à la décroissance (« −12 : tes mutations de septembre vieillissent »).
- Score **privé par défaut**, publication en option (recommandation de 02 § 12.8, que je soutiens).

---

## 6. Associations de vêtements (Fit Builder et Mutation express)

### 6.1 Règles (MVP, sans données)

**Harmonie de couleurs** en LCh (dérivé de Lab : `h = atan2(b, a)`, `C = √(a²+b²)`) :

| Relation entre les couleurs principales | Score |
|---|---|
| Une des deux est neutre (`C < 12` : noir, blanc, gris, beige désaturé) | 0,9 |
| Ton sur ton : ΔE2000 < 10 | 0,8 |
| Analogues : `|Δh| < 30°` | 0,75 |
| Complémentaires : `|Δh − 180°| < 25°` et `|ΔL| > 15` | 0,7 |
| Triade : `|Δh − 120°| < 20°` | 0,55 |
| Autres combinaisons très saturées (`C > 50` des deux côtés) | 0,25 |
| Autres combinaisons | 0,45 |

ΔE2000 (CIEDE2000) sert aussi à dédoublonner les coloris (deux coloris à ΔE < 3 sont considérés comme identiques pour la recherche).

**Compatibilité de catégories** : les règles dures D-002 (≥ 1 Haut, ≥ 1 Bas, ≥ 1 Chaussure ; 3 à 6 principales ; ≤ 4 secondaires) et une matrice de superposition (un seul Bas sauf short sur jogging, un seul Couche ext. par défaut, Hoodie sous Veste autorisé, Manteau + Veste en layering plafonné). **Compatibilité d'univers** : matrice 13 × 13 saisie par la DA (ex. Gorpcore–Techwear 0,8, Archive–Opium 0,7, Football culture–Old school 0,6), puis remplacée en V1 par la matrice apprise (§ 6.2).

### 6.2 Co-occurrence (NPMI), batch hebdomadaire

Corpus : tenues « réussies » (mutées ≥ 1 fois par un compte authentique **ou** ≥ 3 sauvegardes), pondérées par la confiance de l'auteur. On calcule deux niveaux :
- **pièce–pièce** (catalogue) ;
- **classe–classe**, une classe étant `catégorie × univers dominant × bucket de couleur` (12 teintes + neutres). Ce niveau couvre les uploads et les pièces rares.

```
NPMI(a, b) = ln( p(a,b) / (p(a)·p(b)) ) / ( −ln p(a,b) )   ∈ [−1, 1]
p(a,b) = (n_ab + 0,5) / (N + 0,5·V)                         lissage additif
```

Support minimum : `n_ab ≥ 5` (sinon on retombe sur le niveau classe). Les 50 meilleurs voisins par pièce sont stockés dans `garment_assoc(garment_id, neighbor_id, npmi, level)`.

### 6.3 Suggestions

Pour une pièce verrouillée `h` (Mutation) ou pour la tenue en cours (Fit Builder), et pour chaque famille manquante :

```
sugg(x) = 0,35·NPMI⁺(h, x) + 0,25·couleur(h, x) + 0,20·cos(taste_u, style_x) + 0,15·univers(h, x) + 0,05·rareté(x)
rareté(x) = 1 − percentile(nb d'héritages de x)    // contre la méta figée « tout le monde garde les mêmes sneakers » (02 § 11.1)
```

- **Règle dure D-002** : en mode Mutation, **aucune pièce principale du parent autre que `h` n'est jamais suggérée**, même si sa NPMI avec `h` est maximale (ce qui sera fréquent). Un filtre en amont du scoring s'en charge.
- On propose 3 suggestions par famille, issues de 3 classes de couleur ou d'univers différentes (MMR, λ = 0,5) : une « sûre », une « dans ton ADN », une « décalée ». Cela sert l'objectif « mutation en moins de 60 s » de 02.
- Génération aléatoire (V1, brief) : un tirage pondéré par `sugg`, avec une température réglable.

---

## 7. Créations trop similaires et copies

**Vérification à la publication** (asynchrone, < 1 s) contre les tenues qui partagent ≥ 2 pièces (index inversé), publiées dans les 180 derniers jours :

| Cas | Condition | Effet |
|---|---|---|
| Mutation légitime | `o` est une descendante de `x` | aucun : D-002 garantit 1 seule principale commune |
| Republication propre | même auteur, `J ≥ 0,8` | pas de boost `Mut` ni de plancher d'exposition (anti-spam) ; aucun message |
| **Quasi-copie** | auteur différent, `J ≥ 0,8` **et** distance de style `1 − cos < 0,1` **et** `x` antérieure **et** l'auteur de `o` a **vu** `x` (impression ou ouverture enregistrée) | `F_sim = 0,5` dans le feed, pas de crédit O, et la tenue entre dans la file de revue si elle dépasse 500 impressions ou est signalée |
| Convergence | mêmes critères, mais l'auteur n'a jamais vu `x` | aucun effet visible, pas de crédit O |
| Proche | `0,5 ≤ J < 0,8` | pas de crédit O, rien d'autre |
| Image volée (upload) | `pHash` à une distance de Hamming ≤ 6 d'un upload d'un autre compte (V1 : cosinus d'embedding > 0,95) | upload accepté mais **mis en revue avant d'être public** |

Pourquoi la condition « l'auteur a vu `x` » : avec un catalogue de 400 à 600 pièces et des Daily Drop où tout le monde garde la même pièce, **des collisions honnêtes sont inévitables**. Sans preuve d'exposition, on parle de convergence, pas de copie.

**Revue** : un modérateur compare les deux tenues côte à côte. Il peut classer sans suite, retirer le déclassement ou, en cas de copie avérée et répétée, ajouter un crédit « inspiré de @x » (qui rétablit la lignée morale) plutôt que de supprimer. Toute restriction de visibilité est notifiée à l'auteur avec sa raison (DSA art. 17 : la motivation s'applique aussi aux restrictions de visibilité), et l'auteur peut contester.

---

## 8. Anti-fraude côté recommandation

Le vote (BATTLE) a son propre dispositif (GAME_DESIGN § 4.4). Ici, il s'agit de protéger le feed, la North Star et l'Influence.

### 8.1 Signaux

| Famille | Signal | Calcul |
|---|---|---|
| **Anneaux** | taux de réciprocité : part des mutations ou likes donnés par `u` qui vont à des comptes qui le lui rendent sur 30 j | > 0,6 avec ≥ 10 interactions → suspect |
| | communauté Louvain dense et fermée : densité > 0,5, ≥ 4 comptes, > 80 % des interactions de ses membres restent internes | batch hebdomadaire |
| **Comptes neufs** | âge du compte, téléphone ou appareil vérifié | `T` de GAME_DESIGN § 4.4 (0,25 si < 7 j ; 0,5 si < 30 j ; ×0,5 sans vérification) |
| **Vélocité** | likes/min > 20 ; mutation publiée < 25 s après l'ouverture du parent (le serveur connaît le début de la session de brouillon) ; > 30 mutations/jour | Redis, fenêtres glissantes |
| **Incohérences** | like ou sauvegarde sans impression préalable ; interactions groupées sur les tenues d'un seul auteur ; émulateur ou appareil rooté (attestation Play Integrity / App Attest en V1) | flux d'événements |
| **Multi-comptes** | même empreinte d'appareil, même IP résidentielle + créations à moins de 10 min d'intervalle | `user_device_cluster` |

`trust_u = T_âge · Π (1 − s_i)`, borné à [0 ; 1], où `s_i` ∈ [0 ; 0,5] est la sévérité de chaque signal actif. Les signaux expirent après 30 jours sans récidive.

### 8.2 Réponses graduées

| Niveau | Déclencheur | Réponse | Visible par l'utilisateur ? |
|---|---|---|---|
| 0 | trust ≥ 0,7 | normal | — |
| 1 | 0,4 ≤ trust < 0,7 | ses interactions pèsent `trust` dans Qual, la North Star et l'Influence ; ses tenues gardent leur plancher d'exposition | non : simple pondération, décrite dans la page publique « Comment fonctionne le feed » |
| 2 | trust < 0,4 ou anneau confirmé par le batch | interactions à 0 dans les calculs ; ses tenues sortent des emplacements de découverte (`T_a = 0,3`) ; ne compte pas dans la North Star | **oui** : notification motivée (DSA art. 17) et voie de contestation |
| 3 | récidive au niveau 2 ou signalements multiples | file de revue humaine ; limites de débit (mutations/jour) | oui |
| 4 | après revue seulement | suspension | oui |

**Aucune suspension automatique.** Comme pour 02, l'Influence est recalculée sans les contributions neutralisées, mais aucune XP déjà acquise n'est retirée (pas de punition rétroactive opaque). La **North Star** n'est comptée qu'avec des « comptes authentiques » au sens de D-010 : trust ≥ 0,4, hors cluster d'appareil commun avec le créateur muté.

---

## 9. Détourage automatique : état de l'art fin 2026

### 9.1 Options

| Option | Où | Licence / conditions | Qualité sur vêtements | Verdict |
|---|---|---|---|---|
| **Apple Vision `VNGenerateForegroundInstanceMaskRequest`** | on-device iOS ≥ 17 | API système, gratuite | très bonne (« subject lifting ») | **MVP iOS** |
| **ML Kit Subject Segmentation** | on-device Android API ≥ 24 | gratuit, CGU ML Kit ; **en bêta, sans SLA** ; modèle téléchargé via les Google Play services (absent sur les appareils sans Google Play) | bonne ; sortie du bitmap du premier plan et des sujets séparés | **MVP Android**, avec repli serveur |
| **rembg** (bibliothèque) | serveur, CPU, ONNX | code **MIT** ; chaque modèle a **sa propre licence** | dépend du modèle | **outil de repli serveur** |
| ↳ **BiRefNet** (`birefnet-general`, `-lite`) | serveur | **MIT** | meilleure tenue des contours et des matières fines que u2net d'après des tests indépendants ; sous la seconde par image 1024 px sur GPU, plusieurs secondes sur CPU | **repli conseillé** (`-lite` sur CPU) |
| ↳ **IS-Net** (`isnet-general-use`) / **U²-Net** | serveur | Apache-2.0 | correcte, plus rapide sur CPU | repli économique |
| ↳ **BRIA RMBG-2.0** (`bria-rmbg`) | serveur | ⚠️ **CC BY-NC 4.0 : usage commercial interdit sans contrat payant avec BRIA** | excellente | **EXCLU** |
| ↳ `u2net_cloth_seg` | serveur | code permissif, mais modèle entraîné sur un jeu de données de compétition Kaggle (iMaterialist) dont les conditions d'usage commercial sont **à vérifier** | segmente haut/bas/robe | non retenu sans vérification juridique |

⚠️ **Piège concret** : dans les versions récentes de rembg, le modèle **par défaut est `bria-rmbg`**, donc non commercial. Le worker doit **imposer explicitement** `birefnet-general-lite` ou `isnet-general-use`, et un test CI doit échouer si un autre nom de modèle est configuré. Les poids de modèles sous licence MIT ou Apache ont été entraînés sur des jeux de données académiques (DIS5K…) : le risque résiduel est faible mais doit figurer dans la revue de l'avocat PI déjà prévue (D-005).

### 9.2 Architecture proposée

1. Le client tente le détourage **on-device** (Flutter : plugin ML Kit sur Android, canal natif Vision sur iOS). Avantage : la photo brute ne quitte jamais le téléphone (RGPD, mineurs).
2. Si c'est impossible (pas de Google Play services, échec, masque vide), l'utilisateur accepte l'envoi et la photo part au **worker de détourage** : un conteneur Python (rembg + onnxruntime CPU) dans le Docker Compose, alimenté par une file Redis. Il ne s'expose pas sur Internet, et les originaux sont supprimés sous 24 h.
3. Post-traitement commun côté serveur : recadrage sur la boîte englobante, lissage du bord alpha, PNG/WebP, couleurs Lab (§ 2.1), pHash, modération automatique.
4. L'utilisateur peut corriger le masque au pinceau (V1).

Coût : 0 € de licence. Avec 1 à 2 cœurs CPU dédiés au worker, cela suffit pour la bêta, puisque l'essentiel du travail se fait on-device.

---

## 10. Évaluation

### 10.1 Métriques

| Type | Métrique | Rôle |
|---|---|---|
| **Primaire** | créateurs distincts mutés / semaine (D-010), % de tenues mutées sous 72 h (cible ≥ 30 %) | objectif |
| En ligne | taux de mutation par impression, taux de sauvegarde, part des nouvelles tenues ayant atteint le plancher d'exposition, délai jusqu'à la première mutation | diagnostic |
| **Équité d'exposition** | Gini des impressions par créateur, part du top 1 % des créateurs dans les impressions, part des impressions vers des créateurs de moins de 30 jours | garde-fou anti-monopolisation (alerte si le top 1 % dépasse 15 % des impressions) |
| Diversité | diversité intra-page (1 − sim moyenne), entropie des univers vus par utilisateur sur 7 jours, couverture du catalogue | garde-fou |
| Santé | taux de « Pas intéressé », signalements par impression, rétention J7/J30 | garde-fou |
| Hors ligne | rejeu des journaux : rappel@500 des sources (la tenue mutée par `u` était-elle dans ses candidats ?), NDCG@20 avec mutation = 3, sauvegarde = 2, like = 1 | avant toute mise en production d'un changement |

**Pas d'objectif de temps passé.** La durée de session est suivie uniquement comme garde-fou (alerte en cas de hausse brusque sans hausse des créations), conformément à GAME_DESIGN § 10 (marqueur « tu as tout vu », rappel de pause).

### 10.2 Expériences

- Répartition déterministe `hash(userId + expId) % 100` ; flags côté serveur ; une seule expérience de ranking à la fois pendant la bêta.
- **Avec 500 à 1 500 utilisateurs, un A/B classique manque de puissance** pour des effets de quelques points. Pour comparer deux rankings, on utilise donc le **team-draft interleaving** (deux classements entrelacés dans la même page, crédit par interaction), beaucoup plus sensible à faible trafic. L'A/B par groupe reste réservé aux changements structurels (quotas, plancher).
- **Effets de réseau** : une mutation dans le bras B profite à un créateur du bras A. Les métriques côté créateur (North Star) se mesurent donc en **avant/après**, ou par randomisation de clusters (communautés Louvain) à partir de la V1.

### 10.3 Garde-fous éthiques

Aucune donnée sensible ni de localisation dans le scoring ; aucun boost payant (D-011) ; challenges sponsorisés étiquetés et hors scoring personnalisé ; feed chronologique « Abonnements » disponible ; « Pourquoi je vois ça » sur chaque post ; page publique des paramètres du feed ; journal des changements de poids (versionné, daté) ; pour les comptes de 15–16 ans, pas de compteurs de likes dans `Soc` ou dans les raisons affichées (cohérent avec 02 § 7).

---

## 11. Plan d'implémentation

### 11.1 Étapes

| Étape | Contenu | Prérequis |
|---|---|---|
| **R0 — Sprint 1–2** | Événements analytiques (impression, like, save, mutation, ouverture ADN, temps de brouillon) ; `outfit_features`, `outfit_closure`, `eff_generation` ; feed v0 = Fresh + boost Mut + plafond par auteur + exclusions | schéma de 05 |
| **R1 — MVP** | Vecteurs de style (pgvector 13 d), `taste`, 7 sources, score complet, MMR + quotas, plancher et plafond d'exposition, « Pourquoi je vois ça », Influence batch v0, couleurs Lab, règles d'harmonie, suggestions Mutation express, Jaccard/O, détourage on-device + worker rembg (BiRefNet-lite) | catalogue étiqueté par la DA |
| **R2 — Fin de bêta** | Trust score et Louvain, réponses graduées, NPMI hebdomadaire, détection de quasi-copies + file de revue, interleaving, tableaux de bord d'équité | ~4 semaines de données |
| **V1** | Embeddings FashionSigLIP (HNSW), style zéro-shot des uploads, univers appris, ADN public affiché, composante C (BATTLE) et retour aux poids D-008, attestation d'appareil | déclencheurs du § 2.4 |
| V2 | Éventuel modèle appris (learning-to-rank léger, régression logistique ou GBDT sur les mêmes features, toujours explicable) **si** les journaux le justifient | > 50 k utilisateurs actifs |

### 11.2 Structure de dossiers

```
apps/api/src/recommendation/
├── recommendation.module.ts
├── config/
│   └── reco.constants.ts            # TOUS les poids, seuils, demi-vies, versionnés
├── style/
│   ├── style-vector.ts              # 13 univers, normalisation, cosinus
│   ├── color-lab.ts                 # sRGB→Lab, k-means, LCh, CIEDE2000
│   └── garment-features.service.ts  # ingestion pièce : couleurs, pHash, style
├── dna/
│   ├── fashion-dna.service.ts       # taste + dnaPublic, incrémental
│   └── fashion-dna.job.ts           # décroissance nocturne
├── feed/
│   ├── sources/                     # following, style, hot-lineage, daily-drop,
│   │                                # new-creators, never-mutated, explore (*.source.ts)
│   ├── exclusions.ts
│   ├── scorer.ts
│   ├── reranker.ts                  # MMR + quotas + plafonds
│   ├── exposure.service.ts          # compteurs Redis plancher/plafond
│   ├── explain.ts                   # codes de raison « Pourquoi je vois ça »
│   ├── feed.service.ts
│   └── feed.controller.ts
├── influence/
│   ├── sql/influence_daily.sql
│   ├── originality.service.ts       # Jaccard via index inversé
│   ├── influence.job.ts
│   └── influence.controller.ts      # « Pourquoi mon score »
├── associations/
│   ├── color-harmony.ts
│   ├── compatibility.matrix.ts      # catégories + univers (DA)
│   ├── npmi.job.ts
│   └── suggest.service.ts           # Fit Builder + Mutation express (filtre D-002)
├── similarity/
│   └── copy-detector.service.ts
├── integrity/
│   ├── signals.ts                   # vélocité, incohérences (Redis)
│   ├── communities.job.ts           # Louvain (graphology)
│   └── trust-score.job.ts
├── evaluation/
│   ├── offline-replay.ts
│   ├── interleaving.ts
│   └── fairness-metrics.job.ts
└── __tests__/                       # golden tests : formule Influence (exemple @nadia de 02), D-002, licences

infra/segmenter/                     # worker Python rembg, hors apps/api
```

**Tables à proposer à l'Architecte (05)** : `outfit_features`, `outfit_closure`, `outfit.eff_generation`, `user_taste`, `user_dna_public`, `impression` (partitionnée), `influence_snapshot`, `garment_assoc`, `similarity_flag`, `user_trust`, `user_device_cluster`, `user_community`.

---

## 12. Questions ouvertes

1. **ADN en % : MVP caché ou affiché ?** (§ 3.1, désaccord avec PRODUCT § 6).
2. **Lissage de `div` et répartition de O (0,8 / 0,2)** : précisions de ma part à valider avec 02 (§ 5.3).
3. **pgvector** sur l'hébergement PostgreSQL choisi : à confirmer par 05 (l'extension est disponible chez la plupart des hébergeurs managés et s'installe sur un PostgreSQL auto-hébergé).
4. **Worker Python de détourage** dans une stack Node : acceptable pour 05 ? L'alternative onnxruntime-node existe, mais avec moins de pré- et post-traitements prêts à l'emploi.
5. **Revue juridique** : licences des poids BiRefNet et IS-Net et de leurs jeux d'entraînement, à joindre à la revue PI de D-005.

---

## Sources

- rembg, README (modèles, licence MIT du code, licences propres des modèles, `bria-rmbg` par défaut) : https://raw.githubusercontent.com/danielgatis/rembg/v2.0.85/README.md · https://github.com/danielgatis/rembg
- BRIA RMBG-2.0, licence CC BY-NC 4.0, usage commercial sous contrat : https://huggingface.co/briaai/rmbg-2.0 · https://github.com/Bria-AI/RMBG-2.0
- BiRefNet, licence MIT : https://huggingface.co/ZhengPeng7/BiRefNet/blob/main/README.md · article : https://arxiv.org/html/2401.03407v2 · comparatif indépendant avec rembg (avril 2026) : https://ice-ice-bear.github.io/posts/2026-04-15-birefnet/
- IS-Net / DIS (Apache-2.0) : https://huggingface.co/NimaBoscarino/IS-Net_DIS/blob/main/README.md
- ML Kit Subject Segmentation (bêta, API 24, Google Play services) : https://developers.google.com/ml-kit/vision/subject-segmentation/android?hl=en · CGU : https://developers.google.com/ml-kit/terms
- Apple Vision `VNGenerateForegroundInstanceMaskRequest` (iOS 17+) : https://developer.apple.com/tutorials/data/documentation/vision/vngenerateforegroundinstancemaskrequest.md · WWDC23 « Lift subjects from images in your app » : https://developer.apple.com/videos/play/wwdc2023/10176/
- Marqo-FashionSigLIP (Apache-2.0, 0,2 Md de paramètres) : https://huggingface.co/Marqo/marqo-fashionSigLIP
- pgvector, index HNSW : https://access.crunchydata.com/documentation/pgvector/0.8.0/pdf/pgvector.pdf · https://supabase.com/docs/guides/ai/vector-indexes/hnsw-indexes
- graphology-communities-louvain : https://www.npmjs.com/package/graphology-communities-louvain
- DSA et systèmes de recommandation (art. 27 transparence, art. 17 motivation des restrictions) : https://www.mozillafoundation.org/en/blog/action-recommended-how-the-digital-services-act-addresses-platform-recommender-systems/ · https://verfassungsblog.de/action-recommended/
- Références classiques (sans lien) : Carbonell & Goldstein, *MMR*, SIGIR 1998 ; Bouma, *Normalized PMI*, GSCL 2009 ; Sharma et al., *CIEDE2000*, Color Res. Appl. 2005 ; Chapelle et al., *Large-scale validation and analysis of interleaved search evaluation*, ACM TOIS 2012.
