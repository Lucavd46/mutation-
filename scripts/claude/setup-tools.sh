#!/usr/bin/env bash
# Installe les outils de dev de Claude Code (idempotent, non interactif).
# Utilisé par : le hook SessionStart (.claude/settings.json) et le script
# d'initialisation de l'environnement cloud (voir docs/TOOLING.md).
# N'installe rien dans l'application (apps/**) : uniquement des outils globaux.
set -u

GRAPHIFY_VERSION="0.9.131"
CODEX_VERSION="0.179.0"
PLAYWRIGHT_MCP_VERSION="0.0.88"
CONTEXT7_MCP_VERSION="4.9.15"

log() { printf '[setup-tools] %s\n' "$*"; }
export PATH="$HOME/.local/bin:$PATH"

# 1. Graphify (CLI Python, extraction AST locale, sans LLM)
if graphify --version 2>/dev/null | grep -q "$GRAPHIFY_VERSION"; then
  log "graphify $GRAPHIFY_VERSION déjà installé"
elif command -v uv >/dev/null 2>&1; then
  uv tool install --force "graphifyy[sql]==$GRAPHIFY_VERSION" >/dev/null 2>&1 \
    && log "graphify $GRAPHIFY_VERSION installé (uv)" || log "ÉCHEC installation graphify"
else
  pip install --quiet "graphifyy[sql]==$GRAPHIFY_VERSION" \
    && log "graphify $GRAPHIFY_VERSION installé (pip)" || log "ÉCHEC installation graphify"
fi

# 2. Codex CLI (OpenAI) — l'installation marche, l'usage exige réseau + clé
if codex --version 2>/dev/null | grep -q "$CODEX_VERSION"; then
  log "codex $CODEX_VERSION déjà installé"
else
  npm install -g --silent "@openai/codex@$CODEX_VERSION" >/dev/null 2>&1 \
    && log "codex $CODEX_VERSION installé" || log "ÉCHEC installation codex"
fi

# 3. Serveurs MCP npm mis en cache (démarrage rapide de .mcp.json)
npm cache add "@playwright/mcp@$PLAYWRIGHT_MCP_VERSION" "@upstash/context7-mcp@$CONTEXT7_MCP_VERSION" \
  >/dev/null 2>&1 && log "paquets MCP en cache" || log "ÉCHEC cache paquets MCP"

exit 0
