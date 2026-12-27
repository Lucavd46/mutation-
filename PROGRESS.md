# PROGRESS — 27/12/2026

## Corrections de l'audit du 27/12 (D-076)

Audit de la refonte par six agents, puis six défauts corrigés à la demande de luca : B-096 à B-101. Chaque défaut a un test qui échouait avant la correction (`studio_safety_test.dart`, `changes_test.dart`, `account-safety.e2e.spec.ts`). Résultat : 273 tests Flutter, `flutter analyze` sans remarque ; 174 tests API, 2 simulations ignorées par défaut, sur PostgreSQL 16 et base neuve. Pas encore vérifié sur Android ni sur un vrai téléphone.

Relevés par l'audit, **non traités** : mention « Démo » absente de l'arbre et de la page Pièce, coupée sur certains profils ; fil ralenti pendant un pic de mutations sur une même lignée ; aucune limite générale de requêtes ni quota de photos par compte ; catalogue limité à 200 pièces dans l'application, soit exactement son contenu actuel ; export des données personnelles au contrat mais pas développé.

## Refonte visuelle B + C · toujours en 0.9.0-beta.1, locale

| Demande de luca | Preuve |
|---|---|
| Thème central clair, sombre, système | `theme_test.dart`, tour de tous les écrans, `appearance_test.dart` |
| Logo M en deux bandes, icône 24 px (D-074, **à valider par luca**) | `docs/brand/`, icône de l'APK |
| Vêtements agrandis sans changer les compositions (D-073) | `flat_lay_frame_test.dart` ; même tenue sur petit Android : +12 % de largeur dans le fil. Grand écran : tenue déjà à la largeur utile, taille à peu près égale |
| Studio sur petit écran | cadre +3 % panneau ouvert, +70 % panneau replié, tenue entière visible |
| 3D interactive : monogramme et sneaker (D-075) | `mesh3d_test.dart`, tournés au doigt sur émulateur |
| Lots 01 à 08 et 18 conservés | tests métier et six parcours réels rejoués |

Android 11, émulateurs sans accélération, construction de profil, 27/12 :

| Essai | Petit 720 × 1280 | Grand 1080 × 2340 |
|---|---|---|
| `screens_tour_test.dart` | réussi | réussi (premier lancement : émulateur sans réseau, relancé) |
| `appearance_test.dart` (sombre, 3D au doigt, durées) | réussi | réussi |
| Récit A → B → A, branche sœur, blocage (`scripts/ci/recit_local.sh`) | joueurs 2 et 3 : réussis | joueur 1 : réussi |

Linux (jamais présenté comme Android) : `app_flow`, `social_flow`, `first_wave`, `resilience`, `discovery_flow` et `beta_flow` réussis, tour des écrans à 130 % de texte sans erreur Flutter.

Durées médianes sur émulateur, dessin d'une image : 3D 98 à 125 ms, accueil qui défile 96 à 112 ms, fil 242 à 358 ms. Elles ne disent rien d'un vrai téléphone, sauf que la 3D n'y coûte pas plus que le défilement.

Tests : 262 Flutter, `flutter analyze` sans remarque. API et contrats inchangés depuis 5a3aba7 : dernier résultat 165 API, 2 simulations ignorées par défaut, 7 migrations. Par rapport à la PR #9 : +31 API, +68 Flutter. Défauts trouvés et corrigés : B-090 à B-094. Non vérifié : vrai téléphone, TalkBack, clavier Samsung, appareil photo, CI GitHub, `confirm_flow_test.dart` sur Android depuis la refonte, antériorité du logo.

## Première vague jouable · version 0.9.0-beta.1

| Lot | Preuve |
|---|---|
| 01 Visibilité | `visibility.e2e.spec.ts` |
| 02 Premier essai guidé | `first_try_test.dart`, parcours réel sous Linux `first_wave_test.dart` |
| 03 Un seul doigt | `one_finger_test.dart` |
| 04 Trois looks | `looks_test.dart` |
| 05 Deux variantes | `variants_test.dart`, `variants.e2e.spec.ts` |
| 06 Pièce à reprendre | `relays.e2e.spec.ts`, `relays_test.dart`, `docs/SIMULATION_RELAIS.md` (simulation) |
| 07 Depuis ta dernière visite | `changes.e2e.spec.ts`, `changes_test.dart` |
| 08 Rapport privé | `report.e2e.spec.ts`, chiffres attendus à la main dans `docs/MESURES.md` |

| 18 Vérification Android | deux émulateurs Android 11 sans accélération : `scripts/ci/recit_local.sh`, `first_wave_test.dart`, `confirm_flow_test.dart`, `resilience_test.dart`, `screens_tour_test.dart`, `discovery_flow_test.dart`, `beta_flow_test.dart` |

Tests : 165 API (2 simulations ignorées par défaut), 250 Flutter, `flutter analyze` sans remarque. Aucune migration ajoutée (7). Non vérifié : vrai téléphone, CI GitHub (branche non poussée), envoi par Brevo, vrais utilisateurs. Les durées mesurées par un essai automatique ne disent rien de la compréhension d'un débutant.

## Audit et stabilisation avant la bêta privée · version 0.8.0-beta.1

| Demande | Preuve |
|---|---|
| Contours visibles (B-064) | cause trouvée, test qui échoue sans la correction, captures d'émulateur relues |
| Défauts sociaux et de sécurité de l'audit | `beta.e2e.spec.ts`, `concurrency.e2e.spec.ts` |
| Confirmation de l'e-mail | `signup-confirmation.e2e.spec.ts`, `confirm_email_test.dart`, `scripts/ci/signup_compose.sh`. Éteinte. **Pas de parcours Android de l'écran du code** |
| Studio au doigt | `builder_gesture_test.dart` sur quatre tailles d'écran ; `beta_flow_test.dart` |
| Sauvegarde et restauration | essayées sur PostgreSQL, panne au milieu comprise ; mode Docker simulé seulement |

Tests : 134 API, 194 Flutter. Résultats Android dans la PR. Non vérifié : vrai téléphone, envoi par Brevo, HTTPS, vrais utilisateurs.

## E-mails et deux joueurs · version 0.7.1

| Demande | Preuve |
|---|---|
| Mailpit dans Docker Compose | pile démarrée, message reçu et code utilisé : `scripts/ci/mail_compose.sh`, aussi en CI |
| Mot de passe oublié en entier | `discovery_flow_test.dart` : demande, message lu dans Mailpit, code faux, code remplacé, bon code, ancien mot de passe refusé |
| Expiration et usage unique | `account.e2e.spec.ts` : 15 minutes, une seconde après l'échéance, second usage, usages simultanés, code d'un autre compte |
| Aucun compte révélé | idem : réponses identiques, écarts de temps médians contrôlés sur la demande, le code et la connexion. **Pas l'inscription** (B-065) |
| Suppression et restauration | API et parcours réel, avec les trois e-mails |
| Pièces échangées entre deux joueurs | `duo_flow_test.dart` : une application par joueur, même serveur. Résultat sur deux émulateurs dans la PR |

Tests : 96 API, 160 Flutter. Non vérifié : vrai téléphone, envoi par Brevo (clé et domaine attendus).

## Avant la bêta et idées 4 à 7 · version 0.7.0

| Demande | Preuve |
|---|---|
| Suppression : invisible tout de suite, rétablie avant 30 jours, effacée après, photos importées retirées partout | `account.e2e.spec.ts`, parcours réel |
| Mot de passe oublié : même réponse pour un e-mail inconnu, 5 essais, code à usage unique, appareils déconnectés | idem |
| Fil qui suit la pièce : la tenue affichée est celle sur laquelle on agit | `piece_test.dart`, parcours réel |
| En attente de relais : une carte pour dix au plus, jamais une tenue privée, bloquée, fermée, ni deux fois le même auteur | `discovery.e2e.spec.ts` |
| Code de lignée : tout code affiché s'ouvre, un code inaccessible ne dit rien de plus qu'un code inconnu | idem |
| Affiche sans aucun pseudo | `discovery_test.dart` et capture |
| Devine l'ancêtre : une seule bonne réponse, rien dans la réponse ne la trahit | `discovery.e2e.spec.ts` |
| Temps de réponse (p95) sur 12 411 tenues | fil 39 ms, question du jeu 52 ms, code 1 ms (PostgreSQL 16, machine de développement) |
| Taux de mutation à 72 h, exports d'affiches, bonnes réponses au jeu | **non mesurable avant le test privé** ; affiches et parties ne sont pas enregistrées |

Tests : 92 API, 160 Flutter. Parcours réels sous Linux ; résultat sur émulateur Android dans la PR. Non vérifié : vrai téléphone, envoi d'un vrai e-mail (aucun service choisi).

## Sprint 4, noyau 1 à 3 · version 0.6.0

| Critère de validation (`docs/SPRINT4_PROPOSITION.md`) | Preuve |
|---|---|
| G0 → G5 à 6 comptes : une ligne à jour, aucun doublon | `pieces.e2e.spec.ts` |
| Aucune alerte entre comptes bloqués, pseudo masqué, réglage | idem, plus la tournée des écrans |
| 25 générations affichées entières | 26 côté API, 25 côté écran (`piece_test.dart`) |
| Porteur privé, bloqué ou supprimé : place gardée, rien d'autre | API et écran |
| Pièce importée : aucun dressing révélé | API |
| p95 < 300 ms sur 10 000 tenues | page Pièce 55 à 72 ms, héritiers 73 ms, relais 39 ms, Drop 30 ms (PostgreSQL 16, machine de développement, un arbre de 204 générations) |
| Relais en 2 appuis | parcours social réel |
| Deux relais simultanés acceptés, récapitulatif stable et égal au SQL | API |
| ≥ 40 % d'alertes ouvertes en 24 h, ≥ 40 % de relais au Drop | **non mesurable avant le test privé** ; les données sont enregistrées |

Tests : 81 API, 143 Flutter. Parcours social et tournée des écrans verts sous Linux (95 captures par format) ; résultat sur émulateur Android dans la PR. Non vérifié : vrai téléphone.

## Reprise du sprint 3 · version 0.5.1

Audit par 8 agents, corrections et nouveaux tests : `docs/AUDIT_SPRINT3.md`. Sprint 4, noyau 1 à 3 validé (D-049), non commencé : `docs/SPRINT4_PROPOSITION.md`.

| Contrôle | Avant | Maintenant |
|---|---|---|
| Tests API (PostgreSQL réel) | 38 | 66 |
| Tests Flutter | 43 | 122 |
| Contrôles du catalogue | 2, hors CI | 8, en CI |
| Captures sur émulateur Android | 11 | parcours + tournée des écrans en deux formats (résultat dans la PR) |

## Sprint 3 · lot 4

La PR #4 complète la PR #3. Le fil, le studio ADN, le Daily Drop et la progression sont implémentés. La branche `codex/sprint-3-catalogue-200` atteint 200 pièces et ajoute la recherche au studio. Voir `NEXT_SESSION.md` pour la vérification et les limites.

## Historique du 18/12/2026

Phase 1 (conception) : 10 livrables sur 10 terminés et relus par le CTO. Phases 2 à 6 : 0 %, volontairement (attente du choix de DA).

| Agent | Mission | Statut | Avancement réel | Fichiers | Tests effectués | Problèmes | Prochaine action |
|---|---|---|---|---|---|---|---|
| 01 Product | Vision, concurrence, MVP, user stories, roadmap | Terminé | 100 % phase 1 | docs/PRODUCT.md | Sources web citées | Certaines sources concurrentes non neutres | Mettre à jour le MVP selon D-015…D-022 |
| 02 Game Design | Règles, modes, progression, Influence, 20 idées | Terminé | 100 % | docs/GAME_DESIGN.md | — (barèmes à calibrer en bêta) | Vote sur le Drop contredit D-004 (tranché : pas de vote au MVP) | Calibrage en bêta |
| 03 DA | Marque, noms, logo, 3 directions | Terminé | 100 % | docs/BRANDING.md | Recherche de conflits de noms (non juridique) | Contrastes B/C à corriger | Tokens de la direction choisie |
| 04 UX/UI | Écrans, parcours, design system, 3 prototypes | Terminé | 100 % | docs/UX_UI.md, prototypes/*/index.html | `node --check`, captures headless, scénario automatisé sans erreur console | Non testé sur vrai téléphone | Test utilisateur du parcours MUTER |
| 05 Architecte | Architecture, monorepo, contrat API | Terminé | 100 % | docs/ARCHITECTURE.md, docs/api/openapi.yaml | Lint Redocly : 0 erreur, 0 avertissement | MinIO à reconfirmer | Geler le contrat (J0–J2) |
| 09 Database | Schéma, intégrité, cache, seed | Terminé (conception) | 100 % phase 1 | apps/api/prisma/schema.prisma, migrations-notes/integrity.sql, docs/DATABASE.md | prisma validate (7.10.1) OK ; SQL appliqué sur PostgreSQL 16 ; cas valides/invalides/cycles OK ; bench 40 201 tenues | Concurrence, Drop et Battle non testés | Intégrer les 9 demandes de 05 |
| 10 IA | Feed, ADN, Influence, similarité, détourage | Terminé (conception) | 100 % phase 1 | docs/RECOMMENDATION.md | — (conception) | Licence rembg par défaut non commerciale | Port + feed v0 |
| 12 Growth | Modèle éco, viralité, lancement, KPI | Terminé | 100 % | docs/BUSINESS.md | Sources web citées | Taux d'affiliation parfois anciens | Plan des 100 premiers |
| 06, 07, 08 | Développement | Non commencé | 0 % | — | — | — | Après D-013 |
| 11 QA | Tests et sécurité | Non commencé | 0 % | — | — | — | Vague 4 |

Incident : une limite d'usage a coupé 5 agents de la vague 2 vers 09:35 UTC ; ils ont été relancés à 13:15 UTC et ont terminé.

## Mise à jour 19/12/2026 — prototype haute fidélité AFTERHOURS LAB (D-025, D-028)

| Agent | Mission | Statut | Avancement réel | Fichiers | Tests effectués | Problèmes | Prochaine action |
|---|---|---|---|---|---|---|---|
| 04 Front-core | Socle (routeur, store, design system, données) | Terminé | 100 % | prototypes/e-lab/index.html, css/base.css, css/tokens.css, js/core.js, js/data.js | 14 routes sans erreur console | — | — |
| 04 Visuels / Photos | 51 visuels, dont 35 photos réelles CC0 détourées | Terminé | 35/51 en photo | assets/garments, assets/photos, js/photos.js | Planche contact, 0 requête en échec | 16 pièces restent en illustration | Shooting maison de pièces sans logo |
| 04 Écrans (5 agents) | Onboarding, profil, feed, mutation, Fit Builder, Explore, fiche pièce, arbre, passeport, Devine l'ancêtre, Arena, Battle, Swipe Duel | Terminé | 14/14 écrans | js/screens/*, css/* | Parcours rejoués sous Playwright en 412×915 et 1280×900 | Pincement tactile non testé sur vrai téléphone | Validation de luca |
| Critique UX indépendante | Audit | Terminé | 6 P0, 16 P1, 10 P2 relevés | docs/UX_CRITIQUE.md | Captures + mesures | — | — |
| Corrections (4 agents) | P0 et P1 de la critique | Terminé | 6/6 P0 traités (P0-1 en partie : 35/51 photos), P1 traités | voir CHANGELOG | 0 erreur console sur 14 routes | Export vidéo du Replay non fait | — |

## Mise à jour 19/12/2026 (soir) — tour 3 sur les 6 priorités de luca

| Agent | Mission | Statut | Avancement réel | Fichiers | Tests effectués | Problèmes | Prochaine action |
|---|---|---|---|---|---|---|---|
| Rendu | P1 échelle réelle et taille des vêtements, P3 grain, P4 icônes et textes, P6 baskets coupées | Terminé | 4/4 priorités | js/core.js, css/base.css, css/tokens.css, feed, mutate, builder | Tenue à 67–84 % de la hauteur du post (médiane 77 %, avant ~50–57 %) ; 0 pièce coupée (script sur feed, mutation, builder, battle, duel) | Couverture de profil plus petite (format large) | — |
| Photos | P2 remplacer les illustrations restantes | Terminé en partie | 46/51 en photo (+11) | assets/photos, js/photos.js, CREDITS.md | Planche contact relue, boîtes remesurées | 5 pièces sans source fidèle et sans logo | Shooting maison |
| Battle | P5 battles immersives | Terminé | 1/1 | arena.js, battle.js, duel.js, arena.css | Parcours Battle, Battle en direct, revanche, Swipe Duel rejoués ; reduced-motion OK | Non testé sur vrai téléphone | — |
| CTO | Composition « portrait » pour cartes hautes, intégration | Terminé | — | js/core.js, arena.js, profile.css | Silhouette à 72–78 % de la carte Battle (avant ~60 %) ; 0 erreur console sur 14 routes ; `node --check` OK | — | Validation de luca |

## Outillage Claude Code — 20/12/2026
Testé dans un conteneur cloud avec `scripts/claude/check-tools.sh` : Superpowers, Graphify, Frontend Design, Playwright **fonctionnels** ; Context7 et Codex **partiels** (installés, hôtes réseau bloqués ; Codex demande aussi une clé). Détail : `docs/TOOLING.md`. Aucune fonctionnalité de l'application modifiée.

## Mise à jour 20/12/2026 — vague 3, sprints 1 et 2 (développement réel)

Avancement = tâches terminées **et** exécutées. Commandes et résultats exacts dans la PR.

| Agent | Mission | Statut | Avancement réel | Fichiers | Tests effectués | Problèmes | Prochaine action |
|---|---|---|---|---|---|---|---|
| 09 Database | Migration Prisma exécutable | Terminé | 1/1 | apps/api/prisma/migrations/20261220120000_init | `prisma migrate deploy` sur PostgreSQL 16 + pgvector : 17 triggers créés ; 34 tenues de démo (2 lignées profondes, G7 max) acceptées par les triggers | PG 18 seulement en CI | Vérifier le job CI |
| 08 Backend | Auth, catalogue, tenues, mutations, lignée, fil | Terminé (sprint 1-2) | 13 routes | apps/api/src/** | 14/14 tests d'intégration (vraie base) : âge < 15 ans refusé, doublons 409, rotation + réutilisation du refresh, MU012, 1 mutation par parent (409), MU024, accessoire refusé, survie ×2, arbre et statistiques, fil paginé | Écarts au contrat B-016 à B-018, D-032 | Uploads, idempotence, Ajv |
| 06 Flutter | App Android complète du parcours central | Terminé (sprint 1-2) | 8 écrans | apps/mobile/lib/** | `flutter analyze` 0 problème ; 5 tests unitaires ; **parcours réel de bout en bout réussi** (app → API → PostgreSQL : compte, publication, mutation de la tenue d'un autre utilisateur, arbre, profil) sur Linux/Xvfb ; APK release construit (52,8 Mo, arm64 seul 18,5 Mo). Parcours aussi **vert sur émulateur Android** en CI (Keystore réel) | Pas testé sur un vrai téléphone ; B-019, B-020, B-022 | Test de luca sur son téléphone |
| 07 Fit Builder | Sélection de pièces + flat lay + règle en direct | Terminé en partie | sélection, flat lay auto, règles | apps/mobile/lib/features/builder/** | Tests unitaires de la règle D-002 côté client | Pas de déplacement libre ni de brouillon | Sprint 3 |
| 05 Architecte / CI | Pipeline GitHub Actions | Terminé | 3/3 jobs verts sur la PR #2, dont **E2E sur émulateur Android API 34 réussi** (parcours complet en 34 s, run 50621149513) | .github/workflows/ci.yml | Commandes du job API rejouées en local ; job émulateur non exécutable dans le conteneur (pas de KVM) | B-023 | Résultat de la première exécution sur la PR |
| Revue | Relecture indépendante du code | Terminé | 25 constats (0 bloquant, 13 importants, 12 mineurs) | — | Agent `independent-reviewer` (revue Claude à froid, Codex non connecté) | Restent ouverts : arbitrage birth_date (D-030), pagination de l'arbre, cache AVD, validation du canvas | Corrections : compteurs doublés, rotation atomique du refresh, statut du compte au refresh, refresh unique côté app, isMinor, fil ouvert aux invités (D-022), visibilité/masquage, 409 sur inscriptions simultanées, 404 sur id invalide, /static, dates impossibles, temps constant au login ; 19/19 tests API et parcours e2e rejoués verts |

## Mise à jour 21/12/2026 — sprint 3 « Social & création », première livraison

Avancement = tâches terminées **et** exécutées.

| Agent | Mission | Statut | Avancement réel | Fichiers | Tests effectués | Problèmes | Prochaine action |
|---|---|---|---|---|---|---|---|
| 08 Backend | Social, notifications, dressing privé, brouillons, confidentialité | Terminé (lot 1) | 40 routes ajoutées | apps/api/src/social/**, outfits/** | 33/33 tests d'intégration sur PostgreSQL réel (14 nouveaux : parcours Luca → Enzo → Yuki, doublons, blocage, compte privé, dressing inaccessible, canvas invalide, curseur d'arbre) | D-033 à régulariser ; pas de push | Lot 4 (XP, missions, Daily Drop) |
| 07 Fit Builder | Canvas libre, calques, verrou, annuler/rétablir, modèles, brouillons, export PNG | Terminé | 1/1 | apps/mobile/lib/features/builder/** | 19 tests de widgets (écran Galaxy A56, cibles ≥ 48 dp) | Export PNG non testé sur appareil | Retour de luca |
| 06 Flutter | Écrans sociaux, alertes, profils, dressing privé | Terminé (lot 1) | 6 écrans | apps/mobile/lib/features/social/**, wardrobe/** | `flutter analyze` 0 problème ; 27 tests ; **parcours social réel vert sur Linux/Xvfb au format Galaxy A56** ; parcours alpha toujours vert | Pas testé sur vrai téléphone ; galerie/caméra non testées sur appareil | CI émulateur |
| 05 / CI | Cache AVD, 2 parcours sur émulateur, image Docker | Fait, CI en cours | — | .github/workflows/ci.yml, docker-compose.yml | Docker non exécutable dans le conteneur (pas de démon) : vérifié par un job CI | — | Résultat CI |

## Mise à jour 24/12/2026 — reprise du sprint 3 (0.5.1)
Audit, corrections et preuves : `docs/AUDIT_SPRINT3.md`. 66 tests API, 123 tests Flutter, 8 contrôles du catalogue, et sur émulateur Android : APK release, deux parcours, tournée en deux formats, robustesse (190 captures, commit 896e7c7). Non vérifié : vrai téléphone. Sprint 4 : proposition seulement (`docs/SPRINT4_PROPOSITION.md`), noyau 1 à 3 validé par luca le 25/12 (D-049), développement non commencé.
