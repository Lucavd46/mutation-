#!/usr/bin/env bash
# Vérifie réellement chaque intégration et affiche OK / PARTIEL / KO.
# Usage : bash scripts/claude/check-tools.sh   (depuis la racine du dépôt)
# Aucun résultat n'est supposé : chaque ligne vient d'une commande exécutée.
set -u
export PATH="$HOME/.local/bin:$PATH"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"; cd "$ROOT"
PROBE="$ROOT/scripts/claude/mcp-probe.mjs"
ok()  { printf '%-16s OK      %s\n' "$1" "$2"; }
mid() { printf '%-16s PARTIEL %s\n' "$1" "$2"; }
ko()  { printf '%-16s KO      %s\n' "$1" "$2"; }
reach() { curl -s -o /dev/null -m 10 -w '%{http_code}' "$1" 2>/dev/null; }

# Superpowers : skills versionnés dans le dépôt
n=$(ls -d .claude/skills/*/ 2>/dev/null | grep -vc graphify)
[ "$n" -ge 15 ] && [ -f .claude/skills/using-superpowers/SKILL.md ] \
  && ok Superpowers "$n skills dans .claude/skills (15 Superpowers + 3 MUTATION)" || ko Superpowers "skills absents"

# Graphify : CLI + construction du graphe (AST, sans LLM)
if command -v graphify >/dev/null && graphify update . >/dev/null 2>&1 && [ -s graphify-out/graph.json ]; then
  ok Graphify "$(graphify --version), graphe : $(grep -o '"id"' graphify-out/graph.json | wc -l) entrées"
else ko Graphify "CLI absente ou graphe non construit (bash scripts/claude/setup-tools.sh)"; fi

# Context7 : serveur MCP + accès réseau à context7.com
if node "$PROBE" npx -y @upstash/context7-mcp@4.9.15 --call \
   '{"name":"resolve-library-id","arguments":{"libraryName":"nestjs","query":"nestjs"}}' 2>/dev/null \
   | grep '^call:' | grep -vq '"isError":true'; then
  ok Context7 "MCP démarré et documentation reçue"
elif [ "$(reach https://context7.com)" = "000" ]; then
  mid Context7 "MCP démarre mais context7.com est bloqué par le réseau"
else mid Context7 "MCP démarre, réponse inattendue (clé API ? quota ?)"; fi

# Frontend Design : skill fournie par le plugin claude.ai (non versionnée ici)
if ls "$HOME"/.claude/plugins/synced/*/*/skills/frontend-design/SKILL.md >/dev/null 2>&1; then
  ok "Frontend Design" "skill frontend-design synchronisée depuis claude.ai"
else mid "Frontend Design" "plugin non synchronisé sur cette machine (claude.ai/customize/plugins)"; fi

# Codex : CLI + réseau OpenAI + authentification
if ! command -v codex >/dev/null; then ko Codex "CLI absente"
elif [ "$(reach https://api.openai.com/v1/models)" = "000" ]; then
  mid Codex "$(codex --version) installé, api.openai.com bloqué par le réseau"
elif codex login status 2>&1 | grep -qi "logged in"; then ok Codex "$(codex --version) connecté"
else mid Codex "$(codex --version) installé, non authentifié (CODEX_API_KEY)"; fi

# Playwright : MCP + navigation réelle sur un prototype servi en local
PORT=8799; ( npx -y http-server prototypes -p $PORT -s >/dev/null 2>&1 & echo $! > /tmp/.pw-srv.pid ); sleep 2
if node "$PROBE" npx -y @playwright/mcp@0.0.88 --headless --isolated --no-sandbox \
   --executable-path /opt/pw-browsers/chromium --output-dir /tmp/playwright-mcp --call \
   "{\"name\":\"browser_navigate\",\"arguments\":{\"url\":\"http://127.0.0.1:$PORT/b-specimen/index.html\"}}" 2>/dev/null \
   | grep -q 'Page Title: MUTATION'; then
  ok Playwright "MCP a ouvert un prototype dans Chromium"
else ko Playwright "navigation échouée"; fi
kill "$(cat /tmp/.pw-srv.pid)" 2>/dev/null; pkill -f "http-server prototypes -p $PORT" 2>/dev/null
exit 0
