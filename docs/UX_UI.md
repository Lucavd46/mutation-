# UX / UI — MUTATION

> Agent 04 · UX/UI Designer · Vague 2 (conception) · 18/12/2026
> Statut : proposition à arbitrer par le CTO. Ce document s'appuie sur `BRIEF.md`, `DECISIONS.md` (qui fait foi), `PRODUCT.md`, `GAME_DESIGN.md` et `BRANDING.md`.
> Il est **agnostique de la direction artistique** : A AFTERHOURS, B SPECIMEN et C TONER (D-013, en attente de luca) remplissent les mêmes tokens et composants. Les ratios de contraste du §9 ont été **calculés** (formule WCAG 2.x de luminance relative) et non estimés.
> Appareil de référence : Galaxy A56, **412 × 915 dp**, navigation par gestes (environ 24 dp d'encart bas), usage à une main.

---

## 0. Cinq principes UX (ils tranchent les cas non prévus)

1. **La mutation avant tout.** Depuis n'importe quel post, on est à **1 tap** du choix de la pièce et à **6 taps** d'une mutation publiée. Tout ce qui allonge ce chemin doit se justifier.
2. **Prévenir plutôt que refuser.** La règle D-002 (une seule pièce gardée, de 3 à 6 pièces principales) est **appliquée par l'interface** avant d'être validée par le serveur. Les pièces interdites sont grisées avec leur raison, et le bouton Publier dit ce qu'il manque. L'erreur serveur doit rester un cas rare.
3. **L'héritage se voit sans couleur.** La pièce héritée cumule quatre signaux : un cadenas, le tampon texte `HÉRITÉE ×n`, un contour de forme distincte et la couleur. Un seul ne suffit jamais (§9).
4. **Le pouce en bas, la lecture en haut.** Les actions sont dans le tiers inférieur et l'information dans les deux tiers supérieurs. Tout geste a un équivalent par bouton (§3).
5. **Jamais punitif.** Pas de minuteur anxiogène hors de la vraie échéance du Drop, pas de streak, et les états vides proposent toujours une action (D-007, GAME_DESIGN §10).

---

## 1. Architecture de l'information et carte des écrans

### 1.1 Les objets et leurs liens

```
Utilisateur ──publie──► Tenue (Outfit) ──contient──► Pièces (3–6 principales + 0–4 secondaires)
     │                     │  ▲                         │
     │                     │  └── parent (1) ── génération Gn, rootId, code MT-XXXX·Gn·Bk
     │                     └──► enfants (0..n) ──► Lignée / Fashion DNA (arbre)
     └──► Profil (tenues, arbres initiés, Influence, niveau)
Daily Drop (1/jour) = tenue racine éditoriale G0 dont la pièce imposée est la pièce à garder (D-003)
```

Le modèle mental à transmettre en moins de 5 secondes tient en une phrase : **une tenue a toujours un parent (sauf G0), garde une pièce de ce parent, et peut avoir des enfants**. Chaque écran montre au moins l'un des trois : `G3`, la pièce héritée, la frise.

### 1.2 Carte des écrans et routes GoRouter

Toutes les sections de la barre basse sont des branches d'un `StatefulShellRoute.indexedStack`, ce qui conserve la pile et la position de défilement de chaque onglet. Les écrans « plein écran sans barre » (builder, ADN, onboarding) passent par le `parentNavigatorKey` racine.

| Zone | Écran | Route | Statut | Remarque |
|---|---|---|---|---|
| Amorçage | Splash animé | `/splash` | MVP | Moins de 1,2 s, sans blocage (voir 2.1) |
| | Manifeste et règle animée | `/onboarding/intro` | MVP | 1 écran |
| | Choix des styles | `/onboarding/styles` | MVP | 3 univers parmi les 5 du MVP |
| | Âge | `/onboarding/age` | MVP | Date de naissance, refus en dessous de 15 ans (D-006) |
| | Auth (feuille modale) | `/auth?next=` | MVP | Apple, Google ou email, déclenchée à la **publication** |
| | Email / code | `/auth/email` | MVP | |
| | Pseudo | `/auth/handle` | MVP | Unicité vérifiée à la frappe |
| FEED | Feed vertical | `/feed?tab=foryou\|following\|drop` | MVP | Onglet par défaut : `foryou` |
| | Détail tenue (hors feed, lien profond) | `/outfit/:id` | MVP | Même cellule que le feed, avec un bouton retour |
| | Fashion DNA | `/outfit/:id/lineage?focus=:nodeId&view=spine\|tree\|list` | MVP | §6 |
| | Replay animé | `/outfit/:id/lineage/replay` | MVP | D-009 |
| | Export poster 9:16 | `/outfit/:id/lineage/export` | MVP | D-009 |
| | Comparaison de 2 générations | `/outfit/:id/lineage/compare?a=:id&b=:id` | V1 (version adjacente au MVP, voir §6.4) | |
| | Lien par code de lignée | `/l/:code` → redirection vers `/outfit/:rootId/lineage` | MVP | « MT-7K2Q » saisi dans la recherche |
| | Critique en 3 tags (feuille) | `/outfit/:id/critique` | MVP | Remplace les commentaires (D-006) |
| CREATE | Hub Create | `/create` | MVP | Nouvelle tenue, brouillons, « Muter le Drop » |
| | Nouvelle tenue (G0) | `/create/new` | MVP | Fit Builder en mode libre |
| | Choix de la pièce gardée | `/create/mutate/:parentId` | MVP | Feuille plein écran, §2.3 |
| | Fit Builder en mutation | `/create/mutate/:parentId/build?keep=:itemId` | MVP | Pièce héritée verrouillée |
| | Reprise d'un brouillon | `/create/draft/:draftId` | MVP | Brouillon local (Isar/Drift, à arbitrer par 05) |
| | Catalogue (sélecteur) | `/create/:ctx/catalog?slot=:family` | MVP | Feuille aux 2/3 sur le canvas |
| | Upload d'une pièce | `/create/upload` | MVP (SHOULD) | Détourage, puis modération |
| | Publication | `/create/:ctx/publish` | MVP | Feuille modale : légende, vérification, publier |
| EXPLORE | Explore | `/explore` | MVP | Arbres en éruption, univers, Gène du jour (V1) |
| | Recherche | `/explore/search?q=` | MVP | Pseudos, codes de lignée, pièces |
| | Univers | `/explore/universe/:slug` | MVP | |
| | Fiche pièce (« où elle a voyagé ») | `/garment/:id` | V1 | Base de la « Pièce Fossile » |
| ARENA | Arena | `/arena` | MVP | Daily Drop du jour, Drops passés, « Bientôt : BATTLE » |
| | Drop d'un jour | `/arena/drop/:date` | MVP | `:date` au format AAAA-MM-JJ |
| | Bilan d'un Drop (figé) | `/arena/drop/:date/recap` | MVP | Plus longue branche, stats |
| | Battle | `/arena/battle/:id` | V1 (D-004) | |
| PROFILE | Mon profil | `/profile` | MVP | |
| | Profil public | `/u/:handle` | MVP | |
| | Abonnés / abonnements | `/u/:handle/follows?type=` | MVP | |
| | Progression (XP, niveau, mission, badges) | `/profile/progress` | MVP | D-007 |
| | Influence et sa formule | `/profile/influence` | MVP | Formule D-008 affichée en clair |
| Transverse | Notifications | `/notifications` | MVP | Accès par la cloche du profil et de l'en-tête du feed |
| | Signalement (feuille) | `/report?type=outfit\|user\|garment&id=` | MVP | 2 taps (§2.6) |
| | Réglages | `/settings` | MVP | |
| | Notifications (réglages) | `/settings/notifications` | MVP | Par type, heures calmes de 22 h à 8 h par défaut |
| | Confidentialité | `/settings/privacy` | MVP | Compte privé, mutation autorisée par défaut, likes masqués |
| | Comptes bloqués | `/settings/blocked` | MVP | |
| | Accessibilité | `/settings/accessibility` | MVP | Mouvement réduit, main gauche, haptique, flash |
| | Suppression du compte | `/settings/account/delete` | MVP | 3 écrans plus l'export (GAME_DESIGN §10) |
| | Textes légaux | `/legal/:doc` | MVP | |
| | Messagerie | `/messages` | V2 | Hors MVP (D-006) |

**Liens profonds** : `mutation.app/o/:id` → `/outfit/:id` ; `mutation.app/l/:code` → ADN ; `mutation.app/drop` → `/arena/drop/today`. Une `redirect` globale renvoie vers `/onboarding/intro` tant que l'âge n'a pas été déclaré. La lecture est possible sans compte, mais toute action d'écriture ouvre `/auth?next=<route>` et ramène ensuite à l'action interrompue.

---

## 2. Parcours utilisateurs

Chaque parcours précise les états **vide**, **chargement**, **erreur** et **hors-ligne**. Les messages reprennent le ton de BRANDING §1 : tutoiement, verbe d'abord, sans emoji.

### 2.1 Premier lancement : de l'ouverture à la première tenue publiée (cible : moins de 3 min)

| # | Écran | Contenu et action | Détail |
|---|---|---|---|
| 1 | Splash | Le glyphe M, dont la « jambe transmise » glisse d'un M fantôme vers le M plein (600 ms). | Les données sont préchargées en parallèle : Drop du jour et 5 premiers posts. Pas de retenue artificielle : si tout est prêt, l'écran se ferme à 600 ms, et au plus tard à 1 200 ms. |
| 2 | Manifeste et règle | 3 lignes de texte, puis une démonstration en boucle G0 → G3 où le cargo reste immobile pendant que le reste change. Bouton `COMMENCER` en bas, lien `J'ai déjà un compte` dessous. | La règle est *montrée*, pas expliquée. En mouvement réduit, on voit 4 vignettes fixes alignées, avec le cargo entouré. |
| 3 | Choix des styles | Grille 2 colonnes de 5 univers (photo plus nom). Il faut en sélectionner exactement 3 (compteur `2/3`). `CONTINUER` s'active à 3. `Passer` reste disponible. | Les cases font 192 × 160 dp. L'état sélectionné cumule une coche, un contour épais et une inversion du libellé. |
| 4 | Âge | Sélecteur jour / mois / année, sans pré-remplissage, avec une mention neutre : « On demande ton âge pour protéger les plus jeunes. » | En dessous de 15 ans : écran de refus sobre, sans moyen de revenir en arrière dans la même session. Entre 15 et 17 ans : réglages mineurs appliqués (likes masqués, ville cachée, anonymisation des exports, D-006). |
| 5 | Tutoriel = mutation guidée du Daily Drop | Le parcours MUTER (2.3) avec 3 bulles d'aide, chacune passable : ① « La pièce du Drop est déjà verrouillée. » ② « Remplis les cases vides : tape une suggestion. » ③ « Publie. » | La pièce à garder est imposée par le Drop : l'étape du choix est donc **sautée**. On entre directement dans le builder. |
| 6 | Auth au moment de publier | Feuille : `Continuer avec Apple` / `Google` / `Email`, puis le pseudo. | **Inscription différée** : on ne demande le compte qu'au moment où il a une valeur, c'est-à-dire publier sa création. Le brouillon est conservé pendant l'auth. |
| 7 | Naissance de la génération | Animation §8.4, puis « G1 publiée. Le maillot continue. » avec 2 actions : `VOIR LA LIGNÉE` / `CONTINUER`. | La notification push est demandée **ici**, avec sa justification : « Préviens-moi quand on mute ma tenue. » Jamais au lancement. |

- **Vide** : si aucun Drop n'est disponible (incident éditorial), le tutoriel prend la tenue de démo de la lignée MT-7K2Q, qui n'est jamais vide.
- **Chargement** : le splash ne bloque jamais plus de 1,2 s. Au-delà, on affiche l'écran 2 avec un squelette du Drop.
- **Erreur** : en cas d'échec de l'auth, on conserve le brouillon et on affiche un bouton `Réessayer`. Le message de refus d'âge n'est pas une erreur, il est formulé sans jugement.
- **Hors-ligne** : les écrans 2 à 4 fonctionnent sans réseau (assets embarqués). L'étape 5 exige le Drop : on bascule sur le tutoriel de démo embarqué, et la publication est mise en file d'attente.

### 2.2 Publier une tenue (G0)

1. Tap sur `CREATE` (barre basse) → hub → `NOUVELLE TENUE`. Si un seul brouillon existe, on propose aussi `REPRENDRE (il y a 2 h)`.
2. Fit Builder en mode libre : 3 cases obligatoires visibles en pointillés (`HAUT`, `BAS`, `SNEAKERS`) et `+ COUCHE` / `+ ACCESSOIRE` optionnels.
3. Tap sur une case → catalogue filtré sur la famille. Tap sur une pièce → elle est posée à sa place de grille, la feuille reste ouverte sur la case suivante (« remplissage en chaîne »).
4. Ajustements facultatifs sur le canvas (§5).
5. `PUBLIER` (en bas à droite, actif dès que la composition est valide ; sinon le libellé dit ce qui manque, par exemple `IL MANQUE UN BAS`).
6. Feuille de publication : aperçu, légende (2 lignes, 120 caractères), univers (pré-rempli), interrupteur `Autoriser les mutations` (activé par défaut), puis `PUBLIER G0`.
7. Confirmation : « G0 publiée. À qui la suite ? » avec `PARTAGER` / `VOIR`.

- **Vide** : catalogue filtré sans résultat → « Rien en Cargo beige. Essaie une autre couleur. » avec le bouton `Effacer les filtres`.
- **Chargement** : vignettes en squelettes au ratio fixe. Les vignettes basse définition sont en cache et la haute définition arrive en fondu de 120 ms.
- **Erreur** : refus serveur → feuille qui reprend le message serveur mappé (exemple : « Il te faut au moins une paire de sneakers. ») avec un bouton qui **amène à la case fautive**.
- **Hors-ligne** : le builder fonctionne avec le catalogue mis en cache (les 200 dernières pièces vues ou utilisées, plus le pack de démarrage). Sur `PUBLIER`, la tenue passe dans la file avec un bandeau persistant « En attente de réseau. Elle partira toute seule. » Le brouillon est enregistré à chaque modification (debounce de 500 ms).

### 2.3 MUTER une tenue (le parcours critique, cible : moins de 30 s)

**Chemin nominal : 6 taps.**

| Tap | Où | Ce qui se passe | Temps visé |
|---|---|---|---|
| 1 | Bouton **MUTER** (rail droit, zone du pouce) | Micro-interaction §8.1. Le post se « fend » et une feuille plein écran monte : « **Quelle pièce tu gardes ? Une seule.** » | 0,4 s |
| 2 | L'une des 3 à 6 **grandes tuiles de pièces principales** du parent (empilées verticalement, 96 dp de haut, avec photo détourée, nom, famille et compteur de survie `×3` si la pièce est déjà héritée). Les accessoires apparaissent en bas, grisés : « Les accessoires ne se transmettent pas. » | La sélection est immédiate : pas de bouton « Continuer ». La transition partagée (Hero) emmène la pièce choisie vers le canvas. | 3 à 6 s |
| 3-4 | Fit Builder : la pièce gardée est posée et **verrouillée**. Les cases restantes sont en pointillés, chacune avec **3 suggestions** en ligne (mutation express, GAME_DESIGN §11.3). Tap sur une suggestion pour remplir la case. | Les suggestions **excluent toujours les autres pièces du parent**. Le bouton `PUBLIER` compte ce qui manque. | 10 à 15 s |
| 5 | `PUBLIER` | Feuille de publication pré-remplie (la légende est facultative). La vérification locale de la règle est affichée en mono : `GARDÉE : CARGO BEIGE · NOUVELLES : 3 · RÈGLE OK`. | 1 s |
| 6 | `PUBLIER G4` | Envoi optimiste, puis animation de naissance §8.4. | 2 s |

**Variante** : un tap sur `PLUS DE CHOIX` sous une case ouvre le catalogue complet. On peut aussi ignorer les suggestions et composer librement.

**Règle visible et prévention** :
- Dans le catalogue, les autres pièces principales du parent sont **grisées avec un cadenas barré** et le libellé « Déjà dans le parent : une seule pièce survit. » Elles ne peuvent pas être posées, ce qui évite le refus serveur de GAME_DESIGN §1.3.3.
- Pour changer de pièce gardée, un bouton `CHANGER DE PIÈCE GARDÉE` sous la pièce héritée renvoie au tap 2, en conservant les nouvelles pièces si elles restent compatibles.
- Si l'utilisateur a déjà muté ce parent (1 mutation par parent, D-002), le bouton MUTER affiche l'état « déjà muté » (§7.3), et un tap ouvre **sa** mutation avec l'option `Supprimer et refaire` (délai de 10 min, GAME_DESIGN §1.4).
- Si le parent n'autorise pas les mutations, le bouton est remplacé par `MUTATION FERMÉE` (tertiaire, non actionnable, avec la raison au tap).

**États** :
- **Chargement** : le tap 1 ouvre la feuille **instantanément** avec les données déjà présentes dans la cellule du feed (pièces du parent). Aucun spinner sur le chemin critique. Les suggestions se chargent en squelettes de 3 vignettes.
- **Erreur serveur** à la publication (parent supprimé entre-temps, doublon, règle) : le brouillon est conservé, une feuille d'explication apparaît, et l'action proposée dépend du cas. Pour un parent supprimé : « Le parent a été retiré. Ta tenue peut partir en G0. » avec `PUBLIER EN G0`.
- **Hors-ligne** : toute la composition fonctionne. La publication est mise en file et la validation définitive arrive au retour du réseau. En cas de rejet a posteriori, une notification locale « Ta mutation n'a pas pu partir », un tap ouvre le brouillon.
- **Vide** : il n'existe pas de parent sans pièces. Si aucune suggestion ne correspond (catalogue réduit), la case affiche directement `CHOISIR DANS LE CATALOGUE`.

### 2.4 Explorer la lignée (Fashion DNA)

1. Entrées : tap sur l'étiquette `G3` du post, sur la **frise de lignée** (en bas du post, zone du pouce), via `ADN` dans le menu `⋯`, par balayage vers la gauche sur le post, ou en saisissant un code `MT-7K2Q` dans la recherche.
2. Arrivée en **vue Lignée** (« spine ») : chemin vertical G0 → tenue courante, centré sur le post d'origine, la pièce héritée de chaque maillon étant alignée sur une colonne fixe. Au-dessus : un résumé `MT-7K2Q · 6 GÉN. · 4 PAYS · 11 STYLISTES · 214 DESCENDANTS`.
3. À chaque maillon, une pastille `+12 BRANCHES` ouvre une liste horizontale des enfants, triés par nombre de descendants.
4. Le bouton `VUE ARBRE` (segment en haut) bascule sur le graphe complet avec zoom/pan et LOD (§6). Le bouton `VUE LISTE` donne l'alternative accessible.
5. Actions en barre basse de l'ADN : `REPLAY` · `EXPORTER` · `MUTER CE MAILLON`.

- **Vide** (tenue sans enfant) : « Aucune mutation. Pour l'instant. » + `LANCE LA G{n+1}` (BRANDING §1).
- **Chargement** : la vue Lignée s'affiche d'abord avec les ancêtres (déjà connus par `path`) puis les branches en fondu.
- **Erreur** : si un sous-arbre ne se charge pas, la pastille `Branche indisponible · Réessayer` n'affecte pas le reste.
- **Hors-ligne** : la dernière lignée consultée est en cache, avec un bandeau « Version du 18/12 à 14:02 ». La vue Arbre est désactivée si elle n'est pas en cache.
- **Nœuds spéciaux** : fantôme (supprimé), masqué (blocage), verrouillé (compte privé), selon GAME_DESIGN §1.5. Rendu en §6.5.

### 2.5 Participer au Daily Drop

1. Entrées : bandeau mono `DAILY DROP · MAILLOT VINTAGE · 14:22:07` dans le feed (tap), onglet `DROP` du feed, onglet ARENA, ou notification de 19 h (si activée).
2. Écran Drop du jour (`/arena/drop/:date`) : la tenue racine G0 en grand, la pièce imposée marquée `IMPOSÉE`, un compte à rebours **réel**, puis `214 PARTICIPATIONS · PROFONDEUR 6`. CTA principal en bas : `MUTER LE DROP`.
3. Tap → **le choix de la pièce est sauté** (la pièce imposée est la pièce gardée, D-003) → builder (2.3 à partir du tap 3). La mutation complète se fait en **5 taps**.
4. Après publication : on voit sa place dans l'arbre du jour (« Ta G1 est la 215e branche ») et le bouton `MUTER UNE BRANCHE` (voir la question Q1 au §10).
5. À la clôture (24 h) : l'arbre est figé et un **bilan** est publié (`/arena/drop/:date/recap`) : plus longue branche, pièce la plus transmise après la pièce imposée, nombre de pays. Les Drops passés restent jouables hors fenêtre, avec le tag `HORS DÉLAI` (GAME_DESIGN §10).

- **Vide** (Drop pas encore révélé) : « Prochain Drop dans 02:14:09 » avec une seule action, `ME PRÉVENIR` (aucune fausse urgence). Avant 19 h, l'Arena montre le Drop de la veille et son bilan.
- **Chargement / erreur** : la racine est mise en cache dès sa publication (préchargement au réveil de l'app). En cas d'échec, `Réessayer`. Le compteur ne se fige jamais : il est calculé localement à partir de l'heure serveur.
- **Hors-ligne** : on peut muter le Drop en cache et la tenue part en file. Si elle arrive après la clôture, elle est publiée `HORS DÉLAI`, avec ce message au moment de publier : « Le Drop ferme dans 4 min. Hors réseau, ta tenue risque d'arriver après. »

### 2.6 Signaler et bloquer (2 taps, D-006 et PRODUCT US-9)

1. `⋯` sur un post, un profil ou une pièce → **la feuille s'ouvre directement sur les motifs** : `Nudité ou sexuel` · `Haine ou harcèlement` · `Mineur en danger` · `Spam ou faux compte` · `Contrefaçon ou droit d'image` · `Autre`.
2. Tap sur un motif : **le signalement est envoyé**. Un message apparaît : « Signalé. Merci, on regarde. » avec `Annuler` (5 s), suivi d'une proposition non insistante : `Bloquer @x aussi` / `Masquer cette tenue`.
3. Le motif `Autre` ouvre un champ facultatif de 280 caractères. `Mineur en danger` affiche en plus un lien vers une aide externe.
4. **Bloquer** (depuis le profil ou la feuille) : une confirmation en une phrase, « @x ne verra plus tes tenues, et toi les siennes. Il ou elle ne sera pas prévenu·e. », puis `BLOQUER`. Le compte disparaît immédiatement de tous les flux, et ses nœuds dans l'ADN deviennent « 1 nœud masqué ».
5. Débloquer : `/settings/blocked`.

- **Hors-ligne** : signalement et blocage sont mis en file. Le blocage est appliqué **localement tout de suite** (filtrage côté client) en attendant la confirmation serveur.
- **Erreur** : le message persiste avec `Réessayer`. On ne fait jamais perdre un signalement en silence.

---

## 3. Navigation et gestes

### 3.1 Barre basse

`FEED · EXPLORE · CREATE · ARENA · PROFILE`, avec une hauteur de **64 dp** plus l'encart système. Chaque cellule occupe 82 dp de large × 64 dp de haut. CREATE est central et visuellement distinct (forme pleine, selon la direction). Le rendu de chaque direction suit BRANDING §4.

| Onglet | Contenu MVP | Badge |
|---|---|---|
| FEED | Pour toi / Suivis / Drop | Aucun (pas de compteur de nouveautés, c'est un choix anti-addiction) |
| EXPLORE | Recherche, univers, arbres en éruption, records | — |
| CREATE | Hub : nouvelle tenue, brouillons, « Muter le Drop » | Point si un brouillon a moins de 24 h |
| ARENA | Daily Drop du jour, Drops passés, carte `BATTLE · BIENTÔT` (une seule ligne, sans date promise) | Point quand le Drop est révélé et pas encore joué |
| PROFILE | Profil, progression, cloche des notifications | Chiffre de notifications non lues (plafonné à `9+`) |

Un tap sur l'onglet actif remonte en haut de page (ou au post suivant non vu dans le feed). Le retour système Android dépile la branche courante, puis revient à FEED, puis ferme l'app après une confirmation « Encore une fois pour quitter ».

### 3.2 Gestes et leurs équivalents non gestuels (obligatoires)

| Écran | Geste | Effet | Alternative accessible |
|---|---|---|---|
| Feed | Balayage vertical aimanté | Post suivant ou précédent | Actions TalkBack « Post suivant / précédent ». Tap sur l'onglet actif = post suivant non vu. Pas de défilement automatique. |
| Feed | Double tap sur la photo | Like | Bouton Like du rail |
| Feed | Balayage vers la gauche | Ouvre l'ADN | Étiquette `G3`, frise, `⋯ → ADN` |
| Feed | Appui long sur la pièce héritée | Mini-ruban de sa lignée (GAME_DESIGN §1.6) | La ligne de nomenclature de la pièce est tappable et ouvre le même ruban |
| Feed | Appui long sur MUTER | **Non retenu au MVP** (le choix de la pièce est l'acte créatif). Si on le teste, ce sera un raccourci « reprendre la pièce la plus transmise ». | — |
| Builder | Glisser une pièce | Déplacement | Mode `AJUSTER` : flèches ↑↓←→ par pas de 4 dp (appui long = répétition) |
| Builder | Pincer / rotation à deux doigts | Taille et angle | Boutons `−` / `+` (±5 %), `↺` / `↻` (±5° ; appui long = 1°), `RÉINIT.` |
| Builder | Tap sur une pièce | Sélection | TalkBack : ordre de focus = ordre des cases |
| Builder | Secouer | **Non retenu** (annulation accidentelle) | Boutons Annuler / Rétablir |
| ADN | Pincer, glisser | Zoom, déplacement | Boutons `−` `+` `RECENTRER`, `VUE LISTE` |
| ADN | Double tap sur un nœud | Focus sur la lignée | Tap sur le nœud, puis `FOCUS` dans la fiche du nœud |
| Feuilles | Balayage vers le bas | Fermer | Bouton `FERMER` (×) en haut à droite et retour système |

**Mode « main gauche »** (Réglages > Accessibilité) : il inverse le rail d'actions, le bouton MUTER et la barre d'outils du builder. C'est peu coûteux (un `Directionality`-like local au layout) et utile pour un tiers des usages à une main.

---

## 4. Spécifications écran par écran (MVP)

### 4.1 Zones de pouce sur 412 × 915 dp (prise main droite, A56)

```
 y   0 ┌──────────────────────┐
       │ DIFFICILE            │  barre d'état, onglets du feed, recherche
   230 ├──────────────────────┤  → informations, actions rares
       │ ÉTIRÉE               │  photo, étiquette G, légende
   560 ├──────────┬───────────┤
       │ CONFORT  │ CONFORT+  │  rail d'actions (x > 330), MUTER (x 330–396, y 700–790)
   827 ├──────────┴───────────┤  barre basse 827–891, encart gestes 891–915
   915 └──────────────────────┘
```

Règles : (1) l'action principale de chaque écran est entre y = 640 et y = 827 ; (2) aucune action destructive dans la zone de confort (elle va dans `⋯`) ; (3) cibles ≥ **48 × 48 dp**, espacées d'au moins 8 dp. Un visuel peut être plus petit (icône de 24 dp, étiquette B de 72 × 40), mais sa **zone de toucher** est étendue à 48 dp minimum via un `Padding` transparent.

### 4.2 Feed (`/feed`)

**Hiérarchie** (lecture de haut en bas, actions de bas en haut) :
1. En-tête flottant (y 24–72) : onglets `POUR TOI · SUIVIS · DROP` (cibles de 48 dp de haut) et icône recherche. Le bandeau Daily Drop d'une ligne vient juste dessous (tappable, 48 dp de haut).
2. Photo de la tenue (selon la direction : bord à bord, fiche à 62 % ou collage à 72 %).
3. Étiquette `G3` et code de lignée `MT-7K2Q·G3·B2` en haut à gauche de l'image.
4. Bloc info en bas à gauche : auteur (avatar carré de 28 dp, pseudo, `SUIVRE`), légende (2 lignes), **nomenclature** (une ligne par pièce, la pièce héritée en tête avec le tampon `HÉRITÉE ×3`).
5. Rail droit (colonne d'environ 64 dp) : `LIKE` · `CRITIQUE` (3 tags) · `ENREGISTRER` · `⋯` (partager, ADN, signaler, bloquer, masquer) · **MUTER**, qui est le plus gros élément, en bas du rail et dans la zone CONFORT+.
6. Frise de lignée (au-dessus de la barre basse, 48 dp de haut, pleine largeur) : tap = ADN.

**Arbitrage du rail** : le brief en liste 8 actions (like, commenter, enregistrer, partager, suivre, ADN, muter, défier). Au MVP, `Défier` est retiré (c'est BATTLE, en V1 selon D-004) et `Partager` passe dans `⋯`. `ADN` sort du rail car il a déjà deux accès plus grands et plus explicites (l'étiquette G et la frise). On passe ainsi de 7 à 5 éléments, ce qui laisse MUTER sans concurrence visuelle.

**États** : squelette au ratio 9:16 avec frise grise ; fin de flux « Tu as tout vu depuis ta dernière visite » avec deux sorties, `EXPLORER` et `MUTER LE DROP` ; onglet Suivis vide avec le texte BRANDING §1 et 3 stylistes suggérés ; hors-ligne : les 20 derniers posts sont en cache avec le bandeau « Hors ligne · posts en cache ». Les likes sont mis en file, tandis que MUTER reste actif (le builder fonctionne hors ligne).

**Préchargement** : images des 3 posts suivants, plus les données des pièces du post courant et du suivant (pour que la feuille MUTER s'ouvre instantanément).

### 4.3 Choix de la pièce gardée (`/create/mutate/:parentId`)

- Titre (zone étirée) : « Quelle pièce tu gardes ? Une seule. »
- Rappel du parent : vignette de 72 dp avec `@auteur · G3`.
- Liste des tuiles de pièces principales (96 dp de haut, pleine largeur), triées par famille Haut → Couche → Bas → Sneakers. Chaque tuile montre la photo, le nom, la famille et le `×n` de survie si la pièce est déjà héritée. Un indice discret `LA PLUS TRANSMISE` apparaît sur celle qui a le plus long historique (aide à la décision, pas de pré-sélection).
- Accessoires en bas, désactivés, avec leur raison.
- `FERMER` en haut à droite. Le retour système ramène au post.
- Si la liste dépasse la hauteur d'écran (6 pièces principales), on défile. Les tuiles commencent à y = 280 pour que les premières soient atteignables.

### 4.4 Fit Builder — voir §5

### 4.5 Feuille de publication (`/create/:ctx/publish`)

Une feuille à 90 % de hauteur contient : aperçu (40 % de la hauteur), légende, univers (chips), interrupteur `Autoriser les mutations`, ligne de vérification mono et `PUBLIER Gn` (pleine largeur, 56 dp, en bas). En cas d'échec de la vérification locale, le bouton est remplacé par la liste des problèmes, chacun tappable et menant à la case fautive.

### 4.6 Fashion DNA — voir §6

### 4.7 Explore (`/explore`)

De haut en bas :
1. Champ de recherche, qui accepte pseudo, pièce ou code de lignée.
2. `ARBRES EN ÉRUPTION` : liste horizontale de cartes d'arbre (mini-frise, compteur de vitesse sur 24 h).
3. `TES UNIVERS` : les 3 choisis à l'onboarding.
4. `RECORDS` : plus longue survie, arbre le plus profond de la semaine.
5. `NOUVEAUX STYLISTES` : quota de découverte contre la monopolisation.

Le Gène du jour, les Pépites et le Musée arrivent en V1. Les résultats de recherche sont groupés en 3 sections (Stylistes, Lignées, Pièces), chacune limitée à 3 résultats avec un lien `Voir tout`.

### 4.8 Arena (`/arena`)

1. **Carte Drop du jour** : 60 % de la hauteur, avec la racine, la pièce imposée, le compteur, `MUTER LE DROP` en zone de confort.
2. Mission du jour (D-007), une ligne : `MISSION · MUTE UNE TENUE G3+ · +40 XP`.
3. Drops passés : liste de 7 jours avec vignette et bilan.
4. `BATTLE · BIENTÔT` : une ligne, non tappable ou menant à une explication. Pas de faux contenu.

### 4.9 Profil (`/profile`, `/u/:handle`)

- **En-tête magazine** (zone étirée) : bannière, avatar carré, pseudo, niveau (étiquette typographique avec traits, BRANDING §6.8), bio, ville uniquement si l'utilisateur l'a choisie, `SUIVRE` / `MODIFIER`.
- Ligne de stats en mono : `INFLUENCE 412 (?) · 38 TENUES · 7 ARBRES · 1,2K MUTÉS`. Le `(?)` ouvre la formule (D-008).
- Onglets : `TENUES` · `ARBRES INITIÉS` · `MUTATIONS` · `ENREGISTRÉS` (privé).
- Grille 3 colonnes de vignettes 9:16, avec le badge `G` en coin.
- Cloche et réglages en haut à droite pour mon profil. `⋯` (signaler, bloquer) pour un profil public.
- **Mineurs** : likes masqués, ville jamais affichée, mention « compte protégé » invisible aux autres (aucune stigmatisation).

### 4.10 Notifications (`/notifications`)

Les notifications sont groupées par jour, avec les mutations en premier :
- « @kenzo.fr a muté ton fit. Ton baggy noir passe en G3. » (vignette parent → enfant)
- Paliers de lignée.
- Drop.
- Abonnements.

Au-delà de 3 notifications par heure, on regroupe (« 5 mutations de ta veste »). Un tap ouvre le nœud dans l'ADN, focalisé sur la nouvelle branche, et non le post isolé : c'est le moment « ma création vit sans moi ». État vide : « Rien de neuf. Publie une tenue pour que quelqu'un la reprenne. »

### 4.11 Réglages et confidentialité

On utilise des listes simples à filets, avec des cellules de 56 dp. Les interrupteurs couvrent toute la ligne (toute la cellule est tappable). Les sections sont : Compte, Notifications (par type), Confidentialité (compte privé, autoriser les mutations par défaut, masquer les likes, ville), Accessibilité (mouvement réduit, main gauche, haptique, flash de changement de post, taille de texte de l'app), Comptes bloqués, Données (export), Suppression.

---

## 5. Fit Builder

### 5.1 Structure de l'écran (412 × 915)

```
 0   ┌ barre : ← FERMER   ·  G4 · MUTATION DE @nadia  ·  ↶ ↷ ┐  56 dp
 56  │                                                   │
     │      CANVAS flat lay 9:16  (412 × 600 dp env.)    │  grille magnétique 3 zones
     │   [HAUT]        [COUCHE]                          │  (haut / bas / chaussures)
     │   [BAS — 🔒 HÉRITÉE ×3]       [ACCESSOIRES ○ ○]    │  accessoires en satellites
     │   [SNEAKERS]                                      │
 656 ├ barre de cases (scroll horizontal) ─────────────── ┤  72 dp : HAUT ✓ · BAS 🔒 · SNEAKERS ○ · +COUCHE · +ACC
 728 ├ barre d'outils contextuelle (pièce sélectionnée) ──┤  56 dp : AJUSTER · DEVANT/DERRIÈRE · REMPLACER · RETIRER
 784 ├ compteur et action ────────────────────────────── ┤  56 dp : « 3/6 PRINCIPALES · 1 ACC. »   [ PUBLIER ]
 891 └ encart gestes ─────────────────────────────────── ┘
```

(Dans ce schéma, 🔒, ○ et ✓ représentent les **icônes** de l'interface, qui seront dessinées dans le jeu d'icônes de la direction. Ce ne sont pas des emojis.)

La barre basse de navigation est **masquée** dans le builder : on gagne 64 dp et on évite de quitter le builder par erreur. Pour sortir, on passe par `← FERMER`, qui propose `Garder en brouillon` / `Jeter` (le brouillon est déjà enregistré).

### 5.2 Cases par catégorie

- 4 familles principales (D-002) : **HAUT** (t-shirt, maillot, hoodie, pull), **COUCHE** (veste, manteau), **BAS** (jean, baggy, cargo, jogging, short), **SNEAKERS**. Plus **ACCESSOIRES** (casquette, bonnet, lunettes, sac, bijoux, divers).
- Cases obligatoires : HAUT **ou** COUCHE, BAS, SNEAKERS (une case « HAUT/COUCHE » se satisfait avec l'un ou l'autre). Une case pleine affiche une coche ; une case vide obligatoire affiche un cercle et un libellé en gras.
- Une famille peut contenir plusieurs pièces (layering) : `+ HAUT` ajoute un second haut. Le compteur `n/6 PRINCIPALES` bloque l'ajout à 6 (le bouton `+` est désactivé avec la raison au tap). Les accessoires sont limités à 4.
- **Pose « belle par défaut »** : chaque pièce arrive à une position, une échelle et un z-order prédéfinis par famille (haut en haut, bas au centre, sneakers en bas à droite, accessoires en satellites), selon BRANDING §5. Beaucoup d'utilisateurs ne toucheront jamais au placement libre, et c'est voulu.

### 5.3 Manipulation directe

| Action | Geste | Alternative | Détail |
|---|---|---|---|
| Sélection | Tap | Tap sur la case de la barre de cases | Poignées aux coins, cadre de sélection de 2 dp de la couleur `color.focus` |
| Déplacer | Glisser (en un seul mouvement, sans appui long préalable) | `AJUSTER` puis flèches, par pas de 4 dp | Aimant à la grille 4 dp, guides d'alignement centre/bords qui s'aimantent à moins de 6 dp, avec un `selectionClick` à l'aimantation |
| Redimensionner | Pincer | `−` / `+` (±5 %) | Bornes de 50 % à 200 % de l'échelle par défaut de la famille, pour qu'une sneaker ne dépasse jamais un hoodie (BRANDING §5) |
| Pivoter | Rotation à deux doigts | `↺` / `↻` ±5°, appui long ±1° | Aimantation à 0°, ±15° et ±90° (haptique) |
| Z-order | — | `DEVANT` / `DERRIÈRE` (un cran), appui long = premier ou dernier plan | Indicateur `PLAN 2/5` pendant le changement |
| Remplacer | — | `REMPLACER` ouvre le catalogue filtré sur la famille | Position, échelle et rotation conservées |
| Retirer | Glisser vers la zone `RETIRER` qui apparaît en bas pendant le déplacement | Bouton `RETIRER` | Aucune confirmation : l'action est annulable |
| Annuler / Rétablir | — | `↶` / `↷` en haut à droite (zone difficile, mais action fréquente : on les **duplique** dans la barre d'outils quand rien n'est sélectionné) | Pile de 50 pas (au-dessus de PRODUCT, qui en demande ≥ 20) ; un glissement compte pour un seul pas |
| Verrouiller | — | `VERROUILLER` dans la barre d'outils | Une pièce verrouillée par l'utilisateur ne bouge plus, mais reste retirable. Cette fonction est distincte du verrou d'héritage. Elle est classée V1 dans PRODUCT : on la garde au MVP seulement si elle ne coûte rien (c'est le même état que le verrou d'héritage). |
| Comparer au parent | Appui maintenu sur `PARENT` (barre haute, mode mutation) | Tap = bascule | Le parent apparaît en superposition à 40 % d'opacité. C'est la manière la plus simple de vérifier « j'ai bien tout changé ». |

**Performance** : chaque pièce est un `RepaintBoundary` affichant une image pré-décodée à la taille d'affichage (`cacheWidth`). Les transformations passent par `Transform` (sans re-layout). Les ombres sont précalculées par direction. Avec 10 objets, on vise 60 FPS sur A56.

### 5.4 Pièce héritée (mode mutation)

- Elle est posée en premier, à sa place de famille, avec les **4 signaux** : un **cadenas** dans un coin, le **tampon** `HÉRITÉE ×3` (texte), un **contour de forme propre à la direction** (A : liseré plein ; B : pointillés 3/3 ; C : scotch) et la couleur `color.inherited`.
- Elle **peut** être déplacée, redimensionnée et pivotée. Elle **ne peut pas** être retirée ni remplacée : ces boutons sont remplacés par `CHANGER DE PIÈCE GARDÉE` (qui revient au choix, §2.3).
- Le Remplacer/Retirer est remplacé, et non simplement désactivé, ce qui évite le bouton grisé mystérieux.
- Sa case dans la barre de cases porte un cadenas à la place de la coche.
- Lecteur d'écran : « Cargo beige, Dickies. Pièce héritée de @nadia, génération 3. Verrouillée : tu peux la déplacer, pas la retirer. »

### 5.5 Validation 3 à 6

Le compteur en bas à gauche, en mono, reste toujours visible : `3/6 PRINCIPALES · 1/4 ACC.`. Le bouton `PUBLIER` a 3 états :

| État | Libellé | Action |
|---|---|---|
| Incomplet | `IL MANQUE UN BAS` (le premier manque, par ordre de priorité) | Le tap ouvre la case manquante : le bouton reste utile même avant d'être « valide » |
| Interdit (rare : une pièce du parent a été réintroduite via un upload identique, par exemple) | `2 PIÈCES DU PARENT` | Le tap sélectionne la pièce fautive avec le message de BRANDING : « Garde exactement 1 pièce. Là tu en gardes 2. » |
| Valide | `PUBLIER` | Ouvre la feuille de publication |

---

## 6. Fashion DNA

### 6.1 Trois vues, un seul modèle

| Vue | Pour qui | MVP | Contenu |
|---|---|---|---|
| **Lignée (spine)**, par défaut | Tout le monde | ✅ | Chemin G0 → nœud courant, vertical, pièce héritée alignée sur une colonne fixe (l'œil voit **la pièce qui ne bouge pas**). Pastilles `+N BRANCHES` à chaque maillon. |
| **Arbre** | Curieux, créateurs | ✅ avec LOD (indispensable : les arbres du Drop dépasseront 200 nœuds dès la bêta) | Graphe complet, avec zoom, déplacement, LOD et agrégation |
| **Liste** | Lecteurs d'écran, gros caractères, faible réseau | ✅ | Liste par génération (titres `GÉNÉRATION 3 · 41 TENUES`), triée par descendants, avec la même fiche de nœud |

**Écart avec PRODUCT** : PRODUCT place le zoom/pan hors MVP. Je le remets, mais **borné** : le Daily Drop (D-003) produit mécaniquement des arbres larges, et une vue Lignée seule cacherait 95 % du contenu du jour. En revanche, la comparaison libre de deux générations reste en V1.

### 6.2 Disposition de l'arbre

- Orientation **verticale** : G0 en haut, une rangée par génération (cohérent avec le défilement vertical du feed et le pouce).
- Disposition « tidy tree » (Reingold-Tilford) calculée **côté serveur ou dans un isolate**, jamais sur le thread UI. Les positions sont mises en cache par version d'arbre.
- La **lignée dominante** (GAME_DESIGN §2.1) est tracée avec un trait épais (`stroke.lineage.strong`), les autres avec un trait fin.
- La **pièce suivie** : par défaut, celle du nœud d'entrée. Les arêtes où elle est transmise prennent `color.inherited`, avec un motif (tirets) pour l'accessibilité. Le filtre `SUIVRE UNE AUTRE PIÈCE` permet de changer.

### 6.3 Lisibilité à 1 000 nœuds : niveaux de détail (LOD) et agrégation

| Niveau | Échelle | Rendu d'un nœud | Ce qui reste lisible |
|---|---|---|---|
| **L0 Vue d'ensemble** | < 0,25 | Aucun nœud. Une **bande par génération** dont la largeur est proportionnelle au nombre de nœuds (silhouette de l'arbre), avec le compteur `G7 · 128` | Forme globale, profondeur, génération « explosive » |
| **L1 Structure** | 0,25 à 0,6 | Points de 6 dp. Les arêtes sont simplifiées. Les **branches agrégées** apparaissent comme une pastille `+37` | Lignée dominante, gros sous-arbres |
| **L2 Vignettes** | 0,6 à 1,5 | Vignettes de 40 dp (image basse définition de 64 px), étiquette G | Tenues reconnaissables |
| **L3 Fiche** | > 1,5 | Carte de nœud : vignette de 96 dp, `@auteur`, pièce héritée nommée, `n descendants` | Tout |

**Règles d'agrégation** :
- Pour chaque nœud, on affiche les **k = 3 enfants** qui ont le plus de descendants, ainsi que tout enfant contenant le nœud focalisé ou un nœud de l'utilisateur. Les autres sont regroupés en **un nœud cluster** `+N` (N = nombre d'enfants regroupés et, en sous-texte, leurs descendants). Un tap sur un cluster le déplie par pages de 10.
- Un sous-arbre de moins de 3 descendants, à plus de 2 générations du focus, est réduit à un trait court (« brindille »).
- Le serveur renvoie un **arbre fenêtré** : les ancêtres, k enfants par nœud jusqu'à la profondeur d+4 autour du focus, et les compteurs agrégés. Le reste est chargé à la demande quand le viewport s'en approche (contrat à définir avec 05 et 09 : `GET /lineage/:rootId/window?focus=&depth=&k=`).
- Au-delà de G50, l'arbre est replié par segments de 10 générations (GAME_DESIGN §1.4).

**Rendu** : un seul `CustomPainter` pour les arêtes et les points (L0–L1). Les widgets ne sont utilisés qu'en L2–L3, et uniquement pour les nœuds visibles (élimination par viewport). On maintient au maximum environ 60 vignettes montées. Le zoom/pan utilise `InteractiveViewer` avec des bornes et `constrained: false`.

### 6.4 Interactions

- **Zoom/pan** : pincer et glisser, double tap sur le vide pour zoomer ×2. Boutons en bas à droite : `−` `+` `RECENTRER` (revient au focus). Une **mini-carte** (96 × 96 dp, en haut à droite) montre la silhouette L0 et le viewport. Un tap dessus y déplace la vue.
- **Focus sur une lignée** : tap sur un nœud → fiche en bas (35 % de hauteur) avec `OUVRIR` · `FOCUS` · `MUTER`. `FOCUS` estompe tout ce qui n'est ni ancêtre ni descendant du nœud (opacité 0,2) et recentre la vue. Un fil d'Ariane en haut (`G0 › G1 › … › G4`) permet de remonter.
- **Comparaison de 2 générations** :
  - MVP : une version **adjacente** seulement, depuis la vue Lignée : `AVANT/APRÈS` entre un maillon et son parent, avec un curseur horizontal. La pièce héritée reste à la même position, et les pièces changées sont listées (`−` sortie / `+` entrée).
  - V1 : deux nœuds quelconques, choisis par sélection longue de A puis B, ou via `COMPARER` dans la fiche.
- **Replay animé** (`/lineage/replay`) : G0 → nœud courant, sur un rythme de 1,2 s par génération (8 s maximum : au-delà, on accélère). La **pièce héritée reste immobile** pendant que les autres sortent et entrent (signature BRANDING §6.7). Les compteurs défilent en mono. Commandes : pause, ◀ ▶ (génération précédente ou suivante) et vitesse ×1/×2. En mouvement réduit, il s'agit d'un diaporama manuel avec fondu de 100 ms et défilement automatique désactivé.
- **Export poster 9:16** : rendu **dans l'app** (`RepaintBoundary.toImage` à 1080 × 1920, PNG de 2 Mo maximum, PRODUCT US-12). Il contient le glyphe, la frise G0 → Gn (8 maximum, ellipse « … » au-delà), la pièce héritée au centre, le compteur de survie, le code de lignée, le pseudo et un QR ou lien court. Aperçu plein écran avec 2 variantes : `LIGNÉE` (chemin) et `PIÈCE` (« ton cargo a survécu 7 générations », D-009). Ensuite `PARTAGER` (feuille système) / `ENREGISTRER`. Les **mineurs** sont anonymisés par défaut (`@styliste` → `UN·E STYLISTE`), avec un interrupteur visible pour l'auteur sur sa propre tenue seulement si la politique validée par 12 l'autorise (voir Q4).

### 6.5 Nœuds spéciaux

| Nœud | Rendu | Libellé TalkBack |
|---|---|---|
| Fantôme (supprimé ou modéré) | Silhouette grise de catégorie, contour en tirets, `STYLISTE ANONYME` | « Tenue supprimée, génération 2. Elle transmettait le baggy noir. » |
| Masqué (blocage) | Petit carré plein, sans vignette, avec `1 NŒUD MASQUÉ` | « Un nœud masqué » |
| Verrouillé (compte privé) | Vignette floutée, la génération et la pièce héritée restent visibles | « Tenue d'un compte privé, génération 3, garde le cargo » |
| Racine du Drop | Liseré complet autour du `G0` (BRANDING §6.1) avec l'étiquette `DROP 18/12` | — |
| Mes nœuds | Coin marqué d'un triangle de `color.text` | « Ta tenue » |

---

## 7. Design system agnostique

### 7.1 Tokens

Les noms sont sémantiques (rôle) et ne décrivent jamais la valeur. La source unique est un fichier `tokens/{a,b,c}.json` (format proche de W3C Design Tokens), qui génère du Dart (`build_runner`). La propriété du contrat revient à l'Architecte (05), conformément à DECISIONS.

**Couleurs** : `color.bg`, `color.surface1`, `color.surface2`, `color.surfaceSunken`, `color.line`, `color.lineSubtle`, `color.text`, `color.textMuted`, `color.onAccent`, `color.accent` (MUTER, action unique), **`color.inherited`** (pièce héritée ; peut être égal à accent), `color.inheritedText` (version texte à 4,5:1 minimum, voir §9), `color.lineage` (arêtes, frise), `color.lineageStrong`, `color.live` (Arena, compte à rebours), `color.success`, `color.error`, `color.warning`, `color.focus`, `color.scrim` (voile photo), `color.ghost` (nœud fantôme), `color.disabled`.

**Typographie** : `type.display`, `type.h1`, `type.h2`, `type.h3`, `type.editorial`, `type.body`, `type.small`, `type.label` (mono, capitales), `type.stat` (mono, chiffres tabulaires), `type.generation` (l'étiquette G, typo titre), `type.annotation` (C seulement, ou `null`).

**Espacements (base 4)** : `space.0` = 0 · `space.1` = 4 · `space.2` = 8 · `space.3` = 12 · `space.4` = 16 · `space.5` = 20 · `space.6` = 24 · `space.8` = 32 · `space.10` = 40 · `space.12` = 48 · `space.16` = 64. Les marges latérales (`layout.margin` : A 16, B 12, C 14) et les gouttières sont des tokens de layout séparés. Les valeurs 12 et 14 sortent de la base 4 stricte (14) : on accepte cette exception par direction, ou on arrondit C à 16 (recommandé).

**Rayons** : `radius.none` = 0 (défaut des 3 directions), `radius.sm` (champs, A/B = 0, C = 0 avec masque irrégulier), `radius.round` (C : tampon MUTATE uniquement), `radius.avatar` = 0.

**Mouvement** : `motion.duration.micro` / `.standard` / `.screen` / `.emphasis` ; `motion.easing.out` / `.in` / `.emphasis` ; `motion.spring.ui` / `.signature` (pendule B, tampon C) ; `motion.stepFps` (C : 12, sinon `null`).

**Élévation** : le brief exclut les ombres douces empilées, donc l'élévation est un **niveau de couche**, pas une ombre : `elevation.0` (plat) · `elevation.1` (séparé par `color.line`) · `elevation.2` (feuille : `color.surface1` + filet + `color.scrim` derrière) · `elevation.3` (dialogue ou toast : plus filet épais 2 dp). Une direction peut ajouter une ombre dure (A : aucune ; B : ombre courte sur les pièces détourées uniquement ; C : décalage de « papier » de 2 dp).

**Traits** : `stroke.hairline` (A : 1 ; B : 0,75 ; C : 1), `stroke.focus` = 2, `stroke.lineage` / `.lineageStrong`, `stroke.inheritedPattern` (plein, tirets 3/3, scotch).

**Signature** (tokens de composants, là où les directions diffèrent par la forme) : `signature.mutateButton` (enum `square | tag | stamp`), `signature.inheritedMarker` (`outline | dashedCallout | tape`), `signature.cardStyle` (`hairline | cell | paper`), `signature.texture` (`grain | paperNoise | toner | none`), `signature.navStyle`.

### 7.2 Remplissage par direction

| Token | A AFTERHOURS | B SPECIMEN | C TONER |
|---|---|---|---|
| color.bg | `#080808` | `#ECEBE5` | `#D6D2C8` |
| color.surface1 / 2 | `#121212` / `#202020` | `#F7F6F2` / `#E2E0D8` | `#F4F1E8` / `#D6D2C8` |
| color.line / lineSubtle | `#202020` / `#2C2C2A` (décoratif) | `#111111` / `#B9B7AE` (décoratif) | `#0D0D0D` / `#4D4A44` |
| color.text / textMuted | `#F5F5F0` / `#8E8E87` | `#111111` / `#5E5D57` | `#0D0D0D` / `#4D4A44` |
| color.accent | `#C3FF00` | `#FF4F00` | `#FF48B0` |
| color.onAccent | `#080808` | **`#111111`** (correction §9 ; BRANDING disait `#FFFFFF`) | `#0D0D0D` |
| color.inherited | `#C3FF00` | `#FF4F00` (graphisme) | `#FF48B0` (graphisme) |
| color.inheritedText (nouveau) | `#C3FF00` | **`#B83800`** (proposé) | **`#A3005E`** (proposé) |
| color.lineage | `#6A6A64` (proposé ; `#4A4A46` échoue) | `#2340FF` (clair) / `#6F83FF` (sombre, proposé) | `#005A91` (texte) / `#0078BF` (graphisme large) |
| color.live | `#FF3D2E` | `#FF4F00` | `#FFE800` (fond) + texte `#0D0D0D` |
| color.success / error / warning | `#C3FF00` / `#FF3D2E` / `#FFB020` | `#00704A`* / `#B81E33`* / `#8A5F00`* (texte) | `#00663F`* / `#B3192B`* / fond `#FFE800` + texte `#0D0D0D` |
| color.focus | `#F5F5F0`, 2 dp | `#2340FF`, 2 dp | `#0078BF`, 2 dp en tirets |
| color.scrim | `#080808` de 0 à 72 % | `#ECEBE5` à 0 % (aucune photo sous du texte) | `#F4F1E8` (feuille scotchée opaque) |
| type.display / generation | Anton | Archivo wdth 62 / 900 | Anybody wdth 50 / 900 |
| type.body | Inter Tight 15/1.4 | IBM Plex Sans 15/1.45 | Space Grotesk 15/1.4 |
| type.label / stat | JetBrains Mono | IBM Plex Mono | Space Mono |
| type.editorial | Instrument Serif italique | Newsreader italique | Special Elite |
| motion.duration (micro / std / screen) | 120 / 240 / 360 | 160 / 260 / 420 | 90 / 200 / 320 |
| motion.easing.out | `(.2,.8,.2,1)` | `(.3,0,0,1)` | `(.5,0,.1,1)` |
| motion.spring.signature | `k=420, c=32` | pendule `k=180, c=9` | tampon `k=600, c=18` |
| signature.mutateButton | `square` 64 | `tag` 72×40 (zone de toucher 72×48) | `stamp` Ø68 |
| signature.inheritedMarker | `outline` 2 dp (et non 1 px) | `dashedCallout` 2 dp avec ① | `tape` + contour `#0D0D0D` 2 dp |

\* Valeurs corrigées proposées pour le **texte** ; les teintes BRANDING d'origine restent utilisables pour les icônes et les grandes surfaces quand elles atteignent 3:1 (voir §9). À valider par 03.

### 7.3 Composants (variantes et états)

États communs : `default` · `pressed` · `focused` (contour `color.focus` de 2 dp, jamais supprimé) · `disabled` (avec la raison au tap si l'utilisateur peut y remédier) · `loading` · `error`.

| Composant | Variantes | États spécifiques |
|---|---|---|
| **MutateButton** | `rail` (feed), `bar` (Arena ou ADN, pleine largeur), `compact` (fiche de nœud) | `available` · `alreadyMutated` (montre « TA G4 », ouvre ta mutation) · `closed` (mutation désactivée) · `offlineQueued` (petit indicateur d'horloge) |
| **GenerationTag** | `post`, `node`, `poster` | `root` (G0 avec liseré) · `drop` · `ghost` |
| **InheritedStamp** | `inline` (nomenclature), `canvas`, `poster` | Contient toujours du texte (`HÉRITÉE ×n`) et une icône de cadenas |
| **LineageStrip** (frise) | 5 nœuds (feed), n nœuds (poster) | `current` · `ancestor` · `ghost` · `truncated` (…) |
| **LineageCode** | `MT-7K2Q·G3·B2` | `copyable` (appui long ou bouton → copie, toast) |
| **SurvivalCounter** | `CARGO · 6 GÉN. · 4 PAYS · 11 STYLISTES` | — |
| **OutfitPost** | `feed`, `detail`, `grid` (vignette) | `skeleton` · `blurredPrivate` · `ghost` · `moderated` |
| **PieceRow** (nomenclature) | `parent`, `builder`, `picker` (tuile de 96 dp) | `inherited` · `forbidden` (pièce du parent) · `secondary-disabled` |
| **GarmentTile** (catalogue) | `grid` (2 colonnes), `suggestion` (en ligne) | `selected` · `forbidden` · `uploadPending` · `moderationRejected` |
| **BuilderSlot** | par famille | `empty-required` · `empty-optional` · `filled` · `locked-inherited` · `full` |
| **CanvasItem** | — | `selected` (poignées) · `locked-user` · `locked-inherited` · `dragging` · `snapping` |
| **ActionRailItem** | like, critique, enregistrer, `⋯` | `active` (plein) · compteur masqué (mineur ou choix de l'auteur) |
| **Buttons** | primaire, secondaire, tertiaire, destructif, icône | 48 dp de haut minimum (B : 44 visuels, zone de toucher 48 ; C : 40 visuels, zone de toucher 48) |
| **Tabs** | texte (feed), segment (ADN : Lignée/Arbre/Liste) | `selected` signalé par un soulignement **et** une graisse (pas seulement la couleur) |
| **BottomNav** | 5 cellules | `selected` · `badgeDot` · `badgeCount` |
| **Sheet** | `peek` (35 %), `half`, `full` | Poignée et bouton FERMER |
| **Toast / Snackbar** | info, succès, erreur | Avec action `Annuler` (5 s, prolongée si TalkBack est actif) |
| **Chip** | filtre, univers, tag de critique | `selected` avec une coche visible |
| **Countdown** | `banner`, `hero` | `closed` (« FERMÉ ») · `upcoming` |
| **LevelBadge** | Rookie→Legend : mono + 1 à 6 traits | — |
| **EmptyState** | texte et **une** action | — |
| **Banner** | `offline`, `queued`, `stale` | — |
| **DnaNode** | L1 point, L2 vignette, L3 carte, `cluster +N` | `focused` · `dimmed` · `ghost` · `masked` · `locked` · `mine` |
| **Avatar** | carré 24 / 28 / 40 / 96 | `anonymized` |

### 7.4 Correspondance avec Flutter (`ThemeExtension`)

```dart
@immutable
class MutationColors extends ThemeExtension<MutationColors> {
  final Color bg, surface1, surface2, surfaceSunken, line, lineSubtle,
      text, textMuted, accent, onAccent, inherited, inheritedText,
      lineage, lineageStrong, live, success, error, warning, focus,
      scrim, ghost, disabled;
  // copyWith + lerp (Color.lerp champ à champ) générés
}
class MutationType extends ThemeExtension<MutationType> { /* TextStyle display…generation */ }
class MutationMotion extends ThemeExtension<MutationMotion> {
  final Duration micro, standard, screen, emphasis; final Curve out, inCurve, emphasisCurve;
  final SpringDescription springUi, springSignature; final int? stepFps;
  MutationMotion reduced() => /* durées 0 ou 100 ms, ressorts → Curves.linear, stepFps null */;
}
class MutationShape extends ThemeExtension<MutationShape> { /* radius, strokes, elevation */ }
class MutationSignature extends ThemeExtension<MutationSignature> {
  final MutateButtonStyle mutateButton; final InheritedMarkerStyle inheritedMarker;
  final CardStyle card; final TextureStyle texture; final NavStyle nav;
}
extension MutationThemeX on BuildContext {
  MutationColors get mc => Theme.of(this).extension<MutationColors>()!;
  MutationMotion get motion { final m = Theme.of(this).extension<MutationMotion>()!;
    return MediaQuery.disableAnimationsOf(this) || /* réglage app */ false ? m.reduced() : m; }
}
```

**Règles** :
1. Le `ColorScheme` Material est **dérivé** des tokens (`primary` = accent, `onPrimary` = onAccent, `surface` = surface1, `outline` = line, `error` = error), pour que les widgets Material par défaut (dialogues, sélecteurs de date) ne trahissent pas la direction.
2. **Aucune valeur en dur dans les widgets** : une règle de lint (`custom_lint`) interdit `Color(0x…)`, `Duration(milliseconds:)` et `EdgeInsets` littéraux hors de `lib/design_system/`.
3. Les tokens `signature.*` sélectionnent des **implémentations** de composant (`MutateButton` délègue à `_SquareMutate`, `_TagMutate` ou `_StampMutate`). Les 3 prototypes partagent donc **tous** les écrans et ne diffèrent que par 3 fichiers de thème plus 3 implémentations par composant signature. C'est ce qui permet à luca de comparer « le même post » (D-013).
4. B propose un mode sombre : `ThemeMode` choisit entre `specimenLight` et `specimenDark`. Le `lerp` permet une transition propre.
5. Polices embarquées (pas de téléchargement `google_fonts` à l'exécution, pour le hors-ligne et la stabilité du premier rendu).

---

## 8. Micro-interactions et haptique

Les durées sont exprimées en **tokens**. Les valeurs entre parenthèses sont celles de A / B / C. L'haptique est désactivable (Réglages > Accessibilité) et n'est jamais la seule information transmise.

| # | Moment | Séquence | Durée | Courbe | Haptique (Flutter) | Mouvement réduit |
|---|---|---|---|---|---|---|
| 8.1 | **MUTER (tap)** | Pression : écrasement visuel (A : descente de 2 dp et jambe +6 ; B : redressement de l'étiquette ; C : tampon à 0,86). Relâchement : le post s'ouvre vers la feuille de choix, la photo du parent rétrécit vers le haut (Hero) et les tuiles de pièces montent en cascade, décalées de 30 ms. | micro (120/160/90), puis screen (360/420/320) | `easing.out` / `spring.signature` | Pression : aucune ; relâchement : `mediumImpact` (C : `heavyImpact`) | Fondu de la feuille en 100 ms, aucun déplacement ; haptique conservée |
| 8.2 | **Choix de la pièce** | La tuile choisie s'agrandit, les autres s'estompent à 0,2, et la pièce vole vers sa case sur le canvas (Hero). Le cadenas se « ferme » (rotation de l'anse sur 2 images). | screen | `easing.emphasis` | `selectionClick` à la sélection, `lightImpact` à la fermeture du cadenas | Coupe directe vers le builder avec la pièce en place ; le cadenas est fermé d'emblée |
| 8.3 | **Like** | L'icône passe en plein, échelle 1 → 1,15 → 1, et le compteur roule d'un cran (rouleau mono). Double tap : icône à l'endroit du doigt, 400 ms puis disparition. | micro + standard | `spring.ui` | `lightImpact` | Bascule immédiate plein/vide, compteur sans animation |
| 8.4 | **Naissance d'une génération** (publication) | 1) La frise de lignée apparaît en bas ; 2) un trait **se dessine** du dernier nœud vers un nouveau nœud (dashoffset) ; 3) le nouveau nœud apparaît et prend `color.accent` ; 4) `G3 → G4` roule (rouleau mono) ; 5) message « G4 publiée. Le cargo continue. » | 900 ms au total (240 + 300 + 120 + 240) | `easing.out`, puis `spring.ui` sur le nœud | Signature par direction : A `heavyImpact` puis `lightImpact` à +90 ms ; B 3 × `selectionClick` espacés de 60 ms ; C 2 × `heavyImpact` à +120 ms | Le nœud final et `G4` sont affichés d'emblée, avec un fondu de 100 ms et le même haptique |
| 8.5 | **Pièce héritée, apparition sur un post** | Le tampon `HÉRITÉE ×3` se « pose » 200 ms après l'arrêt du post (A : fondu et opacité ; B : le trait du repère ① se dessine ; C : le scotch tombe en 3 images à 12 fps) | standard | `easing.out` | Aucune (changement de post : A rien, B `selectionClick`, C `lightImpact`) | Tampon statique |
| 8.6 | **Toucher une pièce héritée** (appui long dans le feed) | Mini-ruban de lignée qui se déroule horizontalement depuis la pièce : G1 → G3, en vignettes de 32 dp | standard | `easing.out` | `lightImpact` | Ruban affiché sans déroulé |
| 8.7 | **Tentative de retirer la pièce héritée** (glisser vers RETIRER) | La zone RETIRER refuse : la pièce revient à sa place par ressort, le cadenas tremble 2 fois (±3°) et une info-bulle apparaît : « Pièce héritée : elle reste. » | 300 ms | `spring.ui` | `heavyImpact` léger, ou à défaut `vibrate` de 30 ms | Retour sans ressort, info-bulle |
| 8.8 | **Aimantation** (grille, angles) | Le guide d'alignement apparaît en `color.focus` | 80 ms | linéaire | `selectionClick` | Inchangé (pas de mouvement) |
| 8.9 | **Changement de post** | Défilement aimanté vertical ; A : flash blanc à 8 % pendant 60 ms (désactivable, et **désactivé par défaut si le mouvement réduit est actif** : risque photosensible faible, mais inutile) | screen | physique de défilement par défaut | Voir 8.5 | Défilement conservé (il est piloté par l'utilisateur), flash supprimé |
| 8.10 | **Pendule de l'étiquette (B)** | Amplitude proportionnelle à la vitesse de défilement, 6° maximum | — | `spring.signature` | — | Étiquette fixe à −4° (BRANDING) |

**Règle de budget** : au plus une animation « signature » visible à la fois, et aucune boucle infinie à l'écran sauf la démonstration de l'onboarding (qui s'arrête après 3 cycles).

---

## 9. Accessibilité

### 9.1 Contrastes calculés (WCAG 2.x)

Seuils AA : **4,5:1** pour le texte normal, **3:1** pour le gros texte (≥ 24 dp, ou ≥ 18,7 dp en gras) et pour les éléments graphiques porteurs de sens (icônes, contours, traits de lignée).

**A — AFTERHOURS**

| Couple | Ratio | Verdict |
|---|---|---|
| Texte `#F5F5F0` / bg `#080808` | 18,31 | ✅ |
| Texte secondaire `#8E8E87` / bg `#080808` · `#121212` · `#202020` | 6,07 · 5,68 · 4,94 | ✅ |
| Accent `#C3FF00` / bg (texte et graphisme) | 16,81 | ✅ |
| `#080808` sur `#C3FF00` (tampon HÉRITÉE, MUTATE) | 16,81 | ✅ |
| Erreur / live `#FF3D2E` / bg | 5,68 | ✅ |
| Avertissement `#FFB020` / bg | 10,95 | ✅ |
| Frise, nœuds inactifs `#4A4A46` / bg | **2,25** | ❌ graphisme porteur de sens → **`#6A6A64` (3,68)** |
| Filet `#2C2C2A` / bg | 1,43 | ⚠️ acceptable seulement en décoratif ; jamais comme bordure de champ |
| `#F5F5F0` sur la pire photo (blanc) sous voile à 72 % (`#4D4D4D`) | 7,73 | ✅ |
| `#8E8E87` sur la même zone | **2,56** | ❌ → pas de texte secondaire gris sur photo : utiliser `#F5F5F0` à 100 % avec une graisse plus faible |
| Étiquette `G3` et en-tête en **haut** de photo (aucun voile prévu) | Non garanti | ❌ → ajouter un voile haut de 0 à 55 % (pire cas : 4,09 en Anton 56 = gros texte ✅) |

**B — SPECIMEN**

| Couple | Ratio | Verdict |
|---|---|---|
| Texte `#111111` / papier `#ECEBE5` · surface `#F7F6F2` | 15,81 · 17,46 | ✅ |
| Secondaire `#5E5D57` / `#ECEBE5` · `#F7F6F2` · `#E2E0D8` | 5,53 · 6,11 · 5,00 | ✅ |
| **Texte blanc sur l'accent `#FF4F00`** (label MUTATE, 12 pt) | **3,30** | ❌ pour le texte normal. BRANDING l'autorise « en gras ≥ 14 pt », mais en WCAG, 14 pt gras ≈ 18,7 dp, donc le label de 12 et le `KEEP 1` de 9 échouent → **texte `#111111` sur orange (5,73)**, ou orange assombri `#D64000` pour garder le blanc (4,57) |
| Accent `#FF4F00` en graphisme sur papier (pointillé de pièce héritée, nœud courant) | **2,76** | ❌ (< 3:1) → contour doublé d'un filet `#111111`, ou épaissi avec un halo sombre ; texte accent → `#B83800` (4,88) |
| Cobalt `#2340FF` / papier | 5,41 | ✅ |
| Cobalt `#2340FF` / fond sombre `#141413` (mode sombre B) | **2,85** | ❌ → `#6F83FF` (5,59) |
| Ligne héritée de la nomenclature `#111111` sur orange à 12 % (`#EED8CA`) | 13,77 | ✅ (mais le fond à 12 % seul ne se distingue pas du papier : ajouter le repère ① texte, ce qui est déjà prévu) |
| Succès `#00875A` / papier | **3,81** | ❌ texte normal → `#00704A` (5,15) |
| Erreur `#D7263D` / papier | **4,15** | ❌ texte normal → `#B81E33` (5,37) |
| Avertissement `#E8A100` / papier | **1,85** | ❌ même en graphisme → `#8A5F00` pour le texte (4,73), ou usage en fond avec texte `#111111` |
| Filet léger `#B9B7AE` / papier | 1,68 | ⚠️ décoratif seulement |
| Mode sombre `#ECEBE5` / `#141413` ; accent / `#141413` | 15,43 ; 5,59 | ✅ |

**C — TONER**

| Couple | Ratio | Verdict |
|---|---|---|
| Encre `#0D0D0D` / papier journal `#D6D2C8` · feuille `#F4F1E8` | 12,88 · 17,21 | ✅ |
| Secondaire `#4D4A44` / `#D6D2C8` · `#F4F1E8` | 5,85 · 7,82 | ✅ |
| `#0D0D0D` sur le rose `#FF48B0` (surligné de pièce héritée, tampon) | 6,30 | ✅ |
| Rose `#FF48B0` en graphisme sur `#D6D2C8` · `#F4F1E8` | **2,04 · 2,73** | ❌ → l'héritage ne peut pas reposer sur le rose : scotch et contour `#0D0D0D` de 2 dp, avec le texte `← HÉRITÉ` ; texte rose → `#A3005E` (5,12) |
| Bleu riso `#0078BF` / `#D6D2C8` (lignée, liens, annotation) | **3,13** | ⚠️ OK en graphisme et en gros texte ; ❌ texte normal → `#005A91` (4,85) |
| Bleu riso sur feuille `#F4F1E8` | **4,19** | ❌ texte normal |
| Jaune `#FFE800` + texte `#0D0D0D` (Drop, Dymo) | 15,54 | ✅ |
| Jaune `#FFE800` comme graphisme sur `#D6D2C8` (surlignage d'onglet actif) | **1,21** | ❌ → l'onglet actif doit aussi être signalé par la graisse et un soulignement noir |
| Succès `#00A95C` · erreur `#F15060` / `#D6D2C8` | **2,04 · 2,30** | ❌ → `#00663F` (4,68) · `#B3192B` (4,50) |
| Texte sur photo tramée et décalée | Non garanti | ❌ → le texte est toujours sur une feuille opaque `#F4F1E8` (c'est déjà la règle C pour le bloc info, mais **l'annotation au marqueur bleu posée sur la photo** échoue : la poser sur une bande de papier) |

**Synthèse** : A passe presque tout (2 corrections mineures). B a **un échec bloquant de marque** : le texte blanc du bouton MUTATE, plus les couleurs d'état. C a les **échecs les plus structurels** (l'accent rose et les couleurs d'état sont inutilisables seuls sur papier journal). Aucun ne disqualifie une direction si les corrections ci-dessus sont acceptées par 03. Je les ai intégrées au tableau des tokens (§7.2), sous les noms `color.inheritedText` et `color.lineage`.

### 9.2 Lecteurs d'écran (TalkBack / VoiceOver)

- **Post (feed)** : un seul nœud `Semantics` de résumé, lu en premier : « Tenue de @kenzo.fr, génération 3 de la lignée MT-7K2Q. Garde le cargo beige de @mia_lx, hérité depuis 3 générations. 3 pièces : hoodie gris Champion, cargo beige Dickies, TN noires Nike. » Il est suivi des actions dans l'ordre : Muter, Like, Critique, Enregistrer, Plus d'options. Des **actions personnalisées** (`customSemanticsActions`) donnent accès à « Ouvrir la lignée », « Post suivant » et « Post précédent ».
- **MutateButton** : « Muter cette tenue. Garde une seule pièce. 128 mutations. » En état déjà muté : « Tu as déjà muté cette tenue. Ouvrir ta G4. »
- **Pièce héritée** (canvas) : voir §5.4. **Pièce interdite** (catalogue) : « Baggy noir, indisponible : déjà dans la tenue parente, une seule pièce peut survivre. »
- **Builder** : chaque pièce sur le canvas est focalisable, avec des actions « Déplacer vers le haut / le bas / la gauche / la droite », « Agrandir », « Réduire », « Pivoter », « Mettre devant » et « Retirer ». L'état `PUBLIER` annonce ce qui manque.
- **ADN** : la vue Liste est proposée **automatiquement** quand un lecteur d'écran est actif (avec possibilité de revenir à l'arbre). Chaque nœud est annoncé ainsi : « G4, @kenzo.fr, garde le cargo beige, 12 descendants. »
- **Compte à rebours** : il n'est pas annoncé chaque seconde (`liveRegion` seulement aux paliers 1 h, 10 min et clôture).
- Le **replay** propose une description texte de chaque génération (« G2 : le maillot reste ; le baggy devient un cargo beige »).

### 9.3 Taille de texte dynamique

- Les tailles respectent `MediaQuery.textScaler` jusqu'à **200 %** pour `body`, `small` et `label`. `display`, `h1` et `generation` sont **plafonnés à 130 %** (Anton 88 à 200 % déborderait : ce sont déjà des gros textes).
- Au-delà de 130 %, le bloc info du post passe en **feuille repliable** (aperçu de 2 lignes, puis tap pour tout lire). La nomenclature passe sur 2 lignes par pièce. Les libellés de la barre basse sont masqués et remplacés par une info-bulle et une étiquette sémantique (les icônes restent).
- Le texte n'est jamais intégré aux images (sauf le poster exporté, qui est un artefact de partage et dispose de son équivalent texte dans l'app).
- Taille minimale du texte informatif : **11 dp** (BRANDING utilise 9 et 10 dp pour `KEEP 1`, les compteurs B et le texte circulaire C : ces textes doivent être soit décoratifs et doublés sémantiquement, soit remontés à 11).

### 9.4 Daltonisme et signaux redondants

- **Pièce héritée** : cadenas, mot `HÉRITÉE`, contour de **forme** (plein / pointillés / scotch) et couleur. Elle reste identifiable en niveaux de gris : c'est un critère de recette à vérifier par capture désaturée de chaque écran.
- **Arêtes de lignée de la pièce suivie** : trait épais **et** en tirets, en plus de la couleur.
- **Accent et couleurs d'état** : en A, le succès est de la même couleur que l'accent (`#C3FF00`) ; en B, l'orange de l'accent et le rouge d'erreur sont proches pour un œil protanope ; en C, le rose et le rouge d'erreur le sont aussi. Donc **toute erreur porte une icône et un texte**, et l'accent n'est jamais utilisé pour signaler un succès.
- **Onglets et filtres sélectionnés** : graisse et soulignement ou coche, jamais la couleur seule.
- **Photosensibilité** : aucun clignotement au-delà de 3 Hz. Le flash A est désactivable.

### 9.5 Autres points

Ordre de focus logique (de haut en bas, puis le rail). Le focus clavier ou de contacteur est toujours visible (`color.focus` de 2 dp). Le minuteur du Drop n'impose aucune limite d'action à l'intérieur d'un écran (WCAG 2.2.1). Les toasts avec `Annuler` restent affichés 10 s si un lecteur d'écran est actif.

---

## 10. Critique UX et questions pour le CTO

### 10.1 Ce qui est trop complexe, et ma simplification

1. **8 actions sur un post** (brief) : on passe à **5** au MVP (Like, Critique, Enregistrer, `⋯`, MUTER). L'ADN s'ouvre depuis l'étiquette G et la frise, Défier arrive en V1. Sinon, MUTER perd son statut « immédiatement identifiable ».
2. **L'appui long sur MUTATE** (BRANDING A), qui saute le choix de la pièce : il est retiré. Le choix de la pièce **est** l'acte créatif et la règle. Un raccourci caché divise les utilisateurs en deux modèles mentaux.
3. **L'inscription avant le tutoriel** (brief) : je propose l'**inscription différée**, au moment de publier. Seule la déclaration d'âge reste en amont (obligation, D-006). On gagne une étape avant le « aha », et on respecte la limite PRODUCT de 4 écrans au plus avant le builder.
4. **Le Fit Builder « complet » du brief** (génération aléatoire, comparaison de 2 tenues, favoris, verrous multiples, mode silhouette) : le MVP se limite au **remplissage par cases avec suggestions** et à la pose « belle par défaut ». La manipulation libre reste disponible mais secondaire. Hypothèse : plus de 60 % des mutations seront publiées sans placement manuel (à mesurer).
5. **Le Fashion DNA comme un « graphe libre »** : l'entrée se fait par la **vue Lignée** (une colonne, une pièce immobile), et l'arbre complet est un second niveau. Le graphe est l'objet de fierté, pas l'outil de compréhension.
6. **Les signatures de marque à forte charge motrice** (pendule B, tampon et stop-motion C, flash A) : elles sont toutes limitées à une à la fois, toutes désactivées en mouvement réduit, et toutes pilotées par des tokens. Sans cela, les trois prototypes ne seraient pas comparables à coût égal.
7. **Les micro-textes de 9 à 10 dp et l'accent en texte** (B et C) : ils échouent en WCAG (§9.1). Il faut une validation de 03 sur les teintes `*Text` proposées.
8. **GAME_DESIGN décrit un DAILY DROP avec vote en paires et percentiles**, alors que D-004 renvoie tout le vote à BATTLE (V1). Le Drop MVP est donc **sans vote** : la récompense est le bilan de l'arbre du jour. Les autres docs doivent être alignés.

### 10.2 Questions pour le CTO

- **Q1. Que compte comme participation au Drop ?** D-003 dit « muter la racine ». Si seule la racine compte, l'arbre du jour est une **étoile** (200 G1, profondeur 1), ce qui contredit l'objectif PRODUCT d'une profondeur médiane ≥ 6. Ma proposition : participation = muter la racine **ou** tout descendant du jour qui **garde encore la pièce imposée**. On obtient des lignées profondes de la pièce du jour, et la règle D-002 reste intacte.
- **Q2. Lecture sans compte** (feed et ADN accessibles avant l'auth, après la seule déclaration d'âge) : est-ce acceptable du point de vue juridique et modération ? Cela conditionne l'inscription différée.
- **Q3. Pièces identiques sous deux identifiants** (même modèle uploadé deux fois) : l'interface ne peut griser que les pièces du parent par `Garment.id`. Faut-il une détection de quasi-doublon (hash perceptuel) côté 10 ou 09, ou accepte-t-on la faille au MVP ?
- **Q4. Export d'un mineur** : D-006 impose l'anonymisation par défaut. Un mineur peut-il désactiver l'anonymisation sur **sa propre** tenue ? Et un majeur qui exporte une lignée contenant des mineurs voit-il leurs nœuds anonymisés ? (Je propose : oui, toujours.)
- **Q5. Contrat de l'arbre fenêtré** (`/lineage/:rootId/window?focus&depth&k`) et disposition calculée côté serveur : est-ce à charge de 05 et 09 ? Sans cela, le LOD au-delà de 300 nœuds n'est pas tenable sur A56.
- **Q6. Le mode « main gauche » et le mode sombre de B** entrent-ils dans le périmètre MVP ? (Mon avis : oui pour la main gauche, car le coût est faible ; non pour B sombre si B n'est pas choisi.)
- **Q7. Verrou utilisateur** (distinct du verrou d'héritage) : MVP ou V1 ? PRODUCT dit V1, le brief le demande. Je le garde seulement s'il réutilise l'état du verrou d'héritage sans nouvelle logique.
- **Q8. Publication hors-ligne mise en file** : accepte-t-on qu'une mutation soit refusée a posteriori (parent supprimé, double mutation) avec une simple notification locale ? Cela demande une idempotence côté API (clé client, à arbitrer par 05).
- **Q9. Test utilisateur avant le code** : je demande 8 à 10 sessions sur prototype cliquable (une seule DA suffit) avec le parcours 2.3 chronométré. Critère : médiane sous 30 s et au moins 80 % de réussite sans aide. C'est cohérent avec le jalon « Phase 0 » de PRODUCT.
