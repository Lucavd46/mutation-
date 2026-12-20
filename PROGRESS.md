# PROGRESS — état réel au 18/12/2026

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
