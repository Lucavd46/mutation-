# CHANGELOG
## [Non publié] — 2026-12-27 · refonte visuelle B + C (D-072 à D-075), toujours en 0.9.0-beta.1

### Ajouté
- Thème clair, sombre ou « comme le téléphone », mémorisé. Accueil « À la une », fil en grille puis plein écran.
- Logo : M en deux bandes de tissu, mot-symbole, icône 24 px et icône Android.
- Monogramme en ruban et sneaker de démonstration en vraie 3D, au doigt ou avec deux boutons.
### Changé
- Tous les écrans : police Inter, casse naturelle, cobalt réservé à l'action principale et à la sélection.
- Vêtements agrandis à l'affichage selon leurs contours visibles, proportions et compositions inchangées.
- Studio : catalogue dans un panneau repliable, messages au-dessus du panneau.
- L'API lancée sans Docker demande un `JWT_SECRET` et refuse de démarrer sans lui (B-101).
### Corrigé
- Studio : plus de double publication après une coupure, plus de variante ni de retouches perdues (B-096 à B-098).
- Les alertes de réaction ne nomment plus personne (B-099).
- Changer de mot de passe, supprimer son compte ou se déconnecter ferme les sessions, même ouvertes au même moment (B-100).
### Retiré
- Fond noir, vert fluo, polices Anton, Inter Tight et IBM Plex Mono.

## [0.9.0-beta.1] — 2026-12-27 · première vague jouable (D-064 à D-071)

### Ajouté
- **Premier essai guidé** depuis le fil, sans compte pour composer.
- **Studio d'un seul doigt**, **trois looks proposés**, **deux variantes privées** avec comparaison.
- **Trouver une pièce à reprendre** : haut, couche, bas ou chaussures. Route `GET /relays`, contrat 0.7.1.
- **Depuis ta dernière visite** : les nouvelles d'une pièce, par branche, dans les alertes. Contrat 0.7.2.
- **Rapport privé** : reprises à 72 h, retours, Drops. Aucune nouvelle collecte.
### Corrigé
- Bilan du Drop identique pour tous, ADN public à partir de trois créations (B-080, B-081).
- Message technique à la place de la vraie erreur dans le studio (B-087), pièce du Drop qui remplaçait le choix (B-088).
- Une personne bloquée disparaît aussitôt des alertes et des listes déjà chargées (B-089).

## [0.8.0-beta.1] — 2026-12-26 · audit et stabilisation avant la bêta privée (D-062, D-063)

### Ajouté
- **Confirmation de l'e-mail à l'inscription**, éteinte par défaut (`EMAIL_CONFIRMATION`). Développée et testée avec Mailpit, aucun vrai envoi.
- Scripts de sauvegarde, de restauration et de lecture des signalements (`scripts/ops/`), procédure de modération, guide d'installation sur Galaxy A56 pour une personne qui ne code pas.
- Parcours Android de la bêta : 200 pièces cherchées, dressing, Drop et relais, jeu, glisser du studio, texte agrandi.
### Changé
- **Studio** : la pièce suit le doigt, le pincement marche avec un doigt hors de la pièce, un geste = une annulation, une pièce penchée se redresse, une autre pièce de la même famille la remplace.
- Fil : GARDER devient **FAVORI**. Profil et alertes vides ont un bouton. Inscription : date en JJ/MM/AAAA, erreurs au bon moment et au bon endroit.
- API : réponses JSON compressées, `sharp` 0.35.6, arrêt propre.
### Corrigé
- Rectangles autour des vêtements sur Android (B-064), ordre des pièces sur la page Pièce (B-068).
- Studio : changer d'onglet ouvre la liste au début (B-085).
- Sécurité et social : B-047, B-070 à B-076. Détail : `BUGS.md`.

## [0.7.1] — 2026-12-26 · e-mails et vérification à deux joueurs (D-060)

### Ajouté
- **Mailpit** dans `docker compose` : tous les e-mails arrivent sur http://localhost:8025, aucun vrai envoi. Modèle de configuration Brevo dans `.env.example`, sans secret.
- **E-mails aux couleurs de MUTATION**, avec version texte. Deux nouveaux messages : compte rétabli, compte effacé.
- Essai à deux joueurs : deux émulateurs Android sur le même serveur, deux pièces transmises dans les deux sens.
### Changé
- Mot de passe oublié : même travail et même temps de réponse pour un compte inconnu ; dix codes par jour et par adresse au plus.
- Envoi : chiffrement imposé vers un serveur distant, configuration contrôlée au démarrage, deux nouvelles tentatives après une coupure.
### Corrigé
- Arbre : l'ouverture sur la dernière génération coupait son parent en haut alors qu'il restait de la place en bas.
- Mot de passe oublié : clavier ouvert, « Renvoyer un code » restait invisible pour TalkBack tant qu'on n'avait pas fait défiler.

## [0.7.0] — 2026-12-25 · avant la bêta, puis idées 4 à 7 (D-054 à D-059)

### Ajouté
- **Supprimer son compte** : Profil → Réglages. Invisible tout de suite, effacé après 30 jours, rétablissable en se reconnectant.
- **Mot de passe oublié** : code à 8 caractères par e-mail, depuis l'écran de connexion. Sans service d'envoi configuré, le code s'affiche dans le journal du serveur de test.
- **Le fil suit la pièce** : balayer horizontalement passe d'un porteur à l'autre de la pièce héritée, qui reste au centre. RELAIS apparaît au bout de la chaîne.
- **En attente de relais** : au plus une carte pour dix tenues met en avant une tenue que personne n'a encore mutée.
- **Affiche d'une pièce** : image 9:16 avec ses porteurs et le code de sa lignée, sans pseudo. **Ouvrir un code MT-** depuis la loupe du fil.
- **Devine l'ancêtre** : retrouver l'origine d'une tenue parmi quatre, sans score.
- API, contrat 0.5.0 : `DELETE /me`, `POST /auth/password/forgot` et `/reset`, `GET /lineages/{code}`, `GET /ancestor-quiz`, `POST /ancestor-quiz/answers`. Une migration de base (`password_resets`).
### Retiré
- `/me/deletion/cancel` du contrat, jamais servie : la connexion rétablit le compte.

## [0.6.0] — 2026-12-25 · sprint 4, noyau « La pièce a une vie » (D-049 à D-053)

### Ajouté
- **Nouvelles de ta pièce** : une alerte quand une pièce que tu as introduite passe à un autre styliste. Une seule ligne par pièce, à jour jusqu'à sa lecture. Réglage pour la couper dans Profil → Réglages.
- **La vie d'une pièce** : page avec l'origine, tous les porteurs, les bifurcations et le bouton PRENDRE LE RELAIS, qui ouvre le studio avec la pièce déjà gardée. On y arrive en touchant la pièce HÉRITÉE dans le fil ou dans une fiche de l'arbre, depuis l'arbre et depuis une alerte.
- **Le Drop en relais** : PARTIR DE LA RACINE ou PRENDRE LE RELAIS (trois bouts de chaîne au plus), chaîne la plus longue et nombre de stylistes, carte « Hier » avec le replay et ta place. Aucun rang individuel.
- API 0.4.0 : `GET /pieces/{id}`, `GET /pieces/{id}/heirs/{outfitId}`, `GET /daily-drops/{id}/relays`, `GET/PATCH /me/settings`. Aucune migration de base.
### Changé
- Le passeport et le replay de l'arbre mènent à la page Pièce : ils ne s'arrêtent plus aux générations chargées. Les commandes du replay restent visibles sur un petit écran.
- Le Drop est relu à chaque ouverture (B-059).

## [0.5.1] — 2026-12-24 · reprise du sprint 3

Détail et preuves : `docs/AUDIT_SPRINT3.md`.
### Corrigé
- API : mutations simultanées, vie privée des photos importées, comptes privés, jeton expiré, blocage, notifications regroupées, comptes suspendus, entrées invalides en 400.
- App : reprise de la mutation après inscription, données d'un ancien compte, mode hors ligne au démarrage, légende du studio, gestes sur une pièce tournée, brouillons, retour Android, TalkBack, débordements sur petit écran, feuille de réactions.
- Petit écran : champs hors écran signalés, cœur du fil entier, ligne SURVIVOR sur une ligne. Message de suppression affiché. Application en portrait (D-048).
- Catalogue : 95 images corrigées, logos retirés, noms et couleurs vérifiés.
### Ajouté
- Supprimer sa tenue, écrans Collections et Comptes bloqués, synthèse des réactions, recherche par plusieurs mots avec filtres couleur et univers, idempotence et limites de débit, gain d'XP affiché à la publication, réglages du profil.
- CI : APK release réellement démarré, tournée de tous les écrans en deux formats sur l'émulateur, contrôle du catalogue.
### Changé
- Fil plein écran, vêtements à l'échelle avec contour et ombre, studio qui indique la pièce manquante. Le réglage « compte privé », les comptes bloqués et la déconnexion sont dans Profil → Réglages.

## Sprint 3 · Catalogue et recherche

- Ajout de 121 photos CC0 pour atteindre 200 pièces. Pagination par curseur pour les clients de l’API.
- Recherche locale par nom ou catégorie, avec ou sans accents. Le dressing privé et le catalogue restent séparés.
- Le test Android recherche un pull, le sélectionne et vérifie sa présence dans la tenue publiée.

## [0.5.0-alpha.2] — 2026-12-21 · sprint 3, lot 4

- Le fil préserve le cadrage 9:16 et personnalise les suggestions avec les abonnements et l’ADN de style.
- Le studio ADN propose une comparaison, un passeport, un replay SURVIVOR et un poster PNG vertical. L’arbre charge la suite par curseur.
- Le serveur gère le Daily Drop, ses archives, les XP, une mission quotidienne et trois badges.
- Le catalogue passe à 79 pièces. Les licences des trois photos Commons sont rectifiées au réensemencement.
- Deux migrations Prisma et un nouveau seed sont nécessaires. Le guide de test Wi-Fi distingue les deux APK.

## [0.5.0-alpha] — 2026-12-21 · sprint 3 « Social & création » (première livraison)
### Ajouté
- API : abonnements (comptes privés avec demandes), likes, favoris, collections privées par défaut, réactions prédéfinies (1 à 3 tags, synthèse anonyme), profils publics avec ADN de style calculé, notifications internes persistantes (non-lus, regroupement, lien vers la lignée), blocage bilatéral, signalement sans doublon, dressing privé avec import de photo (EXIF et GPS retirés, WebP), brouillons du Fit Builder, fil « abonnements ». 14 nouveaux tests d'intégration (33 au total).
- App : rail J'AIME / GARDER / ADN / PLUS / MUTATE, onglets POUR TOI / ABONNEMENTS, écran ALERTES avec badge de non-lus, profils des autres stylistes (suivre, signaler, bloquer), favoris, compte privé et demandes d'abonnement, dressing privé (import galerie/caméra, recadrage dans l'app), Fit Builder libre (déplacement, rotation, taille, calques, verrou, annuler/rétablir, modèles, cadrage, brouillons, duplication, export PNG 1080×1920) avec alternatives en boutons et TalkBack.
- Test de bout en bout `integration_test/social_flow_test.dart` (Luca → Enzo → Yuki, vraie API et vraie base), Docker (`docker-compose.yml`) et `docs/TEST_DEUX_TELEPHONES.md`.
### Corrigé
- B-019 (HTTP en clair seulement en debug ou APK réseau local), B-020, B-022, B-026, B-027, B-028, B-029 à B-031.

## [0.4.0-alpha] — 2026-12-20 · vague 3, sprints 1 et 2
### Ajouté
- `apps/api` : API NestJS 12 + Fastify + Prisma 7.10.1 sur PostgreSQL ; migration initiale = schéma de l'agent 09 + `integrity.sql` (triggers D-002, arbre, immuabilité) ; comptes (inscription avec contrôle d'âge, connexion, refresh à rotation, `/me`), catalogue (51 pièces), publication de tenues, mutations, Fashion DNA, fils paginés ; erreurs RFC 9457 avec traduction des codes `MU0xx` ; seed du catalogue et des données de démonstration `is_demo` ; 14 tests d'intégration sur vraie base.
- `apps/mobile` : app Flutter Android (bienvenue, inscription, connexion, fil, Fit Builder, mutation, arbre zoomable, profil) au design AFTERHOURS LAB ; réglage de l'adresse du serveur dans l'app ; 5 tests unitaires et un test de bout en bout `integration_test`.
- `.github/workflows/ci.yml` : API sur PostgreSQL, analyse + tests + APK Flutter, parcours de bout en bout sur émulateur Android (premier passage sur la PR #2).
### Corrigé (revue indépendante)
- Double comptage des pièces, rotation non atomique du refresh token, comptes suspendus qui pouvaient rafraîchir, rafraîchissements concurrents côté app, `isMinor` faux jusqu'à un mois, erreurs 500 (id invalide, inscriptions simultanées, dossiers sous `/static`), dates de naissance impossibles, temps de réponse révélant les e-mails, fil fermé aux invités (D-022).

## [Unreleased] — 2026-12-20
### Ajouté
- Outillage Claude Code : skills Superpowers 7.1.0 et Graphify dans `.claude/skills/`, skills `playwright-e2e`, `context7-docs`, `codex-review`, agents `independent-reviewer` et `ui-quality-reviewer`, `.mcp.json` (Playwright, Context7), hook SessionStart et scripts `scripts/claude/` (installation, diagnostic). Voir `docs/TOOLING.md`.

## [0.3.0-prototype] — 2026-12-19 (soir)
### Modifié
- Vêtements posés à leur taille réelle en cm et composés en flat lay (haut, bas sous l'ourlet, paire de chaussures, accessoires) ; la tenue remplit la scène (unités de conteneur).
- Composition « portrait » (chaussures sous l'ourlet) pour les cartes hautes de Battle et Swipe Duel.
- Grain du fond divisé par 4,5, sol plus sombre et plus uni.
- 37 icônes redessinées (versions pleines pour l'onglet actif) ; textes secondaires agrandis (mono 12/11, petit 14).
- Battle en plein écran : entrée animée, VS, compte à rebours, vote par glissé vers le haut, appui long, tap ou bouton, tendance en direct, révélation en volet, série de victoires, revanche, Battle en direct simulée ; Swipe Duel sur la même mise en scène.
### Ajouté
- 11 photos réelles de plus (46/51), crédits et licences dans assets/photos/CREDITS.md.
### Corrigé
- Baskets coupées dans l'aperçu de mutation et ailleurs.

## [0.2.0-prototype] — 2026-12-19
### Ajouté
- Prototype haute fidélité multi-écrans AFTERHOURS LAB (70 % Afterhours, 30 % Specimen) : onboarding, feed, mutation, Fit Builder, Explore, fiche pièce, arbre généalogique, passeport de pièce, Devine l'ancêtre, Arena, Battle 1 vs 1, Swipe Duel, profil.
- 35 photos réelles de vêtements détourées (Clothing dataset, CC0 1.0), crédits dans assets/photos/CREDITS.md.
- Critique UX indépendante (docs/UX_CRITIQUE.md) et corrections des défauts bloquants.
### Archivé
- Prototype D (fusion A×C), remplacé par la demande A+B.

## [0.1.0-conception] — 2026-12-18
### Ajouté
- Documents de conception : PRODUCT, GAME_DESIGN, BRANDING, BUSINESS, UX_UI, ARCHITECTURE, DATABASE, RECOMMENDATION, CONCEPT (synthèse).
- Contrat OpenAPI 3.1 du MVP (`docs/api/openapi.yaml`, lint Redocly 0 erreur).
- Schéma Prisma + `integrity.sql` (triggers de la règle de mutation), testés sur PostgreSQL 16.
- Trois prototypes interactifs de l'écran d'accueil : A Afterhours, B Specimen, C Toner.
- Fichiers de suivi : CLAUDE, AGENTS, ROADMAP, PROGRESS, DECISIONS (24 arbitrages), BUGS.
