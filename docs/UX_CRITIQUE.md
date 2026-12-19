# MUTATION — Critique UX/UI indépendante du prototype AFTERHOURS LAB (direction E)

Auteur : agent critique UX/UI indépendant (n'a pas participé à la construction) · 19/12/2026
Objet : `prototypes/e-lab/index.html` (file://), joué sous Playwright/Chrome, viewport **412×915** (Galaxy A56, tactile) en priorité, puis **1280×900**. Chaque parcours part d'un localStorage vide.
Preuves : toutes les captures citées sont dans `/tmp/critic/` (préfixe `m-` = mobile 412, `d-` = desktop). Scripts de mesure : `/tmp/critic/audit.js` (cibles, contrastes, tailles de texte, troncatures), `m1.js` (géométrie du feed), `m4.js` (débordement de bouton).
Aucun fichier du prototype n'a été modifié. Aucune erreur console sur les 14 routes, avec ou sans paramètres.

---

## 1. Verdict global (5 lignes)

1. La direction a une vraie personnalité : noir, vert #C3FF00, Anton géant, étiquettes mono, pointillé « HÉRITÉE ». C'est reconnaissable, et les moments forts (naissance G4, Replay de lignée, poster de partage, tampons du passeport, fin du Swipe Duel) sont au niveau d'une app qu'on montre à ses amis.
2. Le cœur du produit, c'est-à-dire **la tenue elle-même**, est le point faible : ce sont des illustrations vectorielles détourées, petites (la scène occupe 37 % de l'écran du feed), toutes posées sur le même asphalte gris. La promesse « photo au flash » de la SPEC n'est pas tenue, et le fondateur avait demandé des visuels « réalistes ».
3. Le feed est surchargé et comporte des collisions : la chaussure passe sous le pseudo et le bouton SUIVRE, et MUTATE et CREATE forment deux carrés verts de même poids à 100 px l'un de l'autre. On compte une quinzaine d'unités d'information par post.
4. Le système est cohérent mais fatigué par endroits. Du jargon interne s'affiche à l'écran (D-002, D-008, Bradley-Terry, Glicko-2, « rating − 2 × incertitude »). Le contenu passe sous la barre d'état sur tous les écrans qui défilent, les toasts recouvrent les CTA, et le texte mono descend à 9, 8, voire 6 px.
5. **Note globale : 6,8/10.** Le concept est compris en moins de 10 s grâce à l'onboarding (CREATE → MUTATE → INFLUENCE) et au pointillé vert, mais il faut corriger les P0 avant la démo au fondateur.

### Notes par écran (mobile 412×915)

| Route | Note | En une phrase |
|---|---|---|
| `#onboarding` | 7,5 | Ouverture forte, promesses claires. Trop long (8 écrans, 17 taps) ; le pseudo choisi n'est pas réutilisé dans le feed. |
| `#feed` | 5,5 | Identité réelle, mais tenue trop petite, bloc bas saturé, collisions, MUTATE peu lisible. |
| `#mutate` | 7,5 | Parcours en 6 taps depuis le feed, règle bien expliquée, naissance G4 superbe. Il manque le partage, et du jargon « (D-002) » s'affiche. |
| `#create` (Fit Builder) | 6,5 | Manipulation directe convaincante, échantillons malins. Quatre bandes de contrôles sous la planche, en plus de la tabbar. |
| `#lineage` | 6,5 | La vue Replay est le meilleur écran de l'app (8,5). L'arbre par défaut est illisible : vignettes de 36 px, minimap qui masque des nœuds. |
| `#passport` | 8 | Carte de migration et tampons excellents, très « labo ». Libellés de carte en 6 px. |
| `#explore` | 7 | « Gène du jour » réussi, catalogue propre. En-tête collant de 180 px et tampons « HÉRITÉE ×1 » sur chaque vignette. |
| `#piece` | 7 | Fiche technique cohérente. Le contenu passe sous la barre d'état. |
| `#battle` | 6 | Vote anonyme en 1 tap, efficace. La révélation tombe à plat : vainqueur en gris, score sous deux cartes, jargon statistique, « RESULTAT » sans accent. |
| `#duel` | 8 | Geste et retour instantané (66 % / 34 %) excellents, écran de fin très partageable. |
| `#guess` | 7,5 | Mécanique claire, feedback pédagogique avec mini-lignée. Doublon d'auteur dans les choix, toast sur le CTA. |
| `#arena` | 6,5 | Riche mais surchargé de systèmes (division, rating, percentile, XP, missions). Jargon de classement. |
| `#profile` | 6,5 | « Dossier styliste » original, états vides bien écrits. Trois systèmes de score concurrents, boutons de 40 px. |
| `#user` | 7 | Bonne carte d'identité stylistique (ADN, Influence, Transmission). Même défaut de barre d'état. |

---

## 2. Défauts priorisés

Légende : **Écran** · **Constat** (observable) · **Pourquoi** · **Correction** · **Fichier** · **Preuve** (`/tmp/critic/…`).

### P0 — bloquant pour montrer au fondateur (6)

**P0-1 · Visuels de vêtements : des illustrations, pas des photos, et trop petites**
- Écran : partout, surtout `#feed`, `#battle`, `#duel`, `#explore`.
- Constat : les 51 pièces sont des SVG vectoriels (dégradés, plis flous, `feTurbulence`). Sur le feed, la scène `.fit__stage` mesure 310×419 px sur une zone utile de 412×847, soit environ 37 %. Le cargo vedette fait 170 px de haut. Tous les posts utilisent le même sol asphalte gris et la même composition verticale (haut, bas, chaussure en bas à droite, accessoire à gauche). La doudoune noire montre des surpiqûres translucides superposées qui font « rendu 3D bas de gamme ».
- Pourquoi : la SPEC promet une « photo plein écran au flash, ombre dure ». Le fondateur a demandé des « visuels de vêtements réalistes ». Un 16–25 ans passionné de streetwear juge d'abord la matière, le tombé et la texture, et un rendu clipart casse la crédibilité premium, ce qui donne le côté « jeu mobile » ou « IA ». C'est aussi ce qui rend les posts interchangeables.
- Correction :
  1. Pour la démo, remplacer au minimum les 12 pièces les plus vues (feed vedette, Drop, Battle, Duel) par des **photos détourées réelles de pièces sans marque**. Le plus rapide et le plus propre juridiquement : un shooting maison de pièces de friperie sans logo, au flash cobra sur asphalte, PNG/WebP 1200 px. Sinon, une banque d'images dont la licence autorise l'usage commercial, en vérifiant l'absence de logo (D-005).
  2. Agrandir la tenue. En mode `flatlay` du feed, viser une scène de 100 % de largeur moins le rail : `left:0; right:76px; top:var(--sb)+96px; bottom:250px`. Échelle des pièces ×1,25.
  3. Varier les sols et la lumière par post (`asphalt`, `concrete`, `paper`, sol carrelé, flash décentré gauche ou droite, une teinte froide sur trois) pour casser la monotonie.
- Fichiers : `assets/garments/*`, `js/assets.js`, `js/core.js` (`renderOutfit`, `layoutOutfit`), `css/base.css` (`.fit`), `css/feed.css`.
- Preuves : `m-feed.png`, `feed-post-1.png`, `feed-post-3.png`, `art-sheet.png`, `m-duel.png`.

**P0-2 · Feed : collisions et bloc bas saturé**
- Écran : `#feed`.
- Constat : la boîte de la chaussure `runner_silver` (x 159–329, y 487–657) chevauche la ligne auteur `.fd-who` (y 577–621) et le bouton SUIVRE (264, 584). La chaussure est visuellement coupée par le pseudo sur 4 posts sur 5. Sous la tenue, on empile l'auteur, une légende de 2 lignes, une nomenclature de 4 lignes, une rangée « CRITIQUE » de 3 chips, le rail de 5 actions et la tabbar. En haut, on trouve le bandeau Drop, le G géant, le code spécimen, la ligne branche/ville/date et la frise. Au total, environ 15 unités d'information sur un écran censé être « immersif à 85 % A ».
- Pourquoi : la photo, qui est l'émotion, est écrasée par l'étiquette, qui est l'ADN. Le dosage réel du feed tient plutôt du 50/50 que du 85/15 et le rendu fait « fiche produit ». Le scroll « une tenue par écran » perd son impact.
- Correction :
  - Nomenclature : n'afficher que la ligne de la pièce héritée (`① Cargo beige · HÉRITÉE G2 ×2`) et regrouper les autres sous un « +3 pièces » qui ouvre une feuille.
  - Retirer la rangée « CRITIQUE » du feed (la garder dans la feuille ADN ou un appui long).
  - Ramener l'en-tête à `G3` + `MT-7K2Q·G3` sur une ligne. Ville et date passent dans la feuille.
  - Réserver une zone d'exclusion : `.fd-post .fit__stage{bottom:calc(var(--nav)+ 170px)}` pour que la scène s'arrête au-dessus de `.fd-who`.
- Fichiers : `js/screens/feed.js` (gabarit du post), `css/feed.css`.
- Preuves : `m-feed.png`, `feed-post-1.png`, `onb-feed-after.png`.

**P0-3 · Feed : MUTATE est cryptique et concurrencé par CREATE**
- Écran : `#feed` (rail) avec la tabbar.
- Constat : le bouton principal de l'app est un carré vert de 64 px avec une barre noire verticale (la « jambe transmise »), sans verbe dans le carré. Le libellé « MUTATE » fait 10 px dessous. À 100 px de là, le carré vert CREATE de la tabbar (52×44, `margin-top:-14px`) a le même poids. Deux CTA verts identiques au premier regard.
- Pourquoi : l'action n°1 doit être évidente en moins de 10 s. Aujourd'hui, l'œil hésite entre deux blocs verts et le pictogramme se lit comme un glitch.
- Correction :
  - Carré MUTATE de 64×64 avec le glyphe « M à jambe verte » de l'onboarding (`glyph()` de `onboarding.js`) en noir dans le carré, ou le texte `MUTATE` en Anton 15 px dans le carré, puis le compteur dessous.
  - Sur `#feed`, passer CREATE en état neutre : `.tab-create .tc-sq{background:transparent; box-shadow:inset 0 0 0 1.5px var(--tx); color:var(--tx)}`. Le vert reste réservé à MUTATE. Rendre le vert à CREATE sur les autres onglets.
- Fichiers : `js/screens/feed.js` (`rail()`), `css/feed.css` (`.fd-mut__*`), `css/base.css` (`.tab-create`), `js/core.js` (classe de route sur `.phone`).
- Preuves : `m-feed.png`, `d-feed.png`.

**P0-4 · Le contenu passe sous la barre d'état sur tous les écrans qui défilent**
- Écran : `#piece`, `#profile`, `#user`, `#arena`, `#passport`, `#explore` (au-dessus de l'en-tête collant).
- Constat : `.statusbar` est transparente (z 50). En défilant, les textes passent sous l'heure et les icônes : « 02:42 » imprimé sur « Rookie », chronos de l'Arena sous les icônes réseau.
- Pourquoi : on dirait un bug, visible à chaque scroll, donc forcément vu par le fondateur.
- Correction : `.scr.is-scroll::before{content:"";position:sticky;top:0;display:block;height:var(--sb);margin-bottom:calc(-1 * var(--sb));background:linear-gradient(var(--bg) 70%,rgba(8,8,8,0));z-index:var(--z-floating)}`, ou simplement `.phone:not(.route-feed):not(.route-duel) .statusbar{background:var(--bg)}`.
- Fichiers : `css/base.css` (`.statusbar`, `.scr.is-scroll`), éventuellement `js/core.js` (classe de route).
- Preuves : `piece-s700.png`, `profile-s700.png`, `arena-s700.png`, `arena-s1300.png`, `profile-tenues-empty.png`.

**P0-5 · Du jargon interne et des formules affichés à l'utilisateur**
- Écran : `#mutate` (« LES PIÈCES DU PARENT SONT EXCLUES **(D-002)** »), feuille « déjà muté » du feed (« (D-002) »), feuille Influence du profil (« Formule **(D-008)** »), `#battle` (« **Bradley-Terry** : chance qu'un votant… », « **GLICKO-2** · INDICATIF »), `#arena` (« Classement = **rating − 2 × incertitude** », « seed CHAOS »), et le titre « **RESULTAT** » sans accent.
- Pourquoi : des références de décisions internes et des noms d'algorithmes dans l'UI d'une app grand public 16–25 ans, c'est amateur et ça rompt l'immersion.
- Correction :
  - `mutate.js:277` → « 3 PROPOSITIONS PAR CASE · LES PIÈCES DU PARENT NE SONT PAS PROPOSÉES ».
  - `feed.js:363` → « Une seule mutation par tenue. Tu peux la refaire. »
  - `profile.js:447` → « Comment on calcule ».
  - Battle → « 52 % des votants ont préféré A (790 votes) » et « Points de saison · +20 / −20 ».
  - Arena → « Ton classement monte quand tu joues bien, jamais parce que tu joues beaucoup. »
  - Titre → « RÉSULTAT ».
- Fichiers : `js/screens/mutate.js`, `feed.js`, `profile.js`, `battle.js`, `arena.js`.
- Preuves : `mut-2.png`, `bt-rev-500.png`, `bt-rev.png`, `arena-s700.png`.

**P0-6 · Le pseudo choisi à l'inscription n'apparaît pas dans le feed**
- Écran : onboarding → `#feed`.
- Constat : l'utilisateur saisit `lucas.test` dans « Garde ta création ». L'écran « G0 publiée » affiche bien `@LUCAS.TEST` et le profil aussi (`onb-profile-after.png`), mais le premier post du feed est signé **@toi** avec l'avatar « TO », et le badge « STREETWEAR · TOI ».
- Pourquoi : « voir ma tenue avec mon nom dans le feed », c'est le moment d'appropriation et de fierté. Il est raté dès la première seconde après l'onboarding.
- Correction : résoudre l'auteur `toi` via `M.state.prefs.me.handle` dans `M.data.user('toi')` (ou dans `M.avatar` / `who()`), initiales comprises.
- Fichiers : `js/data.js` / `js/core.js` (`M.data.me`, `M.avatar`), `js/screens/feed.js` (`who()`).
- Preuves : `onb-done.png`, `onb-feed-after.png`, `onb-profile-after.png`.

### P1 — important (16)

**P1-1 · Les toasts recouvrent les CTA principaux**
- Écrans : `#duel` (fin), `#guess` (fin), `#battle` (après vote), `#create` (barre de cases).
- Constat : `.phone.no-tabbar .toast-layer{bottom:24px}` pose le toast « +10 XP » sur « RETOUR À L'ARENA » et « REJOUER », et « +1 XP · Vote compté » sur la carte B et le texte. Dans le Fit Builder, le toast blanc « Échantillon posé… » masque la rangée Haut/Bas/Chaussures.
- Correction : toasts **en haut** (`top:calc(var(--sb) + 8px); bottom:auto`) pour les gains d'XP, ou calcul dynamique `bottom = hauteur du footer de l'écran + 12px`. Durée de 1,6 s pour les toasts XP.
- Fichiers : `css/base.css` (`.toast-layer`), `js/core.js` (`M.toast`, `M.addXp`).
- Preuves : `du-end.png`, `gs-end.png`, `bt-voted.png`, `fb-kit.png`.

**P1-2 · Les garnitures du bouton CREATE débordent sur le contenu**
- Constat : `.tc-sq{margin-top:-14px}` plus les coins `::before/::after` à −6 px dépassent de la tabbar de 20 px et s'impriment sur le contenu : onglet « TENUES » du profil d'autrui, lignes de la chronologie du passeport, commandes du Replay.
- Correction : `margin-top:-8px` et coins à l'intérieur de la tabbar, ou `.screen-host{bottom:calc(var(--nav) + 14px)}` pour laisser l'air nécessaire.
- Fichier : `css/base.css` (l. 89–96).
- Preuves : `m-user.png`, `pp-scroll1.png`, `ln-replay2.png`.

**P1-3 · Cibles tactiles sous 44 px**
- Mesures (`audit.js`) :
  - Feed : lignes de nomenclature 316×**25**, SUIVRE 68×**30**, rangée critique 316×32, onglets « Suivis » **42**×48 et « Drop » **35**×48, bandeau Drop 331×**32**.
  - Explore : chips 30–32 px de haut, « Voir la pièce » 140×36.
  - Lignée : nœuds **36**×49, marqueurs « +N descendants » **13×9**, Arbre/Liste 59×36.
  - Profil : Modifier/Partager/Revoir 40 px, « ? » de l'Influence **33×28**.
  - Builder : cases 43 px, « Laisser le labo tirer au sort » 36 px.
  - Passeport : « Rejouer le trajet » 36 px.
- Correction : `min-height:44px` sur `.chip`, `.fd-follow`, `.fd-n button`, `.btn--sm`. Zone de frappe étendue par `::after{inset:-8px}` sur les nœuds de lignée et les marqueurs +N. Padding horizontal ≥ 12 px sur `.fd-tab`.
- Fichiers : `css/base.css`, `feed.css`, `explore.css`, `lineage.css`, `profile.css`, `builder.css`.

**P1-4 · Texte mono trop petit**
- Constat : de nombreux libellés sont à **9–9,5 px** (feed : « HÉRITÉE · G2 », « HAUT », « CHAUSS. », « CRITIQUE » ; lignée : « Descendants », « GÉN. »), **8 px** (« bientôt » dans le builder), **6 px** (latitudes de la carte du passeport). La SPEC fixe `--t-mono:11px` et `--t-mono-sm:10px`.
- Pourquoi : en majuscules espacées sur un A56 à bout de bras, 9 px est illisible. C'est la signature B, et elle devient du bruit.
- Correction : plancher de 10 px pour toute information, 11 px par défaut. Ne garder 8–9 px que pour du décor `aria-hidden` (repères de carte). Supprimer les libellés décoratifs qui n'aident pas (« ÉCH. 1:8 », « PHOTO 01 · FLASH »).
- Fichiers : `css/feed.css`, `lineage.css`, `builder.css`, `explore.css`.

**P1-5 · Contrastes insuffisants (WCAG AA 4,5:1 sous 18 px)**
- `--tx-3` #5C5C57 sur #080808 = **2,98:1**, utilisé pour de l'information : axe G0–G5 de la lignée (15 px), « Ranger », « 0/50 », « 0/4 » du builder, flèches de la chronologie du passeport.
- #8E8E87 sur #2B2B29 = **4,30:1** (numéros 01/02/03 et « Ou pars d'un échantillon » sur la planche vide du builder).
- Texte à 40 % d'opacité sur #080808 = **3,52:1** (« Spécimen N°26 · éch. 1:6 », « SKT · Skate ») et 3,38:1 sur #2B2B29 (« Planche vierge »).
- Cobalt « ?????? » à 12 px dans Devine l'ancêtre, alors que la SPEC limite le cobalt à 14 px minimum.
- Correction : remplacer `--tx-3` par `--tx-2` dès qu'il s'agit d'information. Opacité minimale de 0,6 pour le texte sur noir. Cobalt en 14 px ou plus, ou passer « ?????? » en `--tx`.
- Fichiers : `css/lineage.css`, `builder.css`, `explore.css`, `css/tokens.css` (documenter l'usage).

**P1-6 · Focus des champs texte doublé et décalé**
- Constat : sur « Pseudo » (inscription), la recherche du catalogue et la recherche d'Explore, le contour du wrapper s'allume et l'`outline` global `:focus-visible` (offset 2 px) de l'`input` dessine un second rectangle décalé, qui chevauche l'icône et dépasse à droite.
- Correction : `.ob-field__in input:focus-visible, .ex-search input:focus-visible, .fb-cat input:focus-visible{outline:none}` et `.ob-field__in:focus-within, .ex-search:focus-within{box-shadow:inset 0 0 0 2px var(--acc)}`.
- Fichiers : `css/base.css` (l. 16), `onboarding.css`, `explore.css`, `builder.css`.
- Preuves : `onb-signup.png`, `fb-catalog.png`, `explore-empty.png`.

**P1-7 · Les pièces de la photo du feed ne sont pas touchables**
- Constat : un tap simple sur la photo ne fait rien (le double tap aime). Pour ouvrir une pièce, il faut viser une ligne de nomenclature de 25 px.
- Pourquoi : « c'est quoi ce cargo ? » est le réflexe n°1, et la découverte des vêtements est un objectif du prototype.
- Correction : tap simple sur une `.pc` → étiquette flottante (« Cargo beige · 75 € → ») qui mène à `#piece`. Garder le double tap pour aimer, avec un délai de 250 ms pour distinguer les deux.
- Fichier : `js/screens/feed.js` (`onPointerUp`).
- Preuve : `feed-tap-photo.png` (rien ne se passe).

**P1-8 · Arbre de lignée illisible au premier affichage**
- Constat : vignettes de nœuds de 36 px (impossible de reconnaître une tenue), axe G gris à 2,98:1, la minimap 64×64 en haut à droite masque des nœuds (`@zoe.opium`), et les libellés « +3 » sont en cobalt minuscule. Il faut zoomer pour comprendre.
- Correction : zoom initial 1,0 centré sur le nœud de la tenue d'origine (« ICI »), vignettes de 64 px minimum, minimap repliée par défaut (bouton 44×44), chemin hérité en vert épais de 2 px. L'onglet « Liste » est plus lisible : en faire la vue par défaut sur mobile et garder « Arbre » en un tap.
- Fichiers : `js/screens/lineage.js`, `css/lineage.css`.
- Preuves : `m-lineage.png`, `ln-node.png`, `ln-list2.png`, `d-lineage.png`.

**P1-9 · La révélation de la Battle n'est pas célébrée**
- Constat : le nom du vainqueur « @AMARA.FTBL » est en Anton gris (#8E8E87), donc lu comme désactivé, et touche le bord droit. Le score 52 %/48 % n'apparaît qu'après deux cartes pleine largeur, soit environ 1 000 px de scroll. Aucun flash ni animation de victoire.
- Correction :
  - En tête d'écran, afficher `A GAGNE` en `--acc`, puis la barre 52/48 en 8 px de haut et le pseudo en `--tx`.
  - Réduire les cartes en 2 colonnes (`grid-template-columns:1fr 1fr`, ratio 4:5) pour que tout tienne au-dessus de la ligne de flottaison.
  - Ajouter `M.flash()` à la révélation et un tampon « VAINQUEUR » qui se pose (rotation −4°, 200 ms).
  - Corriger « RESULTAT ».
- Fichiers : `js/screens/battle.js`, `css/arena.css`.
- Preuves : `bt-rev.png`, `bt-rev-500.png`, `bt-rev-1000.png`.

**P1-10 · Battle (vote) : l'appel à l'action passe sous la ligne de flottaison**
- Constat : en 412×915, la carte B est coupée et la consigne « Touche la tenue que tu préfères » est hors écran. Chaque carte fait environ 320 px et l'en-tête 240 px.
- Correction : en-tête compacté (titre et pièce imposée sur une ligne), cartes A/B côte à côte en 2 colonnes avec VS au centre, consigne au-dessus des cartes.
- Fichiers : `js/screens/battle.js`, `css/arena.css`.
- Preuves : `m-battle.png`, `bt-scrolled.png`.

**P1-11 · Onboarding trop long, et l'écran final ne propose pas de partager**
- Constat : 8 écrans et **17 taps** avant le feed (splash, 3 promesses, 3 univers et plus, date de naissance en 3 sélecteurs, tuto, inscription). L'écran « G0 publiée » propose « Mon profil » et « Entrer dans le feed », mais pas « Partager ». Le bouton « Entrer dans le feed » déborde : `scrollWidth 187 > clientWidth 184`, la flèche touche le bord. Enfin, « G0 » en Anton se lit « **GO** PUBLIÉE ».
- Correction :
  - Fusionner les 3 promesses en un carrousel auto (2,2 s par slide), « Passer » toujours visible.
  - Demander l'âge au moment de publier : c'est déjà le cas quand on passe l'étape, il suffit de généraliser.
  - Ajouter « Partager mon spécimen » (poster 9:16 existant) en action secondaire de l'écran final.
  - Bouton : `padding-inline:14px` ou libellé « Voir le feed ».
  - Écrire « G0 » avec un zéro barré, ou « GÉNÉRATION 0 · PUBLIÉE ».
- Fichier : `js/screens/onboarding.js`, `css/onboarding.css`.
- Preuves : `onb-promise-1.png` → `onb-done.png`.

**P1-12 · Tuto : la bulle d'aide masque la scène**
- Constat : la bulle de coaching (fond crème, environ 100 px) couvre le tiers bas de la scène. La case « Chaussures » et la chaussure posée sont invisibles pendant 2 étapes.
- Correction : ancrer la bulle **sous** la scène, au-dessus des onglets de cases, ou réduire la scène et la placer à droite. Ne jamais recouvrir la case active.
- Fichier : `js/screens/onboarding.js` (`drawTuto`), `css/onboarding.css`.
- Preuves : `onb-tuto.png`, `onb-tuto-1.png`.

**P1-13 · Daily Drop : chronos et dates incohérents**
- Constat : au même instant, le feed et l'onboarding affichent 17:41:59 (`D.drop.endsInSec` fixe) et l'Arena 16:28:20 (`AR.dropLeft()`, calé sur minuit réel). Le Drop « du jour » est daté du 18.12.26 (Explore, Arena), alors que le splash et le profil affichent le 19.12.26.
- Correction : une seule source, `M.data.drop.endsAt` calculée au chargement, utilisée par `feed.js`, `onboarding.js` et `arena.js`. Dater le Drop de la date du jour.
- Fichiers : `js/data.js`, `js/screens/arena.js`, `feed.js`, `onboarding.js`.
- Preuves : `m-feed.png`, `m-arena.png`, `m-explore.png`.

**P1-14 · Trop de systèmes de score**
- Constat : le profil cumule XP et niveau (Rookie → Legend, en anglais), Influence /1000, badges et créations. L'Arena ajoute division (Graine → Apex, en français), rating, percentile « TOP 55 % », mission du jour et XP. À cela s'ajoutent Gardée ×N, Survie, Transmissions.
- Pourquoi : un jeune comprend un, voire deux scores. Ici, on a l'impression d'un tableau de bord.
- Correction : sur le profil, garder **Influence** (le score signature) et le niveau. La division ne vit que dans l'Arena. Une seule langue pour les paliers : divisions et niveaux en français, ou tout en anglais en cohérence avec les tabs.
- Fichiers : `js/screens/profile.js`, `arena.js`, `js/data.js` (`levels`).
- Preuves : `m-profile.png`, `arena-s700.png`, `user-s900.png`.

**P1-15 · Fit Builder : quatre bandes de commandes, plus la tabbar**
- Constat : sous la planche, on empile la ligne d'état « ÉCHANTILLON · 1/50 », la barre d'outils (6 outils, dont « SILH. bientôt » désactivé), la rangée de cases, puis le pied « 0/6 · IL MANQUE UN HAUT », et enfin la tabbar. Soit environ 270 px de chrome pour 500 px de planche. Avec une pièce sélectionnée, la barre d'outils passe à 9 boutons de 45 px.
- Correction : masquer la tabbar dans `#create` (mode focus, comme `#mutate`), retirer l'outil « bientôt », fusionner la ligne d'état dans l'en-tête, et rendre la rangée de cases défilable dans le pied.
- Fichiers : `js/screens/builder.js` (déclaration `tabbar:false`), `css/builder.css`.
- Preuves : `m-create.png`, `fb-kit.png`, `fb-select.png`.

**P1-16 · Mutate : libellés trompeurs et naissance sans partage**
- Constat :
  - À l'étape 2, le bouton s'appelle « PUBLIER G4 », mais il mène à l'aperçu (étape 3), où le même verbe revient : « PUBLIER LA G4 ».
  - La scène de l'étape 2 fait environ 200 px de large et la tenue y est minuscule.
  - L'écran de naissance G4 (le plus beau moment) ne propose que « Voir dans l'arbre » et « Retour au feed », et ses CTA apparaissent après 2,45 s.
- Correction :
  - Étape 2 : « APERÇU DE LA G4 → ».
  - Scène de l'étape 2 en pleine largeur, 4:5, avec la check-list en dessous.
  - Naissance : CTA principal « Partager ma G4 » (poster 9:16 existant dans `feed.js`), CTA secondaire « Voir l'arbre ». Faire apparaître les CTA à 1,6 s.
- Fichiers : `js/screens/mutate.js`, `css/mutate.css`.
- Preuves : `mut-2.png`, `mut-2-ready.png`, `mut-4-final.png`.

### P2 — finition (10)

1. **Mélange de langues dans l'UI** : tabbar en anglais (Feed/Explore/Create/Arena/Profile), « Replay », « Survivor », « UPSET », niveaux en anglais, le reste en français. Règle proposée : seuls les 3 verbes de marque CREATE / MUTATE / INFLUENCE restent en anglais. `index.html` (tabbar), `lineage.js`, `battle.js`. Preuve : `m-feed.png`.
2. **Like sans récompense visuelle** : le cœur se remplit en blanc (`fd-bump` 260 ms), ce qui reste discret. Ajouter un éclat de 6 traits mono et un « +1 » qui monte (200 ms) au double tap. `feed.js`, `feed.css`. Preuve : `feed-like-150ms.png`.
3. **Explore : tampons « HÉRITÉE ×1 » sur presque toutes les vignettes** du catalogue, ce qui dilue le signal. N'afficher le tampon qu'à partir de ×3, et « GÈNE DOMINANT » au-delà de ×5. `explore.js`. Preuve : `explore-s1600.png`.
4. **Explore : en-tête collant de 180 px** (recherche, chips de catégories, chips de filtres) : il ne reste que 2,5 rangées de catalogue. Replier les filtres dans une icône après 40 px de scroll. `explore.css`. Preuve : `explore-s2400.png`.
5. **Devine l'ancêtre** : deux options sur quatre sont du même auteur (A et D = @amara.ftbl) au spécimen 1, ce qui ressemble à un doublon. Le badge « NOUVEAU RECORD » s'affiche sur un score de 1/5 dès la première partie. Varier les auteurs, et n'afficher le record qu'à partir de la 2e partie. `guess.js`, `data.js`. Preuves : `gs-q1.png`, `gs-end.png`.
6. **Incohérence d'Influence** : juste après la première publication, le profil affiche Influence **68**, alors que la Planche dit « Ton score d'Influence s'allume à la première G1 née de toi ». Afficher « — » jusqu'à la première mutation par autrui. `profile.js`. Preuve : `onb-profile-after.png`.
7. **Swipe Duel (fin)** : la grille de 10 vignettes s'affiche en 5 + 3 visibles, la dernière à moitié animée sous la légende. Passer à une grille de 5×2 fixe et faire entrer les vignettes en 40 ms décalés. `duel.js`, `arena.css`. Preuve : `du-end.png`.
8. **Promesses de l'onboarding** : bande vide d'environ 110 px entre les points et les boutons. Remonter le visuel ou agrandir la tenue de 15 %. `onboarding.css`. Preuve : `onb-promise-1.png`.
9. **Catégories trop longues** : « SNEAKERS & CHAUSSURES » passe sur 2 lignes sous les vignettes de mutate et d'explore. Libellé court « CHAUSSURES ». `data.js` (`categories`). Preuve : `mut-2-scroll.png`.
10. **Carte de migration du passeport** : latitudes et longitudes en 6 px et hachures latérales « ÉCH. ÉCOUTÉE » illisibles. Les supprimer ou les passer en 9 px `aria-hidden`. `lineage.css`. Preuve : `m-passport.png`.

---

## 3. Les 5 changements qui augmenteraient le plus la désirabilité

1. **De vraies photos de pièces, plus grandes, avec des sols variés** (P0-1). C'est le changement le plus rentable : il transforme un « jeu de stylisme » en réseau streetwear crédible et donne envie de faire une capture.
2. **Un feed qui respire : une tenue énorme, une seule ligne d'ADN, et MUTATE comme unique CTA vert** (P0-2 et P0-3). L'écran doit tenir en trois lectures : la tenue, la pièce héritée en pointillé vert, MUTATE.
3. **Partager à chaque moment de fierté** : naissance G4, G0 publiée, fin de Duel (« 48 % d'accord, profil ÉQUILIBRÉ »), fin de Devine l'ancêtre, victoire en Battle. Le poster 9:16 existe déjà dans le feed (`openShare`) : le réutiliser partout, avec un format « Story » prérempli au nom de l'utilisateur (P0-6).
4. **Mettre la Battle en scène** : cartes A/B côte à côte, vote en 1 tap au-dessus de la ligne de flottaison, révélation avec flash, tampon VAINQUEUR, pourcentages en Anton vert et zéro jargon statistique (P1-9, P1-10, P0-5).
5. **Le Replay de lignée comme vitrine** : c'est l'écran le plus « wow » (la pièce qui survit de G0 à G5, ville par ville), mais il est caché derrière un onglet en bas de l'arbre. L'exposer dans le feed (une carte « Cette pièce a traversé 7 villes ▶ » tous les 6 posts) et en sortie du passeport, avec export vidéo 9:16.

---

## 4. Ce qui est réussi, à ne surtout pas casser

- **La grammaire de la pièce héritée** : pointillé vert, ①, « HÉRITÉE · G2 ». Lisible, jamais portée par la couleur seule, cohérente sur le feed, mutate, la lignée, le passeport, Devine l'ancêtre et Explore. C'est le cœur de l'identité.
- **Le splash et le glyphe « M à jambe verte »**, ainsi que les promesses CREATE. / MUTATE. / INFLUENCE. en Anton géant avec le point vert : le concept est compris en moins de 10 s.
- **La naissance G4** (`mut-4-final.png`) : G4 vert géant, légende Newsreader, trait de lignée qui se dessine de G3 à G4. C'est exactement le niveau attendu.
- **Le Replay de lignée** (`ln-replay2.png`) et **le passeport** (carte de migration, tampons de transit) : la part labo (30 %) y est la plus juste et la plus originale.
- **Le Swipe Duel** : retour instantané 66 %/34 %, « EN PHASE · 66 % pensent comme toi », écran de fin « 48 % · PROFIL ÉQUILIBRÉ » très partageable.
- **Le poster de partage 9:16** (`feed-share.png`) : « SURVIVANT G3 · Cargo beige a survécu 2 générations ». Prêt pour Instagram.
- **Les états vides et la microcopie** : « PERSONNE ENCORE. », « TON LABO EST PRÊT » (checklist 0/4), « Rien ne correspond » avec suggestion d'un code MT-. Ton juste, en français naturel, jamais culpabilisant.
- **La sécurité des mineurs, bien intégrée** : âge demandé au bon moment, règles 15–17 ans claires, « Aucun avantage payant » dans l'Arena, « Mode calme ».
- **La discipline du système** : angles vifs partout, ombres dures 4 px, une seule couleur d'action, motion 120/200/320 ms respectée (`fd-land` 320 ms, `fd-bump` 260 ms), `prefers-reduced-motion` pris en compte, zéro erreur console sur 14 routes.
- **Le parcours mutate en 6 taps depuis le feed** (MUTATE → garder → 2 suggestions → aperçu → publier), et le Fit Builder publiable en 3 taps via un échantillon.

---

## 5. Mesures brutes (pour l'équipe)

- Taps : mutation depuis le feed = **6** · Fit Builder par échantillon = **3** · onboarding complet jusqu'au feed = **17** (8 écrans) · vote en Battle = **1** · Swipe Duel = 1 geste par paire.
- Animations mesurées : like `fd-land` 320 ms + `fd-bump` 260 ms · pulsation du Drop 1 400 ms · CTA de naissance visibles à **2 450 ms** après « Publier ».
- Géométrie du feed (412×915) : scène 310×419 (≈ 37 % de la zone utile) · rail x 338–402, y 475–832 · MUTATE 64×103 · ligne auteur y 577–621, chevauchée par la chaussure (y 487–657).
- Contrastes calculés : #F5F5F0/#080808 18,3:1 · #8E8E87/#080808 6,0:1 · #8E8E87/#121212 5,7:1 · **#8E8E87/#2B2B29 4,30:1** · **#5C5C57/#080808 2,98:1** · **tx à 40 %/#080808 3,52:1** · tx à 60 % 6,8:1 · #FF3D2E/#080808 5,7:1 · #4C6BFF/#080808 4,6:1.
