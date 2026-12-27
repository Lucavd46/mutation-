# DECISIONS — Journal des arbitrages (CTO)

Format : ID · date · décision · arguments · agents concernés · statut.
Toute modification d'un contrat partagé (API, modèle de données, design tokens) passe par l'Architecte (05) puis une entrée ici.

## Vague 1 — arbitrages du 18/12/2026

**D-001 · Nom de travail : MUTATION.** Nom de store « MUTATION — Outfit DNA ». Plan B : KEEP1. GRAFT, ALLELE, MUTA, LINEAGE écartés ou risqués (conflits trouvés par recherche web, non juridique). Vérification INPI/EUIPO/USPTO obligatoire avant tout dépôt. — 03, 12 · ACCEPTÉ, à valider par luca.

**D-002 · Règle MUTATION précisée.** Pièce principale = Hauts (t-shirt, maillot, hoodie, pull), Couches extérieures (veste, manteau), Bas (jean, baggy, cargo, jogging, short), Sneakers. Accessoires (casquette, bonnet, lunettes, sac, bijoux, accessoires) = secondaires, libres. Une tenue = 3 à 6 pièces principales (≥ 1 haut, ≥ 1 bas, ≥ 1 chaussure) + 0 à 4 secondaires. Une mutation conserve exactement 1 pièce principale du parent et n'en réutilise aucune autre. Validation côté serveur. 1 mutation par utilisateur et par parent. — 01, 02, 05, 09 · ACCEPTÉ.

**D-003 · Modes au MVP : MUTATION + DAILY DROP.** Désaccord 01 (Daily Seed = tenue racine commune) vs 02 (Daily Drop = pièce imposée). Synthèse retenue : le Daily Drop publie chaque jour une tenue racine éditoriale dont la pièce imposée EST la pièce à conserver ; participer = muter cette racine. On garde la promesse du brief (une pièce imposée à tous, 24 h) et on obtient gratuitement un arbre commun par jour, ce qui traite le cold start. — 01, 02 · ACCEPTÉ.

**D-004 · BATTLE = première fonctionnalité post-MVP (V1),** avec CHAOS comme type de point de départ d'une Battle. Vote anonyme en duels, agrégation Bradley-Terry, rating Glicko-2 saisonnier. BLIND FIT V1.1 ; BUDGET BATTLE, SQUAD, CITY WAR en V2 (prix non fiables, coût de dev, densité d'utilisateurs par ville insuffisante). — 01, 02 · ACCEPTÉ.

**D-005 · Catalogue MVP sans visuels de marques.** Pièces génériques produites par nous (illustrations/rendus maison détourés) + uploads détourés des utilisateurs. Marques et modèles en texte uniquement. Catalogues sous licence/affiliation en V1. Avis d'un avocat PI avant lancement public. — 01, 03, 12 · ACCEPTÉ.

**D-006 · Public et protection des mineurs.** Âge minimum 15 ans. Pas de messagerie privée au MVP. Commentaires libres remplacés au MVP par « Critique en 3 tags » (vocabulaire contrôlé) ; commentaires modérés en V1. Ville facultative, jamais affichée par défaut. Stylistes mineurs anonymisés par défaut dans les exports. — 01, 02, 12 · ACCEPTÉ.

**D-007 · Gamification au MVP volontairement légère.** XP (barème 02, plafond 400 XP/jour), les 6 niveaux Rookie→Legend, 1 mission quotidienne, quelques badges, score d'Influence v0 à formule publique. Pas de classements ni de saisons au MVP. Aucun streak qui se remet à zéro : bonus de retour à la place. — 01, 02 · ACCEPTÉ.

**D-008 · Formule d'Influence (02)** : Influence = 1000·D·[0,30 I + 0,25 M + 0,10 P + 0,20 C + 0,15 O], normalisation log, demi-vie 90 j, pénalité de réciprocité. Au MVP, la composante C (compétitions) est à 0 et ses poids sont redistribués au prorata. — 02, 10 · ACCEPTÉ.

**D-009 · Viralité : export « SURVIVOR ».** Le partage de la lignée d'une pièce (« ton cargo a survécu 7 générations ») est le moteur de croissance. MVP : poster 9:16 statique + replay animé dans l'app. Vidéo 15 s en V1, sauf si l'Architecte trouve une voie peu coûteuse (rendu on-device) — à évaluer en vague 2. — 01, 05, 12 · ACCEPTÉ (révisable).

**D-010 · North Star : créateurs mutés par semaine** (créateurs distincts dont une tenue a été mutée par un autre compte authentique, 7 jours glissants). Critère de succès MVP : ≥ 30 % des tenues publiées mutées sous 72 h. — 01, 12 · ACCEPTÉ.

**D-011 · Monétisation : aucune au MVP.** MUTATION+ cible 3,99 €/mois ou 29,99 €/an en V1. Aucun avantage payant en compétition. Pas de publicité native (décision à revoir avant 500k MAU). Refus des collabs ultra fast-fashion. — 12 · ACCEPTÉ.

**D-012 · Lancement : bêta fermée d'une communauté (500–1 500 utilisateurs, ~6 semaines) avant toute ouverture.** Le test manuel de chaînes de mutation sur Instagram/TikTok proposé par 12 implique de publier à l'extérieur : soumis à l'accord de luca. — 01, 12 · EN ATTENTE luca.

**D-013 · Direction artistique : choix de luca** parmi A AFTERHOURS, B SPECIMEN, C TONER, via 3 prototypes interactifs construits sur le même post (G3, lignée MT-7K2Q, pièce héritée = cargo beige). — 03, 04 · EN ATTENTE luca.

**D-014 · Mode silhouette/mannequin hors MVP.** Le flat lay éditorial suffit au MVP. Aucun faux essayage virtuel. — 01, 07 · ACCEPTÉ.

## Vague 2 — arbitrages du 18/12/2026

**D-015 · Participation au Daily Drop.** Désaccord 09 (seules les mutations directes de la racine comptent) vs 05/04 (tout descendant du jour). Retenu : compte comme participation toute tenue publiée dans les 24 h dans l'arbre du Drop du jour ET qui contient la pièce imposée. L'arbre peut ainsi s'approfondir (G1 garde la pièce imposée, G2 peut la garder à son tour). Lève la contradiction relevée par 04 avec la cible « profondeur médiane ≥ 6 ». — 04, 05, 09 · ACCEPTÉ.

**D-016 · Versions.** Prisma épinglé en 7.10.x (le tag `latest` pointe sur une RC 8). Flutter 3.50 / Dart 3.14, Riverpod 3 avec codegen, GoRouter, Dio, Freezed 4, Drift (Isar abandonné, Hive écarté), Node 26 LTS, NestJS sur Fastify, PostgreSQL 18 + pgvector, Redis, BullMQ. Pas de WebSockets au MVP. Versions vérifiées sur les registres le 18/12/2026 par 05. — 05, 09 · ACCEPTÉ.

**D-017 · Contract-first.** docs/api/openapi.yaml fait foi (lint Redocly 0 erreur). Validation des requêtes par Ajv compilé depuis le contrat, types TS générés. Erreurs RFC 9457 ; codes SQL MU0xx de la base traduits par l'API. — 05, 08, 09 · ACCEPTÉ.

**D-018 · Intégrité des mutations garantie en base.** Adjacence + root_id + generation + path uuid[] calculés par trigger et immuables ; règle D-002 vérifiée par trigger différé au COMMIT ; cycle impossible par construction. Testé sur PostgreSQL 16 (cas valides et invalides). — 09 · ACCEPTÉ.

**D-019 · Fashion DNA au MVP : zoom/pan inclus** (proposition 04, contre PRODUCT) car le Drop produira vite de grands arbres. Chargement par fenêtre (paramètre `k`), regroupement des branches au-delà de 3 enfants. — 01, 04, 05 · ACCEPTÉ.

**D-020 · ADN stylistique en % au MVP** : calculé dès le MVP (10) et affiché sur le profil à partir de 3 créations. Le brief le demande et le coût est faible ; PRODUCT le plaçait en V1. — 01, 10 · ACCEPTÉ.

**D-021 · Famille « Chaussures » (et non « Sneakers »)** comme pièce principale, pour accepter derbies, boots, sabots. Corrige D-002. — 02, 09 · ACCEPTÉ.

**D-022 · Rail d'actions du feed ramené à 5** (like, enregistrer, partager, ADN, MUTATE). Suivre reste sur le pseudo, « Défier » arrive avec BATTLE en V1. Inscription différée au moment de publier (âge demandé avant). — 04 · ACCEPTÉ.

**D-023 · Détourage** : on-device d'abord (ML Kit Subject Segmentation sur Android — bêta sans SLA —, Vision sur iOS), repli serveur rembg + BiRefNet (licence MIT) dans un conteneur isolé. BRIA RMBG-2.0 (licence non commerciale) interdit, avec test CI. — 05, 10 · ACCEPTÉ.

**D-024 · Contrastes** : B utilise un texte #111111 sur l'orange #FF4F00 (5,73:1) ; C doit corriger le rose et le jaune en texte (UX §9). Corrections appliquées à la direction retenue uniquement. — 03, 04 · ACCEPTÉ.

## Retour de luca — 18/12/2026 soir

**D-025 · Direction artistique : E « AFTERHOURS LAB » = 70 % A Afterhours + 30 % B Specimen** (choix de luca, son message du 18/12 22:16 remplace sa réponse « A ET C » de 22:12). Spécification : prototypes/e-lab/SPEC.md. Le prototype D (A×C) est archivé. — 03, 04 · REMPLACÉ par D-072 (27/12/2026).

**D-026 · Bêta élargie.** Ajouts demandés par luca : BATTLE 1 vs 1, SWIPE DUEL (comparaison instantanée de deux tenues), Passeport de pièce, statistiques de transmission, mini-jeu Devine l'ancêtre. Ordre de priorité inchangé : la boucle publier → muter → ADN est livrée et stable AVANT ces ajouts. Remplace D-004 pour BATTLE (rating Glicko-2 et vote Bradley-Terry conservés). — 01, 02, 08 · ACCEPTÉ.

**D-027 · Pas de publication externe pour le moment.** Pas de test manuel sur Instagram/TikTok ; on construit d'abord une version jouable testée en privé. Clôt D-012. — 12 · ACCEPTÉ.

**D-028 · Avant la vague 3 : prototype haute fidélité E** (onboarding, feed, Fit Builder, mutation, arbre, Battle, profil, découverte des vêtements), relu par un agent critique UX/UI indépendant, puis validé par luca. — 04 · EN COURS.

## Vague 3 — arbitrages du 20/12/2026 (sprints 1 et 2, lancés par luca)

**D-029 · Lancement et pile réellement installée.** La vague 3 a été lancée par luca le 20/12 (« lance immédiatement la vague 3… enchaîne les sprints 1 et 2 ») : son message vaut feu vert pour le développement prévu par CLAUDE.md ; la validation finale du prototype E (D-028) reste à recueillir. Pile : NestJS 12.7.3 sur Fastify, Prisma 7.10.1 (`@prisma/adapter-pg`), Flutter 3.50.3 / Dart 3.14.3, Riverpod 3.5, GoRouter 18, Dio 5. Le bloc `generator` de `schema.prisma` reçoit `moduleFormat = "cjs"` et `importFileExtension = "js"` (aucun changement du modèle de données) pour que tsc compile le client pour NestJS. Tests API : Vitest sur le code compilé (NestJS 12 est publié en ESM et a besoin des métadonnées de décorateurs, qu'esbuild n'émet pas). Écarts temporaires : Node 22 (vérifié) au lieu de Node 26 ; PostgreSQL 16 en local, image `pgvector/pgvector:pg18` en CI ; pas encore de Freezed ni de Drift (parsing JSON manuel, pas de cache hors ligne). — 05, 06, 08 · ACCEPTÉ.

**D-030 · Authentification MVP.** E-mail + mot de passe (argon2id), jeton d'accès JWT HS256 de 15 min, refresh token opaque de 30 jours stocké haché (SHA-256), rotation à chaque usage et révocation de toute la famille en cas de réutilisation. La date de naissance n'est gardée qu'à l'année et au mois (jour ramené au 1er) ; `isMinor` reste vrai jusqu'à la fin du mois des 18 ans. **Écart à arbitrer par l'Architecte** : le contrat dit « non stockée » alors que `schema.prisma` impose `birth_date NOT NULL` (relevé par la revue indépendante du 20/12). `JWT_SECRET` obligatoire en production. Apple/Google plus tard. — 05, 08 · ACCEPTÉ.

**D-031 · Catalogue et images du sprint 1.** 51 pièces maison seedées (46 photos CC0 détourées du prototype E + 5 illustrations maison rendues en PNG). Les images sont servies par l'API sous `/static/garments/` en attendant le stockage S3 + CDN ; l'API renvoie des chemins relatifs que l'app résout avec l'adresse du serveur. — 05, 08, 10 · ACCEPTÉ (provisoire).

**D-032 · Écarts provisoires au contrat OpenAPI** (à régulariser par l'Architecte avant le gel) : `coverUploadId` non exigé (pas encore d'upload : l'app recompose la tenue en flat lay à partir des pièces, `cover: null`) ; extensions additives `LineageNode.pieces` (vignettes de l'arbre) et `Me.stats` ; statistiques de lignée et `descendants_count` mis à jour dans la transaction de publication au lieu du worker asynchrone ; pas encore d'`Idempotency-Key`, de rate limiting ni de validation Ajv compilée depuis le contrat (D-017) ; codes `CURSOR_INVALID`, `GARMENT_NOT_FOUND`, `TOKEN_EXPIRED` et `ACCOUNT_SUSPENDED` (refresh) à déclarer dans le contrat ; `REFRESH_TOKEN_REUSED` et `AUTH_REQUIRED` alignés sur le contrat. — 05, 08 · ACCEPTÉ (provisoire).

## Sprint 3 « Social & création » — arbitrages du 21/12/2026 (lancé par luca)

**D-033 · Extensions additives du contrat (sprint 3)**, à régulariser par l'Architecte avant le gel : `GET/POST /me/collections`, `PATCH/DELETE /me/collections/{id}`, `PUT/DELETE /me/collections/{id}/outfits/{outfitId}`, `GET /collections/{id}` (collections privées par défaut, titre unique par utilisateur, 100 max) ; `PUT /users/{id}/follow` renvoie `200 {status: accepted|pending}` au lieu de 204 (l'app doit savoir si un compte privé a reçu une demande) ; `GET /me/follow-requests`, `POST /me/follow-requests/{id}/accept|decline` ; `GET /me/blocks` ; `POST /me/drafts` (en plus de `PUT /me/drafts/{id}`) ; `GET /feed?mode=following` ; `PublicProfile.viewer {isSelf, follow, canSeeContent}` et `profile.styleDna` (calculé à la volée sur les univers des pièces publiées) ; `GarmentSummary.isPrivate` ; `Notification.data.lineageOutfitId` ; `POST /reports` renvoie `{reportId, duplicate}` (un seul signalement ouvert par cible et par personne) ; `GET /outfits/{id}/lineage?cursor=` (B-026). Aucune modification de `schema.prisma`. — 05, 08 · ACCEPTÉ (provisoire).

**D-034 · Dressing privé et photos importées.** Une pièce importée (`source USER_UPLOAD`, licence `USER_GRANT` acceptée explicitement) est privée : listée seulement dans `GET /me/wardrobe`, jamais dans le catalogue ; `GET /users/{id}/wardrobe` répond 403 à tout tiers. Sa photo est servie par `GET /v1/media/{uploadId}` au propriétaire, ou à tous dès qu'elle figure dans une tenue publiée et publique. Un autre utilisateur ne peut l'utiliser que par héritage (règle D-002). Stockage local (`UPLOAD_DIR`) en attendant S3/R2 ; envoi `PUT /v1/uploads/{id}/content` au lieu d'une URL présignée. Le serveur applique l'orientation EXIF, supprime toutes les métadonnées (GPS), réduit à 1024 px et ré-encode en WebP (sharp 0.34). Pas de détourage automatique au sprint 3 (recadrage manuel sur le téléphone ; rembg/BiRefNet côté serveur plus tard, jamais BRIA). — 05, 08, 10 · ACCEPTÉ (provisoire).

**D-035 · Confidentialité et blocage.** Compte privé : abonnement en demande (`PENDING`), tenues publiées en `FOLLOWERS`, bio et ADN masqués aux non-abonnés ; repasser en public accepte les demandes. Blocage bilatéral : profils, tenues, likes, fil et nœuds d'arbre (affichés « locked ») invisibles des deux côtés ; abonnements supprimés par le trigger existant. Réactions = critique en 1 à 3 tags prédéfinis (D-006), synthèse anonyme ; ni messagerie ni commentaire libre. Notifications internes persistantes regroupées (likes, réactions) ; pas de push au sprint 3. **La politique de conservation de la date de naissance (D-030) n'est pas modifiée.** — 05, 08, 02 · ACCEPTÉ.

**D-036 · HTTP en clair (B-019).** `usesCleartextTraffic` vaut faux par défaut en release ; vrai en debug/profil (émulateur) et dans l'APK de test réseau local construit avec `ORG_GRADLE_PROJECT_allowCleartext=true` (`docs/TEST_DEUX_TELEPHONES.md`). HTTPS obligatoire avant la bêta publique. — 05, 06 · ACCEPTÉ.

## Sprint 3, lot 4 · 21/12/2026

**D-037 · Cadrage et ADN.** Le fil, les grilles, l’arbre et les outils ADN reprennent les coordonnées de l’éditeur dans un cadre 9:16 centré pour les compositions libres. Les anciennes tenues conservent la disposition automatique. Le passeport décrit les transmissions entre générations visibles. Le replay reste dans l’application. Le poster PNG 1080 × 1920 exclut le pseudo et utilise le sélecteur de documents Android. — 05, 06, 07 · ACCEPTÉ.

**D-038 · Défi et récompenses.** Le Daily Drop suit D-015. Le serveur initialise le défi à la première demande après 19 h à Paris. La participation explicite utilise `dailyDropId`. La transaction vérifie l’éligibilité, sérialise par profil et enregistre au maximum une participation par personne et par défi. Les XP de publication utilisent une référence stable de composition. Une mission quotidienne de création reste disponible pendant trois jours civils. Les trois premiers badges récompensent la première tenue, la première mutation et le premier Drop. — 02, 08, 09 · ACCEPTÉ.

**D-039 · Contrat et fil.** OpenAPI 0.2.0 régularise D-032 à D-034. Les nœuds de lignée exposent `freeLayout`. Le fil « Pour toi » classe chaque page visible selon les abonnements puis la proximité avec l’ADN du profil. La toute dernière publication reste en tête. Le curseur repose sur la chronologie avant classement. Les modes abonnements et participations restent chronologiques. — 05, 08 · ACCEPTÉ.

**D-040 · Catalogue.** Ajout de 28 références CC0 et de deux valeurs de licence pour les œuvres Commons déjà présentes. Relancer le seed après les migrations pour rectifier les trois attributions sur une base existante. Les crédits et les modifications sont décrits dans `apps/api/static/garments/CREDITS.md`. — 05, 09 · ACCEPTÉ.

## Reprise du sprint 3 · 24/12/2026

**D-041 · Pièce importée d'une tenue réservée.** Une pièce importée (`USER_UPLOAD`) visible seulement dans une tenue non publique ne peut pas être héritée par une autre personne : `422 MUTATION_INHERITED_PRIVATE`. Sans cela, la mutation publique d'un abonné rendait publique la photo d'un compte privé. L'auteur peut hériter depuis sa propre tenue. Précise D-034 et D-035. Les photos déjà héritées avant cette règle restent publiques. — 05, 08 · ACCEPTÉ par luca le 25/12/2026.

**D-042 · Contrat 0.3.0.** `DELETE /outfits/{id}` (204 ; une tenue déjà mutée reste un nœud fantôme anonyme). `LineageNode.exportable` : une tenue réservée aux abonnés est lisible par eux mais ne s'exporte pas en poster. Une route publique appelée avec un jeton invalide répond `401 TOKEN_EXPIRED` au lieu de traiter la personne comme invitée. `GET /feed?mode=following` demande un compte. — 05, 08 · ACCEPTÉ.

**D-043 · Idempotence et limites de débit.** `Idempotency-Key` sur publication et mutation : l'identifiant de la tenue en est dérivé, aucune table. Limites en mémoire (connexion, inscription, publication, imports, signalements), donc valables pour **une seule instance** d'API ; `RATE_LIMIT_FACTOR` (0 = désactivé, réservé aux tests), `TRUST_PROXY`. — 08 · ACCEPTÉ.

**D-044 · Disposition automatique à l'échelle réelle.** Précise D-037 : tailles en centimètres par catégorie et boîte visible de chaque image (`garment_boxes.g.dart`, générée et contrôlée en CI). Le haut recouvre 10 cm du bas ; ordre bas, hauts, chaussures, accessoires. Les tenues publiées gardent leurs positions. — 04, 07 · ACCEPTÉ.

**D-045 · Lisibilité des pièces sombres.** Contour clair de 0,6 à 1,2 dp (accent pour la pièce héritée), ombre légère et sol éclairé (#55544F → #363633 → #1A1A19). Nouveaux jetons : `cobaltText` #7489FF (textes), `field` #6A6A64 (contours de champ), `floorLit` #363633. Aucun jeton existant n'est modifié. — 03, 04, 05 · ACCEPTÉ.

**D-046 · Catalogue.** 17 couleurs en français, vocabulaire fermé. Une image corrigée change de nom de fichier (`_vN`), jamais le `slug`. Le seed met à jour les pièces existantes sans changer leur identifiant. — 05, 09 · ACCEPTÉ.

**D-047 · Clé de signature de test.** Une clé stable, conservée hors du dépôt (public), signe les APK de test : les mises à jour s'installent sans désinstaller. La CI la lit dans deux secrets facultatifs (`TEST_KEYSTORE_BASE64`, `TEST_KEYSTORE_PASSWORD`). Ce n'est pas la future clé de publication. — 06 · ACCEPTÉ.

**D-048 · Application en portrait.** Le studio et le fil sont conçus en 9:16 ; en paysage, le catalogue du studio sortait de l'écran. L'orientation est verrouillée en portrait sur téléphone, à revoir avec une version tablette. — 03, 07 · ACCEPTÉ.

**D-049 · Sprint 4, « La pièce a une vie ».** Périmètre validé : les idées 1 à 3 de `docs/SPRINT4_PROPOSITION.md` seulement (nouvelles de ta pièce, la vie d'une pièce, le Drop en relais), puis un point avec luca. Les idées 4 à 8 et la feuille de partage Android ne sont pas validées. — luca · ACCEPTÉ le 25/12/2026.

**D-050 · Identité d'une pièce et contrat 0.4.0.** La vie d'une pièce est identifiée par la ligne `outfit_items` où elle est entrée dans la lignée (`originItemId`), pas par sa fiche du catalogue : le même jean posé dans une autre racine a une autre vie. Aucune table ni migration, l'historique existant est utilisable tel quel. Ajouts : `GET /pieces/{id}`, `GET /pieces/{id}/heirs/{outfitId}`, `GET /daily-drops/{id}/relays`, `GET/PATCH /me/settings` (déjà au contrat, servi pour la première fois), `originItemId` sur les pièces, `chain`, `imposedPieceId` et `myParticipationGeneration` sur le Drop. `DailyDrop.recap`, réservé et toujours nul jusqu'ici, change de type. Un réglage qui n'a pas encore d'effet est refusé (`NOT_SUPPORTED`). — 05, 08 · ACCEPTÉ (périmètre D-049).

**D-051 · Nouvelles de ta pièce.** Une alerte `piece_survival` va à la personne qui a introduit la pièce, sauf si elle reçoit déjà « a muté ta tenue » pour la même mutation. Une seule ligne non lue par pièce, qui suit le dernier porteur ; après lecture, la suite ouvre une nouvelle ligne. Rien entre comptes bloqués, y compris après coup ; le pseudo est masqué si la tenue n'est pas visible du destinataire. Une branche plus courte que le record n'est pas annoncée comme un record. Un réglage du profil coupe ces alertes. Le taux d'ouverture à 24 h se mesure avec `created_at` et `read_at`. — 05, 07, 08 · ACCEPTÉ (périmètre D-049).

**D-052 · Page Pièce.** Elle suit une branche à la fois, la plus longue par défaut. Un porteur privé, bloqué ou supprimé garde sa place sans pseudo ni contenu ; la pièce elle-même reste montrée. La page existe pour qui peut ouvrir au moins une tenue qui porte la pièce, sinon 404 (une pièce importée ne révèle donc pas un dressing). Elle remplace le passeport et le replay de l'arbre, qui y mènent. — 05, 07, 08 · ACCEPTÉ (périmètre D-049).

**D-053 · Le Drop en relais.** Précise D-003 et D-015 sans changer la participation unique. Trois bouts de chaîne au plus sont proposés : la plus longue, celle qui attend depuis le plus longtemps, puis la suivante en longueur. Un relais ne se réserve pas : deux reprises simultanées comptent toutes les deux. La chaîne et le récapitulatif ne comptent que les participations ; ils sont donc les mêmes pour tout le monde et ne bougent plus après 19 h, sauf si une participation est supprimée par son auteur. Aucun rang individuel. — 02, 05, 08 · ACCEPTÉ (périmètre D-049).

**D-054 · Suppression de compte.** Demandée dans l'app avec le mot de passe (RGPD, art. 17). Le compte devient invisible et ses appareils sont déconnectés tout de suite ; l'effacement a lieu 30 jours plus tard, délai déjà prévu par `docs/DATABASE.md` §7.2. Se reconnecter pendant ce délai propose de le rétablir, ce qui remplace la route `/me/deletion/cancel`, retirée du contrat car elle demandait une session que la suppression vient de révoquer. À l'effacement : tenues supprimées, sauf celles que d'autres ont mutées, qui restent en nœuds fantômes sans auteur ni légende ; photos de dressing effacées partout, y compris dans les tenues des autres, où la pièce garde sa place sous le nom « Pièce retirée » ; pseudo et nom de pièce retirés des alertes reçues par les autres. Choix fait pour tout le monde, sans la question de `user_purge(p_withdraw_visuals)`. **D-030 n'est pas modifiée** : la date de naissance disparaît avec le compte, comme le reste. Le sort juridique des nœuds fantômes reste à valider par un avocat. — 05, 08, 09 · PROPOSÉ, à valider par luca avant la bêta.

**D-055 · Mot de passe oublié.** Code de 8 caractères par e-mail plutôt qu'un lien : aucun domaine ni site n'existe pour l'ouvrir. Valable 15 minutes, 5 essais, un seul actif par compte, haché avec une clé du serveur. La réponse est la même pour un e-mail inconnu. Un changement réussi déconnecte tous les appareils ; un jeton d'accès déjà émis vit encore 15 minutes au plus. L'envoi passe par SMTP (`SMTP_URL`, `MAIL_FROM`), accepté par tous les fournisseurs ; dépendance `nodemailer` 11.1.0. Sans `SMTP_URL`, le code est écrit dans le journal, en développement uniquement. Fournisseur : D-060. — 05, 08 · ACCEPTÉ.

**D-056 · Périmètre 0.7.0 et fil qui suit la pièce.** Suite au message de luca du 25/12 (« va aussi loin que tu peux ») : B-046 et les idées 4 à 7 de `docs/SPRINT4_PROPOSITION.md`. L'idée 8 (duel d'héritiers) attend : son feu vert (100 paires d'héritiers réelles) n'est pas atteint, et l'accord des auteurs comme l'anti-fraude sont des choix de luca. La feuille de partage Android reste non validée. Idée 4 : dans le fil, un balayage horizontal suit la branche de la pièce héritée ; les boutons agissent sur la tenue affichée, et le balayage vertical reste celui du fil. — 01, 07 · ACCEPTÉ.

**D-057 · En attente de relais.** Une carte pour dix tenues au plus dans « Pour toi » : tour à tour le bout d'une longue chaîne et une première tenue, d'abord celles des comptes récents, publiées depuis 1 à 90 jours et jamais mutées. L'ordre change chaque jour et selon le lecteur, sans rien enregistrer. Jamais l'auteur d'une autre carte de la page, ni une tenue privée, bloquée ou fermée. — 02, 10 · ACCEPTÉ.

**D-058 · Affiche et code de lignée.** L'affiche d'une pièce montre jusqu'à 8 porteurs exportables, sans aucun pseudo, et le code MT- de la lignée. Le code s'ouvre depuis le fil. Un code inconnu et un code inaccessible donnent la même réponse, et les essais sont limités à 30 par minute et par adresse. Pas de bouton PARTAGER (D-027). — 04, 05, 07 · ACCEPTÉ.

**D-059 · Devine l'ancêtre.** Une tenue G4 ou plus, quatre origines, aucune vie, aucun minuteur, aucun score public ni enregistrement. Rien dans la réponse du serveur ne désigne la bonne origine avant le choix. Sous 20 lignées réelles atteignant G4, le jeu n'utilise que les données de démonstration, étiquetées. Contrat 0.5.0 pour D-054 à D-059. — 02, 05, 07 · ACCEPTÉ.

**D-060 · E-mails : Brevo, et Mailpit en local.** Brevo est le fournisseur d'e-mails transactionnels, validé par luca le 26/12/2026, par SMTP. L'adresse d'expédition sera choisie quand le domaine de MUTATION sera authentifié dans Brevo. En attendant, `docker compose` livre tout dans Mailpit, visible depuis le PC seulement, et aucun vrai message ne part. La clé SMTP vit dans `.env`, jamais dans le dépôt. Le chiffrement est imposé dès que le serveur SMTP n'est pas local. Cinq messages (code, mot de passe changé, suppression, rétablissement, effacement), sans image, lien ni suivi. Dix codes par jour et par adresse au plus. Reste visible : l'inscription répond encore « e-mail déjà utilisé » (B-065). — luca, 08, 11 · VALIDÉ.

**D-061 · Confirmer l'e-mail à l'inscription.** Choix de luca le 26/12/2026, pour la version 0.8.0, une fois Brevo en service. L'inscription demandera un code reçu par e-mail et ne dira plus si une adresse a déjà un compte. Ferme B-065. Le reste de la feuille de route 0.8.0 est une proposition. — luca, 05, 08 · VALIDÉ, développé et éteint (D-062).

**D-062 · Inscription confirmée par un code.** Précise D-061. `EMAIL_CONFIRMATION` vaut `off` par défaut, rien ne change. À `on`, `/auth/register` répond toujours 202 et aucun compte n'existe avant le code. L'inscription attend 24 h au plus dans `pending_signups`, mot de passe et code hachés, naissance au mois (D-030 inchangée). Code aux règles de D-055, dix messages à code par jour et par adresse, mot de passe oublié compris (D-060). Le mot de passe est renvoyé par l'app à la confirmation, pour que personne ne fasse valider son inscription par le propriétaire d'une autre adresse. Le pseudo déjà pris reste signalé. À `on` sans envoi possible, l'API ne démarre pas. **À n'activer qu'avec Brevo en service, l'accord de luca et tous les testeurs en 0.8.0** : une 0.7.1 ne comprend pas cette réponse. Contrat 0.6.0, `/auth/email/verify` (jamais développée) retirée. — 05, 08 · ACCEPTÉ, éteint.

**D-063 · Corrections de l'audit de la bêta.** Trois migrations, sans perte : index des photos, inscriptions en attente, fonction restaurable. Un compte officiel ne se bloque pas (`422 BLOCK_OFFICIAL`, ajouté au contrat). Les tenues de démonstration affichent leurs vrais compteurs, donc zéro au départ. Dans le fil, GARDER devient FAVORI : « garder » est réservé à la pièce transmise. Dans le studio, toucher une autre pièce de la même famille quand une pièce est sélectionnée la remplace sur place. Les réponses JSON sont compressées. Les APK de la CI prennent un numéro de version à partir de 1000. — 01, 05, 08 · ACCEPTÉ.

## Première vague jouable · 27/12/2026 (demande de luca du 26/12, lots 01 à 08 puis 18)

**D-064 · Bilan du Drop et ADN public.** Applique D-053 et D-020, sans les changer. Le bilan collectif (participations, générations, stylistes) est le même pour tout le monde, blocages compris : `participantsCount` est désormais égal à `chain.stylists`. Seuls `endOutfitId` et le nouveau champ `endGeneration` dépendent du lecteur, et ne désignent jamais une tenue qu'il ne peut pas ouvrir. L'ADN de style s'affiche à partir de trois créations publiées, pour l'auteur comme pour les visiteurs ; le classement du fil « Pour toi » garde son calcul privé dès la première tenue. Contrat 0.7.0, champs additifs. Retour arrière : revenir au code précédent, aucune donnée changée. — 05, 08 · ACCEPTÉ (application de règles existantes).

**P-1 · Proposition, à trancher par luca : la pièce héritée dans l'ADN.** Aujourd'hui, toutes les pièces publiées comptent, y compris celle que la mutation oblige à garder. L'autre calcul l'écarterait. Les deux résultats diffèrent sur la même fixture (`visibility.e2e.spec.ts`). Calcul en vigueur conservé.

**P-2 · Reste visible après D-064.** La liste des participations d'un lecteur peut être plus courte que le total collectif : il sait alors qu'une participation lui est cachée (compte privé, blocage ou suppression, sans distinction), jamais laquelle. Le masquer demanderait de changer le total collectif de D-053.

**D-065 · Premier essai guidé.** Dans le fil, un bandeau facultatif mène à un écran où l'on touche la pièce à garder, sur la tenue ou dans la liste. Les pièces impossibles restent visibles avec la raison. Si la tenue vient du Drop en cours, seule la pièce imposée se garde, et l'écran le dit. Un invité compose avant de s'inscrire, son travail l'attend après. Le bandeau disparaît après une mutation, ou quand on le ferme. — 02, 05, 07 · ACCEPTÉ.

**D-066 · Studio d'un seul doigt.** Tous les gestes ont un bouton : déplacer, taille, rotation, plan, centrer, verrouiller, retirer. Un appui maintenu répète, et compte pour une seule annulation. Le pincement reste possible. Disposition enregistrée et 9:16 inchangés. — 02, 05 · ACCEPTÉ.

**D-067 · Trois looks proposés.** Calculés sur le téléphone à partir du catalogue déjà chargé et du dressing : ton sur ton, contraste, autre univers. Règles fixes, sans modèle ni service. La pièce gardée ne bouge jamais, un look complète sans jamais publier, et s'annule d'un geste. Si le catalogue ne permet pas trois looks différents, l'écran en montre moins et dit pourquoi. — 02, 05 · ACCEPTÉ.

**D-068 · Deux variantes privées.** Sur le téléphone seulement, dans deux emplacements contrôlés : un enregistrement coupé ne perd que lui-même. La règle « une mutation par personne et par parent » reste celle de la base : publier la seconde renvoie `MUTATION_EXISTS`. La clé d'envoi est enregistrée avant l'envoi, donc une réponse perdue ne publie pas deux fois. — 02, 05, 07 · ACCEPTÉ.

**D-069 · Trouver une pièce à reprendre.** Étend D-057 sans onglet : l'entrée est dans la recherche du fil et sous une tenue « en attente de relais ». Route publique `GET /relays`, contrat 0.7.1. Un auteur ne revient qu'après tous les autres, trois tenues au plus. L'ordre est propre au lecteur et au jour, et séparé de celui du fil : explorer ne change pas le fil. Aucun compteur d'attente ni mot dévalorisant. Seules les 2 000 tenues ouvertes les plus récentes sont tirées, pour un coût constant. Simulation et plan de requête : `docs/SIMULATION_RELAIS.md`. — 02, 05, 07 · ACCEPTÉ.

**D-070 · Depuis ta dernière visite.** Dans l'onglet ALERTES, les alertes non lues de mutation et de D-051 se regroupent par pièce, puis par branche : la tenue d'avant, la plus récente consultable, puis les étapes inédites. Aucune alerte ni table en plus. Le point de lecture est un ensemble de tenues vues, rangé dans l'alerte non lue : il ne peut que grandir, deux appareils ne se contredisent pas, et une arrivée pendant la lecture reste à voir. Une étape est vue quand sa ligne est restée à l'écran 0,6 seconde. « Dans deux styles » est compté sur ce qui s'affiche. Tout est relu à chaque visite : supprimé, bloqué ou privé n'apparaît plus, et hors ligne aucune carte n'est montrée en entrant. « TOUT LIRE » s'arrête à la plus récente alerte affichée. Contrat 0.7.2. — 02, 05, 07, 08 · ACCEPTÉ.

**D-071 · Rapport privé.** `node dist/report/main.js`, en lecture seule. Aucune nouvelle collecte et aucun identifiant dans le résultat. Ce que les données ne disent pas est écrit « inconnu », avec la donnée qu'il faudrait. Les sessions ne servent pas à mesurer les retours : elles ont été gardées pour la sécurité. Règles, limites et jeu de référence calculé à la main : `docs/MESURES.md`. — 02, 07, 08 · ACCEPTÉ.

## Refonte visuelle · 27/12/2026 (choix de luca)

**D-072 · Direction visuelle : mélange B + C, réparti par écran.** Choix de luca le 27/12/2026 sur la galerie de l'étape 1. Remplace D-025 ; aucune règle métier ne change. Accueil en C (magazine), fil, Studio et dressing en B (réseau de mode), profil avec ouverture C puis grille B, arbre en C avec la carte de B. Tout passe par `lib/core/theme.dart` : couleurs sémantiques, styles, espacements, rayons, icônes, durées. Clair par défaut (#F7F7F5, #181818, #E8E7E4), sombre anthracite, ou « comme le téléphone » ; choix mémorisé sur l'appareil. Le cobalt #3454E8 (en sombre #A8B9FF) ne sert qu'à l'action principale et à la sélection ; le reste est à l'encre. Police Inter embarquée (OFL), casse naturelle. En sombre, les vêtements reposent sur un gris moyen, car une pièce noire disparaît sur l'anthracite. Accueil et fil partagent le premier onglet : quatre onglets, comme avant. — luca, 03, 04, 07 · VALIDÉ (choix), application locale à relire par luca.

**D-073 · Vêtements plus grands, compositions intactes.** À l'affichage seulement, la tenue est agrandie d'un seul tenant jusqu'à ses contours visibles, dans le fil, l'accueil et les vignettes. Dans le fil en plein écran, la légende ne réserve que les lignes qu'elle affiche, et l'agrandissement s'arrête à 1,6. Une tenue déjà aussi large que l'écran (lunettes ou sac sur le côté) ne peut pas grandir. Les proportions entre haut, bas et chaussures, les positions enregistrées, le cadre 9:16 du Studio et les images exportées ne changent pas. — luca, 04, 07 · ACCEPTÉ.

**D-074 · Logo : le M en deux bandes.** Deux bandes de tissu se croisent pour former un M ; l'interruption au croisement montre celle qui passe dessus. Symbole, mot-symbole et icône 24 px, en une couleur, sources dans `docs/brand/`. Aucune recherche d'antériorité de marque n'a été faite : à prévoir avant un usage public. — luca, 03 · À VALIDER par luca.

**D-075 · 3D sobre, et trois mots distincts.** Deux modèles originaux créés par script (`scripts/brand3d/`) : le monogramme en ruban, sur l'accueil, et une sneaker générique sans marque, sur une fiche marquée « démonstration ». « 3D interactive » désigne un maillage éclairé sur le téléphone ; « rendu pré-calculé », une image Blender ; « photo », les vêtements du catalogue. L'image fixe s'affiche d'abord, le maillage ne se charge qu'à la première rotation, rien ne bouge seul, et la réduction des animations est respectée. Aucune photo de vêtement n'est présentée comme un 360°. Aucune dépendance ajoutée. — luca, 04, 07 · ACCEPTÉ.
