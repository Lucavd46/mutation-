# MUTATION — Growth & Business (Agent 12)

> Version 1 · 18/12/2026 · à arbitrer par le CTO avec Product (01), Game Design (02) et DA (03).
> Convention : **[S#]** = fait sourcé (voir la liste en fin de document) · **[H]** = hypothèse de travail, à valider · **[?]** = incertain ou non vérifié.

---

## 0. En une phrase

MUTATION gagne de l'argent comme un **club créatif**, pas comme une régie publicitaire : un abonnement cosmétique et analytique peu cher, de l'affiliation sur les pièces réelles, des drops sponsorisés **clairement étiquetés**. Le modèle ne tient que si la boucle de mutation crée assez de densité. La croissance passe donc avant la monétisation, au moins jusqu'à 100k MAU.

---

## 1. Modèle économique

### 1.1 Gratuit, pour toujours

Tout ce qui touche au jeu et au social reste gratuit : création, mutations, publications, tous les modes (Battle, Daily Drop, Chaos, Budget, Squad, City War, Blind Fit), votes, classements, dressing, messagerie, export vidéo standard (avec watermark).

**Règle absolue (non négociable) : aucun avantage payant en compétition.** On ne vend pas plus de votes, plus de visibilité dans le feed, plus de pièces dans le catalogue de Battle, ni d'XP, de boosts d'influence ou de « relances » de Daily Drop. Le score d'influence et les classements ignorent le statut d'abonné, et c'est vérifiable puisque la formule est publique.

### 1.2 MUTATION+ : 3,99 €/mois ou 29,99 €/an (TTC)

**Contenu** (aucun avantage compétitif) :
- **Stats avancées** : arbre ADN complet avec filtres (pays, générations, pièce survivante), courbe d'influence, carte des mutations, « qui t'a muté le plus ».
- **Exports améliorés** : Fashion DNA Reel en 1080p, sans watermark ou avec un watermark discret, 3 templates de montage, version sans musique, format carré et paysage.
- **Personnalisation du profil-magazine** : thèmes, typographies de couverture, bannière animée, mises en page de collections.
- **Outils de création de confort** : brouillons illimités (10 en gratuit), dossiers de favoris, historique d'undo étendu, comparateur multi-tenues. Ces outils ne doivent **pas** donner d'avantage en Battle : en compétition, tout le monde utilise le même builder et le même catalogue.
- Badge « + » discret, désactivable.

**Benchmarks réels :**

| App | Offre | Prix | Source |
|---|---|---|---|
| Snapchat+ | features cosmétiques et avancées | 3,99 $/mois au lancement (2022) | [S1] |
| Snap (toutes offres payantes) | >30 M d'abonnés annoncés le 04/11/2026 | — | [S2] |
| Discord Nitro Basic / Nitro | cosmétiques, uploads, profil | 2,99 $ / 9,99 $ par mois, 99,99 $/an | [S3] |
| VSCO Pro | outils créatifs | 59,99 $/an ou 12,99 $/mois | [S4] |

**Pourquoi 3,99 € :** le prix se cale sur le seuil « cosmétique social » de Snapchat+ et Nitro Basic, pas sur celui des outils pros comme VSCO. La cible est la Gen Z, souvent étudiante. L'annuel à 29,99 € fait environ −37 % : RevenueCat mesure une rétention à un an de 28,4 % pour les abonnements annuels contre 8,6 % pour les mensuels [S5], donc on pousse l'annuel. **[H]** Tester 2,99 € contre 3,99 € dès qu'on a du volume. Un tarif étudiant n'a pas de sens ici, puisque la cible entière est étudiante.

**Revenu net par abonné [H] :** le prix TTC inclut une TVA d'environ 20 %, puis l'App Store prend 15 % via le Small Business Program (sous 1 M$ de revenus annuels), et seulement 10 % sur les abonnements après un an sous les conditions alternatives UE [S6]. Avec un mix 50/50 mensuel/annuel, il reste **≈ 2,30 €/mois net par abonné**.

### 1.3 Cosmétiques (achat unitaire)

Packs de thèmes de profil, cadres d'arbre ADN, animations de révélation (Blind Fit), « skins » de carte de tenue, titres décoratifs. Prix : 0,99 à 4,99 €. **Les cosmétiques gagnés en jeu (saisons, succès) ne sont jamais vendus** : sinon ils perdent leur valeur de statut. Pas de loot box ni d'achat aléatoire : c'est risqué juridiquement pour un public mineur et contraire à l'esprit du produit.

### 1.4 Affiliation

Chaque pièce du catalogue qui correspond à une référence réelle propose « Où la trouver », avec la mention **« Lien affilié »** visible. Le classement des résultats ne dépend pas de la commission.

| Programme | Commission | Cookie | Réseau | Source / fiabilité |
|---|---|---|---|---|
| StockX | 3 % nouveau client / 1 % client existant (sneakers et streetwear) | 15 j | interne / réseaux | [S7] chiffres de 2019, **[?] à revérifier** |
| GOAT | ~2 % non confirmé | 30 j | Awin (US) | [S7] **[?]** |
| ASOS | 3–7 % (~6–7 % nouveaux clients) | 30–45 j | Awin, Rakuten | [S8] annuaire tiers **[?]** |
| Farfetch | 5–13 % selon éditeur et nouveau client | 30 j | Partnerize/Impact/Rakuten | [S9] annuaire tiers **[?]** |
| Zalando **Lounge** (DK) | 6 % | 30 j | Awin | [S10] concerne seulement le Lounge, pas zalando.fr **[?]** |
| END. | « compétitive », non publiée | — | Impact | [S11] |
| Marques indé DTC (ex. AlphaStyle) | 10–25 % | 30 j | Impact | [S12] |

**Lecture honnête :** les gros marketplaces streetwear paient **1 à 7 %**, les marques indépendantes **10 à 20 %**. Le resell (sneakers) paie mal. L'affiliation est un complément, pas le cœur du modèle. Les taux réels ne seront connus qu'après acceptation dans les programmes, qui refusent souvent les apps sans trafic : **[?]** prévoir un refus initial et commencer par des agrégateurs (Awin, Impact) et des marques indé en direct.

**Attention mineurs :** une part de la cible a entre 13 et 17 ans. Pas d'incitation à l'achat poussée, pas de profilage publicitaire pour les mineurs (le DSA l'interdit pour la publicité ciblée par profilage des mineurs) **[?] cadrage juridique à faire**.

### 1.5 Collaborations marques et challenges sponsorisés

Voir la section 8. Principe : un challenge sponsorisé porte **toujours** l'étiquette « Sponsorisé · [Marque] » sur la carte, dans le feed, dans l'ADN et dans la vidéo exportée. Le jury reste le vote communautaire anonyme, et la marque ne choisit pas le gagnant du classement. Elle peut seulement offrir un « coup de cœur » séparé et étiqueté.

---

## 2. Rentabilité : modèle simple

**Toutes les valeurs ci-dessous sont des hypothèses [H]**, sauf les tarifs unitaires sourcés (R2 [S13], Rekognition [S14]). Elles servent à raisonner, pas à prévoir.

### 2.1 Hypothèses

| Paramètre | 10k MAU | 100k MAU | 1M MAU |
|---|---|---|---|
| Part des MAU abonnés MUTATION+ | 1,0 % | 1,5 % | 2,0 % |
| Net par abonné / mois | 2,30 € | 2,30 € | 2,10 € (perte du taux 15 % au-delà de 1 M$ [S6]) |
| Acheteurs via affiliation / MAU / mois | 0,5 % | 0,5 % | 0,5 % |
| Commission moyenne par commande (panier 90 € × 5 %) | 4,50 € | 4,50 € | 4,50 € |
| Cosmétiques (ARPU mensuel) | 0,01 € | 0,01 € | 0,01 € |
| Collabs et drops sponsorisés / mois | 0 € | 3 000 € | 30 000 € |
| Images uploadées (photos dressing) / MAU / mois | 1 | 1 | 1 |
| Stockage par MAU, cumulé sur 12 mois | ~12 Mo | ~12 Mo | ~12 Mo |

Pour la conversion, RevenueCat mesure 2,18 % de « download-to-paid » à 35 jours pour les apps freemium [S5]. Mais ce chiffre porte sur des apps *dont l'abonnement est le produit*, alors que pour un réseau social la conversion est plus faible. D'où 1 à 2 % des MAU, qui reste **optimiste pour un réseau social** **[H]**.

### 2.2 Compte d'exploitation mensuel [H]

| €/mois | 10k MAU | 100k MAU | 1M MAU |
|---|---|---|---|
| **Revenus** | | | |
| MUTATION+ | 230 | 3 450 | 42 000 |
| Affiliation | 225 | 2 250 | 22 500 |
| Cosmétiques | 100 | 1 000 | 10 000 |
| Collabs / sponsorisé | 0 | 3 000 | 30 000 |
| **Total** | **~555** | **~9 700** | **~104 500** |
| **Coûts** | | | |
| Infra (API, Postgres, Redis, WebSockets) | 150 | 1 500 | 15 000 |
| Stockage objets + CDN / transformation d'images | 10 | 200 | 2 000 |
| Modération auto (~0,001 $/image [S14]) | 10 | 100 | 1 000 |
| Modération humaine | 0 (fondateur) | 2 000 (1 mi-temps) | 18 000 (4–5 ETP ou prestataire) |
| Outils, comptes stores, SaaS, juridique | 100 | 500 | 3 000 |
| Marketing (créateurs, events, print) | 300 | 5 000 | 30 000 |
| Équipe (chargée) | 0 | 12 000 (3 pers.) | 70 000 (12 pers.) |
| **Total** | **~570** | **~21 300** | **~139 000** |
| **Résultat** | **≈ 0** | **≈ −11 600** | **≈ −34 500** |

Ce qu'on en retient :
- **Le stockage d'images est un faux problème.** À 0,0185 $/Go-mois et sans frais d'egress chez Cloudflare R2 [S13], 12 To coûtent environ 220 $/mois. Les vrais postes sont l'**équipe**, la **modération humaine** et le **marketing**. Il faut générer les vidéos *sur l'appareil*, sans les stocker côté serveur.
- **Point mort approximatif [H]** : un ARPU d'environ **0,13–0,14 €/MAU/mois** avec cette structure de coûts, soit **~1,3–1,5 M MAU**, ou **~0,8–1 M MAU** avec une équipe resserrée (~6 personnes) et une conversion à 2,5 %.
- À 10k MAU, le projet s'autofinance tant que le fondateur ne se paie pas. C'est un luxe à protéger.
- **Levier non retenu ici** : la publicité native. Le brief ne la prévoit pas, et elle diluerait la DA premium. Mais sans elle, un réseau social reste rarement rentable sous plusieurs millions de MAU. **Décision CTO/fondateur** à prendre avant 500k MAU.

---

## 3. Le concept viral : « SURVIVOR », le Fashion DNA Reel

### 3.1 L'idée

Le moment viral n'est pas « regarde ma tenue », car tout le monde le fait déjà. Il est : **« regarde ce que les autres ont fait de MA pièce »**. La mécanique « une pièce conservée » crée naturellement un **héros** : la pièce qui survit de génération en génération, comme un relais. La vidéo raconte le **voyage de cette pièce**, pas l'arbre entier.

> Notification déclencheur : *« Ton baggy noir a survécu 7 générations. 340 mutations · 12 pays · 211 stylistes. Ta vidéo est prête. »*

### 3.2 Pourquoi les gens partageraient

1. **Fierté et preuve sociale chiffrée** : « 340 personnes ont repris ma tenue » est un trophée, comme Spotify Wrapped. Wrapped 2025 aurait été partagé plus de 500 M de fois sur les réseaux dès le premier jour [S15].
2. **Récit** : un début, des rebondissements, une révélation finale (le nombre de pays). Un format très adapté au visionnage complet sur TikTok.
3. **Identification** : chaque styliste de la chaîne a une raison de repartager la vidéo, où il apparaît. Un seul export touche ainsi N audiences.
4. **Appel à l'action intégré** : la vidéo se termine par un défi (« mute-la »), pas par une pub.

### 3.3 Format exact : 9:16, 1080×1920, **15 secondes**, 30 fps

| Temps | Contenu | Détail |
|---|---|---|
| 0,0–1,5 s | **Hook texte** plein écran sur #080808 : « J'ai posté cette tenue il y a 9 jours. » | Titre condensé, apparition mot par mot. Pas de logo. |
| 1,5–3,0 s | **G0** : la tenue d'origine en flat lay, @pseudo du créateur | Flash photo blanc subtil à l'entrée |
| 3,0–9,0 s | **Les générations défilent** au rythme du beat (~0,6 s par génération, jusqu'à 10) | La pièce survivante reste **fixe au centre, détourée #C3FF00**, et les autres pièces sont remplacées par un « snap ». En bas : @styliste · pays (drapeau texte, pas emoji) · compteur Gx |
| 9,0–11,5 s | **Dézoom sur l'arbre** complet qui se ramifie | Compteurs en police mono : `340 MUTATIONS · 12 PAYS · 211 STYLISTES` |
| 11,5–13,0 s | **Carte « Survivant »** : « BAGGY NOIR — 7 GÉNÉRATIONS » | Le climax. Haptique au moment de l'export côté app. |
| 13,0–15,0 s | **End card** : « À TOI DE LA MUTER » + URL courte `mttn.co/f/8K2Q` + QR code | Le QR permet de scanner depuis un autre écran |

- **Watermark** : petit logotype MUTATION et @pseudo en bas à gauche, en permanence, à 60 % d'opacité, hors des zones d'UI TikTok et Reels (on garde une marge en bas et à droite). Pour MUTATION+, le logo devient plus discret mais l'URL reste sur l'end card.
- **Son** : 2 exports proposés, « avec beat » (musique libre de droits, propriété MUTATION) et « **sans musique** » pour poser un son tendance directement dans TikTok. C'est crucial pour l'algorithme.
- **Variantes** : Reel « Arbre » (créateur G0), Reel « Ma contribution » (styliste intermédiaire : « j'ai gardé le maillot, voici ce que ça a donné après moi »), Reel « Battle reveal » (identités révélées).
- **Vie privée** : un styliste n'apparaît nommément que si son profil est public **et** qu'il a autorisé l'apparition dans les exports (activé par défaut pour les majeurs, désactivé pour les mineurs). Sinon, il apparaît comme « styliste anonyme ». Le pays seulement, jamais la ville, sauf opt-in.
- **Génération** : côté client (Flutter, rendu image par image ou encodage natif), donc aucun coût serveur.

### 3.4 Les déclencheurs (sans spam)
- **Seuils** : 10, 50, 100 et 500 mutations, 5 pays, 5 générations de survie. Une seule notification par seuil, désactivable.
- **Fin de saison** : un « Season Wrapped » qui résume ton ADN stylistique, ta meilleure chaîne et ta pièce la plus « contagieuse ».

---

## 4. Mécanismes de partage et deep links

### 4.1 Objets partageables
1. **Fashion DNA Reel** (section 3).
2. **Carte de défi** : « Je te défie de muter ma tenue », image 9:16 pour les stories, avec un sticker lien sur Instagram.
3. **Lien de tenue** : ouvre une **page web de preview** (tenue, arbre simplifié, bouton « Muter dans l'app ») lisible sans compte. C'est indispensable pour convertir les non-installés.
4. **Invitation Squad** : lien d'équipe à durée limitée, réelle (pas fictive).
5. **Carte de résultat** : Battle, City War, classement de saison.

### 4.2 Deep links (technique)
- **Universal Links (iOS) / App Links (Android)** sur un domaine court. Format : `/f/{outfitId}` (tenue), `/m/{outfitId}` (ouvre directement le Fit Builder en mode mutation avec la tenue parente), `/t/{treeId}` (arbre), `/c/{challengeId}`, `/s/{squadToken}`.
- **Deferred deep link** : après l'installation, l'utilisateur atterrit sur la tenue qu'il voulait muter, pas sur un onboarding générique. Firebase Dynamic Links a fermé en 2025 **[?] à reconfirmer** : il faut une solution maison (token signé + clipboard désactivé, préférer l'Install Referrer Android et un fingerprint minimal ou une page web d'appariement) ou un prestataire (Branch, Adjust, AppsFlyer). Le choix revient au CTO.
- **Attribution** : paramètre `src` (reel, defi, story, qr) sans identifiant personnel tiers, pour mesurer la viralité par canal.

### 4.3 Garde-fous anti-dark patterns
- Pas d'import forcé ni par défaut des contacts. Pas de « 12 amis t'attendent » inventé.
- Pas de publication automatique sur les réseaux, pas de partage pré-coché.
- Récompenses de parrainage **uniquement cosmétiques**, plafonnées (par exemple un cadre « Recruteur » après 3 filleuls actifs), **jamais d'XP ni d'influence**, sinon on récompense le farming et on biaise la compétition.
- Pas de culpabilisation (« ta série va mourir ! ») ni de punition d'absence, conformément au brief.
- Le watermark peut se réduire mais ne cache jamais l'origine : on reste transparents.

---

## 5. Stratégie TikTok et Instagram

**Ton** : sec, éditorial, un peu pince-sans-rire. On parle comme un magazine underground, pas comme une marque d'app (« Hello la commu ! » est interdit). Visuellement : flash urbain, typo condensée, vert #C3FF00 comme signature, jamais de visuel généré par IA présenté comme réel.

**Fréquence (phase de lancement)** : TikTok 5–7 posts par semaine · Reels 4 par semaine (en partie recyclés, sans watermark TikTok) · Stories quotidiennes (sondages Battle, Daily Drop) · 2 carrousels éditoriaux par semaine.

### Séries récurrentes
1. **« SURVIVANT DE LA SEMAINE »** (lundi) : la pièce qui a survécu le plus longtemps, le Reel de sa chaîne, une interview de 10 s du créateur G0.
2. **« DAILY DROP EN 30 S »** (quotidien) : la pièce imposée du jour, puis les 5 interprétations les plus votées la veille, avec les @ des créateurs. C'est la série cœur, celle qui ramène dans l'app.
3. **« MUTATION DE RUE »** (hebdo) : micro-trottoir. On photographie la tenue d'un passant (avec consentement écrit), on la publie en G0, la communauté la mute, et la semaine suivante on lui montre le résultat face caméra. Réaction réelle, très partageable.
4. **« 50 € VS ILLIMITÉ »** (hebdo) : Budget Battle sur la même pièce de départ, vote en story, puis révélation.
5. **« BLIND FIT »** (bi-mensuel) : un créateur compose sans voir, et on filme la révélation et sa réaction.
6. **« CITY WAR »** (mensuel, par saison) : classement des villes, le meilleur fit de chaque ville, rivalités assumées (Paris contre Marseille, Lyon contre Lille, Bruxelles en invitée).
7. **« FRIPE VS CATALOGUE »** (hebdo, avec les friperies partenaires) : une pièce de fripe à 8 € et 3 stylistes qui la mutent. Ça montre que l'app n'est pas réservée aux riches.
8. **« ARCHIVE NOTES »** (carrousel) : l'histoire d'une silhouette ou d'un univers (Y2K, gorpcore, maillots de foot vintage). C'est un contenu d'autorité, mais attention aux visuels de marque (section 10).

### Créateurs à cibler (profils)
- **Micro-créateurs « fit check »** (5k–50k abonnés), surtout étudiants : bonne crédibilité, coût faible.
- **Gérants de friperies** et vendeurs Vinted/Depop qui stylisent leurs pièces : ils ont un intérêt business direct à créer des G0.
- **Customizers de sneakers** et upcycleurs.
- **Étudiants en stylisme, mode, design graphique** : leur créativité alimente la qualité du feed.
- **Collectionneurs de maillots vintage** (« football culture »), une communauté très active et très partageuse.
- **Photographes de street style au flash** : ils produisent de l'esthétique alignée avec la DA.
- **À éviter au début** : les macro-influenceurs. Trop chers, audience peu engagée sur un produit de niche, et ils noient la communauté.

---

## 6. Plan de lancement

### Phase −3 mois → −1 mois : pré-lancement
- **Test du concept avant le code** (recommandation forte) : lancer 5 à 10 *mutation chains* manuelles sur Instagram et TikTok (« garde 1 pièce, remplace le reste, tag le suivant ») via un compte @mutation. Si personne ne joue à la main, l'app ne sauvera pas le concept. Si ça prend, on a déjà du contenu et une audience.
- **Waitlist** : landing page avec réservation de pseudo et badge cosmétique **« GEN 0 »** pour les 1 000 premiers activés. Pas de « remonte dans la file en parrainant » qui pousse au spam : on donne plutôt un accès anticipé aux personnes qui *créent* un premier look dans la preview web.
- **Seed du contenu** (pour éviter un feed vide) :
  - 200 à 300 tenues G0 réparties sur les 13 univers, faites par l'équipe et 20 à 40 « Founding Stylists » recrutés (écoles, friperies).
  - **30 mutation chains amorcées** de 5 à 10 générations chacune, avec plusieurs branches, pour que l'ADN soit déjà spectaculaire dès J1.
  - **Transparence** : les comptes de l'équipe portent le badge « Équipe MUTATION ». **Aucun faux compte, aucun faux utilisateur.** Les Founding Stylists sont de vraies personnes, identifiées comme telles.
- **Catalogue de démo** légalement propre (section 10) : sans lui, rien ne tient.

### Phase J0 → J+30 : lancement
- Ouverture **par vagues** (ville, puis école) pour garantir la densité : il vaut mieux 1 000 personnes actives à Paris que 1 000 dispersées.
- Daily Drop dès J1 : c'est le rendez-vous quotidien type BeReal.
- **Événement physique de lancement** : « Mutation Night » en friperie partenaire. Les gens viennent avec une pièce, mutent sur place, Battle projetée en direct.
- Première **Saison** de 6 semaines, avec des titres de saison à gagner.

### Phase J+30 → J+180 : post-lancement
- Saisons de 6 à 8 semaines, chacune avec un thème (« Archive », « Football culture »…).
- City War S1 dès qu'au moins 3 villes ont ≥ 300 actifs.
- Première collab de marque indé (Daily Drop sponsorisé) vers J+60.
- Ouverture de MUTATION+ seulement quand D30 ≥ 10 % **[H]** : on ne monétise pas un produit qui ne retient pas.
- Revue hebdo des KPI (section 9) et coupure sans état d'âme des canaux à faible ROI.

---

## 7. Les 100, 1 000 et 10 000 premiers utilisateurs

### 100 premiers : 3–4 semaines, budget < 200 €
- **Où** : l'école du fondateur, 2 ou 3 écoles de mode, design ou commerce voisines (BTS MCO/MMA, écoles de stylisme, BDE), 1 ou 2 serveurs Discord sneakers et streetwear où le fondateur est *déjà* membre.
- **Comment** : onboarding **en personne** (« donne-moi 5 minutes, fais ton premier look »). On recrute **10 Founding Stylists** chargés de lancer les chaînes. Groupe WhatsApp ou Discord direct avec le fondateur pour recueillir les retours.
- **Budget** : stickers et flyers QR (~80 €), 2 tournées de boissons en events BDE (~100 €).
- **Objectif** : 100 comptes, ≥ 40 % ayant fait une mutation, retours qualitatifs sur le Fit Builder.

### 1 000 premiers : 2–3 mois, budget ~1 000–1 500 €
- **Ambassadeurs campus** (10–15) : récompenses en titre « Ambassador », merch, accès anticipé, lettre de recommandation, plus une petite prime **par utilisateur actif à J30** (par exemple 1 €, plafonnée), pas par inscription. Ça évite les comptes vides.
- **Friperies partenaires** (5) : QR en cabine et en caisse, « Fripe Battle » mensuelle dont la friperie offre le lot (bon d'achat), mise en avant gratuite de la friperie dans l'app. Gagnant-gagnant, coût nul pour nous.
- **Discord et Reddit** : participation *authentique* aux communautés streetwear et sneakers, dans le respect des règles de chaque espace (demander aux modérateurs avant de poster, proposer un « server vs server Battle » hebdo plutôt que de la pub). Jamais de comptes multiples ni de faux témoignages.
- **2 events** : une swap party et un concours de fits en bar étudiant, avec Battle en direct sur écran.
- **TikTok quotidien** (section 5) : le fondateur en face caméra, coulisses de la construction de l'app. C'est le format « build in public » qui marche bien avec la Gen Z **[H]**.
- **Objectif** : 1 000 inscrits, ≥ 300 hebdo actifs, ≥ 20 chaînes de ≥ 5 générations créées par la communauté (pas par l'équipe).

### 10 000 premiers : 4–6 mois, budget ~8–12 k€
- **Ville par ville** : Paris, Lyon, Lille, Marseille, Bruxelles. Chaque ville a 2–3 ambassadeurs et une friperie de référence, et on n'ouvre une nouvelle ville qu'une fois la précédente « dense ».
- **Programme micro-créateurs** : 20 à 30 créateurs de 5k–50k abonnés, rémunérés 100–300 € par série de 3 contenus *ou* en rev-share affiliation. Mention « partenariat rémunéré » obligatoire (loi influenceurs de 2023 en France **[?] à faire valider**).
- **Ligue inter-écoles** : classement Squad par école. Les BDE adorent la rivalité.
- **Première collab marque indé** : une Daily Drop sponsorisée avec de vraies pièces à gagner.
- **Relations presse** : médias streetwear et culture jeune, médias étudiants. Angle : « le premier réseau où on ne poste pas sa tenue, on la fait muter ».
- **Objectif** : 10 000 inscrits, ~3 000 WAU, K-factor organique ≥ 0,3, D30 ≥ 12 %.

---

## 8. Collaborations marques

**Cibles, par ordre de priorité :**
1. **Labels streetwear indépendants** (1 à 20 salariés) : budget marketing faible, besoin de visibilité auprès d'une audience qualifiée, et ce sont souvent les plus créatifs.
2. **Friperies, vintage et upcycleurs** : alignés avec la mutation (seconde vie des pièces).
3. **Customizers et petits ateliers** (sneakers, bijoux, casquettes).
4. **Shops sneakers locaux et concept stores**.
5. **Plus tard**, marques établies, uniquement si l'audience dépasse ~100k MAU et à nos conditions.

**Offre et formats :**
- **Daily Drop sponsorisé** : la pièce de la marque devient la pièce imposée du jour. Étiquette « Sponsorisé ».
- **Mutation Chain officielle** : la marque publie un G0 et on suit son arbre pendant 2 semaines. Récap vidéo livré à la marque.
- **Capsule « Mutée par la communauté »** : les tenues les plus votées inspirent un vrai produit en édition limitée. Le crédit et une rémunération reviennent au styliste (**contrat explicite**, à prévoir avec un juriste).
- **Livrable** : rapport agrégé et anonymisé (nombre de mutations, univers associés, pièces gardées avec la leur). **Jamais de données personnelles.**
- **Tarifs [H]** : les 5 premières collabs sont gratuites ou en échange de lots, pour construire des études de cas. Ensuite 300–800 € par drop à 10–50k MAU, puis 1 000–3 000 € à 100k MAU.

**Ce qu'on refuse :**
- Tout avantage compétitif (pièce sponsorisée boostée en Battle, gagnant imposé, votes orientés).
- Les placements non étiquetés ou déguisés en contenu organique.
- Le partage ou la vente de données utilisateurs.
- La contrefaçon et les « reps », y compris les marques qui les tolèrent.
- Les secteurs inadaptés à un public jeune : alcool, jeux d'argent, crypto, paris sportifs.
- **[Position à arbitrer]** : l'ultra fast-fashion. Ma recommandation est de refuser les collabs pour la cohérence de marque, tout en laissant les utilisateurs utiliser leurs propres pièces.

---

## 9. KPI

### 9.1 North Star Metric : **Créateurs mutés par semaine (WMC)**
> *Nombre de créateurs distincts dont au moins une tenue a reçu, sur 7 jours glissants, au moins une mutation par un autre compte authentique (pas lui-même, pas un compte lié ou suspect).*

**Pourquoi celle-ci :**
- Elle capture **la boucle complète** : quelqu'un a créé, quelqu'un d'autre a eu envie de muter. C'est la valeur unique de MUTATION.
- Elle compte des **créateurs distincts** plutôt qu'un volume de mutations, donc elle **pénalise la monopolisation** par quelques comptes stars (objectif du brief) et récompense la distribution de l'influence.
- Recevoir une mutation est **le moment « aha » le plus fort** : c'est le prédicteur de rétention le plus probable **[H à valider par cohortes]**.
- Elle résiste mieux à la fraude (comptes authentiques, mutateurs distincts) que les likes ou les vues.

**Métriques d'appui** : mutations par semaine (volume), profondeur médiane des chaînes, part des nouveaux créateurs parmi les WMC.

### 9.2 Activation
- **Activation** = premier look publié **et** première mutation effectuée en ≤ 48 h. Cible : ≥ 35 % des inscrits **[H]**.
- **Aha** = première mutation *reçue* en ≤ 7 jours. Cible : ≥ 50 % des activés **[H]**. Levier : le feed met en avant les tenues de nouveaux créateurs auprès des utilisateurs qui cherchent quoi muter.
- Temps jusqu'au premier look : < 3 min (indicateur de friction du Fit Builder).

### 9.3 Rétention
Benchmarks des apps sociales (médiane, puis ~75e percentile), d'après UXCam qui s'appuie sur AppsFlyer et Adjust [S16]. Ces chiffres catégoriels ne sont pas attribués précisément à un rapport **[?]**.

| | Médiane sociale | « Forte » | **Cible MUTATION (beta)** | **Cible à 6 mois** |
|---|---|---|---|---|
| D1 | 40 % | 50–60 % | ≥ 40 % | ≥ 50 % |
| D7 | 18 % | 25–30 % | ≥ 20 % | ≥ 25 % |
| D30 | 12 % | 15–20 % | ≥ 10 % | ≥ 15 % |

Ratio d'engagement DAU/MAU : cible ≥ 25 % **[H]**, porté par le Daily Drop.

### 9.4 Viralité
- **K-factor** = invitations envoyées par utilisateur × taux de conversion des invitations en utilisateurs activés. Cible réaliste : 0,2–0,4 **[H]**. Un K > 1 durable est exceptionnel. La croissance viendra d'un K modeste combiné au contenu TikTok.
- **Taux d'export** : part des utilisateurs éligibles (≥ 10 mutations reçues) qui exportent un Reel. Cible ≥ 20 % **[H]**.
- **CTR des deep links**, conversion preview web → install → activation, par canal (`src`).
- **Cycle viral** : délai entre publication d'une tenue et première mutation par un nouvel utilisateur venu d'un partage.

### 9.5 Santé de la communauté
- **Distribution de l'influence** : part des mutations reçues par le top 1 % des créateurs (alerte au-delà de 30 % **[H]**) et part des WMC qui sont de « nouveaux » créateurs.
- **Signalements** pour 1 000 posts, délai médian de traitement (< 24 h), part des décisions contestées puis infirmées.
- **Fraude** : comptes suspendus pour votes coordonnés ou faux comptes, anomalies de votes en Battle.
- **Qualité des commentaires** : part des commentaires masqués pour toxicité.
- **Diversité** : répartition des univers stylistiques et des pays dans le feed.

---

## 10. Risques business et parades

| Risque | Gravité | Parade |
|---|---|---|
| **Droits d'images du catalogue.** Les photos produits des marques sont protégées par le droit d'auteur, et les utiliser sans licence expose à des retraits ou des litiges. L'usage de noms de marques est plus défendable (usage descriptif) **[?] avis juridique**. | **Critique** | (1) Catalogue V1 en **pièces génériques illustrées** maison (« baggy noir », « runner rétro blanc »), cohérentes avec la DA. (2) **Flux produits d'affiliation**, dont les conditions autorisent souvent l'affichage des visuels pour promouvoir le produit **[?] à vérifier programme par programme**. (3) **Photos détourées par les utilisateurs** de leurs propres pièces, ce qui engage la responsabilité de l'uploader (CGU + notice-and-takedown). (4) Partenariats directs avec les marques indé, qui *fournissent* leurs visuels. |
| **Feed vide, démarrage à froid** | Critique | Seed transparent, ouverture par ville et école, chaînes amorcées (section 6). |
| **Dépendance aux stores** (commission, refus en review, règles sur les liens d'achat) | Élevée | Small Business Program [S6], conformité stricte aux règles d'affiliation in-app, page web de preview pour ne pas tout faire passer par les stores. |
| **Dépendance à TikTok et Instagram** (algorithme, régulation) | Élevée | Diversifier : events, écoles, Discord, presse, et surtout la viralité *dans* l'app (défis, Squad) qui ne dépend pas d'eux. Récupérer une adresse e-mail à l'inscription (opt-in newsletter). |
| **Copie par les géants** (ils ont déjà des remix : Duet, Stitch, Remix Reels) | Moyenne à élevée | Le fossé tient à l'**arbre ADN**, à la règle « 1 pièce », au catalogue structuré et à la communauté de niche. Un géant ne fera pas un mode de jeu dédié à la mode streetwear. |
| **Saisonnalité.** Pics à la rentrée (sept.–oct.), à Black Friday et Noël (affiliation) et au printemps. Creux l'été et en période d'examens. | Moyenne | Saisons calées sur ces cycles, contenus « summer fits » et « festival », pas d'objectifs linéaires. Budget marketing concentré sur la rentrée. |
| **Mineurs** (protection, DSA, affiliation, photos de corps) | Élevée | Mode silhouette et flat lay par défaut (pas besoin de photo de soi), paramètres protecteurs par défaut pour les moins de 18 ans, pas de messagerie privée ouverte aux inconnus pour les mineurs, pas de ciblage. |
| **Coûts de modération** sous-estimés | Moyenne | Pré-modération auto [S14], catalogue pré-validé (la plupart des contenus sont des compositions de pièces du catalogue, donc à faible risque), signalement communautaire, modérateurs bénévoles encadrés pour les communautés locales. |
| **Faible monétisation** sans publicité | Élevée | Section 2. Décision sur la publicité native avant 500k MAU. Collabs B2B, potentiellement le meilleur levier par utilisateur. |
| **Fraude et farming** (votes, faux comptes, chaînes artificielles) | Moyenne | WMC calculée sur comptes authentiques, détection des graphes de votes réciproques, récompenses de parrainage cosmétiques uniquement. |

---

## 11. Critique honnête du potentiel commercial

**Ce qui est fort :**
- **Une mécanique vraiment originale et contraignante.** « Garde exactement une pièce » supprime l'angoisse de la page blanche, crée un lien entre inconnus, et produit un **objet viral natif**, l'arbre. Peu de réseaux ont un artefact partageable aussi lisible.
- **Une créativité accessible sans exposer son corps** (flat lay, silhouette). C'est un avantage réel pour les jeunes qui ne veulent pas poster de selfie.
- **Monétisation alignée** : l'affiliation et les marques indé viennent naturellement d'un produit de mode, sans détruire l'expérience.

**Ce qui est fragile :**
- **L'effort de création.** Composer une tenue sur le téléphone demande plus d'effort qu'une photo miroir. Si le Fit Builder n'est pas *excellent* et rapide (< 3 min), le volume de création s'effondre. C'est le risque produit n°1.
- **Le catalogue est tout le produit**, et c'est aussi le plus gros risque juridique. Sans pièces belles, détourées, reconnaissables *et* légales, l'esthétique premium s'écroule. Des pièces génériques limitent le désir (« je veux *cette* Jordan, pas un runner générique »).
- **La niche.** Les passionnés de streetwear prêts à *jouer* (pas seulement regarder) forment une audience réelle mais limitée. Un scénario réaliste **[H]** : un succès de niche entre 50k et 300k MAU, durable avec une petite équipe et grâce aux collabs. Le million de MAU suppose une percée mainstream au-delà du streetwear.
- **L'ARPU faible** : environ 0,10 €/MAU/mois sans publicité. Il faudra soit l'échelle, soit des revenus B2B (marques, études de tendance agrégées).
- **La rétention après l'effet nouveauté.** Les jeux sociaux s'essoufflent souvent après 4 à 8 semaines. Les saisons, le Daily Drop et la *réception* de mutations doivent porter la rétention. C'est à prouver par cohortes.
- **Le budget de modération et de juridique** est disproportionné pour un fondateur étudiant (mineurs, images, marques).

**Verdict :** le concept a **un vrai potentiel viral** et une **identité défendable**, mais son potentiel commercial est **modeste à moyen terme** et dépend de deux paris non vérifiés : un Fit Builder sans friction et un catalogue désirable et légal. **Ma recommandation est de valider la mécanique en 4 semaines avec des mutation chains manuelles sur Instagram et TikTok *avant* d'écrire le gros du code.** C'est quasi gratuit, ça produit du contenu de lancement, et ça répond à la seule question qui compte : est-ce que des inconnus *veulent* muter la tenue d'un autre ?

---

## Sources

- [S1] PhoneArena, *Snapchat+ officially launched… $3.99/month* (29/06/2022) — https://www.phonearena.com/news/snapchat-plus-premium-tier-official_id141057
- [S2] Snap Newsroom, *Snapchat's Subscription Offerings Surpass 30 Million Subscribers* (04/11/2026) — https://newsroom.snap.com/snapchat-subscription-offerings-surpass-30-million?lang=fr-FR
- [S3] GamesRadar, *Discord Nitro Basic price* — https://www.gamesradar.com/discord-nitro-basic-price
- [S4] VSCO, page des offres (consultée le 17/12/2026) — https://www.vsco.co/subscribe/plans
- [S5] RocketShip HQ, synthèse de RevenueCat *State of Subscription Apps 2025* — https://www.rocketshiphq.com/revenuecat-state-of-subscription-apps-2025-summary/
- [S6] Apple, *App Store Small Business Program* — https://developer.apple.com/app-store/small-business-program/
- [S7] MakeInfluence, *StockX and GOAT affiliate programs compared* (cite la FAQ StockX de 2019 et Awin) — https://www.makeinfluence.com/en/academy/stockx-and-goat-sneaker-resale-marketplace-affiliate-programs-compared
- [S8] UpPromote, annuaire, fiche ASOS — https://uppromote.com/affiliate-directory/asos/
- [S9] UpPromote, annuaire, fiche Farfetch — https://uppromote.com/affiliate-directory/farfetch/
- [S10] MakeInfluence, *Zalando and Boozt affiliate programs compared* — https://www.makeinfluence.com/en/academy/zalando-and-boozt-nordic-fashion-retailer-affiliate-and-creator-programs-compared
- [S11] END., *Affiliate Program* — https://www.endclothing.com/affiliate-program/
- [S12] impact.com, *15 of the best fashion affiliate programs in 2026* — https://impact.com/affiliate/fashion-affiliate-programs/
- [S13] Cloudflare, *R2 pricing* — https://developers.cloudflare.com/r2/pricing
- [S14] Activepieces, *AWS Rekognition pricing: cost per feature (2026)* — https://www.activepieces.com/blog/aws-rekognition-pricing-cost-per-feature-2026 (tarif officiel : https://aws.amazon.com/rekognition/pricing/)
- [S15] RouteNote, *Spotify Wrapped 2025 record-breaking launch* (cite TechCrunch) — https://routenote.com/blog/spotify-wrapped-2025-record-breaking-launch/
- [S16] UXCam, *Mobile app retention benchmarks* (s'appuie sur AppsFlyer 2025 et Adjust 2026) — https://uxcam.com/blog/mobile-app-retention-benchmarks/

*Les sources tierces (annuaires d'affiliation, synthèses) sont moins fiables que les pages officielles. Toutes les commissions sont à reconfirmer à l'inscription aux programmes.*
