# MUTATION — instructions pour les agents

Réseau social gamifié streetwear (« Create. Mutate. Influence. »). Monorepo : `apps/mobile` (Flutter), `apps/api` (NestJS + Prisma/PostgreSQL + Redis), `docs/`, `prototypes/`.

## Phase actuelle
Application développée et testée, préparation de la bêta privée. État et prochaines étapes : `NEXT_SESSION.md`. Direction artistique choisie : D-072 (remplace D-025). Aucune fusion, aucun déploiement et aucune nouvelle fonctionnalité majeure sans l'accord de luca.

## Règles
- Lire `DECISIONS.md` avant toute chose : ses entrées font foi sur les documents de `docs/`.
- Chaque agent n'écrit que dans son périmètre (`AGENTS.md`, et `docs/ARCHITECTURE.md` §12.2). Aucun agent n'écrase le travail d'un autre.
- Contrats partagés (`docs/api/openapi.yaml`, `apps/api/prisma/schema.prisma`, design tokens) : modification seulement avec l'accord de l'Architecte (05) + entrée dans `DECISIONS.md` + information des agents concernés.
- Ne jamais prétendre qu'une fonctionnalité marche sans l'avoir exécutée. Pourcentages d'avancement = tâches terminées ET vérifiées.
- Aucun visuel ni logo de marque réelle (D-005). Données de démonstration toujours marquées `is_demo` / « Données de démonstration ».
- Rien n'est publié sur un service externe sans l'accord de luca.
- Après chaque étape importante : tests, puis mise à jour de `PROGRESS.md`, `CHANGELOG.md`, `BUGS.md`.
- Prisma épinglé en 7.10.x. Pas de BRIA RMBG-2.0 (licence non commerciale).

## Outils de développement (détail et état réel : `docs/TOOLING.md`)
- **Superpowers** (skills dans `.claude/skills/`) : avant une tâche de dev, lire `using-superpowers` ; `brainstorming` → `writing-plans` → `executing-plans`/`subagent-driven-development`, avec `test-driven-development`, `systematic-debugging` et `verification-before-completion`. Les règles de ce fichier priment sur les skills.
- **Graphify** : si `graphify-out/graph.json` existe (sinon `graphify update .`, AST local, sans LLM), interroger le graphe avant de fouiller les fichiers : `graphify query "…"`, `graphify explain "…"`, `graphify section "…"`, `graphify def|callers|outline …`. Après modification de code : `graphify update .`. `graphify-out/` n'est pas versionné.
- **Documentation technique** : skill `context7-docs` (Context7, sinon doc officielle à la version exacte de D-016).
- **Qualité d'interface** : skill `frontend-design` (plugin claude.ai) + agent `ui-quality-reviewer`.
- **Revue indépendante** : skill `codex-review` + agent `independent-reviewer` (Codex si disponible, sinon revue Claude à froid, jamais présentée comme Codex).
- **Tests web** : skill `playwright-e2e` (MCP `playwright` ou bibliothèque préinstallée).
- Diagnostic des intégrations : `bash scripts/claude/check-tools.sh`.
