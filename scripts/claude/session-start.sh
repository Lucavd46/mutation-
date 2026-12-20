#!/usr/bin/env bash
# Hook SessionStart : installe les outils en session cloud puis met à jour le
# graphe Graphify. Sur un poste local, ne fait rien (CLAUDE_CODE_REMOTE != true).
# Note : les threads d'un « projet » Claude n'exécutent pas les hooks ; c'est le
# script d'initialisation de l'environnement qui prend le relais (docs/TOOLING.md).
set -u
[ "${CLAUDE_CODE_REMOTE:-}" = "true" ] || exit 0
cd "${CLAUDE_PROJECT_DIR:-$(dirname "$0")/../..}" || exit 0
bash scripts/claude/setup-tools.sh >&2
export PATH="$HOME/.local/bin:$PATH"
graphify update . >/dev/null 2>&1 && echo "[session-start] graphe graphify-out/ à jour" >&2
exit 0
