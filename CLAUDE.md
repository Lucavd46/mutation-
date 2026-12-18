# MUTATION — instructions pour les agents

Réseau social gamifié streetwear (« Create. Mutate. Influence. »). Monorepo : `apps/mobile` (Flutter), `apps/api` (NestJS + Prisma/PostgreSQL + Redis), `docs/`, `prototypes/`.

## Phase actuelle
Phase 1 (conception) terminée le 18/12/2026. **Le développement complet ne commence qu'après le choix de la direction artistique par luca** (D-013) et la validation de la synthèse `docs/CONCEPT.md`.

## Règles
- Lire `DECISIONS.md` avant toute chose : ses entrées font foi sur les documents de `docs/`.
- Chaque agent n'écrit que dans son périmètre (`AGENTS.md`, et `docs/ARCHITECTURE.md` §12.2). Aucun agent n'écrase le travail d'un autre.
- Contrats partagés (`docs/api/openapi.yaml`, `apps/api/prisma/schema.prisma`, design tokens) : modification seulement avec l'accord de l'Architecte (05) + entrée dans `DECISIONS.md` + information des agents concernés.
- Ne jamais prétendre qu'une fonctionnalité marche sans l'avoir exécutée. Pourcentages d'avancement = tâches terminées ET vérifiées.
- Aucun visuel ni logo de marque réelle (D-005). Données de démonstration toujours marquées `is_demo` / « Données de démonstration ».
- Rien n'est publié sur un service externe sans l'accord de luca.
- Après chaque étape importante : tests, puis mise à jour de `PROGRESS.md`, `CHANGELOG.md`, `BUGS.md`.
- Prisma épinglé en 7.10.x. Pas de BRIA RMBG-2.0 (licence non commerciale).
