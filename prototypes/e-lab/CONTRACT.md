# CONTRACT — socle du prototype AFTERHOURS LAB (FRONT-CORE)

Direction : `SPEC.md` (fait foi). Règles produit : `../../DECISIONS.md` (D-002, D-005, D-021, D-022, D-025, D-026).
Ouvrir `index.html` (marche en `file://` et en iframe sandboxé). `M.reset()` dans la console remet le store à zéro.

## 1. Règles de travail (6 agents en parallèle)
- **Chaque agent n'écrit que dans ses fichiers** : `js/screens/<écran>.js` + son `css/<écran>.css` (déjà créés et chargés). Ne jamais modifier `index.html`, `css/tokens.css`, `css/base.css`, `js/core.js`, `js/data.js` : demander à FRONT-CORE (besoin d'un composant, d'une donnée → le signaler dans votre rapport).
- **Agent visuels** : `assets/garments/<id>.svg` + `js/assets.js` (manifeste).
- Répartition des CSS : `onboarding.js`→onboarding.css · `feed.js`→feed.css · `mutate.js`→mutate.css · `builder.js`→builder.css · `explore.js` + `piece.js`→explore.css · `lineage.js` + `guess.js`→lineage.css · `arena.js` + `battle.js` + `duel.js`→arena.css · `profile.js`→profile.css. Si deux agents partagent un CSS, chacun ajoute sa **section délimitée** `/* === <écran> === */` et n'édite que la sienne.
- **Scoper** tout sélecteur : `.scr[data-screen="feed"] …` ou préfixe de classe propre (`.fd-`, `.mu-`, `.fb-`, `.ex-`, `.pc-…` interdit car pris → `.pp-` pour la fiche pièce, `.ln-`, `.gs-`, `.ar-`, `.bt-`, `.du-`, `.pf-`, `.ob-`).
- Scripts classiques uniquement (IIFE, pas de modules ES, pas de `fetch` de fichiers locaux). Pas d'`alert/confirm/prompt`. Ressources externes : Google Fonts uniquement (déjà chargées).
- Aucun logo / nom de marque réelle (D-005). Toute donnée affichée vient de `M.data` (démo). Mention « Données de démonstration » : `M.data.label`, une fois par écran, discrète (`.demo-mark`).
- Couleurs : `--acc` #C3FF00 = MUTATE, pièce héritée, génération active, succès (texte dessus : `--on-acc`). `--cobalt` = branches / liens de lignée / sélection dans l'arbre, **jamais une action**, ≥ 14 px. `--red` = live/chrono Arena/Battle + erreurs uniquement. Angles vifs partout (rayon 0). Pièce héritée = **pointillé vert + ① + texte** (jamais la couleur seule).
- Accessibilité : cibles ≥ 44 px, `:focus-visible` fourni, `aria-label` sur les boutons icône, tout geste a un équivalent bouton/clavier, `M.reducedMotion()` respecté.
- Vérifier : `node --check` sur vos fichiers + page en headless, **zéro erreur console**, sur la route avec et sans params.

## 2. Coquille et routes
Téléphone 412×915 (`.phone`, mis à l'échelle sur desktop : `M.scale`, ≤ 1 ; **diviser les deltas clientX/Y par `M.scale`** dans un drag). Sous 500 px : plein écran.
Couches dans `.phone` : `.statusbar` (32 px, z 50, transparente, par-dessus l'écran) · `.screen-host` (écrans, s'arrête au-dessus de la nav) · `.tabbar` (68 px) · `.sheet-layer` · `.toast-layer` · `.camflash`.
Un écran est une `<section class="scr" data-screen="<route>">` en `position:absolute; inset:0` dans `.screen-host`. Avec `scroll:true` elle reçoit `.is-scroll` (défilement vertical). Contenu standard : `<div class="scr-pad">` (padding haut = barre d'état). Le feed est plein cadre (il gère lui-même `--sb`).

Routes = **hash simple** (`#feed`), jamais `#/x` ni `#k=v`. Paramètres en mémoire uniquement. **Toute route doit s'afficher sans params** (lien de la légende) avec une donnée de démo par défaut.

| Route | Fichier | nav | tabbar | params (défaut) |
|---|---|---|---|---|
| `onboarding` | onboarding.js | null | non | — |
| `feed` | feed.js | feed | oui | — |
| `mutate` | mutate.js | create | non | `{id}` tenue parente (`o_7k2q_g3`) |
| `create` (Fit Builder) | builder.js | create | oui | `{parent, keep}` mode mutation, `{draft}` |
| `explore` | explore.js | explore | oui | `{q, cat, universe}` |
| `piece` | piece.js | explore | oui | `{id}` pièce (`cargo_beige`) |
| `lineage` | lineage.js | feed | oui | `{id}` tenue (`o_7k2q_g3`) ou `{code}` |
| `passport` | lineage.js | explore | oui | `{id}` pièce (`jeans_baggy_raw`) |
| `guess` | guess.js | arena | non | — |
| `arena` | arena.js | arena | oui | — |
| `battle` | battle.js | arena | non | `{id}` (`BT-0412` vote, `BT-0398` terminée) |
| `duel` | duel.js | arena | non | — |
| `profile` | profile.js | profile | oui | — (toi) |
| `user` | profile.js | feed | oui | `{handle}` (`nadia.wav`) |

Démarrage : hash présent → cette route ; sinon `onboarding` tant que `M.state.onboarded` est faux, puis `feed`.

## 3. API `M` (js/core.js)
**Écrans**
- `M.screen(name, { title, nav, tabbar=true, scroll, render(params) → string|HTMLElement, mount(el, params), unmount(el) })`. `render` construit, `mount` branche les écouteurs (sur `el`, pas sur `document` ; sinon les retirer dans `unmount`). Timers / rAF : les arrêter dans `unmount`.
- `M.go(route, params?, {dir:'push'|'back'|'tab'|'up'|'none', replace:bool}?)` · `M.back()` · `M.refresh()` (re-rendu sans transition) · `M.current()` → `{name, params, el, def}` · `M.stack`.
- Délégation HTML (sans JS) : `<button data-go="lineage" data-params='{"id":"o_7k2q_g3"}'>` · `<button data-back>` · onglets `data-nav` gérés par la coquille. Re-tap sur l'onglet actif → remonte en haut + événement `M.on('retap', fn)`.

**Store** (persisté `localStorage['mutation.elab.v1']`, try/catch)
- `M.state` : `onboarded, styles[], likes{}, saves{}, savedPieces{}, follows{}, published[], drafts[], votes{battleId:'a'|'b'}, duel{done,agree,history[]}, guess{best,played}, xp, prefs{haptics,flash}`.
- `M.set(key, val)` ou `M.set({…})` · `M.on(key|'*'|'route'|'retap', fn)` → désabonnement · `M.toggle(mapKey, id)` → bool · `M.has(mapKey, id)` · `M.addXp(n, raison?)` (toast) · `M.reset()`.
- Ne jamais muter un objet de `M.state` en place : copier puis `M.set`.
- **Publier une tenue** (mutate / builder) : objet tenue complet (format §4) avec `id:'u_'+Date.now()`, `author:'toi'`, `demo:true`, `parent`, `code` du parent, `gen = parent.gen+1`, `inherited = M.data.computeInherited(o)`, `items` = ids ou `{p,x,y,w,r,z}`. Vérifier `M.data.validate(o).ok`, puis `M.set('published', M.state.published.concat([o]))`. La tenue est alors vue par `M.data.outfit()`, `lineageNodes()`, `passport()`, `childrenOf()`.

**Utilitaires** : `M.h(v)` échappement HTML (à utiliser pour TOUTE donnée interpolée) · `M.el(html)` · `M.$ / M.$$` · `M.hash(s)` · `M.clamp` · `M.haptic(ms=10)` · `M.flash()` (flash d'appareil photo) · `M.reducedMotion()` · `M.toast(msg, {tone:'acc'|'err', icon, action:{label, run}, ms})` · `M.sheet({title, body, foot, label, onOpen(el), onClose})` → `{el, close}` (focus piégé, Échap, tap voile ; `[data-sheet-close]` ferme) · `M.sheet.close()` · `M.sheet.isOpen()`.
**Format FR** : `M.fmt(2400)` → « 2,4 k » · `M.fmt.int(1284)` → « 1 284 » · `M.fmt.pct(.62)` → « 62 % » · `M.fmt.price(85)` → « 85 € » · `M.fmt.date(iso)` → « 2 nov. 2026 », `(iso,'short')` → « 02.11.26 » · `M.fmt.clock(s)` → « 17:42:00 » · `M.fmt.gen(3)` → « G3 » · `M.fmt.circled(1)` → « ① ».
**Fragments HTML** : `M.icon(name, {fill, size, stroke})` (feed, explore, create, arena, profile, back, close, heart, save, share, dna, mutate, more, check, plus, search, filter, bolt, tree, undo, redo, lock, trash, shuffle, timer, pin, copy, flag, settings, bell, eye, arrowR, arrowL, swap, crown) · `M.regs('photo'?)` croix de repérage aux 4 coins (parent `position:relative`) · `M.inhTag(n, gen, solid?)` → « ① HÉRITÉE · G2 » · `M.avatar(userOrHandle, 'sm'|'lg')` · `M.topbar(title, {right, noBack, clear})` · `M.empty({k,t,p,cta})` · `M.skeleton(lines)`.

**Tenues et pièces**
- `M.renderOutfit(outfit, { mode:'flatlay'|'card'|'thumb', highlightInherited=true, regs=true, full=false, floor, cls })` → HTML. Sol au flash (asphalte / `concrete` / `paper`), point chaud, vignettage, grain, croix de repérage, pièces en flat lay. `flatlay` = remplit son parent (`position:absolute; inset:0`) en laissant la place au rail et à la légende du feed (`full:true` → marges égales de 6 %). `card` = 4:5, `thumb` = 1:1 (sans étiquettes). Pièce héritée : `.pc.is-inh` + tampon. Chaque pièce : `<figure class="pc" data-piece="id" style="left;top;width;--r;--z">` (coordonnées en % de `.fit__stage`).
- `M.layoutOutfit(ids)` → disposition par défaut `[{p,x,y,w,r,z}]` (point de départ du Fit Builder).
- `M.pieceImg(id)` → `<img>` si `M.hasArt(id)`, sinon placeholder (silhouette de la famille + nom). `M.piecePlaceholder(piece)`. Une image manquante est remplacée automatiquement.
- `.piece-tile` : vignette carrée d'une pièce (`<div class="piece-tile"><figure class="pc">…</figure></div>`).

## 4. Données `M.data` (js/data.js) — toutes `demo:true`
- `families` (haut, couche, bas, chaussures = principales ; secondaire) · `categories` (18, `{id,label,family}` ; « chaussures » = D-021) · `universes` (13, `{id,label,code}`).
- `pieces` (51) : `{id, name, cat, family, colors[], hex, universes[], price, fit, season, popularity 0-100, isNew, img, art, demo}`. `piece(id)`, `isMain(id)`, `category(id)`, `universe(id)`.
- `users` (16 stylistes + `daily.drop` officiel + `toi`) : `{handle, name, city, country, level, dna{univers:%}, bio, initials, followers, following, rating, official?, me?}`. `user(handle)`, `me`.
- `outfits` (34) : `{id, code, gen, parent, author, city, country, date, style, items[], caption, likes, saves, children, floor, mode:'lineage'|'original'|'drop'|'battle', inherited, featured?}`. `outfit(id)` (inclut les publiées), `allOutfits()`, `ids(o)`, `computeInherited(o)`, `inheritance(o)` → `{piece, fromGen, originGen, survived}`, `ancestors(id)`, `childrenOf(id)`, `root(id)`.
- Lignées `lineages[code]` = `{code, root, title, totals{mutations, stylists, countries, branches, maxGen}, durable{piece, generations}}` pour **MT-7K2Q** (14 nœuds, vedette `o_7k2q_g3` G3 @nadia.wav, cargo hérité de G2 ; maillot vert = 5 générations), **MT-2B9F** (G0→G7, 10 nœuds ; jean baggy brut 7 générations, Tokyo→Paris), **MT-4TQX**. `lineageNodes(code)`, `transmissionStats(code)` → `[{piece, worn, transmitted, longest}]`, `passport(pieceId)` → `{piece, entries[{outfit, inherited}], cities[], lineages[], generations}`.
- `validate(o)` → `{ok, errors[]}` (D-002/D-021 : 3–6 principales dont ≥ 1 haut **ou couche extérieure**, ≥ 1 bas, ≥ 1 chaussures ; ≤ 4 secondaires ; mutation = exactement 1 principale du parent, gen = parent+1). Toutes les tenues de démo passent.
- `feed` (ids ; `'DROP'` = carte Daily Drop) · `feedFollowing()` · `drop` `{piece:'bomber_orange', endsInSec, participants:1284, outfits[], rule}`.
- `battles` : `BT-0412` (vote, `votes{a,b}`, `endsInSec`) et `BT-0398` (terminée, `winner`, `rating{a,b:{before,after,rd}}`, `upset`). `battle(id)`.
- `duelPairs` (10) `{a, b, crowdA}` · `guess` (5) `{child, options[3], answer, hint, explain}` · `levels`, `levelOf(xp)`, `badges`.

## 5. Composants CSS partagés (css/base.css)
Typo : `.t-hero .t-d1 .t-d2 .t-d3` (Anton) · `.t-h1 .t-h2 .t-body .t-sm` · `.t-2` (gris) `.t-acc` · `.t-ed` (Newsreader italique, parcimonie) · `.t-num`.
Étiquettes mono : `.label` (+ `--sm --tx --acc --cobalt --red --box --solid`), `.live-dot`. Filets : `.rule`, `.rule--v`, `.ruled`, `.boxed`, table `.nomen` (N° | PIÈCE | CATÉG. | ORIGINE, ligne `.is-inh`). Repères : `.regs` (+`--photo`), `.cross`. Héritage : `.inh` (pointillé), `.inh-tag` (+`--solid`).
Boutons : `.btn` + `--primary` (vert, ombre dure) `--secondary` (filet blanc) `--tertiary` (souligné) `--danger` `--block --sm --lg` ; `.ibtn` (44×44, icône). `.topbar` (+`__title`, `--clear`).
Chips : `.chips > .chip[aria-pressed]` (+`--acc`, `.chip__n`). Onglets : `.tabs > .tabs__t[aria-selected]` (+`.tabs--mono`). Progression : `.progress > i` (`style="--v:40%"`, `--red`), `.progress--seg > b.is-on`. Avatar : `.avatar` (+`--sm --lg --acc`). Feuille : via `M.sheet` (`.list-btn` pour les lignes d'action). Toast : via `M.toast`. Vide : `.empty`. Squelette : `.skel`, `.skel--line`. Tracés : `.draw` (strokeDashoffset 400 ms ; régler `--len`). Mise en page : `.row .col .grow .grid2 .grid3 .mt-2/4/6 .demo-mark`.
Tokens (css/tokens.css) : couleurs `--bg --s1 --s2 --s3 --line --line-2 --tx --tx-2 --tx-3 --acc --on-acc --acc-dim --cobalt --cobalt-dim --red --red-dim --warn --photo-cross`, typos `--f-display --f-ui --f-mono --f-ed`, tailles `--t-*`, espacements `--sp-1…--sp-16` (4 pt), `--gutter`, `--tap`, `--mutate` (64), `--sb`, `--nav`, motion `--ease --ease-in --d-1 (120) --d-2 (200) --d-3 (320) --d-draw (400)`, z-index `--z-*`.

## 6. Visuels (agent visuels)
- `assets/garments/<id>.svg` pour chaque id de `M.data.pieces` ; brief visuel dans le champ `art`. Références de style : `hoodie_grey.svg`, `cargo_beige.svg`, `runner_silver.svg` (viewBox 600×600, fond transparent, silhouette centrée qui occupe ~75 % de la largeur, lumière de flash en haut à gauche, plis en ombres floutées découpées à la forme, coutures en pointillés, texture tissu par `feTurbulence` légère, ombre portée douce en dessous ; chaussures de profil pointe à gauche ; ids de `<defs>` **préfixés** par pièce pour éviter les collisions).
- Après chaque fichier livré, ajouter l'id dans `js/assets.js` (`M.assets = [...]`, ou `'all'` à la fin). Sans cela le placeholder s'affiche (aucune requête 404).

## 7. Rendu à l'échelle réelle (tour 3, 19/12)
- `M.realSizes` / `M.pieceCm(id)` : tailles réelles en cm par catégorie (+ exceptions par pièce).
- `M.pieceBoxes` / `M.pieceBox(id)` : partie visible de chaque visuel (SVG et photo). Après tout ajout de photo, relancer le script de remesure (réécrit la table `BB` de core.js).
- `M.composeOutfit(ids, {portrait})`, `M.placeOutfit(ids, {portrait})` → positions en unités de conteneur ; `M.layoutOutfit(ids, {aspect, fill})` → positions en %.
- `M.renderOutfit(outfit, {portrait:true})` : chaussures sous l'ourlet pour les cadres en hauteur (Battle, Duel).
- `M.pieceFigure`, `M.pieceVars`, `M.posVal`, `M.iconsFull`, icône `grid`. `.fit__stage` est un conteneur (`container-type:size`), variable `--fill`.
- Arena : `AR.tallFit`, `AR.vcard`, `AR.bindVote`, `AR.intro`, `AR.createChallenge` (partagées entre Battle et Duel).
