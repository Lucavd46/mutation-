# MUTATION — Document Produit (Agent 01 · Product Manager)

> Version 0.1 — 18/12/2026. Base : `BRIEF.md` du fondateur. Document de travail destiné au CTO et aux agents 02 (Game Design), 03 (DA), 12 (Growth).
> Convention : **[source]** = info vérifiée en ligne (URL en bas de section) ; **[incertain]** = info datée, partielle ou issue d'une source non neutre ; **[avis PM]** = jugement, pas un fait.

---

## 1. Vision produit

**MUTATION transforme le style en jeu collectif à transmission.** Personne ne part d'une page blanche : on hérite d'une tenue, on garde une pièce, on réinvente le reste, on la passe au suivant. Chaque tenue devient un maillon d'une lignée visible (le *Fashion DNA*) qui montre comment une pièce traverse les styles, les villes et les personnes. Là où Pinterest collectionne, où TikTok montre et où Vinted vend, MUTATION fait **jouer** : la contrainte « 1 pièce gardée » abaisse la barrière créative, crée une conversation entre inconnus et produit un objet partageable que personne d'autre n'a — l'arbre généalogique d'un look.

### Personas et proposition de valeur

| Persona | Qui | Job-to-be-done | Ce que MUTATION lui apporte | Ce qui le fera partir |
|---|---|---|---|---|
| **Yanis, 17 ans, sneakerhead** (Lyon) | Suit les drops, regarde des fit checks TikTok, n'a pas le budget pour tout acheter | « Prouver que j'ai l'œil » sans acheter | Composer avec des pièces qu'il n'a pas ; être reconnu (niveau, classement, « ma Jordan a survécu 7 générations ») | Catalogue sans les modèles qu'il connaît ; feed rempli de tenues médiocres |
| **Inès, 22 ans, styliste amateure** (étudiante mode/design) | Crée des moodboards, a un œil sûr, peu d'audience | Construire un portfolio et une réputation | Le score d'influence mesure *l'inspiration transmise*, pas les followers ; un arbre qui part d'elle = preuve d'impact | Outil de création pauvre (pas de flat lay soigné) ; algorithme qui ne la fait jamais émerger |
| **Malik, 26 ans, curieux en panne d'inspiration** | Achète en ligne, s'habille « safe » | « Comment porter cette pièce que j'ai déjà ? » | Partir d'*une* pièce et voir 30 façons de la porter (branches de l'arbre) | Obligation de créer pour en tirer de la valeur ; gamification infantilisante |
| **Clara, 20 ans, créatrice TikTok mode** (40 k abonnés) | Produit du contenu quotidien | Formats récurrents, engageants, faciles à tourner | Un format vidéo natif (« ma tenue a muté 12 fois, regardez où elle a fini ») + défis à lancer à sa communauté | Export vidéo médiocre/watermark envahissant ; pas de moyen d'amener sa commu sur *son* arbre |

**[avis PM]** Le persona prioritaire du MVP est **Yanis + Inès** (créateurs actifs). Malik est un consommateur passif : précieux à l'échelle, inutile au démarrage. Clara est un *canal* (Growth), pas un cœur de cible produit.

---

## 2. Étude de la concurrence

### 2.1 Synthèse

Le marché se coupe en quatre familles ; **aucune ne propose la transmission/lignée de tenues comme mécanique centrale** (à ma connaissance, au 18/12/2026 — vérification non exhaustive) :

1. **Collage/outfit social** (Polyvore †, Combyne, Shuffles) — prouvé : les gens aiment composer des tenues virtuelles. Échec récurrent : rétention et monétisation.
2. **Dressing digital utilitaire** (Whering, Acloset, Indyx) — très gros volumes, usage solitaire, peu social.
3. **Jeu de mode** (Dress To Impress sur Roblox) — preuve massive que *thème + temps limité + vote* fonctionne chez les ados.
4. **Commerce social / revente** (Depop, Vinted, GOAT, StockX) — transactionnel, la social sert la vente.
5. Et la concurrence réelle : **TikTok / Instagram / Pinterest**, où se passe déjà la conversation mode.

### 2.2 Fiches

**Polyvore (2007–2018) — l'ancêtre direct**
- *Ce qu'il faisait* : index produits alimenté par les utilisateurs (« clipper ») et des retailers ; collages appelés « Sets » ; like/commentaire ; chaque pièce renvoyait vers la page produit (affiliation). [source]
- *Ce qui marchait* : jusqu'à ~17 M visiteurs uniques/mois en 2012, ~20 M rapportés en 2013-14 ; rachat par Yahoo (2015, ~230 M$ allégués). [source]
- *Failles* : dépendance à un propriétaire ; fermeture sans préavis le 5 avril 2018 après rachat par SSENSE, données utilisateurs mal restituées → colère de la communauté. [source] La gestion des droits images (catalogue « clippé » sur des sites tiers) n'est pas documentée publiquement [incertain] — c'était un modèle toléré par les marques car il générait du trafic affilié.
- *MUTATION diffère* : la tenue n'est pas un objet final mais un maillon ; mobile vertical ; jeu. **Leçon** : un catalogue « clippé » depuis le web n'est pas un modèle juridique reproductible en 2026 sans accord ; et la confiance communauté = exportabilité des données.

**Combyne (Allemagne, depuis ~2015)**
- *Ce qu'il fait* : « combyner » virtuel, items de 800+ marques/boutiques, 35+ catégories ; **Outfit Challenges quotidiens** créés par les utilisateurs, vote par likes ; suivi, chat, matching par style ; achat via partenaires ; upload de ses propres pièces. Premium (2,99 $ / 19,99 $) et **« Superlikes » payants**. Note App Store 4,8 (~88 k avis). [source]
- *Revendique* 10 M+ utilisateurs, 85 k tenues créées/jour [source, auto-déclaratif, non daté → incertain].
- *Ce qui marche* : preuve que le défi quotidien de collage retient une niche Gen Z très engagée.
- *Failles* [avis PM] : esthétique « collage d'ado » peu premium, faible visibilité culturelle hors app, Superlikes payants = pay-to-win sur les votes (exactement ce que le brief interdit).
- *MUTATION diffère* : la lignée (Combyne = défis isolés), DA underground streetwear vs mode générale, aucun avantage payant en compétition. **C'est le concurrent le plus proche fonctionnellement : il faut l'étudier à fond (test utilisateur interne).**

**Shuffles by Pinterest (2022) → Pinterest Collages (2023)**
- *Ce qu'il fait* : collages à partir des images Pinterest ou de photos, **détourage automatique**, animations d'objets, objets liés à leurs Pins, liens marchands. [source]
- *Ce qui a marché* : lancement sur invitation (5 invitations/utilisateur), viralité TikTok, n°1 Lifestyle US en août 2022, top 20 non-gaming iOS. [source]
- *Failles* : en sept. 2023, retombé n°121 Lifestyle ; Pinterest intègre la fonction dans l'app principale (« Collages »). [source] Statut actuel de l'app autonome : toujours listée sur l'App Store, activité réelle **[incertain]**.
- *MUTATION diffère* : Shuffles = outil créatif sans boucle sociale forte → pic puis chute. **Leçon clé : un bel outil de collage ne retient pas ; il faut une raison de revenir (un autre humain qui attend votre réponse).**

**Whering (UK, 2021)**
- *Ce qu'il fait* : dressing digital, planification de tenues, valises, partage d'idées ; « Dress Me » aléatoire ; IA d'outfits ; prévu : reco météo/humeur, scan de galerie, essayage virtuel, revente. **10 M utilisateurs, levée seed 7 M$ (eBay Ventures, Google AI Futures Fund), juillet 2026.** [source]
- *Ce qui marche* : utilité quotidienne (« quoi porter ? »), argument durabilité.
- *Failles* : usage solitaire, peu/pas de feed social [source Indyx, non neutre] ; la valeur dépend de l'effort de numérisation de son dressing (friction d'onboarding).
- *MUTATION diffère* : jeu social, pas utilitaire. **Risque** : Whering/Acloset peuvent ajouter un mode social ; nous ne pouvons pas, nous, devenir un bon dressing utilitaire — ne pas les affronter sur ce terrain.

**Acloset (Corée)**
- Dressing IA, détourage auto, reco quotidienne météo, **feed social (follow, commentaires)**, marketplace d'occasion (mise en relation simple). Freemium : 100 pièces gratuites, abonnement 3,99 $ à 24,99 $/mois selon taille du dressing. [source Indyx — concurrent, non neutre]
- *MUTATION diffère* : orienté créativité/compétition, pas gestion. Leçon : le **détourage automatique** est désormais un standard attendu, pas un différenciateur.

**Indyx (US)** — dressing digital + stylistes humains, cible plutôt 25-45 ans [source site officiel]. Pas concurrent direct ; idée à retenir : « styliste reconnu = statut ».

**Lookbook.nu (2008–2023)**
- Photos de tenues portées, pièces taguées, système de « hype » anonyme, réputation. ~60 k membres actifs, jusqu'à 1,75 M visiteurs uniques/mois ; absorbé par Instagram, site inaccessible depuis fin sept. 2023. [source]
- **Leçon** : un réseau social mode *généraliste* se fait manger par la plateforme généraliste qui fait mieux le feed. MUTATION ne doit pas être « Instagram pour streetwear » — il doit offrir une mécanique qu'Instagram ne peut pas copier facilement sans dénaturer son produit (la lignée contrainte).

**Dress To Impress (Roblox, nov. 2023)**
- Thème imposé, **6 minutes** pour composer, défilé, notes 1-5 étoiles par les autres joueurs, podium ; 14 rangs (« New Model » → « Fashion Goddess ») ; modes Style Showdown (élimination, 10 joueurs), Duos, Freeplay. ~9,7 Md de visites, pic 1,5 M joueurs simultanés, >250 k CCU moyens en sept. 2024 ; collaborations Charli XCX, Lady Gaga, Wicked. [source — site d'analytics tiers, chiffres à recouper]
- *Ce qui marche* : boucle courte, contrainte de thème + temps, jugement par les pairs, progression par rangs. **C'est la meilleure preuve de marché pour BATTLE / BLIND FIT.**
- *Failles* : vote toxique/troll connu de la communauté [incertain, non sourcé], avatars ≠ vraies pièces, aucune passerelle vers le style réel.
- *MUTATION diffère* : vraies pièces/streetwear réel, asynchrone (pas besoin de 10 joueurs en même temps), lignée persistante. **Mais** DTI montre que les ados veulent du *synchrone/compétitif* ; notre asynchronisme est un pari.

**Depop / Vinted**
- Revente C2C. Depop perçu par la Gen Z comme « plus social que shopping » ; racheté par eBay (~1,4 Md$, clôture 30/07, année non précisée sur la page — **2026** d'après le contexte [incertain]). Vinted a dépassé Depop en utilisateurs actifs hebdo aux US en 2026. [source Apptopia]
- *MUTATION diffère* : nous ne vendons pas. **Opportunité V2** : « Cette pièce existe sur Vinted/Depop » = affiliation seconde main, cohérent avec l'archive/vintage.

**GOAT / StockX**
- Marketplaces sneakers/streetwear ; la social reste marginale, StockX lance du **live shopping** en 2026. [source]
- *MUTATION diffère* : nous sommes l'endroit où l'on *joue* avec les pièces avant de les acheter → partenaire d'affiliation potentiel, pas concurrent.

**TikTok / Instagram / Pinterest — la vraie concurrence pour le temps d'attention**
- Formats « fit check », « styling one piece 5 ways », Duet/Stitch, sticker « Add Yours » (chaînes de participation) [connaissance générale, non sourcé ici].
- *MUTATION diffère* : ces chaînes existent déjà mais sont **éphémères et non structurées** ; MUTATION les rend persistantes, traçables et contraintes. **Corollaire stratégique : on ne bat pas TikTok, on l'utilise comme canal de distribution (export vidéo de l'ADN).**

**BeReal (leçon, pas concurrent)**
- Pic >10 M DAU (août 2022) puis ~6 M DAU au printemps 2023, racheté par Voodoo en juin 2024 (~500 M€ rapportés). [source]
- **Leçon** : un rendez-vous quotidien crée un pic, pas une rétention. Le DAILY DROP du brief doit produire du contenu qui *vaut* d'être revu, pas seulement une notification.

**Sources §2** :
[Polyvore – Wikipedia](https://en.wikipedia.org/wiki/Polyvore) · [TechCrunch – fermeture Polyvore](https://techcrunch.com/2018/04/05/polyvore-is-shutting-down-after-being-acquired-by-fashion-e-commerce-site-ssense) · [Combyne – App Store](https://apps.apple.com/us/app/id989727742) · [Combyne – About](https://www.combyne.com/about) · [TechCrunch – Shuffles viral 2022](https://techcrunch.com/2022/08/24/shuffles-pinterests-invite-only-collage-making-app-is-blowing-up-on-tiktok-heres-how-to-get-in) · [TechCrunch – Pinterest Collages 2023](https://techcrunch.com/2023/09/14/pinterests-gen-z-focused-shuffles-app-has-now-inspired-a-new-pinterest-feature) · [Tech.eu – Whering 7 M$](https://tech.eu/2026/07/07/whering-lands-7m-as-digital-wardrobe-platform-reaches-10m-users/) · [Indyx – Acloset vs Whering (non neutre)](https://www.myindyx.com/versus/acloset-vs-whering) · [Indyx](https://www.myindyx.com) · [Snagged – Lookbook.nu](https://snagged.com/post/what-happened-to-lookbook-nu-the-rise-of-fashion-influencers-before-instagram) · [RoWatcher – Dress To Impress](https://rowatcher.com/news/dress-to-impress-how-a-teen-developer-s-fashion-game-hit-9-7-billion-visits) · [Apptopia – Vinted vs Depop](https://apptopia.com/en/insights/vinted-passed-ebays-depop/) · [StockX Live](https://stockx.com/about/en-us/stockx-live-coming-this-summer/) · [BeReal – Wikipedia](https://en.wikipedia.org/wiki/BeReal)

---

## 3. Analyse honnête du potentiel (cofondateur sceptique)

### Forces réelles
- **Une mécanique, pas une feature.** « Garder 1 pièce, changer le reste » est compréhensible en 5 secondes, se joue sans talent particulier (la contrainte guide) et produit mécaniquement du contenu dérivé. C'est rare.
- **Un artefact viral natif** : la lignée animée (« G0 → G7, 4 pays ») est un format vidéo que TikTok/Reels n'ont pas. C'est notre meilleur canal d'acquisition.
- **Mesure d'influence différente** : on mesure l'inspiration transmise (descendants), pas les followers → donne une chance aux petits comptes, argument fort pour Inès.
- **Preuves de marché adjacentes** : Polyvore (20 M visiteurs), Combyne (10 M revendiqués), DTI (milliards de visites) — composer des tenues virtuelles est un comportement de masse chez les 13-25 ans.

### Faiblesses
- **Cold start structurel.** Un arbre a besoin d'autres joueurs *après* moi. Sans volume, ma tenue n'est jamais mutée → la promesse centrale échoue → churn. C'est le risque n°1.
- **Le catalogue est le produit.** Sans les pièces que les ados désirent (Jordan, Salomon, Carhartt, Corteiz…), Yanis ne reste pas. Avec, on a un problème de droits (voir §4). Il n'y a pas de solution gratuite.
- **Création = effort.** Composer une tenue prend 2-5 min. La majorité des utilisateurs d'un réseau social ne créent pas (règle 90/9/1). Il faut un mode consommation solide (feed, explore ADN) sinon on ne garde que 10 % des inscrits.
- **Qualité moyenne faible** : les collages amateurs sont souvent laids. Un feed de collages laids tue la promesse « premium underground ». Il faut un Fit Builder qui rend beau par défaut (cadrage, ombres, fond, grille flat lay).
- **Combyne existe** et fait déjà 80 % de « composer + défis quotidiens + vote ». Notre différenciation repose entièrement sur la lignée + DA + streetwear. Si la lignée n'engage pas, nous sommes un Combyne mieux dessiné.

### La règle « exactement 1 pièce » est-elle trop rigide ?
**[avis PM] Non, à garder — c'est l'identité du produit — mais à préciser :**
- Elle est **rigide sur des tenues pauvres** : si G0 a 3 pièces, garder 1 = changer 2 ; si G0 en a 8, garder 1 = tout reconstruire (effort élevé). → Imposer **3 à 6 pièces par tenue** au MVP (minimum = tenue lisible, maximum = mutation faisable).
- **Quelle pièce compte ?** Garder une paire de lunettes ou une bague rend la lignée illisible. → La pièce transmise doit appartenir aux **catégories « principales »** (haut, bas, chaussures, veste/manteau, couvre-chef éventuellement). Accessoires libres, non transmissibles au MVP.
- **Le reste est-il « obligatoirement remplacé » ?** Le brief dit « remplaçant les autres ». Si je retire une pièce sans la remplacer, est-ce valide ? → Règle : toutes les autres pièces du parent disparaissent ; la nouvelle tenue respecte 3-6 pièces. On vérifie *une seule pièce en commun* (par identifiant Garment), donc garder deux fois la même pièce par hasard = invalide → message clair.
- Variantes à tester **après** le MVP (A/B, par Game Design) : « Mutation douce » (2 pièces gardées) pour les débutants ; « Mutation inverse » (changer 1 seule pièce). À ne pas lancer sans données.

### Questions ouvertes (qu'on ne sait PAS aujourd'hui)
1. Les gens mutent-ils des tenues **d'inconnus** spontanément, ou seulement dans un cadre de défi ? (hypothèse à valider en premier)
2. La lignée est-elle intéressante à *regarder* pour les non-créateurs ? (sinon le Fashion DNA est un gadget de créateur)
3. Catalogue curé (pauvre mais propre) ou upload utilisateur (riche mais sale) : lequel produit le plus de mutations ?
4. Asynchrone suffit-il, ou faut-il des moments synchrones (DTI) pour créer l'adrénaline ?
5. Quelle part du public 16-20 ans accepte une app de plus ? (coût d'acquisition inconnu)

---

## 4. Risques principaux et solutions

| # | Risque | Gravité | Solution concrète |
|---|---|---|---|
| R1 | **Cold start** : tenues jamais mutées, arbres vides | Critique | (a) **Daily Seed** : chaque jour, *une* tenue racine officielle que tout le monde mute → tout le monde joue sur le même arbre, densité garantie ; (b) seed initial : 30-50 stylistes recrutés (Growth) produisant 300+ tenues avant ouverture ; (c) lancement sur **une communauté/ville** (invitation, à la Shuffles) plutôt que mondial ; (d) notification « Ta tenue a été mutée » = moteur de retour n°1, à prioriser. |
| R2 | **Droits images & marques** (photos produit = œuvres protégées par le droit d'auteur des photographes/marques ; logos = marques déposées ; risque de notifications de retrait, voire action) | Critique | MVP : **aucune image scrapée**. Trois sources seulement : (1) **pièces génériques produites par nous** (photos/illustrations de pièces non logotées, « archétypes » : baggy noir, maillot vintage rayé…) ; (2) **uploads utilisateurs de leurs propres vêtements** (ils sont auteurs de la photo ; CGU avec licence d'usage + garantie) avec détourage ; (3) marques citées **uniquement en métadonnées texte** (« type Jordan 4 »). V1 : flux produits sous licence (programmes d'affiliation / partenariats marques) avec conditions écrites. Procédure de notification/retrait (DSA/DMCA) dès le jour 1. **Validation par un avocat PI avant lancement public** — en particulier la question des photos utilisateurs montrant des logos et des modèles protégés par dessins & modèles [incertain juridiquement]. |
| R3 | **Mineurs & conformité** (cible 16-20 → mineurs ; DSA art. 28 sur la protection des mineurs, RGPD consentement, règles des stores) | Élevée | Âge minimum **15 ans** au MVP (pas 13) [à valider par juriste, réglementation FR/UE mouvante] ; pas de messagerie privée au MVP ; profil mineur privé par défaut pour la localisation ; pas de ciblage publicitaire ; ville facultative et jamais plus fine que la ville. |
| R4 | **Modération** : photos uploadées (nudité, visages, contenus haineux sur vêtements), commentaires toxiques, harcèlement sous les votes | Élevée | Uploads = **pièces détourées uniquement** (pas de photos de personnes au MVP → réduit drastiquement le risque) ; modération auto d'images à l'upload (service tiers) + file humaine ; commentaires avec filtre + possibilité de les désactiver ; signalement/blocage dès le MVP ; votes de Battle anonymes et sans commentaire. |
| R5 | **Rétention** : pic de curiosité puis chute (Shuffles, BeReal) | Élevée | Boucle de retour basée sur **autrui** (« ta tenue a muté », « ta pièce a survécu à G5 ») plutôt que sur une streak ; Daily Seed ; récap hebdo « ton ADN cette semaine ». Pas de streak punitive (conforme au brief). |
| R6 | **Qualité de contenu** : collages laids → DA premium contredite | Moyenne | Fit Builder « beau par défaut » : grille flat lay magnétique, ombres auto, fond éditorial ; catalogue curé ; ranking feed pondéré par qualité (mutations reçues, sauvegardes) plutôt que par likes bruts. |
| R7 | **Fraude / triche** : multi-comptes pour gonfler arbres et influence, votes de complaisance | Moyenne | Influence pondérée par la **diversité des stylistes distincts** et l'ancienneté des comptes ; plafonnement des mutations d'un même compte dans un arbre ; vérification téléphone pour voter en Battle (V1) ; détection de graphe (V1). |
| R8 | **Technique** : arbres profonds/larges (requêtes récursives), canvas 60 FPS sur milieu de gamme, export vidéo coûteux | Moyenne | Stocker `rootId`, `depth`, `path` matérialisé sur Outfit (pas de récursion au runtime) ; vue ADN paginée par génération ; canvas limité à 6 pièces + accessoires ; export vidéo **côté client** en V1, image statique au MVP. Cible A56 testée dès la semaine 1. |
| R9 | **Marché** : Combyne ou Pinterest copie la lignée ; ou TikTok suffit aux utilisateurs | Moyenne | La défense n'est pas la feature mais la **communauté streetwear + DA + données de lignée** accumulées. Aller vite sur une niche dense plutôt que large. |
| R10 | **Suppression & intégrité de l'arbre** : un utilisateur supprime une tenue au milieu d'une lignée (RGPD : droit à l'effacement) | Moyenne | Nœud « fantôme » : la tenue disparaît (images, auteur anonymisé) mais le maillon structurel et la pièce transmise restent visibles en « tenue supprimée » ; règle à valider par le juriste. |

---

## 5. Fonctionnalités différenciantes vs « nice to have »

**Différenciantes réelles (ce qui fait que MUTATION n'est pas Combyne) :**
1. **Mutation contrainte (1 pièce gardée)** avec validation serveur.
2. **Fashion DNA** : lignée navigable, pièce transmise surlignée, stats d'arbre (descendants, profondeur, stylistes, pays).
3. **Daily Seed** (fusion de MUTATION et DAILY DROP, voir §6) : un arbre commun quotidien.
4. **Export « lignée » 9:16** (image au MVP, vidéo animée en V1) — moteur viral.
5. **Score d'influence par transmission** (descendants, diversité), formule publique.
6. **DA underground premium** (rôle de l'agent 03) — différenciation perçue réelle sur ce segment.

**Utiles mais standard (attendus, pas différenciants) :** détourage auto, feed vertical, likes/sauvegardes, profil, recherche catalogue, notifications.

**Nice to have (plus tard) :** mode silhouette/mannequin, rotation libre avancée et verrouillage de pièces, comparaison 2 tenues, génération aléatoire, ADN stylistique en %, cosmétiques, saisons, titres, messagerie, SQUAD, CITY WAR, CHAOS, BUDGET BATTLE (nécessite des prix fiables = catalogue sous licence), BLIND FIT, thèmes de profil, collections.

---

## 6. Le MVP

### Hypothèse à valider (une seule)
> **« Des inconnus mutent spontanément les tenues des autres, et le fait d'être muté fait revenir le créateur. »**
Tout ce qui ne sert pas à tester ça sort du MVP.

### Modes de jeu : 8 → 2
| Mode | MVP ? | Raison |
|---|---|---|
| **MUTATION** | ✅ | C'est le produit. |
| **DAILY DROP → refondu en DAILY SEED** | ✅ | Au lieu d'« une pièce imposée », chaque jour une **tenue racine officielle** (G0) à muter en 24 h. Résout le cold start (tout le monde sur le même arbre), crée le rendez-vous quotidien, produit chaque jour un arbre riche exportable. |
| BATTLE | ❌ → V1 | Nécessite assez de votants simultanés pour être équitable ; anti-fraude des votes à construire. Premier mode ajouté si les métriques MVP sont atteintes. |
| CHAOS | ❌ → V1 | Variante de règles, peu coûteuse ensuite (Game Design). |
| BLIND FIT | ❌ → V2 | Fort potentiel « révélation » mais casse la qualité de contenu ; à tester comme événement. |
| BUDGET BATTLE | ❌ → V2 | Exige des prix fiables = catalogue licencié. |
| SQUAD | ❌ → V2 | Collaboratif temps réel/asynchrone complexe, besoin d'amis déjà présents. |
| CITY WAR | ❌ → V2 | Exige une densité par ville que nous n'aurons pas ; risque vie privée (mineurs + localisation). |

### DEDANS
- **Onboarding** : choix de 3 univers, tutoriel = première mutation guidée du Daily Seed (objectif : tenue publiée < 3 min).
- **Auth** : email + Apple/Google ; âge ≥ 15 ans déclaré.
- **Fit Builder flat lay** : drag & drop, resize, rotation simple, z-order, suppression/remplacement, undo/redo, brouillon local, 3-6 pièces principales + 0-3 accessoires, rendu « beau par défaut ».
- **Catalogue curé** ~400-600 pièces génériques (13 univers → MVP : 5 univers max, ex. Streetwear, Y2K, Workwear, Gorpcore, Football culture — choix à arbitrer avec DA), filtres catégorie/couleur/univers.
- **Upload de ses pièces** avec détourage (service ou on-device) + modération auto.
- **Mutation** : bouton MUTER sur toute tenue, sélection de la pièce gardée (verrouillée sur le canvas), validation serveur (parent existant, 1 seule pièce commune, pas de cycle — garanti par construction : un enfant est toujours créé après son parent).
- **Fashion DNA v1** : vue arbre verticale par générations, pièce transmise surlignée, compteurs (descendants, profondeur, stylistes distincts), navigation parent/enfants. Pas de zoom/pan libre ni comparaison.
- **Export image 9:16** de la lignée (G0 → tenue courante) avec marque MUTATION discrète.
- **Feed vertical** (Pour toi + Daily Seed) avec like, sauvegarde, partage externe, suivre, MUTER, ouvrir l'ADN. Reco simple : récence + mutations reçues + diversité créateurs (plafond d'apparition par créateur).
- **Profil** : avatar, pseudo, bio, niveau, tenues publiées, arbres initiés, score d'influence.
- **Gamification minimale** : XP, 3 premiers niveaux (Rookie → Creator → Stylist), 1 mission quotidienne, 5-8 badges, score d'influence v0 (formule publiée).
- **Notifications** : « ta tenue a été mutée », « nouveau Daily Seed », « ta pièce a atteint G5 » — configurables.
- **Sécurité** : signalement, blocage, suppression de compte, CGU/confidentialité, back-office modération minimal.
- **Analytics produit** (événements définis dès le sprint 1).

### DEHORS (et pourquoi)
- 6 modes de jeu sur 8 (cf. tableau).
- **Commentaires** → V1 (coût de modération élevé sur un public mineur ; les réactions + mutations sont *la* réponse sociale). [désaccord possible avec Growth]
- **Messagerie** → V2 (risque mineurs, modération).
- Mode silhouette/mannequin, comparaison, génération aléatoire, verrouillage multiple → V1/V2.
- Export **vidéo** animé → V1 (image d'abord, pour valider l'appétit de partage).
- Classements, saisons, cosmétiques, titres, niveaux 4-6 → V1 (pas de classement sans masse critique, sinon il est figé par les 10 premiers).
- ADN stylistique en % → V1 (dépend d'un tagging catalogue fiable).
- Monétisation (MUTATION+, affiliation, sponsoring) → V1/V2 : aucune ligne de revenu au MVP.
- Catalogue de marques réelles sous licence → V1, conditionné juridique.
- WebSockets / temps réel → inutile au MVP (notifications push + polling suffisent).
- Internationalisation complète → MVP en FR + EN de base, lancement sur un marché.

### Critères de succès du MVP (bêta fermée, 6 semaines, 500-1 500 utilisateurs d'une même communauté)
| Métrique | Seuil « go V1 » | Seuil « pivot » |
|---|---|---|
| % de tenues publiées mutées au moins 1 fois sous 72 h (hors Daily Seed) | **≥ 30 %** | < 10 % |
| % de nouveaux utilisateurs publiant une mutation en 1re session | ≥ 50 % | < 25 % |
| Rétention J7 / J30 (actif = ouvre l'app) | ≥ 30 % / ≥ 15 % | < 15 % / < 5 % |
| Retour sous 24 h après notification « ta tenue a été mutée » | ≥ 40 % | < 15 % |
| Profondeur médiane des arbres Daily Seed | ≥ 6 générations | < 3 |
| Exports partagés / créateurs actifs hebdo | ≥ 15 % | < 3 % |

Le critère **n°1 est le taux de mutation organique** : s'il échoue, la gamification ne sauvera rien.

---

## 7. User stories du MVP (MoSCoW)

### MUST
1. **Mutation** — En tant que créateur, je veux muter une tenue du feed en gardant exactement une pièce principale, afin de répondre à un autre styliste.
   *CA* : bouton MUTER visible sur chaque post ; je choisis la pièce gardée avant d'entrer dans le builder ; elle est verrouillée ; la publication est refusée (message explicite) si 0 ou ≥ 2 pièces communes avec le parent ; le parent/génération s'affichent sur ma tenue.
2. **Daily Seed** — En tant qu'utilisateur, je veux une tenue du jour commune à muter, afin d'avoir une raison simple de créer chaque jour.
   *CA* : un seed publié chaque jour à heure fixe (fuseau du marché) ; muter le seed ou une de ses descendantes compte ; fenêtre 24 h puis l'arbre est « figé » mais consultable.
3. **Fit Builder** — En tant que créateur, je veux composer une tenue par glisser-déposer sur un flat lay, afin de produire un visuel soigné en moins de 3 minutes.
   *CA* : drag, resize, rotation, z-order, suppression, undo/redo (≥ 20 pas) ; 3-6 pièces principales ; brouillon conservé si l'app est tuée ; 60 FPS sur Galaxy A56 avec 9 éléments.
4. **Catalogue** — En tant que créateur, je veux trouver une pièce par catégorie, couleur et univers, afin de compléter ma tenue rapidement.
   *CA* : résultats < 500 ms (p95) ; images détourées ; aucune image sans licence documentée en base (champ `licenseSource` obligatoire).
5. **Fashion DNA** — En tant qu'utilisateur, je veux voir la lignée d'une tenue et la pièce transmise à chaque génération, afin de comprendre comment elle a évolué.
   *CA* : accès depuis tout post ; affichage par générations ; pièce transmise surlignée ; compteurs descendants/profondeur/stylistes distincts ; tenue supprimée affichée en nœud anonyme.
6. **Notification de mutation** — En tant que créateur, je veux être prévenu quand ma tenue est mutée, afin de voir ce que les autres en ont fait.
   *CA* : push ≤ 5 min ; regroupement au-delà de 3/heure ; désactivable par type.
7. **Feed** — En tant qu'utilisateur, je veux un feed vertical plein écran de tenues, afin de découvrir et choisir quoi muter.
   *CA* : préchargement des 3 suivants ; même créateur max 1 fois sur 10 posts ; like, sauvegarde, suivre, partager, MUTER, ADN.
8. **Onboarding + première mutation** — En tant que nouvel utilisateur, je veux être guidé sur ma première mutation, afin de comprendre la règle sans lire.
   *CA* : ≤ 4 écrans avant le builder ; tutoriel sautable ; première tenue publiée mesurée (événement analytics).
9. **Sécurité** — En tant qu'utilisateur, je veux signaler/bloquer un compte ou une tenue et supprimer mon compte, afin de me sentir en sécurité.
   *CA* : signalement en 2 taps ; bloqué = invisible des deux côtés ; suppression de compte effective ≤ 30 jours, nœuds anonymisés.
10. **Auth & âge** — En tant que nouvel utilisateur, je veux créer un compte en 30 s, afin de commencer à jouer.
    *CA* : Apple/Google/email ; âge déclaré ≥ 15 ans sinon refus ; pseudo unique filtré.

### SHOULD
11. **Upload de mes pièces** — … afin de jouer avec mon vrai dressing. *CA* : détourage auto ; modération auto avant publication ; pièce privée par défaut, publique quand utilisée dans une tenue publiée ; CGU acceptées (je suis auteur de la photo).
12. **Export lignée 9:16** — … afin de partager mon arbre sur TikTok/Instagram. *CA* : image PNG ≤ 2 Mo, G0→ma tenue (max 8 générations, ellipse au-delà), pseudo + logo discret, lien profond.
13. **Profil & influence** — … afin de montrer mon impact. *CA* : score d'influence v0 visible avec sa formule (« ? ») ; liste tenues + arbres initiés.
14. **Progression** — … afin de sentir que je progresse. *CA* : XP par publication/mutation reçue ; niveaux 1-3 ; 1 mission/jour ; aucune perte d'XP en cas d'absence.

### COULD
15. Commentaires filtrés (si modération prête). 16. Recherche de stylistes. 17. Choix des univers modifiable dans les réglages. 18. Mode sombre/clair (si DA le souhaite — probablement sombre uniquement).

### WON'T (MVP)
Battle, Chaos, Blind Fit, Budget Battle, Squad, City War, messagerie, classements, saisons, cosmétiques, silhouette, export vidéo, MUTATION+, affiliation.

---

## 8. Roadmap

| Phase | Durée indicative* | Contenu | Jalon de sortie |
|---|---|---|---|
| **Phase 0 — Cadrage** | 2-3 sem. | Livrables Phase 1 du brief ; choix DA ; avis juridique catalogue/mineurs ; **test papier/Figma de la mutation avec 15-20 ados** ; production de 400 pièces génériques | Juriste OK sur sources catalogue ; ≥ 70 % des testeurs comprennent la règle sans aide |
| **MVP — Bêta fermée** | 10-12 sem. dev + 6 sem. bêta | Périmètre §6 ; lancement sur invitation dans 1 communauté (ex. un serveur Discord sneakers + 2-3 créateurs TikTok FR — Growth) | Seuils « go V1 » du §6 |
| **V1 — Lancement public FR** | +3-4 mois | BATTLE (vote anonyme, révélation), CHAOS, commentaires, export **vidéo** animé, classements hebdo, niveaux 4-6, ADN stylistique %, comparaison 2 générations, 1er catalogue sous licence (affiliation), MUTATION+ v0 (stats avancées, exports HD — jamais d'avantage compétitif) | 50 k inscrits, J30 ≥ 15 %, ≥ 1 partenariat marque signé, premier revenu |
| **V2 — Scale / international** | +6 mois | Saisons, cosmétiques, SQUAD, BLIND FIT (événementiel), BUDGET BATTLE, CITY WAR (si densité), messagerie (avec garde-fous mineurs), challenges sponsorisés, liens seconde main (Vinted/Depop), EN + 2 marchés | Coût d'acquisition < LTV estimée ; 2e marché avec J30 comparable |

\* Durées à confirmer par le CTO selon l'équipe réelle.

---

## 9. Remises en question du brief

1. **« 8 modes de jeu » → 2 au lancement.** Chaque mode fragmente une base d'utilisateurs déjà trop petite. DTI a grandi sur *un* mode avant d'en ajouter. On lance MUTATION + DAILY SEED, on ajoute BATTLE seulement si le taux de mutation organique est prouvé.
2. **DAILY DROP (pièce imposée) devrait devenir DAILY SEED (tenue racine commune).** Une pièce imposée crée N tenues isolées ; une tenue racine crée *un arbre* commun — c'est le seul moyen de garantir des arbres profonds au démarrage et un contenu quotidien exportable.
3. **Le catalogue « marques réelles » ne peut pas être le socle du MVP.** « Uniquement visuels autorisés » + « architecture prête pour vraies références » est juste, mais le brief sous-estime qu'il n'existe pas aujourd'hui de source légale gratuite d'images Nike/Jordan détourées. MVP = pièces génériques maison + uploads utilisateurs ; marques sous licence en V1. Accepter que le MVP soit moins « hype » côté sneakerheads.
4. **« Startup internationale » ≠ lancement international.** Le cold start impose une densité locale. Lancer sur une communauté (une ville / un réseau de créateurs FR), internationaliser l'architecture mais pas le go-to-market.
5. **Trop de gamification avant le cœur.** 6 niveaux, saisons, cosmétiques, titres, classements, collections au lancement = une méta-couche autour d'une boucle non prouvée. Au MVP : XP, 3 niveaux, 1 mission, score d'influence. Les classements sans masse critique figent le haut du tableau et démotivent.
6. **Fonctions à risque pour un public mineur (messagerie, CITY WAR, ville sur le profil, commentaires) hors MVP.** Le brief vise 16-20 ans ; la conformité (DSA, RGPD mineurs) et la modération doivent dicter le périmètre social, pas l'inverse. Corollaire : âge minimum 15 ans.

---

## 10. Questions pour le CTO / les autres agents

**CTO**
- Modèle de lignée : OK pour `Outfit.parentId`, `rootId`, `depth`, `path` matérialisé + table `OutfitItem.inheritedFromParent` ? La validation « exactement 1 pièce commune » se fait sur l'identité `Garment` — comment traiter un même modèle uploadé deux fois par deux utilisateurs (deux Garments distincts) ?
- Détourage : service tiers (coût/latence, données envoyées hors UE ?) ou modèle on-device sur A56 ?
- Export image 9:16 : rendu client (Flutter) ou serveur ?
- Budget de dev réel : 10-12 semaines pour le périmètre §6 est-il crédible avec l'équipe disponible ?
- Arbitrage nœud « supprimé » vs droit à l'effacement : besoin d'un avis juridique, à mettre au planning.

**Game Design (02)**
- Formule exacte du score d'influence v0 (simple, publique, résistante aux multi-comptes) ?
- XP : quelle récompense pour *être muté* vs *muter* ? (Je propose : être muté par un styliste distinct > muter.)
- Que se passe-t-il à la fin des 24 h du Daily Seed (révélation de la « branche la plus longue », de la « pièce survivante » ?) — c'est notre moment de fierté quotidien.
- Règle des accessoires : transmissibles ou non ? Ma position : non au MVP.

**Direction Artistique (03)**
- Le Fit Builder doit rendre un collage amateur « éditorial » par défaut : grille, ombres, fonds — quelles contraintes de rendu ?
- Style des pièces génériques maison : photo détourée réaliste ou illustration ? (Impact coût de production + cohérence + droits.)
- Comment rendre la pièce transmise immédiatement lisible dans le feed (pas seulement dans l'ADN) ?

**Growth (12)**
- Quelle communauté de lancement unique (ville, Discord, collectif) permet 500-1 500 utilisateurs denses ?
- Recrutement de 30-50 « stylistes fondateurs » avant ouverture : faisable ? contrepartie ?
- L'export lignée 9:16 vous suffit-il comme format TikTok au MVP, ou l'animation vidéo est-elle indispensable dès le jour 1 ? (Si oui, je remonte l'export vidéo en MUST.)
- Invitation-only (modèle Shuffles 2022) : pour ou contre ?
