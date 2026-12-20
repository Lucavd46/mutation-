---
name: playwright-e2e
description: Tester dans un vrai navigateur les prototypes web (prototypes/**) ou toute page servie en local, prendre des captures et lire la console. À utiliser avant d'affirmer qu'un écran fonctionne.
---

# Tests web avec Playwright (MUTATION)

Règle du dépôt : ne jamais prétendre qu'un écran marche sans l'avoir exécuté.

## Choisir l'outil
1. **Outils MCP `playwright`** (`browser_navigate`, `browser_snapshot`, `browser_click`, `browser_take_screenshot`…) s'ils sont chargés : session cloud simple (`.mcp.json`) ou plugin `playwright` activé sur claude.ai.
2. **Sinon, la bibliothèque Playwright** préinstallée dans le conteneur cloud (`require('playwright')`, Chromium dans `/opt/pw-browsers/chromium`).

## Servir les fichiers
```bash
npx -y http-server prototypes -p 8765 -s &   # puis http://127.0.0.1:8765/<dossier>/index.html
```
Arrêter ce serveur à la fin (par son PID).

## Script minimal (repli bibliothèque)
```js
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch();               // aucune option nécessaire en cloud
  const p = await b.newPage({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2 });
  const errors = []; p.on('pageerror', e => errors.push(e.message));
  p.on('console', m => m.type() === 'error' && errors.push(m.text()));
  await p.goto('http://127.0.0.1:8765/b-specimen/index.html');
  await p.screenshot({ path: '/tmp/shot.png', fullPage: true });
  console.log({ title: await p.title(), errors });
  await b.close();
})();
```
Lancer depuis un dossier hors du dépôt (`node /tmp/x.js`). Lancer les suites `@playwright/test` avec `--trace off`.

## Rendre compte
Pour chaque parcours : URL, actions, résultat observé, erreurs console, chemin de la capture. Les erreurs console préexistantes vont dans `BUGS.md`, pas dans un correctif non demandé.
