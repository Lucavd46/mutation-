# MUTATION — Game Design

> Agent 02 · Innovation & Game Design · 18/12/2026 · Statut : **proposition, à arbitrer par le CTO**
> Source : `BRIEF.md`. Ce document ne contient aucune donnée mesurée : tous les chiffres (barèmes, seuils, poids) sont des **valeurs de départ à calibrer** en bêta, et non des résultats.

---

## 0. Trois décisions structurantes (à lire en premier)

1. **Trois axes de progression séparés, jamais mélangés.**
   - **Niveau (XP)** = effort et régularité. Tout le monde progresse, et ça ne baisse jamais.
   - **Rating compétitif (Glicko-2)** = talent en compétition. Il est saisonnier et sert au matchmaking et aux divisions.
   - **Influence** = impact créatif sur les autres (mutations générées). Score transparent avec une décroissance temporelle.
   Séparés, ils évitent le farm d'XP pour paraître influent, et chaque profil (créatif, compétiteur, régulier) a un endroit où briller.
2. **La mutation est le cœur, la compétition est une couche.** Toute création issue d'un mode de jeu (Battle, Daily Drop, Chaos…) est **aussi** une tenue mutable qui s'inscrit dans un arbre. Les modes alimentent l'arbre au lieu de le concurrencer.
3. **Pas de punition de l'absence.** Aucun streak qui se remet à zéro. À la place : un **bonus de retour** (XP doublée après une absence) et des missions **en banque**.

---

## 1. La règle MUTATION, précisément

### 1.1 Pièce principale vs pièce secondaire

| Type | Catégories (brief) | Rôle dans la mutation |
|---|---|---|
| **Principale — Haut** | T-shirts, Maillots, Hoodies, Pulls | Éligible comme pièce héritée |
| **Principale — Couche ext.** | Vestes, Manteaux | Éligible |
| **Principale — Bas** | Jeans, Baggys, Cargos, Joggings, Shorts | Éligible |
| **Principale — Chaussures** | Sneakers (plus tard : boots, mocassins…) | Éligible |
| **Secondaire** | Casquettes, Bonnets, Lunettes, Sacs, Bijoux, Accessoires | **Non éligible**, libre |

**Accessoires et bijoux ne comptent pas comme pièce principale.** Raison : sinon, la stratégie dominante devient « je garde la casquette et je change tout le reste », ce qui vide la contrainte de son sens (la lignée se transmet par un détail invisible). Les secondaires sont **libres** : on n'en hérite pas automatiquement, mais on peut réajouter le même article du catalogue sans qu'il soit marqué « hérité ».
→ Variante événementielle « **Gène récessif** » (voir 1.6) : un week-end où seuls les accessoires sont transmissibles.

### 1.2 Composition d'une tenue publiable

- **Minimum 3 pièces principales**, dont **au moins 1 Haut (ou Couche ext.), 1 Bas et 1 Chaussure**. On évite ainsi les « tenues » à deux pièces qui rendent l'arbre illisible.
- **Maximum 6 pièces principales** (pour permettre le layering : tee, hoodie, veste) et **4 secondaires** → 10 objets au maximum sur le canvas. Au-delà, le canvas devient illisible sur un A56 et la règle « une seule pièce conservée » perd sa tension.
- **Identité d'une pièce** = `Garment.id` (catalogue) ou `WardrobeItem.id` (dressing). Un coloris différent est une **pièce différente**.

### 1.3 Validation serveur d'une mutation (règle dure)

Une tenue `T` mutée depuis le parent `P` est valide si et seulement si :
1. `P` existe, est visible par l'auteur et autorise la mutation ;
2. **exactement une** pièce principale de `P` est présente dans `T` (`inheritedItem`) ;
3. **aucune autre** pièce principale de `P` n'est présente dans `T`, même réajoutée manuellement depuis le catalogue. Sinon il y aurait deux pièces conservées, et la mutation est refusée avec un message clair : « Ta tenue garde aussi le baggy noir du parent. Une seule pièce peut survivre. » ;
4. `T` respecte la composition 1.2 ;
5. on ne peut pas créer de cycle, puisque `T` est toujours un **nouveau nœud** (`generation = P.generation + 1`, `rootId = P.rootId`).

Une pièce du dressing d'autrui s'hérite **en tant qu'image**. Les CGU doivent prévoir une licence d'usage des visuels dans les descendants (Q3).

### 1.4 Branches, profondeur, limites

- **Branches illimitées** par nœud. Le feed et l'ADN gèrent la densité (voir « Héritier légitime », §8).
- **Une seule mutation par utilisateur et par parent.** Il peut la supprimer puis la refaire, avec un délai de 10 min. Cela empêche de « spammer » une tenue virale de 40 variantes.
- **Auto-mutation** (muter sa propre tenue) : autorisée une fois par parent. Elle compte dans l'arbre mais **ne rapporte rien en Influence**, et la profondeur effective ne compte pas un auteur déjà présent parmi les 3 ancêtres directs (anti ping-pong A→B→A→B).
- **Profondeur illimitée.** Le numéro de génération (G0, G1…) est affiché partout. Au-delà de G50, l'ADN se replie par segments de 10 générations.
- **Mutation désactivable** par le créateur, tenue par tenue. Elle est activée par défaut et ne change rien pour les enfants déjà publiés.

### 1.5 Cas limites : suppression, blocage, compte privé

| Situation | Comportement proposé |
|---|---|
| **Le parent est supprimé par son auteur** | Le nœud devient un **nœud fantôme** : il garde sa position, sa génération et les références aux pièces du **catalogue**, mais perd le pseudo (« styliste anonyme »), la légende et les photos de dressing (remplacées par une silhouette grise de la catégorie). L'arbre reste connexe et les enfants gardent leur lien. |
| **Le compte est supprimé (RGPD)** | Même traitement « fantôme » pour tous ses nœuds. Les données personnelles sont effacées, et il ne reste que le squelette nécessaire à la lignée (ids et pièces catalogue). **À valider juridiquement** (Q2). |
| **Pièce héritée issue du dressing d'un compte supprimé** | Les enfants gardent leur copie (licence, cf. 1.3), sauf retrait explicite des visuels : silhouette grise « pièce retirée par son auteur ». |
| **A bloque B** | B ne voit plus les tenues de A et ne peut plus les muter. Les mutations existantes restent. Dans l'ADN vu par B, les nœuds de A apparaissent repliés (« 1 nœud masqué »), et inversement. Les relations ne sont jamais révélées. |
| **Le parent appartient à un compte privé** | Seuls les abonnés acceptés peuvent muter. L'enfant peut être public : pour un visiteur sans accès, le parent s'affiche en nœud verrouillé (génération et pièce héritée visibles, le reste flouté). Un compte privé peut aussi interdire les enfants publics (option). |
| **Parent modéré** | Nœud fantôme « contenu retiré ». Enfants non pénalisés, sauf si l'infraction porte sur la pièce héritée. |

### 1.6 Marquage visuel de la pièce héritée

- Sur le canvas, la pièce héritée porte un **liseré vert #C3FF00 d'un pixel** et une étiquette mono : `HÉRITÉE · G2 → @nadia`.
- Dans le Fit Builder, elle est **verrouillée** par défaut : on ne peut ni la supprimer ni la remplacer, seulement la déplacer ou la redimensionner.
- Un **compteur de survie** indique depuis combien de générations consécutives la pièce se transmet (`SURVIE ×4`). C'est la base des records (§2).
- Feed : appui long sur la pièce héritée → mini-ruban de sa lignée.

### 1.7 Variantes de règle

| Variante | Règle | Intérêt | Reco |
|---|---|---|---|
| **Mutation inversée / SWAP** | Tout garder **sauf une** pièce principale | Accessible aux débutants et rapide, mais faible créativité : l'arbre se remplit de quasi-doublons | **Non dans le cœur.** Oui comme mission d'onboarding (« ta première retouche ») et mode événement. Ces tenues ne comptent pas dans la profondeur. |
| **Alternance** | La pièce héritée doit être d'une **autre famille** (Haut/Bas/Chaussure/Couche) que celle de la génération précédente | Casse la stratégie « je garde toujours les sneakers » et rend les lignées plus variées | **Oui, en tag « hardcore » optionnel** pour la saison 2. Un bonus d'originalité est attribué en Influence. |
| **Fusion (2 parents)** | Garder 1 pièce de A **et** 1 de B | Très créatif et viral (« bébé de deux tenues ») | **Plus tard (V2).** L'arbre devient un graphe acyclique (DAG), avec un coût de dev et d'UX important (Q1). |
| **Gène récessif** | Seul un accessoire ou bijou est transmissible | Met en valeur les détails | **Oui, en événement week-end**, pas en règle permanente. |
| **Mutation à l'aveugle** | On voit seulement la pièce héritée, pas le reste du parent | Libère du mimétisme | Intégrée à BLIND FIT (§3). |

---

## 2. Fashion DNA : métriques et usage dans le jeu

### 2.1 Métriques par arbre (calculées en asynchrone et mises en cache)

| Métrique | Définition | Usage dans le jeu |
|---|---|---|
| **Descendants** | Nombre de nœuds sous un nœud (fantômes compris) | Notifications de paliers (10, 50, 100, 500), badges |
| **Profondeur max** | Génération max − génération du nœud | Influence (composante P), records |
| **Profondeur effective** | Profondeur sans auteur répété dans les 3 ancêtres | Version anti-ping-pong utilisée pour l'Influence |
| **Pays / villes traversés** | Distincts, déclarés (ville facultative) ou estimés au pays par l'IP | Carte de migration (§8), badge « Passeport » |
| **Stylistes uniques** | Auteurs distincts dans le sous-arbre | Diversité (Influence) |
| **Pièce la plus durable** | Plus longue chaîne de transmission consécutive d'une même pièce | Record public, statut « Fossile » (§8) |
| **Lignée dominante** | Branche (chemin racine → feuille) qui porte le plus de descendants, et pièce la plus héritée de l'arbre | Mise en avant dans l'ADN (tracé épais) et dans l'export vidéo |
| **Dérive stylistique** | Distance entre les univers (Y2K, Archive…) de la racine et d'une feuille | « Mutation la plus lointaine », le moment le plus fun de l'export |
| **Vitesse** | Mutations des dernières 24 h | Section Explore « Arbres en éruption » |

### 2.2 Comment l'ADN alimente le jeu

- **Notifications de lignée**, regroupées et désactivables : « Ton baggy noir vient d'atteindre la 7e génération, à Séoul. » C'est la récompense émotionnelle principale du produit : **ta création vit sans toi**.
- **Comparer deux générations** : un slider avant/après qui met en évidence la pièce transmise.
- **Export vidéo vertical** : la lignée dominante est animée en 8 à 15 s, avec les pièces héritées surlignées, les compteurs (générations, pays, stylistes) et une carte finale. C'est le moteur viral.
- **Records publics** de saison dans le « Musée » (§8).

---

## 3. Modes de jeu

**Principe commun.** Chaque compétition part d'une **seed** : une pièce, une tenue parente, une contrainte ou un budget. Toutes les participations sont **anonymes pendant le vote**, révélées à la fin, et elles deviennent des tenues mutables rattachées à la seed. Le vote se fait toujours en **paires** (§4).

| Mode | Règles | Durée | Vote | Anti-triche spécifique | Intérêt joueur | Dev | MVP |
|---|---|---|---|---|---|---|---|
| **MUTATION** | Règle §1 | Permanent | Aucun vote, seulement les likes et l'Influence | Validation serveur, 1 mutation par parent, auto-mutation neutre | Cœur créatif : voir sa pièce voyager | M | **OUI** |
| **BATTLE** | Une seed commune (pièce ou tenue). **Battle ouverte** : N joueurs, 24 h pour soumettre et 24 h de vote. **Duel** (« défier le créateur ») : 1 contre 1, 24 h pour répondre, sinon le défi expire sans pénalité | 48 h | En paires et anonyme. Résultat par Bradley-Terry, impact sur le rating par Glicko-2 | Pas de vote sur sa propre paire, poids réduit des abonnés, détection d'anneaux de vote (§4.4), soumission figée à la clôture | Compétition loyale, divisions, révélation des identités | M→L | **OUI** (battle ouverte d'abord, duel en V1.1) |
| **DAILY DROP** | Chaque jour, une pièce imposée à tous, dévoilée à **une heure fixe par fuseau** (19 h locale). Tenue libre autour de cette pièce | 24 h de création, puis vote le lendemain dans le Drop suivant | En paires, résultats en **percentiles** (top 1/5/10/25 %) | Une participation par jour, pas d'édition après soumission, drops passés jouables **hors classement** | Le rendez-vous quotidien façon BeReal, sans culpabilité | S-M | **OUI** (le rituel quotidien) |
| **CHAOS** | Le serveur tire au sort 3 pièces de familles différentes (seed identique pour tous), à intégrer. Minuteur optionnel de 10 min pour le badge « Sang-froid » | 24 h | En paires entre participants de la même seed | Tirage côté serveur, seed déterministe et journalisée | Rire, contrainte créative, clips partageables | S | **OUI en tant que type de seed de BATTLE** (coût marginal faible) |
| **BUDGET BATTLE** | Plafond de 50 / 100 / 250 / 500 € / illimité, calculé sur le prix catalogue de référence | 48 h | En paires, par palier de budget | Prix figé au moment de la soumission, pas de pièces de dressing (prix inconnu) | Inclusif, montre qu'on peut avoir du style sans argent | M | **NON** : il faut des prix fiables et datés, ce qui est impossible avec un catalogue de démo. V2 avec des partenaires. |
| **SQUAD** | 2 à 4 joueurs (crew), chacun **une famille** (Haut, Bas, Chaussures, Couche ou accessoires). Mode secret : personne ne voit les choix des autres jusqu'à la révélation | 24 h | Squads contre squads en paires, ou hors compétition | Une seule squad par joueur et par événement, membres vérifiés comme distincts (anti multi-comptes) | Social, se jouer entre potes | L (synchronisation, état partagé, révélation) | **NON**, V2 |
| **CITY WAR** | Les joueurs représentent leur ville déclarée. Score de ville = somme des **percentiles** de ses meilleurs participants (top 20, normalisé), pas le volume | Week-end mensuel | Votes en paires **inter-villes uniquement** | Ville verrouillée 30 jours, vérification d'IP grossière, normalisation par taille | Fierté locale, très bon contenu Growth | M | **NON au lancement** : il faut une densité par ville. On le lance quand ≥ 5 villes ont ≥ 300 actifs hebdomadaires. |
| **BLIND FIT** | On compose depuis des **cartes texte** (marque, catégorie, couleur), sans voir le canvas, puis le rendu est révélé en animation | 15 min, en solo ou en battle | En paires (les tenues Blind sont comparées entre elles) | Les vignettes des pièces sont masquées côté client et le rendu est fait par le serveur | Surprise, moments partageables, très bon pour TikTok | S-M | **NON au jour 1**, OUI en V1.1 (bon rapport fun/coût) |

**MVP recommandé : MUTATION + DAILY DROP + BATTLE ouverte (avec seeds Chaos).** Ce sont 3 surfaces et 1 seul système de vote. Tout le reste réutilise ce socle.

---

## 4. Vote et classement équitables

### 4.1 Pourquoi voter en paires

Noter de 1 à 5 étoiles est biaisé : chaque votant a son échelle et ses notes gonflent. Le duel « laquelle ? » est plus rapide (1 tap, à une main), plus fiable et naturellement anonyme. Chaque écran montre deux tenues, avec une option « égalité » discrète et un bouton « passer ».

### 4.2 Score d'une participation dans un concours : Bradley-Terry

Chaque participation `i` a une force `s_i`. La probabilité que `i` batte `j` vaut :

```
P(i > j) = s_i / (s_i + s_j)
```

À la clôture, on estime les forces par l'algorithme MM itératif avec des votes pondérés :

```
s_i ← W_i / Σ_{j≠i} ( n_ij / (s_i + s_j) )
  W_i  = somme des poids des votes gagnés par i (une égalité vaut 0,5)
  n_ij = somme des poids des duels i–j
on normalise Σ s_i = N, et on itère jusqu'à ce que la variation soit < 1e-6
```

On ajoute un **a priori** équivalent à 2 votes nuls contre une participation fictive de force 1, pour qu'une entrée peu vue ne finisse pas première ou dernière par hasard.

**Choix des paires (matchmaking des votes)** : on privilégie (a) les entrées qui ont peu de duels, puis (b) les paires de forces proches. Une entrée doit avoir au moins 15 duels pondérés pour être classée. Sinon elle est « non classée », sans pénalité.

### 4.3 Rating joueur : Glicko-2 saisonnier

Un concours à N joueurs est décomposé en duels virtuels : chaque joueur « affronte » les **8 voisins** au-dessus et en dessous de lui dans le classement final. Le résultat vaut 1, 0,5 ou 0. On applique ensuite une mise à jour Glicko-2 par période (un concours = une période).

```
Échelle interne : μ = (R − 1500)/173,7178 ; φ = RD/173,7178
g(φ)   = 1 / √(1 + 3φ²/π²)
E_j    = 1 / (1 + exp(−g(φ_j)(μ − μ_j)))
v      = [ Σ_j g(φ_j)² E_j (1 − E_j) ]⁻¹
Δ      = v Σ_j g(φ_j)(s_j − E_j)
σ'     = volatilité (procédure itérative de Glickman, τ = 0,5)
φ*     = √(φ² + σ'²)
φ'     = 1 / √(1/φ*² + 1/v)
μ'     = μ + φ'² Σ_j g(φ_j)(s_j − E_j)
```

Valeurs initiales : R = 1500, RD = 350, σ = 0,06.
- **Classement affiché = R − 2·RD** (« rating conservateur »). Un nouveau joueur chanceux ne passe pas devant un joueur régulier, et jouer davantage n'est jamais pénalisé.
- **Divisions** affichées par nom (Graine, Bouture, Greffe, Hybride, Mutant, Apex), jamais avec le chiffre brut pour les joueurs sous le top 1 000.
- **Inactivité** : le RD remonte (incertitude), mais le rating ne baisse jamais. On ne perd rien en étant absent, on redevient seulement « à confirmer ».

### 4.4 Pondération des votants et anti-fraude

Le poids d'un vote vaut :

```
w = T · Q · Rel
  T   (confiance compte) ∈ [0,1] : 0,25 si compte < 7 jours ; 0,5 si < 30 j ;
       ×0,5 sans vérification du téléphone ou de l'appareil ; 1 sinon
  Q   (qualité de vote) ∈ [0,5 ; 1] : cohérence sur des paires répétées en contrôle
       (1 paire sur 20 est reproposée inversée) et temps de décision > 1,2 s
  Rel (relation) : 0 si le votant est l'auteur ; 0,3 s'il suit l'auteur ou est suivi par lui
       (les identités sont cachées, mais le serveur les connaît) ;
       0,5 s'il participe au même concours ; 1 sinon
```

- **Quota** : 60 votes par concours et par votant, et 300 votes par jour au total. Au-delà, les votes restent possibles (c'est amusant) mais pèsent 0.
- **Pas de consensus forcé** : Q mesure la cohérence du votant avec lui-même, **pas** son accord avec la majorité (qui punirait les goûts minoritaires).
- **Détection de vote coordonné**, en batch toutes les heures pendant un concours :
  1. un graphe votant → entrée gagnante, puis détection de communautés (Louvain) ;
  2. alerte si un cluster de 5 comptes ou plus présente un taux de victoire **> 90 % pour la même entrée** alors que le taux global de cette entrée est **< 60 %** ;
  3. signaux complémentaires : même appareil ou même empreinte, création de comptes groupée, pics de votes à moins de 2 min d'une publication externe ;
  4. sanction : les poids du cluster passent à 0 **pour ce concours**, une revue humaine est déclenchée si le cluster fait partie du top 10, et l'entrée bénéficiaire n'est disqualifiée qu'après revue.
- **Révélation** : identités et classement final 1 h après la clôture (le temps du batch anti-fraude), avec une animation de révélation.

---

## 5. Progression

### 5.1 Barème d'XP (valeurs de départ)

| Action | XP | Plafond / jour |
|---|---|---|
| Première tenue publiée (une seule fois) | 100 | — |
| Publier une tenue originale (G0) | 20 | 3 tenues → 60 |
| Publier une mutation | 30 | 5 → 150 |
| Participer au Daily Drop | 50 | 1 → 50 |
| Participer à une Battle | 40 | 3 → 120 |
| Finir dans le top 25 / 10 / 1 % d'un concours | +30 / +80 / +200 | — |
| Voter (duel complété) | 1 | 60 → 60 |
| Commentaire (≥ 8 caractères, non supprimé sous 24 h) | 3 | 5 → 15 |
| **Être muté** par un compte unique (hors amis mutuels proches, §6) | 15 | 10 comptes → 150 |
| Mission quotidienne / hebdomadaire | 40 / 150 | 3 / — |
| Like donné ou reçu | **0** | — (n'est pas une monnaie de jeu) |

- **Plafond global** : 400 XP par jour pour les actions et 150 XP par jour pour l'impact reçu. Au-delà, l'action continue de fonctionner mais ne rapporte plus d'XP. Le compteur est visible (« XP du jour : 400/400, le reste compte pour l'Influence »).
- **Bonus de retour (anti-streak)** : après 3 jours d'absence ou plus, les 300 XP suivantes sont **doublées**. Revenir est récompensé, partir n'est jamais puni.
- **Pas d'XP pour la suppression puis republication** : la tenue est identifiée par l'empreinte de ses pièces.

### 5.2 Niveaux (50 niveaux, 6 rangs)

XP cumulée pour atteindre le niveau n : **`XP(n) = 60 · (n − 1)^1,8`**

| Rang | Niveaux | XP cumulée au 1er niveau du rang | Temps indicatif (≈180 XP/j actif) |
|---|---|---|---|
| **Rookie** | 1–9 | 0 | Jour 1 |
| **Creator** | 10–19 | 3 132 | ≈ 2–3 semaines |
| **Stylist** | 20–29 | 12 020 | ≈ 2 mois |
| **Trendsetter** | 30–39 | 25 732 | ≈ 4–5 mois |
| **Icon** | 40–49 | 43 860 | ≈ 8 mois |
| **Legend** | 50 | 66 146 + **condition** | ≈ 1 an |

Legend demande en plus **un accomplissement créatif** au choix : une lignée personnelle atteignant G15 (profondeur effective), 300 stylistes inspirés, ou un top 100 de fin de saison. Ainsi Legend reste un titre de création et pas seulement de présence. Aucun de ces niveaux ne s'achète.

### 5.3 Missions

- **Quotidiennes** : 3 au choix parmi 5, une relance gratuite. **En banque** : les missions non faites restent disponibles jusqu'à 3 jours. Exemples :
  - « Mute une tenue d'un pays que tu n'as jamais touché. »
  - « Garde une **chaussure** comme pièce héritée. »
  - « Vote 20 duels au Daily Drop. »
  - « Compose une tenue Gorpcore avec une pièce Archive. »
  - « Laisse un commentaire constructif sous une tenue G0 d'un Rookie. »
- **Hebdomadaires** (3, une semaine pour les faire) :
  - « Fais vivre une de tes tenues jusqu'à G3. »
  - « Termine dans le top 25 % d'un Daily Drop. »
  - « Mute 5 stylistes différents. »
  - « Explore l'ADN de 3 arbres de plus de 50 nœuds. »

### 5.4 20 succès / badges

| # | Nom | Condition |
|---|---|---|
| 1 | **Patient Zéro** | Une de tes G0 atteint 10 descendants |
| 2 | **Épidémie** | 100 descendants sur un seul arbre |
| 3 | **Pandémie** | 1 000 descendants |
| 4 | **Fossile** | Une pièce que tu as introduite survit 10 générations |
| 5 | **Passeport** | Une de tes lignées traverse 5 pays |
| 6 | **Tour du monde** | 4 continents |
| 7 | **Ancêtre** | Être l'ancêtre G0 d'une tenue en G20 |
| 8 | **Greffeur** | 50 mutations publiées sur 50 stylistes différents |
| 9 | **Caméléon** | Avoir hérité des 4 familles de pièces |
| 10 | **Résurrection** | Muter une branche dormante depuis plus de 30 jours, qui repart ensuite (≥ 3 enfants) |
| 11 | **Sang-froid** | Chaos réussi en moins de 10 min dans le top 25 % |
| 12 | **Œil du Drop** | Top 10 % du Daily Drop 5 fois (pas forcément d'affilée) |
| 13 | **Outsider** | Gagner une Battle avec un rating initial dans le dernier tiers |
| 14 | **Juge** | 1 000 votes de qualité (Q ≥ 0,9) |
| 15 | **Mentor** | 10 Rookies ont publié une mutation de ta tenue comme toute première mutation |
| 16 | **Archiviste** | Une collection sauvegardée par 100 personnes |
| 17 | **Héritier légitime** | Élu héritier d'un nœud de plus de 20 enfants (§8) |
| 18 | **Contre-courant** | Une tenue au fort score de dérive stylistique (≥ 3 univers d'écart avec la racine) atteint 10 enfants |
| 19 | **Squad Goals** | Gagner un SQUAD (V2) |
| 20 | **Prophète** | 5 pronostics de lignée réussis (§8) |

Il n'y a pas de badges de présence (« 30 jours d'affilée »).

### 5.5 Saisons

- **10 semaines de saison + 1 semaine d'intersaison** (Musée, rétrospective, export « ma saison », pas de classement). Environ 4,7 saisons par an, chacune avec un **thème** (ex. « S1 — Patient Zéro », « S2 — Football Culture ») et un **Grand Arbre** (§8).
- **Reset doux** du rating : `R' = 1500 + 0,5·(R − 1500)` et `RD' = min(RD + 80, 250)`. L'XP et le niveau ne sont **jamais** remis à zéro. L'Influence décroît naturellement (§6).
- **Récompenses de fin de saison** : uniquement cosmétiques et permanentes, attribuées selon la division atteinte **ou** la contribution (missions, Grand Arbre), pour que les non-compétiteurs soient récompensés aussi.

### 5.6 Cosmétiques et titres

- **Cosmétiques** (gagnés, ou achetables seulement s'ils n'ont aucun lien avec la compétition) : cadres de profil « magazine », fonds de canvas (béton, papier journal, flash), thèmes du rendu ADN (néon, encre, plan technique), animations de révélation, typographies de pseudo, stickers éditoriaux pour l'export vidéo. Les cosmétiques de saison ne sont **jamais en vente**.
- **Titres** (un seul affiché, choisi par le joueur) : *Généticien*, *Patient Zéro*, *Faiseur de lignées*, *Œil du Drop*, *Fossiliste*, *Apex S1*, *Ambassadeur de [Ville]*, *Juge intègre*, *Mentor*, *Contre-courant*.

---

## 6. Score d'Influence : formule transparente

### 6.1 Composantes (fenêtre glissante, décroissance exponentielle)

Chaque événement `e` reçoit le poids `d(e) = 2^(−âge/90 j)`. La demi-vie est de 90 jours, environ une saison.

| Composante | Définition | Référence `x_ref` | Poids |
|---|---|---|---|
| **I — Inspirés** | Comptes **uniques** ayant muté une de tes tenues (directement), pondérés par `d` et par le facteur relation `r` | 500 | 0,30 |
| **M — Mutations générées** | Descendants à toute profondeur, pondérés par `0,5^(k−1)` (k = distance générationnelle), `d` et `r` | 2 000 | 0,25 |
| **P — Profondeur** | Profondeur **effective** max de tes lignées actives | 20 | 0,10 |
| **C — Compétitions** | Somme des points de placement (top 1 % = 100, 10 % = 40, 25 % = 15), pondérés par `d` | 1 000 | 0,20 |
| **O — Originalité** | Part de tes G0 et mutations dont l'ensemble de pièces a une similarité de Jaccard < 0,5 avec les 10 000 tenues les plus proches, plus un bonus si une pièce que tu as introduite est héritée ailleurs. Déjà dans [0,1] | — | 0,15 |

**Normalisation logarithmique** : `N(x) = min(1, ln(1+x) / ln(1+x_ref))`. Passer de 0 à 10 inspirés compte autant que de 50 à 500. Les gros comptes ne monopolisent pas le score, et les petits voient leurs progrès.

**Multiplicateur de diversité** : `D = 0,6 + 0,4·div`. Ici `div ∈ [0,1]` est le nombre effectif de communautés distinctes parmi les inspirés (exp de l'entropie de Shannon sur les clusters Louvain), divisé par le nombre d'inspirés, avec un plafond à 1.

```
INFLUENCE = round( 1000 · D · [0,30·N(I) + 0,25·N(M) + 0,10·N(P) + 0,20·N(C) + 0,15·O] )   ∈ [0, 1000]
```

### 6.2 Anti-boucles entre amis

- **Facteur relation `r`** pour chaque contribution venant d'un compte `u` : `r = 1 / (1 + m_u)`, où `m_u` est le nombre de fois où **tu** as toi-même muté `u` dans les 30 derniers jours. La réciprocité est amortie.
- **Plafond par compte source** : 3 contributions de `u` au maximum sont comptées sur 30 jours.
- **Auto-mutation et multi-comptes** (même appareil ou même empreinte) : `r = 0`.
- **Profondeur effective** : le ping-pong A→B→A→B ne crée pas de profondeur.
- **Les références `x_ref` sont publiques** et recalibrées **une fois par saison** (au 99e percentile des actifs), avec une annonce. Pas de changement silencieux.

### 6.3 Exemple chiffré

**@nadia (créative, régulière)** : I = 38, M = 120, P = 9, C = 220, O = 0,62, div = 0,70.

```
N(I) = ln 39 / ln 501   = 0,589
N(M) = ln 121 / ln 2001 = 0,631
N(P) = ln 10 / ln 21    = 0,756
N(C) = ln 221 / ln 1001 = 0,781
Somme pondérée = 0,30·0,589 + 0,25·0,631 + 0,10·0,756 + 0,20·0,781 + 0,15·0,62 = 0,659
D = 0,6 + 0,4·0,70 = 0,88
INFLUENCE = round(1000 · 0,88 · 0,659) = 580
```

**Un anneau de 5 amis qui se mutent entre eux 200 fois** : après les plafonds et `r`, il reste I ≈ 4, M ≈ 9, P effective ≈ 5, C = 0, O = 0,2, div = 0,1.
→ `round(1000 · 0,64 · 0,242) = 155`. Tricher rapporte peu. Il vaut mieux être muté par des inconnus.

**Transparence dans l'app** : une page « Comment est calculée mon influence » affiche les 5 jauges, la formule et la composante la plus faible.

---

## 7. Mécaniques sociales

- **Crédit de lignée automatique** : chaque mutation cite son parent et sa pièce héritée (« via @nadia · baggy noir »). Ce crédit n'est **pas retirable** : c'est l'éthique du remix.
- **Merci d'héritage** : en un tap, le muté remercie l'auteur de l'enfant. Seul le muté le voit, sans compteur public. C'est un lien positif à faible coût.
- **Défier le créateur** : un duel 1 contre 1 sur sa propre tenue comme seed. Le défié peut refuser sans que personne ne le sache.
- **Crews** (2 à 8 personnes) : groupe persistant avec un mur de lignées communes, la base de SQUAD et CITY WAR. Pas de classement des membres au sein du crew.
- **Collections partagées** : moodboards coécrits, mutables en bloc pour les événements.
- **Feedback en tags** après un vote (optionnel, §8 n°15) : de la critique constructive sans toxicité.
- **Messagerie** : abonnés mutuels par défaut (obligatoire pour les mineurs).
- **Garde-fous** : like count masquable par l'auteur (et masqué par défaut pour les < 16 ans), signalement en 2 taps, blocage silencieux (§1.5), « mode calme » qui coupe les classements sur le profil.

---

## 8. 20 idées inédites de mécaniques (⭐ = top 5)

| # | Nom | Description | Pourquoi c'est fun | Effort |
|---|---|---|---|---|
| 1 ⭐ | **Le Grand Arbre** | Chaque saison, une racine G0 unique est créée par un invité (designer, artiste) et toute la plateforme la mute. À la fin, l'arbre complet est figé en **affiche géante** où chaque participant retrouve sa feuille. | Œuvre collective, sentiment d'appartenance, contenu de presse et Growth. | M |
| 2 ⭐ | **Héritier légitime** | Quand un nœud dépasse 20 enfants, la communauté vote en paires pour désigner l'enfant qui prolonge la « lignée principale » (tracé épais dans l'ADN). | Structure les arbres touffus, crée un enjeu dans chaque tenue virale, donne une narration. | M |
| 3 ⭐ | **Draft Battle** | 2 à 4 joueurs choisissent **à tour de rôle** dans un pool commun de 16 pièces (comme une draft sportive), puis chacun compose sa tenue. Les pièces prises par l'un sont refusées aux autres. | Stratégie, bluff, rejouabilité infinie, spectacle en direct. | M |
| 4 ⭐ | **Passeport de pièce** | Chaque pièce héritée accumule des « tampons » de pays et de villes. Une carte de migration animée (trajets type vols) est exportable. | Visualisation virale, fierté de voir sa pièce à Tokyo. | M |
| 5 ⭐ | **Critique en 3 tags** | Après un duel, le votant peut ajouter jusqu'à 3 tags parmi 12 (« silhouette », « palette », « audace », « cohérence »…). Le créateur reçoit une synthèse anonyme. | Perdre devient utile, on apprend. C'est ce qui retient les joueurs du milieu de classement. | S |
| 6 | **Pièce Fossile** | Une pièce qui a survécu 10 générations obtient le statut Fossile : une page « biographie » montre toutes ses apparitions, sur tous les arbres. | Les objets deviennent des personnages, et les marques adoreront. | M |
| 7 | **Branche dormante / Résurrection** | Une branche sans mutation depuis 30 jours est marquée « dormante » (simple statut). La ressusciter donne un marqueur spécial sur le nœud. | Valorise l'exploration des archives au lieu du dernier contenu viral. | S |
| 8 | **Relais** | Une chaîne de 6 joueurs inscrits : chacun a 2 h pour muter la tenue du précédent, puis la lignée est révélée d'un coup. | Suspense, coopération entre inconnus. | M |
| 9 | **Pronostic de lignée** | Sans argent ni monnaie : parier qu'une tenue G0 récente atteindra G5 ou 50 descendants en 7 jours. Les bons pronostics donnent des points de « Flair » et le badge Prophète. | Découverte active de petits créateurs, effet « dénicheur ». | M |
| 10 | **Capsule temporelle** | Publier une tenue scellée qui s'ouvre à une date choisie (anniversaire, sortie d'une paire). Les mutations n'ouvrent qu'au moment de la révélation. | Rendez-vous, mise en scène. | S |
| 11 | **Devine l'ancêtre** | Un mini-jeu de 20 s dans le feed : on voit une G6 et on devine laquelle de 4 tenues est sa racine, ou quelle pièce a été héritée. | Fait comprendre l'ADN en jouant, idéal pour l'onboarding. | S |
| 12 | **Pièce signature** | Chaque joueur épingle une pièce signature. Quand quelqu'un en hérite, une mention spéciale apparaît (« a hérité de la signature de @kai »). | Identité stylistique, hommage. | S |
| 13 | **Défi de génération** | « G30 sur l'arbre X en 72 h » : tous les contributeurs gagnent un cosmétique commun. | Coopératif, sans perdant. | S |
| 14 | **Fit météo** | Une seed contextuelle : la météo réelle de ta ville impose une contrainte (pluie → au moins une couche technique). | Ancré dans la vraie vie, localement différent chaque jour. | S |
| 15 | **Échange de gènes** | Deux joueurs s'échangent une pièce : chacun doit l'intégrer à sa prochaine tenue, et les deux tenues sont liées dans l'ADN. | Lien social à deux, sans compétition. | S-M |
| 16 | **Musée** | Galerie éditoriale des arbres et pièces records, curatée par la DA chaque saison sur nominations. | Prestige non algorithmique. | S |
| 17 | **Atelier Mentor** | Les Icon et Legend ouvrent un créneau où ils mutent des tenues de Rookies avec un commentaire audio de 30 s. | Transmission, rétention des débutants. | M |
| 18 | **Dérive maximale** | Défi hebdo en relais à 4 : passer d'une tenue Y2K à du Workwear en 4 générations max. | Logique stylistique pure. | S |
| 19 | **Pépites** | Une file de vote spéciale qui propose des tenues au bon taux de mutation mais peu vues. Les votants sont crédités s'ils les font remonter. | Équité de découverte, combat la monopolisation (brief Feed). | S |
| 20 | **Gène du jour** | La pièce la plus héritée de la veille sur toute la plateforme est affichée dans Explore avec son arbre. On peut la muter avec un marqueur dédié. | Un baromètre des tendances en temps réel, issu des joueurs et non imposé. | S |

---

## 9. Boucle d'engagement

```
QUOTIDIENNE (5–15 min, jamais obligatoire)
  19h local : DAILY DROP révélé ─► composer (3–5 min) ─► soumettre
        │                                                   │
        ▼                                                   ▼
  voter 20 duels du Drop d'hier ◄── résultats d'hier (percentile + tags de critique)
        │
        ▼
  feed ─► MUTER une tenue ─► notif plus tard : « ta pièce est en G4 à Lyon »
        │
        └─► missions en banque (3 au choix, relançables)

HEBDOMADAIRE
  Battle(s) ouverte(s) + seed Chaos ─► révélation et mise à jour du rating
  missions hebdo ─► « Gène du jour » / Pépites / Héritier légitime
  récap du dimanche : ta semaine en lignées (export vidéo)

SAISONNIÈRE (10 semaines + 1 d'intersaison)
  thème + GRAND ARBRE ─► divisions Glicko ─► Musée et records
  fin : affiche du Grand Arbre, cosmétiques, reset doux du rating
  intersaison : rétrospective, « ma saison » partageable, pas de classement

MOTEUR LONG TERME = « ma création vit sans moi »
  publier ─► être muté ─► notif de lignée ─► fierté / partage ─► revenir créer
```

**Moteurs de retour** : curiosité, créativité, maîtrise, lien social. Jamais la culpabilité.

---

## 10. Éthique : les pratiques que nous REFUSONS

| Pratique refusée | Ce qu'on fait à la place |
|---|---|
| **Streaks punitifs** (compteur remis à zéro) | Compteur de **jours de création cumulés** jamais remis à zéro, bonus de retour XP ×2, missions en banque sur 3 jours |
| **FOMO artificiel** (faux minuteurs, « plus que 2 places ») | Seules les vraies échéances de compétition sont affichées. Les Daily Drop passés restent jouables hors classement |
| **Loot boxes, gacha, récompenses aléatoires payantes** | Tous les cosmétiques sont visibles, avec leur condition d'obtention ou leur prix fixe |
| **Monnaie virtuelle opaque** | Pas de monnaie intermédiaire : les prix sont en euros, et MUTATION+ est un abonnement clair |
| **Pay-to-win** | Aucun avantage payant en compétition, en vote, en Influence ou en visibilité du feed (les challenges sponsorisés sont clairement identifiés) |
| **Notifications culpabilisantes** (« tes amis t'attendent », « tu vas perdre… ») | Seules des notifications **informatives** et regroupées. Chaque type peut être coupé et les heures calmes sont réglées par défaut (22 h–8 h) |
| **Scroll infini sans repère** | Un marqueur « Tu as tout vu depuis ta dernière visite » et un rappel de pause optionnel |
| **Classements humiliants** | Pas de rang de dernier ; affichage en percentiles et divisions ; mode calme qui masque tous les classements |
| **Comparaison sociale forcée pour les mineurs** | Likes masqués par défaut chez les < 16 ans, MP limitées, pas de classement CITY WAR nominatif pour les mineurs |
| **Suppression de compte compliquée** | 3 écrans, export des données |
| **Revente des données de goût** | Aucune revente ; affiliation toujours déclarée |

---

## 11. Critique honnête : où le concept risque d'ennuyer

1. **Une méta qui se fige** : tout le monde garde les sneakers (la pièce la plus « safe »). *Remède* : afficher la statistique « famille la plus héritée », bonus d'Originalité pour les héritages rares, tag Alternance (§1.7), missions « garde un Bas ».
2. **Des arbres vides au lancement (démarrage à froid)** : une mutation sans mutants n'a aucun intérêt. *Remède* : le Grand Arbre dès la S1, 200 à 300 graines créées par l'équipe et des créateurs invités (**identifiées comme telles**, jamais de faux comptes ou de bots), Daily Drop comme point d'entrée universel, et une communication sur la profondeur plutôt que le volume.
3. **La friction de création sur mobile** : composer 4 à 6 pièces prend du temps. *Remède* : un flux « Mutation express » (la pièce héritée est verrouillée et 3 suggestions de remplacement par famille s'affichent en un tap), plus des brouillons. Objectif : une mutation en moins de 60 s.
4. **La fatigue de vote** : voter est une corvée si ça ne rapporte rien. *Remède* : des duels rapides et agréables (gros visuels, un tap), les tags de critique, le badge Juge, la révélation qui montre si on avait « vu juste » (sans pénaliser l'écart).
5. **La lassitude de perdre** : 90 % des joueurs ne gagnent jamais. *Remède* : percentiles, divisions, feedback, modes coopératifs (Grand Arbre, Défi collectif, Relais), et l'Influence qui récompense autre chose que la victoire.
6. **Un catalogue limité** : les mêmes pièces reviennent. *Remède* : rotation thématique par saison, import du dressing, partenariats de marques sous licence.
7. **Trop de modes = dispersion** : 8 modes au lancement, c'est un catalogue de mini-jeux sans profondeur. *Remède* : 3 modes au MVP, puis un nouveau mode par saison, présenté comme un événement.

---

## 12. Questions et désaccords pour le CTO

1. **Arbre ou DAG ?** Je recommande un **arbre strict au MVP** (un seul parent, ce qui rend les requêtes simples, par exemple en closure table ou ltree sous PostgreSQL). La Fusion (2 parents) imposerait un DAG : il faut décider dès maintenant si le schéma doit le permettre plus tard (une table `MutationParent` N:N avec une contrainte d'un seul parent au MVP coûte peu).
2. **RGPD et nœuds fantômes** : peut-on garder un squelette anonymisé (ids et pièces catalogue) après une suppression de compte ? Il faut un avis juridique. L'alternative est de casser les arbres, ce qui détruit la valeur des autres utilisateurs.
3. **Licence des visuels de dressing hérités** : la CGU accorde-t-elle une licence pour les descendants ? Comment gérer un retrait (remplacement par une silhouette dans tous les enfants) ?
4. **Calculs Influence et anti-fraude** : je propose un batch horaire (worker + Redis) au MVP, sans temps réel. Louvain en Node ou dans un service Python séparé ?
5. **Désaccord probable avec Product et Growth** : ils voudront sans doute CITY WAR et SQUAD dès le lancement pour la viralité. **Je m'y oppose** pour le MVP, faute de densité par ville et à cause du coût de SQUAD. Je propose BLIND FIT en V1.1, car il est viral et peu coûteux.
6. **Streaks** : je refuse tout streak qui se remet à zéro, même « doux ». Si Growth en demande un, l'arbitrage doit être tracé comme un choix éthique explicite.
7. **Âge minimum** : 13 ans, ou 15 ans (majorité numérique en France) ? Cela change la messagerie, les classements et les likes visibles.
8. **Influence publique ou privée ?** Je recommande **privée par défaut**, avec le choix de l'afficher sur son profil. Un score public pousse à la course aux chiffres.
9. **Prix catalogue** : BUDGET BATTLE dépend de prix fiables et datés. Existe-t-il une source contractuelle ? Sinon, le mode reste hors périmètre.
10. **Calibrage** : tous les nombres de ce document (XP, seuils, poids, demi-vies) sont des hypothèses. Je demande une **bêta fermée de 4 semaines** avec télémétrie avant de figer les barèmes, et des tableaux de constantes côté serveur (config, pas de valeurs en dur).
