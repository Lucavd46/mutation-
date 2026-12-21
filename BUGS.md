# BUGS

| ID | Zone | Description | Trouvé par | État |
|---|---|---|---|---|
| B-001 | prisma/integrity.sql | `lineage_new_code()` faisait échouer toute création de tenue racine | 09 (tests SQL) | corrigé |
| B-002 | prisma/integrity.sql | Parent inexistant renvoyait une erreur CHECK au lieu de la FK 23503 | 09 | corrigé |
| B-003 | prisma/schema.prisma | Index GIN sur `colors` supprimé par Prisma à chaque migration | 09 | corrigé (déclaré dans le schéma) |
| B-004 | prisma | L'index HNSW pgvector n'est pas exprimable en Prisma : `migrate diff` propose de le supprimer | 09 | ouvert, contournement documenté (DATABASE.md §12) |
| B-005 | prototypes/c-toner | Annotation « 2e vie du cargo » coupée au bord de l'écran | CTO (capture) | corrigé |
| B-006 | prototypes/b-specimen | Étiquette MUTATE en partie hors cadre sur la photo | 04-B | ouvert, mineur |
| B-007 | e-lab/core | Contenu sous la barre d'état sur les écrans qui défilent | Critique UX | corrigé |
| B-008 | e-lab/feed | Mes tenues signées « @toi » au lieu du pseudo | Critique UX | corrigé (M.me()) |
| B-009 | e-lab/explore | Retour impossible depuis un arbre ouvert par un code MT- | 04 | corrigé |
| B-010 | e-lab/topbar | Interligne d'Anton qui coupe les accents des capitales dans la barre de titre | 04 | ouvert (contourné sur Battle) |
| B-011 | e-lab/photos | Pièces sans photo fidèle : 5 restantes (hightop_white_grey, platform_white, bag_crossbody, chain_silver, scarf_football) | 04 | ouvert (16 → 5) |
| B-012 | e-lab/feed | Baskets coupées dans l'aperçu de mutation | luca | corrigé |
| B-013 | e-lab/core | `navigator.vibrate` bloqué par Chrome avant le premier geste (erreur console) | Rendu | corrigé |
| B-014 | e-lab/profile | Tenue de couverture du profil limitée par le format large (~66 % de la hauteur) | CTO | ouvert, mineur |
| B-015 | prototypes/b-specimen | 1 erreur console à l'ouverture de la page (vue par Playwright MCP le 20/12), non analysée | outillage (check-tools) | ouvert, à qualifier |
| B-016 | apps/api | Validation des requêtes manuelle (classe `V`) au lieu d'Ajv compilé depuis `openapi.yaml` (D-017) | CTO (vague 3) | ouvert, sprint 3 |
| B-017 | apps/api | Pas d'`Idempotency-Key` ni de rate limiting sur publication, mutation et inscription | CTO (vague 3) | ouvert, avant bêta |
| B-018 | apps/api | Pas d'upload : `coverUploadId` facultatif, `cover: null`, avatars absents (D-032) | CTO (vague 3) | ouvert |
| B-019 | apps/mobile | HTTP en clair autorisé (`usesCleartextTraffic`) pour le serveur de dev ; à remplacer par HTTPS + network security config avant la bêta | CTO (vague 3) | corrigé en partie (D-036 : refusé par défaut en release, APK réseau local explicite) ; HTTPS avant bêta |
| B-020 | apps/mobile | Fit Builder sans déplacement libre des pièces (flat lay automatique uniquement), pas de brouillon ni de mode hors ligne (Drift) | CTO (vague 3) | corrigé (canvas libre + brouillons serveur, sprint 3) ; cache hors ligne Drift reste à faire |
| B-021 | apps/mobile | SnackBar visible pendant une transition → assertion Hero (tag = contenu) au retour arrière | test e2e | corrigé (SnackBar retirée à chaque `pop`) |
| B-022 | apps/mobile | Fil chargé avant une publication : la nouvelle tenue n'apparaît qu'après « tirer pour rafraîchir » | test e2e | corrigé (rechargement après publication, vérifié par `social_flow_test`) |
| B-023 | CI | Job `android-e2e` jamais exécuté avant la première PR ; versions Node 22 / PG 18 à aligner sur D-016 | CTO (vague 3) | E2E vert sur la PR #2 ; reste l'alignement Node 26 |
| B-024 | apps/api | Compteurs `uses_count`/`inherited_count` incrémentés deux fois (API + trigger) | revue indépendante | corrigé (test ajouté) |
| B-025 | apps/api | Rotation du refresh non atomique, statut du compte non vérifié au refresh | revue indépendante | corrigé (test de concurrence ajouté) |
| B-026 | apps/api | Arbre : ancêtres non bornés, `hasMore` sans curseur pour la descendance | revue indépendante | corrigé (racine + 20 ancêtres, `collapsedAncestors`, curseur testé) |
| B-027 | apps/api | `canvas` stocké sans validation de forme ni de taille | revue indépendante | corrigé (forme et taille validées, test 400) |
| B-028 | CI | AVD de l'émulateur non mis en cache (job long) | revue indépendante | corrigé (cache + instantané, à confirmer sur la 2e exécution CI) |
| B-029 | apps/mobile | Arbre mis en cache pour toute la session : une mutation publiée ensuite par un autre n'apparaissait pas | test e2e sprint 3 | corrigé (`autoDispose`) |
| B-030 | apps/mobile | Dépendance circulaire Riverpod au moment de publier (session → non-lus → session) | test e2e sprint 3 | corrigé |
| B-031 | apps/mobile | Déconnexion : l'app restait sur le fil invité sans accès direct à la connexion | test e2e sprint 3 | corrigé (retour à l'accueil) |
| B-032 | apps/mobile | Une SnackBar en bas d'écran recouvre le bouton MUTATE pendant 4 s | test e2e sprint 3 | ouvert, mineur |
| B-033 | apps/api | Pas de notifications push ni de détourage serveur ; photos importées sur disque local | sprint 3 | ouvert (D-034) |
| B-034 | apps/mobile | Fil : une tenue composée librement est rendue sur toute la hauteur de la carte (pièces grandes, chaussures parfois sous le pseudo et le rail) au lieu du cadre 9:16 du Fit Builder | captures sprint 3 | corrigé, cadre 9:16 testé sur trois tailles et rail séparé |
