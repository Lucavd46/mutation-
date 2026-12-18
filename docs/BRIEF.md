# BRIEF FONDATEUR — MUTATION (source : luca, 18/12/2026)

Réseau social gamifié streetwear. Slogan provisoire : « Create. Mutate. Influence. »
Repart de zéro (aucun ancien code / identité). Ambition : startup internationale, finition « startup financée ».
Inspirations : TikTok (fluidité), Pinterest (découverte), BeReal (rendez-vous quotidien), Duolingo (progression), jeux multijoueurs (compétition), magazines de mode underground (DA). Identité propre.

## Concept central — MUTATION
Un utilisateur compose une tenue (catalogue virtuel ou son dressing) et la publie. Un autre utilisateur la récupère et DOIT conserver exactement UNE pièce principale en remplaçant les autres. La nouvelle tenue peut à son tour être mutée → arbre de mutations (plusieurs branches possibles). Chaque tenue garde historique, créateur, descendants, pièces transmises.
Ex : G0 veste bleue + baggy noir + Jordan 4 → G1 maillot vintage + baggy noir conservé + Superstar → G2 maillot conservé + cargo beige + ASICS → G3 hoodie + cargo conservé + TN.

## Signature — FASHION DNA (arbre généalogique interactif)
Navigation générations, zoom/pan, branches, pièces conservées surlignées, nb descendants, nb pays traversés, nb stylistes, pièce ayant survécu le plus longtemps, comparaison 2 générations, animation des transformations, export vidéo verticale partageable.

## Modes de jeu
MUTATION ; BATTLE (même point de départ, vote anonyme, identités révélées après, classement équitable) ; DAILY DROP (pièce imposée à tous, 24 h) ; CHAOS (3 pièces aléatoires à intégrer) ; BUDGET BATTLE (50/100/250/500 €/illimité) ; SQUAD (tenue à plusieurs, chaque participant une catégorie, mode secret jusqu'à révélation) ; CITY WAR (représenter sa ville) ; BLIND FIT (composer sans voir le résultat, révélation animée).

## Fit Builder
Canvas, pièces détourées PNG transparent, drag & drop, resize, rotation, z-order, suppression/remplacement rapides, undo/redo, verrouillage des pièces, génération aléatoire, comparaison 2 tenues, brouillons, favoris, import galerie, suppression d'arrière-plan si possible. Catégories : T-shirts, Maillots, Hoodies, Pulls, Vestes, Manteaux, Jeans, Baggys, Cargos, Joggings, Shorts, Sneakers, Casquettes, Bonnets, Lunettes, Sacs, Bijoux, Accessoires. 2 modes : flat lay éditorial / silhouette (mannequin). Pas de faux essayage virtuel.

## Catalogue
Recherche par marque, modèle, couleur, catégorie, prix, style, coupe, saison, popularité, nouveauté. Univers : Streetwear, Y2K, Archive, Opium, Skate, Workwear, Gorpcore, Minimaliste, Techwear, Luxury streetwear, Old school, Football culture, Japanese streetwear. Uniquement visuels autorisés ; catalogue de démo cohérent en dev ; architecture prête pour vraies références.

## Feed
Plein écran vertical. Chaque post : tenue, pseudo, style, nb mutations, génération, pièces, interactions. Actions : like, commenter, enregistrer, partager, suivre, explorer l'ADN, MUTER (action centrale, immédiatement identifiable), défier le créateur. Reco : préférences, interactions, diversité, découverte nouveaux créateurs, pertinence, qualité ; éviter la monopolisation par quelques comptes.

## Gamification
Niveaux Rookie → Creator → Stylist → Trendsetter → Icon → Legend. XP, missions quotidiennes/hebdo, succès, badges, classements, saisons, cosmétiques, titres, stats, événements, collections. Score d'influence (personnes inspirées, mutations générées, profondeur des arbres, compétitions, diversité des participants, originalité) — formule transparente. Anti-fraude (votes, spam, faux comptes, échanges artificiels). Engagement volontaire ; notifications configurables ; pas de punition des absences.

## Profil = magazine personnel
Avatar, bannière, pseudo, bio, ville facultative, niveau, abonnés, ADN stylistique (ex. 45 % Y2K / 25 % Archive / 20 % Sportwear / 10 % Workwear), meilleures créations, historique mutations, palmarès, badges, dressing, collections, stats.

## DA
Premium, audacieuse, underground, reconnaissable. Palette initiale : #080808, #121212, #202020, #F5F5F0, vert électrique #C3FF00. Titres condensés puissants, typo éditoriale, sans-serif moderne, mono pour stats. Inspirations : magazines expérimentaux, campagnes sneakers, skate, affiches underground, interfaces musicales premium, photo urbaine au flash. Grandes images, asymétrie maîtrisée, transitions fluides, micro-interactions, physique naturelle, haptique subtile, textures discrètes. À ÉVITER : look IA générique, dégradés violets, cartes arrondies empilées, emojis comme icônes, glassmorphism, surcharge, look dashboard SaaS, boutons décoratifs.

## Navigation
FEED · EXPLORE · CREATE (central) · ARENA · PROFILE. + splash animé, onboarding, choix des styles, auth, notifications, messagerie, paramètres, confidentialité, signalement/blocage, tutoriel du premier look.

## Monétisation
Gratuit : création, mutations, publications, compétitions, social, dressing. MUTATION+ : stats avancées, perso profil, exports vidéo améliorés, outils de création, thèmes, collections. Autres : collabs marques, challenges sponsorisés identifiés, affiliation, cosmétiques. AUCUN avantage payant en compétition.

## Stack
Mobile : Flutter, Dart, Riverpod, GoRouter, Dio, Freezed, stockage local offline. Backend : Node/TS, NestJS, Prisma, PostgreSQL, Redis, WebSockets, S3-compatible, Docker Compose. Clean Architecture pragmatique, feature-first, OpenAPI, auth sécurisée, permissions, validation, erreurs centralisées, pagination curseur, cache d'images.

## Modèle de données (minimum)
User, Profile, Garment, Brand, Category, Wardrobe, Outfit, OutfitItem, Mutation, Follow, Like, Comment, Collection, Battle, Vote, Challenge, Achievement, UserAchievement, Notification, Report, Season, Ranking. Mutation : parent valide, exactement 1 pièce conservée, pas de cycle, historique fiable, consultable selon règles de confidentialité/suppression.

## Perf
Cible Samsung Galaxy A56 (+ Android, iOS). 60 FPS, mémoire maîtrisée, images optimisées, préchargement feed, réseau instable, usage à une main, accessibilité, réduction des animations.

## Première mission (Phase 1 — avant tout code)
1 analyse honnête du potentiel ; 2 risques + solutions ; 3 dix fonctionnalités originales ; 4 trois DA très différentes ; 5 concept viral ; 6 boucle quotidienne ; 7 MVP ; 8 architecture pro ; 9 stratégie 1 000 premiers utilisateurs ; 10 branding complet (5 noms alternatifs). Puis 3 propositions visuelles INTERACTIVES de l'écran d'accueil pour choisir la DA. Ne pas lancer le développement complet avant validation.

Consignes : force de proposition, challenger les idées, mécaniques originales, honnêteté (ne jamais prétendre que ça marche sans vérifier), qualité > quantité, rien publié à l'extérieur sans autorisation.
