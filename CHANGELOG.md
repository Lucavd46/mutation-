# CHANGELOG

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
