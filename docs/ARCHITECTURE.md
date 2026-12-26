# MUTATION — Architecture logicielle (Agent 05 · Architecte)

> Vague 2 · 18/12/2026 · Statut : **proposition à valider par le CTO**.
> Sources : `docs/BRIEF.md`, `DECISIONS.md` (fait foi), `docs/PRODUCT.md`, `docs/GAME_DESIGN.md`, `docs/UX_UI.md`,
> `docs/RECOMMENDATION.md`, `apps/api/prisma/schema.prisma` + `migrations-notes/integrity.sql` (agent 09),
> contrat HTTP `docs/api/openapi.yaml` (agent 05).
> Les versions citées ont été **vérifiées le 18/12/2026** sur les registres officiels (npm, pub.dev, nodejs.org,
> index des releases Flutter, Docker Hub). Les chiffres de performance non mesurés sont marqués *estimation*.

---

## 0. Résumé des arbitrages techniques

| # | Arbitrage | Pourquoi |
|---|---|---|
| A-01 | **Monolithe modulaire NestJS + un worker** (même image, deux rôles) + un worker Python de détourage. Pas de microservices. | 1 500 bêta-testeurs tiennent sur un serveur (§10). La complexité distribuée est la première cause de retard d'une petite équipe. |
| A-02 | **Pas de WebSockets au MVP.** Push (FCM/APNs) + polling léger (`/notifications/unread-count`). Le module `realtime` est réservé pour BATTLE (V1). | Conforme à PRODUCT §6 « DEHORS ». Aucun écran MVP n'exige du temps réel. |
| A-03 | **Contract-first** : `docs/api/openapi.yaml` est la source de vérité. Validation des requêtes par **Ajv compilé depuis l'OpenAPI** ; types TS générés (`openapi-typescript`) ; modèles Dart écrits à la main en Freezed, vérifiés par tests de contrat. | Une seule définition des contrats ; aucune dérive DTO ↔ doc. |
| A-04 | **Riverpod 3 avec génération de code** (`riverpod_generator`). | build_runner est de toute façon requis par Freezed/json_serializable/Drift ; la codegen supprime le choix du type de provider et donne les familles typées. |
| A-05 | **Drift** pour le stockage local (brouillons, cache de feed, file d'envoi). Isar écarté, Hive écarté. | Drift est maintenu (2.36.0 publié le 09/12/2026). Isar 3.1.0 n'a plus de release depuis avril 2023 (fork communautaire seulement). Les brouillons sont relationnels. |
| A-06 | **Brouillons ≠ tenues** : une tenue n'existe en base qu'une fois publiée, puis est immuable (modèle de 09). L'OpenAPI a été réaligné (suppression de `POST /outfits/{id}/publish`, ajout de `/me/drafts`). | Intégrité de la lignée garantie par le SQL de 09 (`created_txid`, MU030). |
| A-07 | **Idempotence** par `Idempotency-Key` stockée dans **Redis** (24 h), doublée de l'index unique `(author_id, parent_id)`. Pas de table SQL. | Rejeu sûr des publications hors ligne (UX Q8) sans toucher au schéma. |
| A-08 | **Export vidéo (D-009)** : MVP = poster PNG 9:16 + replay in-app (inchangé). **V1 = rendu vidéo on-device** par capture d'images + encodeur matériel natif (MediaCodec / AVAssetWriter) via un petit plugin maison. Pas de FFmpeg GPL, pas de rendu serveur. | ffmpeg_kit_flutter est abandonné ; ses forks sont GPL ou mono-mainteneur. Le rendu serveur obligerait à recoder le rendu Flutter. |
| A-09 | **Détourage** : on-device d'abord (ML Kit Subject Segmentation / Apple Vision), repli serveur **rembg + `birefnet-general-lite`** dans un conteneur Python, **BRIA RMBG-2.0 interdit** par test CI. | Confirme RECOMMENDATION §9 ; coût 0 €, photo brute qui reste sur l'appareil dans le cas nominal. |
| A-10 | **Stockage objet S3-compatible** en UE (Scaleway Object Storage ou Cloudflare R2 avec juridiction UE), uploads directs par URL présignée. | Le serveur API ne transporte jamais d'octets d'image. |
| A-11 | **pgvector accepté** (image `pgvector/pgvector:pg18`) pour le vecteur de style 13 d (RECOMMENDATION §0). | Disponible chez les hébergeurs managés courants ; zéro service en plus. |
| A-12 | **PostgreSQL 18**, pas 19, au lancement. | 18.7 est mûr ; 19 vient de sortir et les hébergeurs managés suivent avec retard. Le SQL de 09 est compatible (≥ 16). |

---

## 1. Vue d'ensemble

```mermaid
flowchart LR
  subgraph Device["Téléphone (Android / iOS)"]
    APP["App Flutter<br/>Riverpod · GoRouter · Dio<br/>Drift (offline) · cache images"]
    SEG["Détourage on-device<br/>ML Kit / Vision"]
    APP --- SEG
  end

  subgraph Edge["Bord"]
    CDN["CDN images<br/>(cache public, URLs signées)"]
    LB["Reverse proxy TLS<br/>(Caddy / LB managé)"]
  end

  subgraph Server["Serveur(s) applicatif(s) — Docker Compose"]
    API["API NestJS (rôle api)<br/>REST /v1 · Ajv · JWT"]
    WRK["Worker NestJS (rôle worker)<br/>BullMQ : compteurs, Influence,<br/>Daily Drop, notifications, RGPD"]
    PY["Worker Python<br/>rembg + BiRefNet-lite<br/>(réseau interne seulement)"]
  end

  PG[("PostgreSQL 18<br/>+ pgvector")]
  RD[("Redis 8<br/>files BullMQ · rate limit ·<br/>idempotence · compteurs chauds")]
  S3[("Stockage objet S3<br/>(UE)")]
  PUSH["FCM / APNs"]

  APP -- "HTTPS JSON" --> LB --> API
  APP -- "PUT présigné" --> S3
  APP -- "GET images" --> CDN --> S3
  API --> PG
  API --> RD
  API -- "présigne" --> S3
  WRK --> PG
  WRK --> RD
  WRK --> S3
  WRK --> PUSH
  PY -- "jobs segment" --> RD
  PY --> S3
```

**Flux critique « muter une tenue »** : l'app compose le canvas (local), rend la couverture 9:16 (`RepaintBoundary`),
demande un ticket d'upload (`POST /uploads`), envoie le PNG/WebP directement sur S3, confirme (`/uploads/{id}/complete`),
puis appelle `POST /outfits/{parentId}/mutations` avec `Idempotency-Key`. L'API ouvre **une** transaction (§8),
la base valide la règle D-002 au COMMIT, l'API émet l'événement `outfit.published` vers BullMQ, et le worker met à jour
descendants, stats de lignée, XP, missions et notifications (cohérence à terme ≤ 1 min, annoncée dans l'OpenAPI).

**WebSockets** : le brief les liste dans la stack, DECISIONS/PRODUCT les jugent inutiles au MVP. Je tranche **non au
MVP**. Le compteur « +1 mutation » sur l'écran du Drop se rafraîchit par polling (30 s, en premier plan seulement).
En V1 (BATTLE, révélations synchronisées), `@nestjs/websockets` + adaptateur Redis, dans le même monolithe.

---

## 2. Monorepo

### 2.1 Arborescence

```
mutation/
├── apps/
│   ├── mobile/                        # Flutter (agents 06, 07)
│   │   ├── lib/
│   │   │   ├── main.dart · bootstrap.dart
│   │   │   ├── app/                   # MaterialApp.router, thème, router, observers
│   │   │   │   ├── router/            # routes.dart (table UX_UI §1.2), guards (âge, auth)
│   │   │   │   └── theme/             # ThemeExtension (tokens UX_UI §7.4)
│   │   │   ├── core/                  # transverse, sans UI métier
│   │   │   │   ├── api/               # Dio, intercepteurs, Problem, modèles Freezed du contrat
│   │   │   │   ├── db/                # Drift : schéma local, DAO, migrations
│   │   │   │   ├── images/            # cache manager, tailles, préchargement
│   │   │   │   ├── offline/           # outbox (file d'envoi), connectivité
│   │   │   │   ├── analytics/ · logging/ · haptics/ · a11y/
│   │   │   │   └── utils/
│   │   │   ├── design_system/         # composants (boutons, MUTER, chips G, frise)
│   │   │   └── features/
│   │   │       ├── onboarding/ auth/ feed/ outfit/ lineage/ explore/
│   │   │       ├── arena/ (daily_drop) profile/ progress/ notifications/
│   │   │       ├── settings/ safety/ wardrobe/
│   │   │       └── studio/            # Fit Builder, catalogue sélecteur, upload, publication (agent 07)
│   │   ├── test/ · integration_test/ · assets/ · l10n/
│   │   └── pubspec.yaml · analysis_options.yaml · build.yaml
│   └── api/                           # NestJS (agents 08, 09, 10)
│       ├── prisma/                    # schema.prisma, migrations/, migrations-notes/, seed/ (09)
│       ├── prisma.config.ts           # Prisma ≥ 7 : URL de connexion ici
│       ├── src/
│       │   ├── main.ts · app.module.ts · worker.ts (entrée du rôle worker)
│       │   ├── common/                # filtres d'erreurs, Ajv, guards, interceptors, pagination
│       │   ├── infra/                 # prisma, redis, s3, queue, push, clock, config
│       │   ├── modules/               # auth, users, catalog, wardrobe, outfits, mutations,
│       │   │                          # lineage, feed (façade), daily-drop, progress,
│       │   │                          # notifications, safety, uploads, privacy, admin
│       │   ├── recommendation/        # agent 10 (structure RECOMMENDATION §11.2)
│       │   └── generated/             # client Prisma + types OpenAPI (non versionnés)
│       └── test/                      # e2e (Testcontainers)
├── packages/
│   ├── api-contract/                  # openapi.yaml publié + types TS générés + fixtures JSON
│   └── design-tokens/                 # tokens JSON (03/04) → génération Dart
├── infra/
│   ├── docker-compose.yml             # postgres+pgvector, redis, s3 local, api, worker, segmenter
│   ├── docker-compose.override.yml    # dev (volumes, ports)
│   ├── segmenter/                     # worker Python rembg (Dockerfile, requirements.lock)
│   ├── caddy/ · scripts/
├── docs/                              # BRIEF, PRODUCT, …, ARCHITECTURE.md, api/openapi.yaml
├── .github/workflows/                 # ci-api.yml, ci-mobile.yml, ci-contract.yml
├── DECISIONS.md · README.md · package.json (workspace pnpm) · pnpm-workspace.yaml · turbo.json
```

`docs/api/openapi.yaml` reste le fichier maître ; `packages/api-contract` le référence (lien symbolique ou copie en CI)
pour générer les types.

### 2.2 Outils et versions cibles (vérifiées le 18/12/2026)

| Domaine | Retenu | Dernière version constatée | Remarque |
|---|---|---|---|
| Flutter (stable) | **3.50.x** | 3.50.3 (10/12/2026) | Dart embarqué 3.14.3 |
| Dart | **3.14.x** | 3.14.3 | |
| flutter_riverpod / riverpod_generator | **3.5.x / 4.0.x** | 3.5.0 / 4.0.10 (06/11/2026) | codegen (A-04) |
| go_router | **18.2.x** | 18.2.1 (14/12/2026) | `StatefulShellRoute.indexedStack` |
| dio | **5.11.x** | 5.11.1 (09/2026) | |
| freezed / json_serializable | **4.0.x / 6.15.x** | 4.0.3 / 6.15.2 | |
| drift | **2.36.x** | 2.36.0 (09/12/2026) | |
| cached_network_image / flutter_cache_manager | 4.1.x / 3.6.x | 4.1.2 / 3.6.0 (12/2026) | |
| google_mlkit_subject_segmentation | 0.3.x | 0.3.2 (11/2026) | API ML Kit en **bêta** |
| very_good_analysis | 11.1.x | 11.1.0 | lint Dart |
| patrol | 4.12.x | 4.12.0 | E2E mobile |
| Node.js | **26 LTS « Lithium »** | v26.15.1 (17/12/2026) | Node 27 n'existe qu'en alpha |
| NestJS | **12.7.x** | @nestjs/core 12.7.3 (18/12/2026) | plateforme **Fastify** (`@nestjs/platform-fastify` 12.7.3) |
| Prisma | **7.10.x** | @prisma/client 7.10.1 ; CLI `latest` = 8.0.0-rc.45 | ⚠️ le tag npm `latest` du CLI pointe sur une **RC 8** : épingler `prisma@7.10.1` et `@prisma/client@7.10.1` (+ `@prisma/adapter-pg`), réévaluer à la GA de la 8. |
| TypeScript | 7.1.x (à confirmer au sprint 0) | 7.1.2 | vérifier la compatibilité décorateurs Nest + client Prisma généré ; sinon épingler la dernière version supportée par Nest |
| BullMQ / @nestjs/bullmq | 6.7.x / 12.0.x | 6.7.16 / 12.0.2 | |
| Ajv / ajv-formats | 8.20.x / 3.0.x | | JSON Schema 2020-12 (= OpenAPI 3.1) |
| argon2 (npm) | 0.45.x | 0.45.3 | argon2id |
| pino / nestjs-pino | 10.4.x / 5.3.x | | logs JSON |
| PostgreSQL | **18.7** + pgvector | images `postgres:18.7`, `pgvector/pgvector:pg18` (pgvector 1.0.0) | 19 disponible, non retenu (A-12) |
| Redis | **8.6** | `redis:8.6.10` | licence tri-AGPL/RSAL/SSPL : utilisation serveur non modifiée = OK. Alternative drop-in : **Valkey 9.2** (BSD), compatible BullMQ. |
| pnpm / turbo | dernières stables | | workspace TS |
| Redocly CLI | latest (lint en CI) | 2.96.0 | |

Règle : versions **épinglées** (lockfiles `pnpm-lock.yaml`, `pubspec.lock` commités), Renovate hebdomadaire,
montée de version majeure = ticket dédié.

---

## 3. Application Flutter

### 3.1 Architecture : Clean pragmatique, feature-first

Chaque feature a trois couches **au maximum**, créées seulement si elles servent :

```
features/lineage/
├── data/          # LineageApi (Dio), LineageDao (Drift), DTO Freezed ↔ entités, LineageRepositoryImpl
├── domain/        # entités Freezed (LineageNode, LineageWindow), règles pures (agrégation k, LOD), interfaces
└── presentation/  # écrans, widgets, controllers Riverpod (@riverpod), états Freezed
```

- **Pas d'use case** « passe-plat » : un use case n'existe que s'il porte une règle (ex. `ValidateComposition` qui
  reproduit D-002 côté client pour un retour instantané ; le serveur reste juge).
- Dépendances : `presentation → domain ← data`. `core/` ne dépend d'aucune feature. Une feature n'importe pas une autre
  feature ; un besoin commun remonte dans `core/` ou `design_system/`. Vérifié en CI par `import_lint`/règle custom.
- Modèles du contrat (`core/api/models/`) partagés : `Outfit`, `GarmentSummary`, `Problem`, `PageInfo`… générés à la main
  en Freezed, testés contre `packages/api-contract/fixtures/*.json` (fixtures produites par les tests e2e de l'API).

### 3.2 Riverpod (codegen) et état

- `@riverpod` partout ; `keepAlive: true` uniquement pour sessions, config, repositories.
- Listes paginées : un `AsyncNotifier` par liste avec `PagedState<T>{items, nextCursor, isLoadingMore, error}`.
- Pas de logique dans les widgets ; `ref.watch` en haut d'arbre fin (`select`) pour éviter les rebuilds du feed.
- Les mutations optimistes (like, save, follow) passent par le repository : mise à jour locale immédiate → requête →
  rollback + toast si échec.

### 3.3 GoRouter

- Table des routes = UX_UI §1.2, déclarée dans `app/router/routes.dart` (go_router_builder **non** retenu : la table
  est petite, la codegen ajoute de la friction).
- `StatefulShellRoute.indexedStack` pour FEED · EXPLORE · CREATE · ARENA · PROFILE ; écrans plein écran (studio, ADN,
  onboarding) via le navigator racine.
- `redirect` global : âge non déclaré → `/onboarding/intro` ; écriture sans session → `/auth?next=`.
- Liens profonds `mutation.app/o/:id`, `/l/:code`, `/drop` : App Links (Android, `assetlinks.json`) et Universal Links
  (iOS, `apple-app-site-association`) servis par le domaine web.

### 3.4 Réseau : Dio et intercepteurs (ordre)

1. **RequestId/Trace** : ajoute `traceparent` (W3C) ; corrèle les logs client ↔ serveur.
2. **Auth** : `Authorization: Bearer <access>` ; sur `401 TOKEN_EXPIRED`, un **seul** refresh en vol (verrou
   `Completer`), rejeu des requêtes en attente ; `401 REFRESH_TOKEN_REUSED` → déconnexion forcée.
3. **Idempotency** : génère un UUIDv7 pour les POST à effet de bord **au moment où l'action est mise en file**
   (pas à l'envoi) : la même clé survit aux retries et aux redémarrages (stockée dans l'outbox Drift).
4. **Retry** : backoff exponentiel + jitter (300 ms → 5 s, 3 essais) sur erreurs réseau, 502/503/504 et 429
   (respect de `Retry-After`) ; **jamais** sur 4xx métier.
5. **Problem** : convertit `application/problem+json` en `ApiException(code, status, errors, traceId)` ; l'UI traduit
   par `code` (catalogue §7.6).
6. **Logging** (debug uniquement) et Sentry breadcrumbs.

Timeouts : connexion 10 s, réception 20 s ; uploads S3 hors Dio API (client dédié, timeout 60 s, reprise).

### 3.5 Stockage local et hors-ligne

**Comparatif 2026** (vérifié sur pub.dev le 18/12/2026) :

| Option | État | Verdict |
|---|---|---|
| **Drift 2.36** (SQLite) | publié le 09/12/2026, très actif, requêtes typées, migrations testables, isolates | **Retenu** |
| Isar 3.1.0+1 | dernière release le 25/04/2023 ; `isar_community` 3.4.1 (fork) | écarté : mainteneur d'origine absent, fork jeune |
| Hive 2.2.3 | dernière release 06/2022 ; `hive_ce` 2.25 maintenu | écarté : clé-valeur, pas de requêtes ; inutile à côté de Drift |
| shared_preferences / flutter_secure_storage | — | préférences simples / **refresh token** (Keystore/Keychain) |

Tables Drift : `drafts` (payload canvas versionné, parent, pièce gardée, miniature), `outbox` (action, corps,
`idempotencyKey`, tentatives, état), `feed_cache` (dernières 30 cartes « pour toi » + `nextCursor`),
`catalog_cache` (catégories, univers, 600 pièces : ~200 Ko JSON), `kv`.

**Outbox** (UX Q8) : publier hors-ligne met l'action en file ; un `OutboxRunner` la rejoue quand la connectivité revient
(et au démarrage). Réponse `409 MUTATION_ALREADY_EXISTS`/`403 MUTATION_NOT_ALLOWED`/`422` a posteriori → le brouillon
est restauré et une **notification locale** explique pourquoi. Acceptable au MVP (réponse à Q8 : oui).

### 3.6 Images : cache, tailles, préchargement

- Le serveur sert des variantes figées : `thumb 64`, `node 160`, `card 720×1280` (WebP q≈80, ~60–120 Ko *estimation*),
  `full 1080×1920`. `ImageAsset` porte `url`, `width`, `height`, `blurhash`/couleur dominante.
- `cached_network_image` + `CacheManager` dédié (500 Mo max, 30 j) ; `memCacheWidth` = largeur réelle en pixels.
- **Préchargement du feed** : à l'affichage de la carte *n*, `precacheImage` des cartes *n+1* et *n+2* (variante
  `card`), et des miniatures de lignée de *n+1*. Page suivante demandée quand il reste 5 cartes.
- `PageView` vertical avec au plus 3 cartes montées (`allowImplicitScrolling` ou cache extent maîtrisé).
- Réseau lent (détecté par débit des 3 dernières images) : variante `node` agrandie + flou, puis `card` ; vue
  « Liste » de l'ADN proposée.

### 3.7 Budget performance (Galaxy A56)

| Indicateur | Budget | Mesure |
|---|---|---|
| Frame UI / raster (profil) | < 12 ms au p90 sur le feed et le studio (marge sur 16,6 ms) | `flutter drive --profile` + DevTools, CI hebdo sur appareil réel |
| Démarrage à froid → feed affiché | < 2,0 s (p50) | trace de démarrage |
| Mémoire | < 350 Mo RSS en usage feed 5 min | `adb shell dumpsys meminfo` |
| Taille APK (split par ABI) | < 35 Mo | CI |
| Canvas studio | 10 objets, 60 FPS en drag | test Patrol + timeline |
| ADN | ≤ 60 vignettes montées, painter unique L0–L1 | UX_UI §6.3 |

Règles : Impeller par défaut ; pas d'`Opacity`/`ClipPath` animés sur grandes surfaces ; `RepaintBoundary` par carte ;
calculs lourds (layout d'arbre, décodage JSON > 100 Ko) en `Isolate.run`.

---

## 4. Fit Builder (studio, agent 07)

### 4.1 Modèle du canvas

```dart
@freezed
abstract class CanvasDoc with _$CanvasDoc {            // sérialisé dans drafts.payload (schemaVersion: 1)
  const factory CanvasDoc({
    required int schemaVersion,
    required String? parentOutfitId,
    required String? inheritedGarmentId,        // verrou d'héritage (non supprimable)
    required CanvasBackground background,
    required List<CanvasItem> items,            // ordre de la liste = z-order
  }) = _CanvasDoc;
}
@freezed
abstract class CanvasItem with _$CanvasItem {
  const factory CanvasItem({
    required String id,                         // id local stable
    required String garmentId,
    required GarmentFamily family,
    required double x, required double y,       // centre, fraction 0..1 du repère 9:16
    required double scale, required double rotationDeg,
    @Default(false) bool flipX,
    @Default(false) bool userLocked,
  }) = _CanvasItem;
}
```

Repère **logique** 9:16 indépendant de l'écran (aligné sur `Transform` de l'OpenAPI et sur `pos_x/pos_y/scale/
rotation_deg/z_index` de 09). L'écran applique une matrice `logique → pixels`.

### 4.2 Undo / redo (command pattern)

- `abstract class CanvasCommand { CanvasDoc apply(CanvasDoc d); CanvasDoc revert(CanvasDoc d); }` — commandes :
  `AddItem`, `RemoveItem`, `ReplaceItem`, `Transform(id, before, after)`, `Reorder`, `SetBackground`, `ToggleLock`.
- Un geste continu (pinch/rotate/drag) = **une** commande créée à `onScaleEnd` (fusion des deltas), pas une par frame.
- Deux piles bornées à 50 ; tout nouvel ordre vide la pile redo. Comme `CanvasDoc` est immuable, l'option « snapshots »
  est aussi possible ; les commandes sont gardées car elles alimentent l'analytics (temps de brouillon, nb d'actions)
  et le replay.
- Invariants appliqués **avant** d'exécuter une commande (retour haptique + message si refus) : pièce héritée non
  supprimable/remplaçable ; ≤ 6 principales, ≤ 4 secondaires ; pas de deuxième pièce principale du parent (grisée
  dans le catalogue, UX_UI §5.4).
- Autosave Drift débouncé (800 ms) ; sync `/me/drafts/{id}` en option toutes les 30 s si connecté.

### 4.3 Rendu

- `Stack` de widgets `Transform` (pas de `CustomPainter` pour les pièces : hit-test et accessibilité gratuits) ;
  ombres pré-calculées (image d'ombre floutée une fois par pièce, pas de `BoxShadow` dynamique).
- Images détourées en WebP/PNG alpha 1024 px max, décodées à la taille d'affichage.
- Sélection : poignées hors `Transform` (overlay) pour rester nettes à toutes échelles.
- Accessibilité : chaque pièce = nœud `Semantics` avec actions personnalisées (déplacer, agrandir, au premier plan,
  supprimer), équivalents non gestuels UX_UI §3.2.

### 4.4 Export 9:16

- Couverture de la tenue : `RepaintBoundary` hors écran à **1080×1920**, `toImage(pixelRatio)` puis encodage WebP
  (q 85) dans un isolate → ~150–300 Ko *estimation* → upload `outfit_render`.
- Poster de lignée (D-009) : même mécanique, gabarit dédié (UX_UI §6.4), PNG ≤ 2 Mo → partage système ; upload
  `lineage_export` facultatif (seulement si l'utilisateur crée un lien court).
- Polices et images **préchargées** avant capture (sinon cadre vide) ; test golden sur les gabarits.

---

## 5. D-009 : export vidéo « SURVIVOR »

### 5.1 État de l'art (décembre 2026)

| Voie | État vérifié | Problème |
|---|---|---|
| `ffmpeg_kit_flutter` | **discontinued** sur pub.dev, dernière version 09/2023 (projet arrêté par son auteur en 2025, binaires retirés) | inutilisable |
| `ffmpeg_kit_flutter_new` (fork) 6.0.0, `_min` 5.0.0, `_min_gpl` 4.0.0 | publiés le 15/12/2026, actifs | variantes « full » et « gpl » = **GPL** (libx264) incompatible avec une app propriétaire ; `_min` (LGPL) sans x264, encodage via `h264_mediacodec`/`h264_videotoolbox` possible mais à valider ; **mono-mainteneur** ; +20–35 Mo par ABI *estimation* |
| `flutter_quick_video_encoder` 1.7.2 | dernière release 09/2024 | encodeur matériel RGB → MP4, idée bonne, maintenance faible |
| **Plugin maison** : MediaCodec + MediaMuxer (Android), AVAssetWriter (iOS) | API système stables | ~300–500 lignes natives par plateforme |
| Rendu serveur (FFmpeg/Remotion/headless) | possible | il faudrait **reproduire le rendu Flutter** côté serveur (polices, mise en page, animations) : double implémentation, coût CPU, files d'attente |

### 5.2 Recommandation chiffrée

- **MVP (inchangé)** : poster 9:16 statique + replay animé in-app. 0 jour supplémentaire au-delà de US-12.
- **V1 : vidéo 15 s on-device**, 720×1280, 30 fps, H.264 matériel, ~2–4 Mo :
  1. le replay existant est piloté par une horloge déterministe (`AnimationController` avancé image par image) ;
  2. chaque frame est capturée (`RepaintBoundary.toImage`, 720p) et poussée au plugin natif (`encodeFrame(rgba, ptsUs)`) ;
  3. 450 frames ; temps de rendu *estimé* 8–20 s sur A56 (capture ~15–30 ms/frame), barre de progression, annulable ;
  4. musique : aucune au départ (droits) ; ajout d'une piste maison possible (MediaMuxer accepte l'AAC).
  - **Coût** : plugin `mutation_video_encoder` (agent 07 + un dev natif) **6–9 jours** (2 j Android, 2 j iOS, 1 j API
    Dart, 1–2 j tests appareils, 1–2 j marge) ; 0 € d'infrastructure.
  - **Seuil de bascule** : si > 10 % d'échecs d'encodage sur le parc Android de la bêta, repli V1.1 = rendu serveur
    *uniquement* pour ces appareils (worker FFmpeg LGPL qui assemble les PNG de frames envoyés par l'app ; coût
    estimé 5 j + ~1 vCPU par 1 000 exports/jour).
- **Pourquoi pas au MVP ?** Le critère MVP « exports partagés / créateurs actifs ≥ 15 % » se mesure avec le poster ;
  la vidéo ajoute 1,5 semaine sur le chemin critique d'une équipe de 10–12 semaines.

---

## 6. Détourage sans API payante

| Étape | Choix | Détails |
|---|---|---|
| 1. On-device Android | **ML Kit Subject Segmentation** (`google_mlkit_subject_segmentation` 0.3.2) | API ≥ 24, modèle téléchargé via Google Play services (absent sur appareils sans GMS) ; **bêta sans SLA**. |
| 1. On-device iOS | **Vision** `VNGenerateForegroundInstanceMaskRequest` (iOS ≥ 17) via canal de plateforme | gratuit, très bonne qualité. |
| 2. Contrôle qualité client | masque vide, < 3 % ou > 95 % de l'image, plusieurs sujets → proposer le repli | |
| 3. Repli serveur (consentement explicite) | conteneur `infra/segmenter` : Python 3.12, `rembg` + `onnxruntime` CPU, **modèle imposé `birefnet-general-lite`** (MIT), alternative `isnet-general-use` (Apache-2.0) | consomme la file BullMQ `segment` via Redis ; pas d'exposition Internet ; original supprimé sous 24 h. |
| 4. Post-traitement serveur commun | recadrage boîte englobante, lissage alpha, WebP alpha 1024 px, couleurs Lab, pHash, modération auto | worker Node (sharp) ou Python selon 10. |

**Interdit** : `bria-rmbg` (RMBG-2.0, CC BY-NC 4.0). Rembg le choisit **par défaut** dans ses versions récentes :
la config doit nommer explicitement le modèle et un test CI (`infra/segmenter/tests/test_license.py`) échoue si un
autre nom que `birefnet-general-lite`/`isnet-general-use` est configuré. `u2net_cloth_seg` exclu sans avis juridique.

**Réponse à RECOMMENDATION Q4 (worker Python dans une stack Node)** : **accepté**, à condition qu'il reste un
conteneur isolé, sans état, alimenté par la même file Redis (protocole BullMQ via la bibliothèque Python `bullmq`,
ou liste Redis simple si la compatibilité pose problème). onnxruntime-node n'apporte pas le pré/post-traitement de rembg.
Capacité *estimée* : BiRefNet-lite CPU 1024 px ≈ 2–5 s/image/cœur → 2 cœurs ≈ 1 500–3 500 images/h, très au-delà
du repli attendu en bêta.

---

## 7. Backend NestJS

### 7.1 Modules

| Module | Responsabilité | Agent |
|---|---|---|
| `infra/*` | Prisma (client 7 + adapter pg), Redis, S3, BullMQ, push (FCM HTTP v1 / APNs), horloge injectable, config typée | 08 |
| `auth` | inscription, login, OAuth Apple/Google (vérif. `idToken`), refresh rotatif, vérif. email, mot de passe oublié | 08 |
| `users` / `privacy` | profil, réglages, follow, block, export et suppression RGPD | 08 |
| `catalog` / `wardrobe` / `uploads` | recherche catalogue, dressing, tickets présignés, finalisation, pipeline image | 08 |
| `outfits` / `mutations` | publication, immutabilité, suppression/fantôme, mutation D-002 | 08 (+ SQL 09) |
| `lineage` | ADN fenêtré, résolution de code, stats | 08 (requêtes 09) |
| `daily-drop` | planification, ouverture/fermeture, bilan | 08 |
| `progress` | XP (grand livre), niveaux, mission, badges ; lecture de l'Influence | 08 |
| `notifications` | in-app + push, regroupement, heures calmes | 08 |
| `safety` / `admin` | signalements, file de modération minimale, rôles | 08 |
| `recommendation` | feed, Influence, associations, intégrité | **10** |
| `feed` (façade) | contrôleur `/feed` qui délègue à `recommendation` | 10 (contrôleur) |

Communication inter-modules par **services exportés** et **événements de domaine** (`@nestjs/event-emitter` en
processus pour les effets locaux ; BullMQ pour tout ce qui doit survivre à un crash). Aucun module n'écrit dans les
tables d'un autre sans passer par son service.

### 7.2 Validation (tranché)

- **Ajv 2020-12 compilé au démarrage depuis `openapi.yaml`** : un intercepteur valide `params`, `query`, `body`
  contre le schéma de l'opération (`operationId` ↔ handler via un décorateur `@Operation('createMutation')`).
  `removeAdditional: false`, `additionalProperties` refusé sauf mention, coercition des query strings uniquement.
- Types TS des corps générés par `openapi-typescript` → les handlers sont typés sans DTO de classe.
- Règles métier (D-002, cooldown, droits) **dans les services et le SQL**, jamais dans le schéma.
- En test e2e, les **réponses** sont aussi validées contre l'OpenAPI (mode strict) : tout écart casse la CI.
- Pas de class-validator (0.15.1, maintenance faible, double source de vérité).

### 7.3 Authentification

- **Access token** JWT signé **EdDSA (Ed25519)**, durée **10 min**, claims minimaux (`sub`, `sid`, `role`, `minor`,
  `iat`, `exp`, `aud`). Clé publique exposée en interne seulement ; rotation par `kid`.
- **Refresh token** opaque 256 bits, durée 30 j glissants, stocké haché (SHA-256) dans `sessions` (modèle de 09) ;
  **rotation à chaque usage** ; la réutilisation d'un token déjà tourné révoque toute la famille (`family_id`) et
  renvoie `401 REFRESH_TOKEN_REUSED`. Côté app : `flutter_secure_storage`.
- Mots de passe : **argon2id** (m = 64 Mio, t = 3, p = 1 ; *à calibrer* pour ≤ 250 ms sur le serveur), vérification
  HIBP k-anonymity à l'inscription, 10 caractères mini.
- OAuth : vérification locale des `idToken` Apple/Google (JWKS mis en cache), `nonce` obligatoire.
- Âge : `birthDate` obligatoire à l'inscription, refus < 15 ans (`422 AGE_BELOW_MINIMUM`), statut mineur calculé
  à chaque émission de token (claim `minor`).

### 7.4 RBAC

Rôles de 09 : `USER`, `OFFICIAL`, `MODERATOR`, `ADMIN`. Guard `@Roles()` + **contrôle d'objet systématique** dans les
services (`assertCanView(outfit, viewer)`, `assertOwner`) : le rôle ne suffit jamais (OWASP API1). Politique de
visibilité centralisée dans `outfits/visibility.policy.ts` (bloqué, privé, fantôme, masqué), réutilisée par feed,
lineage, recherche et notifications.

### 7.5 Rate limiting

`@nestjs/throttler` 6.8 avec stockage Redis, clés par utilisateur (ou IP pour l'anonyme) et par route :

| Route | Limite *de départ* |
|---|---|
| `POST /auth/login`, `/auth/password/forgot` | 5 / 15 min / IP+email |
| `POST /auth/register` | 3 / h / IP |
| `POST /outfits`, `/outfits/{id}/mutations` | 20 / h / utilisateur (+ règle 1/parent, cooldown 10 min) |
| `POST /uploads` | 60 / h |
| `POST /reports` | 20 / jour |
| like/save/follow | 300 / h |
| lecture | 600 / min |

En-têtes `RateLimit-Policy`/`RateLimit`/`Retry-After` (déjà au contrat).

### 7.6 Erreurs RFC 9457

Filtre global → `application/problem+json` (`type`, `title`, `status`, `detail`, `instance`, `code`, `traceId`,
`errors[]`). Les SQLSTATE `MU0xx` levés par le SQL de 09 sont **traduits** par un `PrismaErrorMapper` :

| SQLSTATE (09) | HTTP | `code` API |
|---|---|---|
| MU001 | 403 | `MUTATION_DISABLED` (fermée) / `MUTATION_NOT_ALLOWED` (fantôme, masqué) |
| MU002 / MU003 | 403 | `MUTATION_NOT_ALLOWED` (raison non révélée pour un blocage) |
| MU004 | 422 | `MUTATION_INVALID_CHRONOLOGY` |
| MU010 / MU011 / MU012 | 422 | `OUTFIT_COMPOSITION_INVALID` (`errors[]` précise) |
| MU020 / MU021 | 422 | `MUTATION_INHERITED_MISSING` |
| MU022 | 422 | `MUTATION_INHERITED_NOT_IN_PARENT` ou `MUTATION_INHERITED_NOT_PRINCIPAL` |
| MU023 | 500 | `INTERNAL_ERROR` (bug applicatif : l'API résout l'item elle-même) |
| MU024 | 422 | `MUTATION_TOO_MANY_INHERITED` (+ `conflictingGarmentIds`) |
| MU030 / MU031 | 409 | `OUTFIT_IMMUTABLE` |
| MU040 / MU041 | 422 | `DAILY_DROP_ENTRY_INVALID` |
| MU099 | 500 | `INTERNAL_ERROR` + alerte |
| 23505 sur `outfits_one_mutation_per_parent_uq` | 409 | `MUTATION_ALREADY_EXISTS` |

Catalogue complet des `code` : `VALIDATION_FAILED`, `AUTH_REQUIRED`, `TOKEN_EXPIRED`, `INVALID_CREDENTIALS`,
`REFRESH_TOKEN_REUSED`, `FORBIDDEN`, `ACCOUNT_RESTRICTED`, `NOT_FOUND`, `HANDLE_TAKEN`, `EMAIL_TAKEN`,
`SIGNUP_CODE_INVALID`, `SIGNUP_REPLACED` (D-061),
`IDEMPOTENCY_KEY_REUSED`, `VERSION_MISMATCH`, `CURSOR_EXPIRED`, `AGE_BELOW_MINIMUM`, `UPLOAD_*` (cf. OpenAPI),
`RATE_LIMITED`, `MUTATION_COOLDOWN`, les codes ci-dessus, `NOT_IMPLEMENTED`, `SERVICE_UNAVAILABLE`, `INTERNAL_ERROR`.
Tout nouveau code = PR sur ce tableau + OpenAPI.

### 7.7 Logs, traces, métriques

- `nestjs-pino` : JSON, une ligne par requête (`traceId`, `userId` haché, route, statut, durée), **jamais** de corps,
  d'email, de token ou de date de naissance (redaction pino).
- OpenTelemetry (SDK Node) : traces HTTP → Prisma → Redis → BullMQ ; export OTLP vers un collecteur (Grafana Cloud UE
  ou auto-hébergé). Sentry pour les exceptions (API et app).
- Métriques clés : latence p95 par route, taux de 5xx, profondeur des files, âge du plus vieux job, taux de refus
  D-002 par code (signal UX).

### 7.8 Jobs (BullMQ, rôle `worker`)

| File / job | Déclencheur | Rôle | Idempotence |
|---|---|---|---|
| `lineage.recompute` | `outfit.published`, `outfit.deleted` (débouncé 30 s par racine) | `descendants_count` des ancêtres (via `path`), stats `lineages` (nœuds, profondeur, stylistes, pays, survivant) | recalcul complet du sous-ensemble = idempotent ; jobId = `lineage:{rootId}` |
| `progress.award` | événements métier | XP (grand livre `xp_events`, unicité `(user, action, ref)`), plafond 400/j, missions, badges, niveau | contrainte unique de 09 |
| `notify.*` | événements | création in-app + push, regroupement (> 3/h), heures calmes, préférences | jobId = `notif:{type}:{ref}:{recipient}` |
| `influence.daily` | cron 04:00 Europe/Paris | SQL RECOMMENDATION §5.3, `influence_snapshots`, `profiles.influence_score` | un snapshot par jour et version de formule |
| `dailydrop.open` / `.close` / `.recap` | cron selon `challenges.starts_at/ends_at` | statut LIVE/CLOSED, notification, bilan figé | transitions conditionnelles (`WHERE status = …`) |
| `uploads.process` / `segment` | `/uploads/{id}/complete` | vérif. type/taille/sha256, variantes, modération auto, détourage serveur | état `uploads.status` |
| `privacy.export` / `privacy.purge` | demande / cron quotidien | archive JSON+images (lien signé 7 j) ; `user_purge()` de 09 puis suppression S3 | `deletion_scheduled_for` |
| `maintenance.*` | cron | purge clés idempotence expirées (TTL Redis), uploads `PENDING` > 24 h, partitions d'impressions | |

Retries : 5 essais, backoff exponentiel ; échecs → file morte surveillée. Toutes les jobs sont **rejouables** sans
effet double.

---

## 8. Intégrité des mutations côté applicatif

### 8.1 Séquence de `POST /outfits/{parentId}/mutations`

1. **Idempotence** : `SET idem:{userId}:{key} = "pending" NX EX 86400`. Si la clé existe avec une réponse → rejouer
   (même statut, même corps) ; si le corps diffère (hash SHA-256) → `409 IDEMPOTENCY_KEY_REUSED` ; si `pending` →
   `409` avec `Retry-After: 1`.
2. **Validation de forme** (Ajv) puis **pré-validation applicative** pour des messages précis : charger le parent et
   ses pièces, vérifier visibilité/blocage/politique, cooldown 10 min (Redis `cooldown:{user}:{parent}`), que
   `inheritedGarmentId` ∈ pièces principales du parent, qu'aucune autre pièce principale du parent n'est dans `items`
   (→ `conflictingGarmentIds`), composition 3–6 / 0–4 / haut-bas-chaussure. Ces contrôles évitent un aller-retour SQL
   mais **ne remplacent pas** le SQL.
3. **Transaction** Prisma interactive (`isolation: ReadCommitted`, timeout 5 s) :
   - `INSERT outfits` (author, parent, policy, caption, render, canvas, `garment_set_hash`) — `root_id`,
     `generation`, `path` sont calculés par le trigger `outfits_tree_bi` (valeurs applicatives ignorées) ;
   - `INSERT outfit_items` : pour la pièce gardée, `inherited_from_item_id` = id de l'`outfit_item` du parent dont
     `garment_id = inheritedGarmentId` (résolu par l'API) ;
   - si le parent est la racine d'un Drop LIVE et que la pièce gardée est la pièce imposée : `INSERT challenge_entries` ;
   - suppression du brouillon serveur `clientDraftId` le cas échéant ;
   - `COMMIT` → la contrainte différée `outfits_mutation_rule_ct` exécute `mutation_validate()` (D-002 complète).
4. Erreur SQL → mapping §7.6 ; la clé d'idempotence est **supprimée** (un retry corrigé reste possible).
5. Succès → réponse stockée sous la clé (24 h) ; **après COMMIT**, événement `outfit.published` (outbox
   transactionnelle légère : `jobId` = outfitId, ajouté après COMMIT ; un balayage toutes les 5 min rattrape les tenues
   sans `lineages.stats_computed_at` récent si le processus meurt entre les deux).

**Exactement 1 pièce conservée** : garantie par trois couches — UI (catalogue grisé), service (pré-validation),
**base** (index unique partiel `outfit_items_one_inherited_uq` + contrainte différée MU021/MU024). La base est juge.

**Concurrence** : deux mutations simultanées du même parent par le même utilisateur → l'index unique partiel
`outfits_one_mutation_per_parent_uq` en rejette une (`409`). Pas de verrou applicatif nécessaire.

**Pas de cycle** : par construction (09, preuve dans `integrity.sql` §3).

### 8.2 Compteurs

| Compteur | Mode | Source |
|---|---|---|
| `children_count`, `outfits_count`, `mutations_count`, likes/saves/critiques, follows | **synchrone** (triggers 09) | MVP OK ; bascule en write-behind Redis si contention sur une tenue virale (> 50 likes/s) |
| `descendants_count`, `lineages.*`, `inspired_count` | **asynchrone** (worker) | cohérence ≤ 1 min, affichée « à terme » |
| `influence_score` | batch quotidien | 10 |
| `mutations24h` | worker (toutes les 5 min) | Explore « arbres en éruption » |

### 8.3 Écarts entre le schéma de 09 et le contrat (à régler en vague 3)

Vérification champ par champ de `openapi.yaml` contre `schema.prisma`. **Corrigés dans l'OpenAPI** aujourd'hui :

| Sujet | Avant (OpenAPI) | Maintenant | Raison |
|---|---|---|---|
| Brouillons | tenues `status: draft` + `POST /outfits/{id}/publish` | brouillons dans `/me/drafts` (≙ `OutfitDraft`), tenues toujours publiées, `OutfitStatus = published/hidden/ghost` | modèle immuable de 09 |
| Pseudo | `username`, `/usernames/{username}` | `handle`, `/handles/{handle}`, `HANDLE_TAKEN` | `profiles.handle`, routes UX `/u/:handle` |
| Rôles | `editor` | `official` | `UserRole.OFFICIAL` |
| Motifs de signalement | `nudity_sexual`, `hate_symbol`, `spam_fake`, pas de `self_harm` | `nudity, hate, harassment, violence, self_harm, minor_safety, spam, ip_infringement, impersonation, other` | `ReportReason` (+ `violence`, voir ci-dessous) |
| Types de notification | `survival_milestone`, `outfit_liked`, `badge_earned` | `piece_survival`, `likes_grouped`, `achievement_unlocked` (+ types Prisma) | `NotificationType` |
| Usages d'upload | `outfit_cover`, `lineage_poster` | `outfit_render`, `lineage_export` | `UploadKind` |
| ADN fenêtré | pas de `k` | paramètre `k` (enfants par nœud), clusters `+N` déduits de `childrenCount` | UX_UI Q5 |

**Demandes à 09** (modifs de schéma, aucune bloquante pour démarrer) :

1. `ReportReason` : ajouter **`VIOLENCE`** (présent dans la feuille de signalement UX).
2. `NotificationType` : ajouter **`DAILY_DROP_RECAP`** (bilan du Drop, PRODUCT/UX).
3. `OutfitItem` : ajouter **`flip_x boolean`** (le contrat et le builder le supportent) — ou je le retire du contrat.
4. `PushDevice` : ajouter **`installation_id uuid unique`** (le contrat identifie l'appareil par installation, le
   jeton push change).
5. **Export RGPD** : aucune table. Proposer `data_exports(id, user_id, status, storage_key, requested_at, expires_at)`
   ou `UploadKind.DATA_EXPORT` + état en Redis. Je préfère la table (traçabilité de la demande, art. 12 RGPD).
6. **Réglages** absents du schéma : `appear_in_exports` (anonymisation des exports, D-006 — défaut `false` pour un
   mineur), `allow_public_children` (enfants publics d'un compte privé, GAME_DESIGN §1.5). `reduceMotion` reste local.
7. **ETag / `version`** : le contrat expose `Outfit.version` ; sans colonne, l'API dérive l'ETag de `updated_at`
   (suffisant). Je propose de retirer `version` du contrat en vague 3 si 09 ne veut pas de colonne.
8. **Recommandation (10)** : les tables `impression` (partitionnée), `outfit_features`, `user_taste`, vecteurs
   pgvector, `similarity_flag`… ne sont pas dans le schéma. Elles appartiennent au périmètre `recommendation` mais
   vivent dans `prisma/` : **09 les ajoute sur spécification de 10** (une migration dédiée), l'extension
   `CREATE EXTENSION vector` étant ajoutée à `integrity.sql`. `outfit_closure` est **inutile** : `path uuid[]` + GIN
   couvre « tous les descendants de X » (`path @> ARRAY[X]`) ; 10 réécrit le SQL d'Influence (§5.3) avec `path`
   (profondeur relative = `generation − ancêtre.generation`).
9. **Daily Drop, règle de participation** : `challenge_entries_bi` exige une mutation **directe** de la racine ; UX Q1
   propose « racine **ou** tout descendant du jour qui garde encore la pièce imposée » pour obtenir des arbres profonds
   (objectif profondeur médiane ≥ 6). Avec `origin_item_id`, la règle s'écrit simplement :
   `origin_item_id(pièce héritée) = imposed_item_id` et publication dans la fenêtre. **Je recommande la version UX**,
   mais c'est un arbitrage produit → **question CTO** (§13). Le contrat ne change pas (`dailyDropId` sur `Outfit`).

**Correspondances de nommage** (pas de changement, mapping dans l'API) :

| OpenAPI | Prisma / SQL | Règle de mapping |
|---|---|---|
| `inheritedGarmentId` (entrée) | `outfit_items.inherited_from_item_id` | l'API résout l'item du parent par `(outfit_id, garment_id)` (unique) |
| `OutfitItem.survivalStreak` (0 = non héritée) | `survival_generations` (1 = introduite ici) | `streak = survival_generations − 1` |
| `Transform{x,y,scale,rotation,z}` | `pos_x, pos_y, scale, rotation_deg, z_index` | direct |
| `OutfitItem.role` | `is_main` / `family` | `principal ⇔ is_main` |
| `OutfitItem.locked` | — | état de builder seulement (draft), toujours `false` en lecture : à retirer de la réponse en vague 3 |
| `Outfit.cover` / `coverUploadId` | `render_upload_id` | direct |
| `Outfit.mutationsEnabled` | `mutation_policy` (`OPEN`/`FOLLOWERS_ONLY`/`CLOSED`) | `enabled ⇔ policy ≠ CLOSED` ; `FOLLOWERS_ONLY` exposé en V1 |
| `Outfit.visibility` (relative à l'appelant : visible/ghost/locked/hidden) | `outfits.visibility` (PUBLIC/FOLLOWERS) + `status` + blocs | calculé par la politique de visibilité ; homonyme trompeur, documenté |
| `LineageStats.descendants` | `lineages.node_count` | `node_count − 1` |
| `distinctStylists`, `countries`, `branches`, `mutationsLast24h`, `computedAt` | `stylist_count`, `country_count`, `leaf_count`, `mutations_24h`, `stats_computed_at` | direct |
| `longestSurvivor` | `top_survivor_item_id`, `top_survivor_gens` | jointure item → garment |
| `DailyDrop` | `challenges` (`kind = DAILY_DROP`) + `challenge_entries` | `imposedGarment` = garment de `imposed_item_id` ; statut `CANCELLED` non exposé (404) |
| `Garment.source` `in_house`/`user_upload`/`licensed` | `source` + `license_source` | `CATALOG+IN_HOUSE` / `USER_UPLOAD` / `CATALOG+PARTNER_FEED` |
| `Garment.visibility`, `moderationStatus` | `garments.status` + `uploads.status` | `ACTIVE→public`, `VISUAL_WITHDRAWN/MODERATED→withdrawn` ; `private` = upload non encore `READY` |
| `Garment.fit`, `season`, `colors` (enums) | `fit`, `season_tag`, `colors` (texte libre) | vocabulaire contrôlé imposé par l'API ; CHECK SQL souhaitable (09, optionnel) |
| `Settings.notifications.quietHours` `HH:MM` | `quiet_start_min`, `quiet_end_min` | conversion minutes |
| `Settings.privacy.showCity`, `privateAccount`, `showInfluence`, `hideLikeCounts` | `city_visible`, `is_private`, `influence_public`, `hide_like_counts` | direct ; `calm_mode` non exposé (à ajouter au contrat en vague 3) |
| `Upload.status` `pending_upload/…/expired` | `PENDING/PROCESSING/READY/REJECTED` | `expired` = `PENDING` > 24 h (calculé) |
| `Profile.universes` | `profile_style_tags` | slugs |

---

## 9. Sécurité, RGPD, mineurs

### 9.1 OWASP API Security Top 10 (2023)

| Risque | Mesure |
|---|---|
| API1 BOLA | contrôle d'objet dans chaque service (§7.4), tests e2e « autre utilisateur » obligatoires sur chaque route d'écriture |
| API2 Auth cassée | JWT 10 min EdDSA, refresh rotatif + détection de réutilisation, rate limit login, argon2id |
| API3 Propriétés | Ajv `additionalProperties: false` sur les entrées ; sérialiseurs explicites (jamais d'objet Prisma brut renvoyé) ; email, date de naissance, ville jamais dans `UserSummary` |
| API4 Ressources | `limit` ≤ 100 (200 pour l'ADN), `depth` ≤ 10, `k` ≤ 20, corps ≤ 256 Ko (64 Ko brouillon), uploads ≤ 8 Mo, timeouts SQL 5 s |
| API5 Fonctions | routes `admin/*` séparées, `@Roles(MODERATOR|ADMIN)`, journal d'audit des actions de modération |
| API6 Flux sensibles | mutation/like/follow/vote limités + signaux anti-fraude (10) ; inscription : limite IP + vérif. email |
| API7 SSRF | aucune URL fournie par l'utilisateur n'est récupérée côté serveur ; uploads par URL présignée uniquement |
| API8 Configuration | Helmet (Fastify), CORS fermé (app mobile), TLS 1.2+, secrets via variables d'environnement/gestionnaire, images Docker non-root |
| API9 Inventaire | OpenAPI unique, `x-release`, staging/prod séparés, routes non documentées interdites (test CI qui compare routes Nest ↔ OpenAPI) |
| API10 Consommation tierce | réponses Apple/Google/FCM validées, timeouts, pas de confiance dans les métadonnées d'images (ré-encodage systématique, suppression EXIF/GPS) |

Images : ré-encodage serveur systématique (strip EXIF, dont la géolocalisation — critique pour des mineurs).

### 9.2 RGPD

- **Base légale** : contrat (compte, publications), intérêt légitime (sécurité, anti-fraude), consentement (push,
  analytics non essentielles). Hébergement **UE** (base, stockage, logs).
- **Export** (art. 15/20) : `POST /me/data-exports` → job → archive ZIP (JSON + images propres) sur S3, lien signé 7 j,
  notification. Délai cible < 24 h (légal : 1 mois).
- **Suppression** (art. 17) : `DELETE /me` → `PENDING_DELETION` 30 j (annulable en se reconnectant, D-054), puis
  `user_purge()` (09) : feuilles supprimées, nœuds internes → **nœuds fantômes** (squelette : ids, génération,
  pièces catalogue ; pas d'auteur, de légende, de rendu, de pays) ; option de retrait des visuels uploadés
  (`VISUAL_WITHDRAWN` → silhouette). Les clés S3 renvoyées par la fonction sont supprimées par le job, puis purge
  des sauvegardes au fil de leur rotation (35 j max, documenté dans la politique).
- **Nœuds fantômes** : le squelette ne contient plus de donnée personnelle *directement* identifiante ; le risque
  résiduel (ré-identification par la structure de l'arbre + pièces uploadées) justifie l'avis juridique demandé
  par 02 (Q2). En attendant, le comportement par défaut retire aussi les visuels uploadés **si** le compte supprimé
  est mineur. *(Depuis D-054 : les visuels importés sont retirés pour tout le monde.)*
- Minimisation : pas d'IP stockée (pays estimé à la connexion seulement, déjà prévu par 09), logs 30 j, analytics
  pseudonymisées (id haché salé).
- Registre des traitements et AIPD (public mineur + profilage de recommandation) : à produire avant la bêta (12/juridique).

### 9.3 Mineurs (D-006)

- Âge minimum **15 ans** déclaré (date de naissance), sans vérification documentaire au MVP ; signalement
  `minor_safety` prioritaire dans la file de modération.
- Par défaut pour un mineur : `hideLikeCounts = true`, ville jamais affichable (403 si tentative), `appearInExports =
  false`, Influence non publique, heures calmes forcées 22 h–8 h, aucun ciblage publicitaire (pas de pub au MVP).
- Pas de messagerie, pas de commentaires libres (Critique en 3 tags) au MVP.
- Exports : nœuds de mineurs anonymisés **toujours** dans l'export d'un tiers ; sur sa propre tenue, le mineur peut
  afficher son pseudo **si** 12/juridique l'autorise (UX Q4) — le contrat le permet (`appearInExports`).
- Le claim `minor` du JWT est recalculé à chaque refresh (passage à 18 ans automatique).
- DSA : point de contact, motifs de signalement, explication des paramètres du feed (« Pourquoi je vois ça », 10).

---

## 10. Montée en charge

### 10.1 Capacité d'un serveur (*estimations à mesurer au sprint 3 par test de charge k6*)

Hypothèses bêta : 1 500 inscrits, 40 % DAU = 600, 15 sessions/jour, ~40 requêtes API/session → **360 000 req/jour**,
pointe ×10 sur l'heure du Drop ≈ **40 req/s**. Écritures : ~3 000 tenues/jour, ~50 000 likes/jour.

| Composant | Dimensionnement bêta | Marge estimée |
|---|---|---|
| 1 VM 8 vCPU / 32 Go (API ×2 processus, worker, Postgres, Redis, segmenter) | Postgres 8 Go `shared_buffers`, Redis 1 Go | une instance NestJS/Fastify tient plusieurs centaines de req/s sur des requêtes indexées de quelques ms ; **x10–x20 de marge** sur 40 req/s |
| Base | ~5 Go la première année (impressions 90 j partitionnées comprises, RECOMMENDATION §1) | |
| Stockage objet | 3 000 tenues/j × ~0,5 Mo (variantes) ≈ 1,5 Go/j → ~45 Go/mois | coût de quelques €/mois |

Conclusion : **un seul serveur** (plus une base managée si budget) suffit jusqu'à ~20–50 k MAU *estimation*.

### 10.2 Maintenant vs plus tard

| Maintenant (MVP) | Déclencheur | Plus tard |
|---|---|---|
| Docker Compose sur 1 VM, Postgres sur la VM **ou** managé (recommandé : managé UE avec sauvegardes PITR) | > 50 % CPU soutenu ou SLA | API sans état sur 2+ instances derrière un LB ; worker séparé |
| Redis unique | > 1 Go ou files en retard | Redis managé, séparation cache/files |
| Feed calculé à la requête (~500 candidats) | p95 feed > 300 ms | pré-calcul par utilisateur dans Redis (worker) |
| Compteurs synchrones | contention de verrous sur tenues virales | write-behind Redis + flush |
| Lecture seule sur primaire | > 70 % de lectures lentes | réplica de lecture pour feed/ADN |
| Disposition d'arbre côté client (isolate) | arbres > 2 000 nœuds | disposition précalculée par version d'arbre (worker) |
| Pas de WebSocket | BATTLE V1 | gateway WS + adaptateur Redis |
| Pas de Kubernetes | > 5 services ou équipe ops | orchestrateur managé |

---

## 11. Conventions

### 11.1 Nommage

- **API** : chemins kebab-case pluriels (`/daily-drops`), JSON camelCase, enums snake_case minuscules, codes d'erreur
  SCREAMING_SNAKE_CASE. IDs UUIDv7. Dates RFC 3339 UTC.
- **Base** (09) : tables/colonnes snake_case, modèles Prisma PascalCase, `@@map`/`@map`.
- **TS** : fichiers kebab-case (`mutation.service.ts`), classes PascalCase, pas de `default export`.
- **Dart** : fichiers snake_case, un widget public par fichier, providers suffixés `Provider` (générés).

### 11.2 Lint et formatage

- TS : ESLint 10 (flat config, `typescript-eslint` strict-type-checked) + Prettier 3 ; `tsc --noEmit` strict.
  (Biome 2.6 évalué : plus rapide, mais règles typées encore moins riches → ESLint retenu.)
- Dart : `very_good_analysis` 11 + `dart format` ; `custom_lint`/`riverpod_lint`.
- SQL : `sqlfluff` sur `migrations-notes/` (dialecte postgres).
- OpenAPI : `redocly lint` (0 erreur, 0 avertissement aujourd'hui) + `oasdiff breaking` contre `main`.
- Hooks locaux : lefthook (format + lint des fichiers modifiés, commitlint).

### 11.3 Git

- **Trunk-based** : `main` protégée, branches courtes `feat/<agent>-<sujet>`, `fix/…`, `chore/…`, PR obligatoire,
  1 relecture, squash merge.
- **Conventional Commits** avec scope : `feat(api/mutations): …`, `fix(mobile/studio): …`, `docs(contract): …`.
  Changement incompatible de contrat : `feat(contract)!:` + entrée DECISIONS.
- Tags `api-vX.Y.Z` et `mobile-vX.Y.Z+build` ; changelog généré.

### 11.4 CI GitHub Actions

| Workflow | Déclencheur (paths) | Étapes |
|---|---|---|
| `ci-contract.yml` | `docs/api/**` | redocly lint, oasdiff breaking (échec si cassant sans `!`), génération types TS, publication artefact |
| `ci-api.yml` | `apps/api/**`, `packages/**` | pnpm install (cache), lint, typecheck, tests unitaires, `prisma validate` + `migrate diff`, tests e2e avec **Testcontainers** (Postgres 18 + pgvector, Redis) dont le SQL d'intégrité de 09, validation des réponses contre l'OpenAPI, build image Docker, scan (Trivy) |
| `ci-mobile.yml` | `apps/mobile/**` | `flutter analyze`, `dart format --set-exit-if-changed`, `build_runner` vérifié, tests unitaires/widgets/goldens, build APK debug ; nightly : Patrol sur Firebase Test Lab (dont un Galaxy A5x) |
| `ci-segmenter.yml` | `infra/segmenter/**` | tests Python, **test de licence du modèle**, build image |
| `deploy-staging.yml` | merge sur `main` | build/push images, `docker compose pull && up -d`, `prisma migrate deploy`, smoke tests |

### 11.5 Pyramide de tests

- **Unitaires** (~70 %) : règles pures (composition D-002 côté client, mapping d'erreurs, scoring 10, undo/redo).
- **Intégration** (~20 %) : services + vraie base (Testcontainers) — **chaque code MU0xx a un test** ; triggers de 09 ;
  requêtes de lignée ; repositories Dart contre un serveur mock (fixtures du contrat).
- **Contrat** : réponses e2e validées contre l'OpenAPI ; modèles Dart décodent les fixtures.
- **E2E** (~10 %) : 5 parcours Patrol (onboarding → 1re mutation < 3 min ; muter ; ADN ; Drop ; signaler/bloquer).
- **Golden** : poster 9:16, cartes du feed (3 DA si besoin).
- **Charge** : k6 sur feed, mutation, ADN (sprint 3, puis avant chaque ouverture de vague d'utilisateurs).

### 11.6 Versioning de l'API

- Majeure dans l'URL (`/v1`) ; dans une version, **changements additifs uniquement** (nouveaux champs optionnels,
  nouvelles valeurs d'enum annoncées : le client Dart traite toute valeur inconnue comme `unknown`).
- `info.version` SemVer du contrat ; `x-release: v1` pour les opérations figées mais pas livrées (501).
- Les apps envoient `X-App-Version` ; l'API peut répondre `426`-like via `Problem` `APP_UPDATE_REQUIRED` pour forcer
  une mise à jour (à ajouter au contrat avant la bêta).
- Dépréciation : en-têtes `Deprecation` et `Sunset` (RFC 9745/8594), 90 jours minimum.

---

## 12. Plan de la vague 3

### 12.1 Contrats à figer avant de coder (J0–J2)

| Contrat | Fichier | Propriétaire | Consommateurs | État |
|---|---|---|---|---|
| API HTTP v1 | `docs/api/openapi.yaml` | 05 | 06, 07, 08, 10 | **lint OK**, à geler après intégration des demandes §8.3 |
| Schéma de données | `apps/api/prisma/schema.prisma` + `integrity.sql` | 09 | 08, 10 | 9 demandes §8.3 |
| Codes d'erreur | §7.6 de ce document | 05 | 06, 07, 08 | figé |
| Payload de brouillon `CanvasDoc` v1 | `apps/mobile/lib/features/studio/domain/canvas_doc.dart` | 07 | 06 (reprise de brouillon), serveur (opaque) | à écrire J1 |
| Événements de domaine | `apps/api/src/common/events/*.ts` (`outfit.published`, `outfit.deleted`, `outfit.liked`, `user.followed`, `user.deleted`, `dailydrop.closed`) | 08 | 10 | à écrire J1 |
| Interface recommandation | `apps/api/src/recommendation/recommendation.port.ts` (`getFeedPage(viewer, cursor)`, `recordImpressions`, `explain`) | 10 | 08 (contrôleur feed) | à écrire J1 |
| Design tokens | `packages/design-tokens/tokens.json` | 03/04 | 06, 07 | dépend de D-013 |

### 12.2 Périmètres de fichiers (exclusifs : un fichier = un agent)

| Agent | Écrit dans | Ne touche pas | Livrables vague 3 |
|---|---|---|---|
| **06** Flutter (app) | `apps/mobile/**` **sauf** `lib/features/studio/**` ; possède `core/`, `app/`, `design_system/`, toutes les autres features | `features/studio` (07), `apps/api` | squelette app, router complet, Dio + intercepteurs, Drift + outbox, feed + préchargement, ADN (spine/arbre/liste), Drop, profil, réglages, auth, notifications |
| **07** Studio | `apps/mobile/lib/features/studio/**` (+ `test/features/studio/**`, plugin `packages/mutation_video_encoder` en V1) | `core/` (demande à 06 par PR) | Fit Builder, `CanvasDoc`, commandes undo/redo, catalogue sélecteur, upload + détourage on-device, publication, poster 9:16 |
| **08** Backend | `apps/api/src/**` **sauf** `src/recommendation/**` ; `apps/api/test/**` ; `infra/**` (hors `infra/segmenter`) | `prisma/` (09), `recommendation/` (10) | infra, auth, users/privacy, catalog/wardrobe/uploads, outfits/mutations (§8), lineage, daily-drop, progress, notifications, safety/admin, filtre d'erreurs, Ajv, jobs |
| **09** Données | `apps/api/prisma/**` (schéma, migrations, `migrations-notes`, seed démo) | `src/` | intégration des demandes §8.3, tables de 10, seed cohérent (catalogue 400–600 pièces + arbres de démo), requêtes SQL de lignée (fenêtre `k`) fournies à 08 sous forme de fonctions SQL ou `TypedSQL` |
| **10** Recommandation | `apps/api/src/recommendation/**`, `infra/segmenter/**` | `prisma/` (spécifie à 09) | feed v0/v1, Influence batch, associations, détourage serveur, signaux anti-fraude |
| **05** Architecte | `docs/ARCHITECTURE.md`, `docs/api/**`, `.github/workflows/**`, fichiers racine (`package.json`, `pnpm-workspace.yaml`, `turbo.json`) | code applicatif | gel du contrat, CI, revue des PR qui touchent un contrat |

Règle : toute modification d'un fichier hors périmètre passe par une PR relue par le propriétaire.
`app.module.ts` (08) importe `RecommendationModule` (10) : seul point de couplage, figé à J1.

### 12.3 Ordre et dépendances

1. J0–J2 : 05 gèle le contrat, CI de base ; 09 applique les demandes §8.3 + migration `init` + seed ; 08 squelette Nest
   + infra Docker ; 06 squelette Flutter + router + core ; 07 `CanvasDoc` + commandes ; 10 port + feed v0 (récence).
2. Sprints 1–2 : flux complet « publier G0 → muter → voir l'ADN » de bout en bout (démo interne).
3. Sprints 3–4 : Drop, progression, notifications, signalement, RGPD ; test de charge ; Patrol.
4. Sprint 5 : durcissement, accessibilité, perf A56, bêta.

---

## 13. Critique des choix techniques du brief et questions au CTO

### 13.1 Critique

1. **« WebSockets » dans la stack MVP** : coût réel (connexions persistantes, reconnexion mobile, scaling) sans écran
   qui en dépende. Retiré du MVP (A-02).
2. **« Stockage local offline »** sans précision : on limite le hors-ligne au **studio** (brouillons, publication
   différée) et à un cache de lecture du feed. Un réseau social « offline-first » complet (sync bidirectionnelle) est
   hors de portée et inutile.
3. **Prisma + règles d'arbre** : Prisma ne sait exprimer ni contraintes différées, ni triggers, ni index partiels. Le
   choix tient grâce au SQL complémentaire de 09, mais crée un **risque de dérive** (Prisma ignore ce SQL). Mesure :
   test CI qui applique les migrations sur une base vide et vérifie la présence des triggers/contraintes.
   Prisma 8 est en RC : on reste en 7.10.
4. **Fit Builder « complet »** (aléatoire, comparaison, verrous multiples, silhouette) : le MVP suit UX_UI §10.1
   (cases + suggestions), D-014 (pas de silhouette).
5. **« Suppression d'arrière-plan si possible »** : faisable gratuitement, mais ML Kit est **en bêta** et dépend des
   Google Play services : prévoir le repli serveur dès le MVP (sinon les appareils sans GMS ne peuvent rien uploader).
6. **Docker Compose en production** : acceptable pour la bêta fermée sur une VM, à condition d'avoir sauvegardes PITR
   de la base (idéalement managée), supervision et procédure de restauration testée. Pas au-delà de ~50 k MAU.
7. **Stockage objet local** : MinIO, référence historique, a cessé de publier ses binaires/images communautaires
   en 2025 (à reconfirmer) → pour le dev local, préférer **Garage** ou **SeaweedFS** (S3-compatibles, licences
   ouvertes) ; en prod, un service managé UE.
8. **Redis 8 et licences** : AGPL/RSAL/SSPL au choix ; aucun problème pour un usage serveur non modifié, mais Valkey
   (BSD) est un remplacement sans friction si la direction juridique préfère.

### 13.2 Questions au CTO

- **Q-A1 Daily Drop** : participation = mutation directe de la racine (schéma 09) ou « tout descendant du jour qui
  garde la pièce imposée » (UX Q1, ma recommandation) ? Impacte `challenge_entries_bi` (09) et le bilan.
- **Q-A2 Lecture sans compte** (UX Q2) : l'API la supporte déjà (sécurité `{}` optionnelle sur les lectures). Feu vert
  juridique ?
- **Q-A3 Pièces dupliquées** (UX Q3, PRODUCT) : au MVP, on **accepte la faille** (identité = `Garment.id`) ; en V1,
  10 calcule un pHash à l'upload et `mutation_validate` peut refuser un `perceptual_hash` identique à une autre pièce
  principale du parent. D'accord ?
- **Q-A4 Hébergement** : base managée UE (≈ 30–60 €/mois) dès la bêta, ou tout sur la VM ? (Je recommande managée.)
- **Q-A5 Push** : FCM pour Android **et** iOS (via APNs derrière FCM) pour simplifier, ou APNs direct ?
- **Q-A6 Vidéo V1** : valider l'investissement de 6–9 jours pour l'export vidéo on-device (§5.2) après la bêta.
- **Q-A7 Avis juridique** groupé : nœuds fantômes (RGPD), licence des visuels uploadés dans les descendants,
  licences des poids BiRefNet/IS-Net, exports de mineurs.
- **Q-A8 Équipe** : un développeur natif (Kotlin/Swift) ponctuel est-il disponible pour le détourage iOS (Vision) et,
  en V1, l'encodeur vidéo ?

---

*Annexe — vérification du contrat (18/12/2026)* : `npx @redocly/cli@latest lint docs/api/openapi.yaml` (Redocly CLI
2.96.0, règles « recommended ») → **valide, 0 erreur, 0 avertissement** après les corrections §8.3 (un avertissement
`operation-4xx-response` introduit par l'ajout de `/me/drafts` a été corrigé).
