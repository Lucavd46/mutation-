# Sprint 4 · « La pièce a une vie » — noyau 1 à 3 validé par luca (D-049)

**Idées 1 à 3 développées en 0.6.0** (D-050 à D-053, preuves dans `PROGRESS.md`). **Idées 4 à 7 développées en 0.7.0** (D-056 à D-059), sans la feuille de partage. L'idée 8 reste une proposition. Difficulté : S, M ou L, relative entre les idées.

## Le parti pris
Partout ailleurs, on suit des personnes ou des images. Ici, on peut suivre **une pièce** : qui l'a introduite, qui l'a portée, où elle s'est arrêtée. L'app possède déjà cette donnée mais ne la montre que dans un sous-menu de l'arbre.

La clé existe en base : `outfit_items.origin_item_id` identifie une pièce depuis son entrée dans une lignée, et `survival_generations` compte ses générations. Un index couvre les deux. Ce n'est pas la fiche du catalogue : le même jean choisi par deux inconnus donne deux pièces, deux vies. Sur la base de démonstration, augmentée de mes comptes de test, une requête retrouve bien ces vies, par exemple « Jean baggy brut », 7 générations et 7 stylistes.

**Question à laquelle le sprint doit répondre** : savoir ce que devient sa pièce donne-t-il envie de revenir et de muter ?

## Ordre proposé
| Ordre | Idée | Priorité | Difficulté |
|---|---|---|---|
| 0 | Corrections préalables (racine du Drop, retour après inscription, brouillons, alertes) | **Déjà faites** dans la reprise du sprint 3 | — |
| 1 | Nouvelles de ta pièce | Indispensable | S |
| 2 | La vie d'une pièce | Indispensable | M |
| 3 | Le Drop en relais | Indispensable | M |
| 4 | Le fil suit la pièce | Forte | M |
| 5 | En attente de relais | Forte | S |
| 6 | SURVIVOR : la chaîne sur une affiche | Forte | M |
| 7 | Devine l'ancêtre | Si le temps le permet | S |
| 8 | Duel d'héritiers | Conditionnelle | L |

L'idée 1 passe avant la 2 : ses alertes ouvrent d'abord l'arbre actuel, puis la page de la pièce. Si le sprint doit être réduit : 1 à 3 seulement. C'est déjà une version cohérente.

---

## 1. Nouvelles de ta pièce
- **Problème** : après la première mutation, le créateur n'apprend plus rien. Vérifié : une chaîne va jusqu'à G5, l'auteur du G0 ne reçoit que G1.
- **Écran par écran**
  - *Alertes* : « Ton Jean baggy brut est passé en G4, porté par @x. » Vignette de la pièce. Une seule ligne par pièce, qui se met à jour tant qu'elle n'est pas lue.
  - *Appui* : l'arbre centré sur le nouveau porteur, puis la page de la pièce (idée 2).
  - *Profil* : un réglage pour couper ce type d'alerte.
- **Destinataire** : la personne qui a introduit la pièce, sauf si elle est l'auteur du parent (déjà alertée) ou de la mutation.
- **Intérêt pour la communauté** : le petit compte qui a introduit une pièce reste relié à tout ce qui suit.
- **Technique** : S. `Notification` et `NotificationPreference` existent, les types `PIECE_SURVIVAL` et `LINEAGE_MILESTONE` aussi. Regroupement par `groupKey = piece:<originItemId>`. Point d'accroche : `outfits.service.ts`, après publication. À ajouter : la route de réglage, prévue au contrat (`PATCH /me/settings`) mais absente (404).
- **Dépendances** : aucune. Pas de push : l'effet hors de l'app restera limité (B-033).
- **Validation**
  - Chaîne G0→G5 à 6 comptes : une ligne à jour pour l'introducteur, aucun doublon avec « a muté ta tenue ».
  - Zéro alerte entre comptes bloqués ; pseudo masqué si la tenue n'est pas visible pour le destinataire.
  - En test privé : ≥ 40 % des alertes de pièce ouvertes sous 24 h (`read_at`).

## 2. La vie d'une pièce
- **Problème** : le passeport actuel se cache dans l'arbre et ne voit que les générations chargées. Personne ne peut répondre à « où est passée ma pièce ? ».
- **Écran par écran**
  - *Page Pièce* : la pièce en grand, « Introduite par @nadia en G0 · 7 générations · 7 stylistes ». Dessous, ses porteurs en ligne verticale, la pièce toujours au même endroit et la tenue qui change autour.
  - *Bifurcations* : « 3 stylistes l'ont gardée ici », avec choix de la branche.
  - *Bout de ligne* : « Portée en dernier par @x », bouton **PRENDRE LE RELAIS**, qui ouvre la mutation avec la pièce déjà gardée.
  - *Accès* : appui sur toute pièce marquée HÉRITÉE dans le fil, l'arbre ou une alerte.
- **Intérêt pour la communauté** : chaque porteur est crédité ; l'objet devient un personnage commun.
- **Technique** : M. Aucune table. Nouvelle route `GET /pieces/{originItemId}` à partir de `outfit_items` et `outfits`, avec les règles d'`Access` et un curseur. Le contrat doit aussi exposer `originItemId` : accord de l'Architecte et entrée dans `DECISIONS.md`. Le passeport et le replay actuels se rebranchent dessus.
- **Dépendances** : aucune ; sert de base aux idées 4, 5 et 6.
- **Validation**
  - Une vie de 25 générations s'affiche entière, y compris au-delà de la fenêtre actuelle.
  - Un porteur privé, bloqué ou supprimé garde sa place dans la ligne, sans pseudo ni contenu.
  - Une pièce importée ne révèle jamais le dressing de son propriétaire.
  - p95 < 300 ms sur 10 000 tenues ; relais lancé en 2 appuis.

## 3. Le Drop en relais
- **Problème** : tout le monde mute la même racine, donc l'arbre du jour reste plat. À 19 h, le Drop disparaît sans résultat.
- **Écran par écran**
  - *Drop en cours* : deux choix clairs, **PARTIR DE LA RACINE** ou **PRENDRE LE RELAIS**. Le second propose 3 bouts de chaîne, les plus longs et les moins repris mélangés.
  - *En-tête* : « Chaîne la plus longue : G4 » et « 12 stylistes ».
  - *Après 19 h* : carte « Hier : la pièce a tenu 6 générations », replay de la chaîne la plus longue et ta place dans l'arbre. Aucun rang individuel, aucun perdant.
- **Intérêt pour la communauté** : un objectif commun, aller le plus loin possible ensemble, plutôt qu'une juxtaposition de tenues.
- **Technique** : M. `Challenge` et `ChallengeEntry` existent ; le serveur accepte déjà un G2 (vérifié). Le champ `recap` existe au contrat, toujours nul. Il se calcule à la lecture, une fois le Drop fermé, sur les participations. Pas de tâche planifiée nécessaire.
- **Dépendances** : aucune restante. Respecte D-003 et D-015 ; une participation par personne reste la règle.
- **Validation**
  - ≥ 40 % des participations partent d'une tenue autre que la racine.
  - Profondeur médiane des Drops en hausse chaque semaine, vers la cible de 6 du CONCEPT.
  - Récapitulatif identique à chaque relecture et conforme à un calcul SQL indépendant.
  - Deux relais simultanés sur le même bout sont acceptés tous les deux.

## 4. Le fil suit la pièce
- **Problème** : le fil ressemble à un fil de collages. Rien n'y montre au premier regard qu'une pièce voyage.
- **Écran par écran**
  - *Balayage vertical* : tenue suivante, comme aujourd'hui.
  - *Balayage horizontal sur une tenue mutée* : génération précédente ou suivante **de la même pièce**. La pièce reste fixe au centre, tout le reste change.
  - *Bas de carte* : un ruban `G0 — G1 — G2 ● — G3` indique la position.
  - *Alternative au geste* : flèches accessibles et transition sans animation si le téléphone le demande.
- **Intérêt pour la communauté** : regarder une lignée devient un plaisir pour ceux qui ne créent pas, et fait découvrir les stylistes qui l'ont construite.
- **Technique** : M. Aucune table. Utilise la route de l'idée 2, avec préchargement d'un voisin de chaque côté. Le cadrage fixe existe déjà dans le replay (`dna_studio.dart`). Risques : conflit de gestes et fluidité.
- **Dépendances** : idée 2.
- **Validation**
  - 5 testeurs sur 5 expliquent la règle « une pièce survit » après 30 secondes de fil, sans aide.
  - Fluide sur Galaxy A56 : moins de 1 % d'images au-delà de 16 ms.
  - ≥ 25 % des sessions utilisent le balayage horizontal (mesure à ajouter).

## 5. En attente de relais
- **Problème** : une tenue jamais reprise tue la promesse, et le fil ne lui donne aucune seconde chance.
- **Écran par écran**
  - *Fil* : au plus une carte sur dix, « EN ATTENTE DE RELAIS · ce maillot a tenu 5 générations ».
  - *Carte* : la pièce seule, ses porteurs en petit, bouton **PRENDRE LE RELAIS**.
  - *Première génération comprise* : les G0 de comptes récents, jamais mutés, y ont leur place.
  - *Ton* : un constat, jamais de compte à rebours ni de « sauve-la avant qu'elle meure ». L'auteur ne reçoit pas d'alerte d'échec.
- **Intérêt pour la communauté** : redistribue l'attention vers les nouveaux et les branches oubliées.
- **Technique** : S. Lecture de `outfits.children_count = 0`, `published_at` et `survival_generations`. Aucune table. Nouvelle raison à déclarer pour le fil dans le contrat.
- **Dépendances** : idée 2 pour les porteurs ; la carte peut sinon ouvrir la mutation directement.
- **Validation**
  - ≥ 30 % des tenues publiées mutées sous 72 h par un autre compte (critère D-010), avec mesure avant et après.
  - ≥ 50 % des emplacements vont à des comptes de moins de 30 jours ou à des tenues jamais mutées.
  - Jamais deux cartes du même auteur dans une page ; aucune tenue privée, bloquée ou fermée aux mutations.

## 6. SURVIVOR : la chaîne sur une affiche
- **Problème** : le poster montre une tenue isolée, et son code MT- ne s'ouvre pas.
- **Écran par écran**
  - *Page Pièce → AFFICHE* : image 9:16, la pièce au centre et ses porteurs successifs autour. « 7 générations · 7 stylistes · MT-2B9F ».
  - *PARTAGER* : feuille de partage Android, après un aperçu exact de l'image.
  - *Retour dans l'app* : un champ « CODE MT- » dans le fil ouvre l'arbre correspondant.
- **Intérêt pour la communauté** : l'affiche parle du groupe, chacun des porteurs a une raison de la montrer.
- **Technique** : M. L'export PNG existe. À ajouter : partage natif et route `GET /lineages/{code}`, déjà au contrat ; `Lineage.code` est unique en base. Pas de lien web ni de QR tant qu'aucun serveur public n'existe.
- **Dépendances** : idée 2. **Accord de luca nécessaire** : D-027 écarte les publications externes. L'app ne publierait rien d'elle-même, mais la feuille de partage permet à un testeur de le faire. Sans accord, livrer l'affiche et le code, sans PARTAGER.
- **Validation**
  - Aucun pseudo sur l'image par défaut, donc aucun mineur identifiable (D-006, D-037).
  - Tout code imprimé ouvre le bon arbre ; un code inconnu ou inaccessible ne révèle rien.
  - ≥ 15 % des créateurs actifs de la semaine exportent une affiche (seuil PRODUCT §6).

## 7. Devine l'ancêtre
- **Problème** : la majorité des gens ne créent pas ; ils ont besoin d'une façon légère de comprendre une lignée.
- **Écran par écran**
  - *Fil, de temps en temps* : une tenue G4 ou plus, puis « Laquelle de ces 4 tenues est son origine ? »
  - *Réponse* : la bonne origine apparaît et le replay relie les deux.
  - *Fin* : **MUTER CETTE TENUE** ou continuer. Pas de vies, de minuteur ni de score public.
- **Intérêt pour la communauté** : fait revoir les tenues d'origine et leurs auteurs.
- **Technique** : S. Aucune table : `outfits.root_id`, `generation` et 3 autres racines aux univers proches. Déjà demandé par luca (D-026).
- **Dépendances** : ≥ 20 lignées visibles atteignant G4. En dessous, seulement avec les données de démonstration étiquetées.
- **Validation**
  - Une seule bonne réponse par question, jamais une tenue inaccessible au joueur.
  - Taux de bonnes réponses entre 40 % et 80 % (25 % = hasard).
  - ≥ 10 % des parties mènent à l'arbre ou à une mutation.

## 8. Duel d'héritiers
- **Problème** : un duel de tenues au hasard existe déjà ailleurs et ne dit rien de MUTATION.
- **Écran par écran**
  - *Vote* : même parent, même pièce gardée, deux réponses côte à côte. « Qui a le mieux prolongé cette pièce ? » Auteurs masqués.
  - *Après le vote* : pourcentages et auteurs, puis accès à l'arbre.
  - *Limite* : aucun classement ni défaite affichée sur un profil. Participation des auteurs sur accord explicite.
- **Intérêt pour la communauté** : donne à Swipe Duel et Battle (D-026) une forme propre à l'app.
- **Technique** : L. `Battle`, `BattleEntry` et `Vote` existent, et `seedOutfitId` peut désigner le parent commun ; aucune route n'existe. Il reste la fermeture des votes, l'anti-fraude et le calcul. Livrer d'abord sans rating.
- **Dépendances** : boucle stable (condition de D-026) et assez de paires. La base de test n'en contient qu'**un seul** groupe.
- **Feu vert** : ≥ 100 paires d'héritiers hors démonstration et critère de 30 % à 72 h atteint. Sinon, sprint 5.
- **Validation** : un vote par personne et par paire, vote impossible sur sa propre tenue, aucun auteur révélé par l'API avant le vote, ≥ 15 votes par paire médiane.

---

## Ce que je déconseille maintenant
- **Battle classée, rating, saisons, classements** : trop peu de joueurs, le haut du tableau se figerait.
- **Passeport par pays ou par ville** : le pays n'est jamais enregistré aujourd'hui, et D-006 protège la localisation. Commencer par générations et stylistes.
- **Vidéo SURVIVOR** : coûteuse ; prouver d'abord que l'affiche est exportée.
- **Score d'Influence public** : instable sur si peu de données.
- **Fusion de deux parents** : casse l'arbre à parent unique garanti par la base.
- **Alertes push de rappel** : si le push arrive, le réserver aux nouvelles réelles d'une pièce, avec heures calmes. Jamais « tu nous manques ».
- **Commentaires et messagerie** : exclus par D-006.

## Mesurer sans outil externe
| Indicateur | Source |
|---|---|
| Tenues mutées sous 72 h, créateurs mutés par semaine | `outfits` |
| Alertes ouvertes sous 24 h | `notifications.read_at` |
| Relais et profondeur des Drops | `challenge_entries` + `outfits` |
| Retour à J7 | Approximation par les dates de `sessions` |
| Balayage, exports, parties de Devine | Rien n'existe : petit journal interne à décider, sans donnée personnelle inutile |

Exclure toujours `is_demo` et le compte éditorial. Les seuils chiffrés sans référence sont des hypothèses de départ, à lire avec prudence sur un petit groupe.

## Décisions demandées à luca
1. Valider le parti pris « la pièce a une vie » et le noyau 1 à 3.
2. Accepter ou non la feuille de partage Android en test privé (D-027).
3. Accepter que Battle attende le seuil de l'idée 8.
