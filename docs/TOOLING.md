# TOOLING — outils de développement de Claude Code

Mis en place le 20/12/2026 à la demande de luca, sans la commande `/plugin`. Aucune fonctionnalité de l'application (`apps/**`, `prototypes/**`, `docs/api/**`, schéma Prisma) n'a été modifiée.

## 1. État réel (testé le 20/12/2026 dans un conteneur Claude Code Cloud)

Rejouer à tout moment : `bash scripts/claude/check-tools.sh`.

| Outil | État | Ce qui a été exécuté | Ce qui manque |
|---|---|---|---|
| Superpowers 7.1.0 | **Fonctionnel** | 15 skills copiés depuis `obra/superpowers` (MIT, commit `522986d`) dans `.claude/skills/`, préfixe `superpowers:` retiré des renvois | Le hook SessionStart du plugin (injection auto de `using-superpowers`) est remplacé par une consigne dans `CLAUDE.md` |
| Graphify 0.9.131 | **Fonctionnel** (code et Markdown) | CLI installée (`uv tool install "graphifyy[sql]"`), `graphify update .` construit le graphe en ~2 s (423 nœuds), `query`, `explain`, `god-nodes` testés | Le passage « sémantique » (PDF, images) dépend du modèle ou d'une clé API ; non testé. Hooks PreToolUse de Graphify volontairement non installés (ils bloqueraient Read/Grep si la CLI manque, p. ex. sur le PC Windows) |
| Context7 | **Partiel** | Le serveur MCP `@upstash/context7-mcp@4.9.15` démarre et expose `resolve-library-id` et `query-docs` | Tout appel échoue : `context7.com` / `mcp.context7.com` sont refusés par le réseau de l'environnement (HTTP 403 du proxy) |
| Frontend Design | **Fonctionnel** | Skill `frontend-design` déjà activée sur le compte claude.ai (plugin Anthropic), chargée dans cette session | Non versionnée dans le dépôt (elle vient du compte) |
| Codex 0.179.0 | **Partiel** (installé, inutilisable) | CLI installée ; `codex exec` répond « Not logged in » ; `api.openai.com`, `chatgpt.com` refusés par le réseau | Hôtes OpenAI à autoriser + clé `CODEX_API_KEY` (abonnement ChatGPT ou clé API OpenAI). Le plugin `openai/codex-plugin-cc` n'est pas dans le répertoire de plugins claude.ai |
| Playwright | **Fonctionnel** | `@playwright/mcp@0.0.88` lancé avec le Chromium préinstallé (`--no-sandbox` obligatoire), navigation réelle sur `prototypes/b-specimen` ; bibliothèque `playwright` 1.63 aussi disponible | — |

## 2. Où chaque outil est branché

| Mécanisme | Fichier | Chargé dans |
|---|---|---|
| Skills | `.claude/skills/*` (Superpowers, graphify, `playwright-e2e`, `context7-docs`, `codex-review`) | Toutes les sessions (cloud, threads de projet, local) |
| Agents personnalisés | `.claude/agents/independent-reviewer.md`, `ui-quality-reviewer.md` | Toutes les sessions |
| Consignes | `CLAUDE.md` § Outils de développement | Toutes les sessions |
| Serveurs MCP | `.mcp.json` (`playwright`, `context7`) | Sessions cloud à **un seul dépôt** hors projet. **Pas** dans les threads d'un projet Claude (voir §3) |
| Hook SessionStart | `.claude/settings.json` → `scripts/claude/session-start.sh` | Sessions cloud hors projet (installe les CLI, reconstruit le graphe). Ne fait rien en local. **Pas** exécuté dans les threads de projet |
| Script d'initialisation | `scripts/claude/setup-tools.sh` (versions épinglées, idempotent) | À coller dans le script d'initialisation de l'environnement cloud (§3) |

## 3. Persistance entre les sessions

- **Skills, agents, CLAUDE.md, .mcp.json, hook** : versionnés dans git, donc présents à chaque clone.
- **CLI (graphify, codex) et cache des MCP** : un conteneur cloud repart de zéro ; le script d'initialisation de l'environnement les installe et l'environnement est mis en cache (instantané du disque, ~2 jours). Dans les threads de projet, c'est le **seul** moyen, car ils n'exécutent ni hooks ni `.mcp.json`.
- **Plugins et connecteurs claude.ai** : liés au compte, ils suivent toutes les sessions cloud. C'est la voie pour avoir les outils MCP dans les threads de projet :
  - plugin `playwright` (Microsoft) et plugin `context7` (Upstash) sur claude.ai/customize/plugins, ou le connecteur Context7 sur claude.ai/customize/connectors ;
  - ne **pas** activer aussi le plugin Superpowers : les mêmes skills sont déjà dans le dépôt (doublons).
- **Graphe Graphify** : non versionné (`graphify-out/` dans `.gitignore`) ; il se reconstruit en 2 s avec `graphify update .`.

## 4. Actions restantes pour luca

1. Environnement cloud : accepter la carte proposée (script d'initialisation + hôtes `context7.com`, `mcp.context7.com`, `api.openai.com`, `chatgpt.com`), puis la choisir dans Paramètres du projet > Environnement.
2. Codex : enregistrer la clé OpenAI comme secret réseau de l'environnement pour `api.openai.com` (jamais dans le dépôt).
3. Facultatif : activer les plugins `playwright` et `context7` sur claude.ai pour les threads de projet.
4. Relancer `bash scripts/claude/check-tools.sh` dans une nouvelle session pour confirmer.
