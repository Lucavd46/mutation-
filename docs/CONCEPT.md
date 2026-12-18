# MUTATION — Synthèse de conception (Phase 1)

CTO · 18/12/2026 · synthèse des travaux des agents 01, 02, 03, 04, 05, 09, 10 et 12. Les détails sont dans les documents cités ; les arbitrages font foi dans `DECISIONS.md`.

**En une phrase** : MUTATION peut devenir le premier réseau où l'on ne poste pas sa tenue pour être liké, mais pour qu'elle *vive sans soi*. C'est une vraie mécanique, simple et neuve, mais tout dépend d'une seule hypothèse non prouvée : des inconnus mutent spontanément les tenues des autres. Le MVP est construit pour tester ça vite, et rien d'autre.

---

## 1. Analyse honnête du potentiel

**Ce qui est réellement fort**
- *Une mécanique, pas une feature.* « Garde une pièce, change le reste » se comprend en 5 secondes, se joue sans talent (la contrainte guide) et fabrique du contenu dérivé à chaque partie.
- *Un format viral que personne n'a* : la lignée d'une pièce (« ton cargo a survécu 7 générations, 12 pays »). TikTok et Reels n'ont pas d'équivalent.
- *Une mesure d'influence différente* : on compte l'inspiration transmise (descendants), pas les abonnés. Les petits comptes ont une vraie chance.
- *Un marché prouvé* : composer des tenues virtuelles est un comportement de masse (Polyvore, Combyne revendique 10 M d'utilisateurs, Dress To Impress sur Roblox). Aucune app trouvée ne fait de la transmission sur plusieurs générations sa mécanique centrale (recherche non exhaustive, voir PRODUCT §2).

**Ce qui est réellement fragile**
- *Démarrage à froid* : un arbre a besoin d'autres joueurs après moi. Une tenue jamais mutée tue la promesse. C'est le risque n°1.
- *Le catalogue est le produit* : sans les pièces que les 16-20 ans désirent, ils ne restent pas ; avec les vrais visuels de marques, on a un problème de droits. Il n'y a pas de solution gratuite.
- *Créer demande un effort* : 2 à 5 minutes par tenue, et la majorité des gens d'un réseau social ne créent pas. Il faut que regarder les lignées soit déjà un plaisir.
- *Combyne fait déjà 80 % de « composer + défis + vote »*. Notre différence tient entièrement dans la lignée, la DA et la culture streetwear. Si la lignée n'engage pas, nous sommes un Combyne mieux dessiné.

**Verdict** : potentiel réel, risque concentré sur un point mesurable. C'est une bonne situation pour une startup.

## 2. Principaux risques et solutions

| Risque | Gravité | Solution retenue |
|---|---|---|
| Démarrage à froid | Critique | Daily Drop = une tenue racine commune à muter chaque jour (D-003, D-015) ; 200–300 tenues « graines » créées par l'équipe et des stylistes invités, **badgées comme telles** ; bêta fermée sur une seule communauté (D-012) ; le feed pousse les tenues jamais mutées (RECOMMENDATION §4) |
| Droits des visuels de marques | Critique | Aucun visuel de marque au MVP : pièces génériques dessinées par nous + pièces des utilisateurs détourées ; marques en texte seulement ; avis d'un avocat PI avant le lancement public (D-005) |
| Mineurs et conformité (DSA, RGPD) | Élevée | Âge minimum 15 ans, pas de messagerie, pas de commentaires libres au MVP, ville jamais affichée par défaut, mineurs anonymes dans les exports (D-006) |
| Qualité visuelle des créations | Moyenne | Fit Builder « beau par défaut » : grille flat lay magnétique, ombres et fond automatiques |
| Méta figée (tout le monde garde les sneakers) | Moyenne | Bonus d'originalité pour les héritages rares, statistique « famille la plus héritée », missions ciblées (GAME_DESIGN §11) |
| Fraude (multi-comptes, anneaux d'amis) | Moyenne | Influence pondérée par la diversité des stylistes, pénalité de réciprocité, 1 mutation par personne et par parent, détection de communautés (Louvain) |
| Intégrité des arbres | Moyenne | Garantie par la base elle-même (triggers testés : exactement 1 pièce héritée, pas de cycle), nœud « fantôme » anonymisé en cas de suppression (D-018) |
| Licence des modèles de détourage | Moyenne | Le modèle par défaut de rembg (BRIA RMBG-2.0) est non commercial : interdit, BiRefNet (MIT) à la place, test CI (D-023) |

## 3. Dix fonctionnalités originales supplémentaires

Sélection CTO parmi les 20 idées du Game Design (§8), classées par rapport valeur/effort :
1. **Le Grand Arbre** — chaque saison, une racine unique mutée par toute la plateforme, figée à la fin en affiche géante où chacun retrouve sa feuille.
2. **Passeport de pièce** — chaque pièce héritée collecte les tampons des villes traversées ; carte de migration animée exportable.
3. **Critique en 3 tags** — retour anonyme en vocabulaire contrôlé (« silhouette », « palette », « audace »…). Remplace les commentaires libres au MVP.
4. **Héritier légitime** — au-delà de 20 enfants, la communauté désigne l'enfant qui prolonge la lignée principale.
5. **Draft Battle** — 2 à 4 joueurs choisissent à tour de rôle dans un pool de 16 pièces, puis composent.
6. **Pièce Fossile** — une pièce qui survit 10 générations obtient sa page biographie, sur tous les arbres.
7. **Devine l'ancêtre** — mini-jeu de 20 s dans le feed : retrouver la racine d'une G6. Idéal pour l'onboarding.
8. **Branche dormante / Résurrection** — relancer une branche oubliée depuis 30 jours donne un marqueur spécial.
9. **Pépites** — une file de découverte de tenues peu vues mais souvent mutées ; lutte contre la monopolisation.
10. **Capsule temporelle** — une tenue scellée qui ne s'ouvre aux mutations qu'à une date choisie.

## 4. Trois directions artistiques très différentes

Les trois prototypes interactifs affichent exactement le même contenu (lignée MT-7K2Q, G3, cargo hérité) pour que seule la DA change. Détail complet dans BRANDING §4.

| | A · AFTERHOURS | B · SPECIMEN | C · TONER |
|---|---|---|---|
| Idée | Une nuit de shooting au flash direct | Chaque tenue est un spécimen de laboratoire catalogué | Un fanzine riso fait main au local de la photocopieuse |
| Fond | Noir #080808 | Papier clair #ECEBE5 | Gris papier #D6D2C8 |
| Accent | Vert électrique #C3FF00 (+ rouge #FF3D2E en Arena) | Orange #FF4F00 + bleu cobalt #2340FF | Rose #FF48B0, bleu #0078BF, jaune #FFE800 |
| Typos | Anton, Instrument Serif, Inter Tight, JetBrains Mono | Archivo étroit, Newsreader italique, IBM Plex Sans/Mono | Anybody, Special Elite, Space Grotesk, Space Mono |
| MUTATE | Carré vert d'où dépasse la « jambe transmise » | Étiquette orange pendue à un fil | Tampon/sticker imprimé |
| Forces | La plus « app de nuit », très lisible, contrastes AA presque partout | La plus singulière et la plus « ADN » : la lignée devient le système graphique | La plus chaleureuse et communautaire, très capturable |
| Faiblesses | Proche des codes sombres déjà vus | Mode clair rare en streetwear, demande des visuels propres | Contrastes à corriger, risque de fatigue visuelle, vieillit vite |

**Avis de l'équipe** : le Directeur artistique recommande **B**, en empruntant à A un mode sombre et la photo au flash. A est le choix le plus sûr si le détourage n'est pas parfait au MVP. **Le choix t'appartient.**

## 5. Le concept qui peut rendre l'app virale : « SURVIVOR »

Le moment viral n'est pas « regarde ma tenue » (tout le monde le fait) mais **« regarde ce que les autres ont fait de MA pièce »**. Une vidéo verticale de 15 s suit la pièce survivante de génération en génération : accroche texte, tenue d'origine, les générations défilent au rythme du beat pendant que la pièce reste fixe au centre, dézoom sur l'arbre (« 340 mutations · 12 pays · 211 stylistes »), carte « Survivant », puis fin sur « À TOI DE LA MUTER » avec QR et lien profond qui ouvre directement le Fit Builder. Chaque styliste de la chaîne a une raison de la repartager : un export touche N audiences. Au MVP : poster 9:16 + replay animé dans l'app ; vidéo en V1 (encodeur natif maison estimé 6–9 jours, car ffmpeg_kit est abandonné) (D-009, BUSINESS §3, ARCHITECTURE §5).

## 6. La boucle d'utilisation quotidienne

```
Ouvrir (5–15 min, jamais obligatoire)
  → le Daily Drop du jour : une racine, une pièce imposée, 24 h
  → composer en 3 min (la pièce imposée est verrouillée, 3 suggestions par case)
  → feed : muter une tenue qui m'inspire
  → plus tard, notification utile : « ton cargo est en G4 à Lyon »
  → fierté, partage du poster de lignée, retour pour créer
```
Moteur de long terme : *ma création vit sans moi*. Ce qu'on refuse : streaks punitifs, faux minuteurs, loot boxes, notifications culpabilisantes. Une absence ne coûte rien ; un retour rapporte un bonus d'XP ×2 (GAME_DESIGN §9–10).

## 7. Le MVP le plus pertinent

**Hypothèse unique à tester** : des inconnus mutent spontanément les tenues des autres, et être muté fait revenir le créateur.

**Dedans** : onboarding avec première mutation guidée · inscription différée au moment de publier · Fit Builder flat lay (drag, resize, rotation, calques, undo/redo, verrou, brouillons) · catalogue générique curé + upload détouré · MUTATION avec validation serveur · Daily Drop · Fashion DNA (arbre avec zoom/pan, pièce héritée marquée, stats, poster 9:16) · feed vertical (like, enregistrer, partager, ADN, MUTATE) · profil magazine avec ADN stylistique en % · XP, 6 niveaux, 1 mission/jour, badges, Influence v0 à formule publique · notifications réglables · signalement, blocage, suppression de compte.

**Dehors** : BATTLE et CHAOS (V1), commentaires libres (V1), messagerie (V2), BLIND FIT, BUDGET, SQUAD, CITY WAR (V1.1–V2), classements et saisons (V1), vidéo (V1), mode silhouette (V1+), toute monétisation (V1).

**Critère « go V1 »** : ≥ 30 % des tenues publiées mutées sous 72 h ; rétention J7 ≥ 30 %, J30 ≥ 15 % ; profondeur médiane des arbres du Drop ≥ 6. Sous 10 % de tenues mutées : on pivote, la gamification ne sauvera rien.

**Mes remises en question de ton brief** (portées par l'équipe et retenues) : 8 modes au lancement → 2 ; un lancement international → une communauté puis ville par ville ; des visuels de vraies marques → pièces génériques d'abord ; la messagerie et les commentaires libres → plus tard, pour protéger les mineurs.

## 8. Architecture technique

Monorepo `apps/mobile` (Flutter 3.50, Riverpod 3 + codegen, GoRouter, Dio, Freezed, Drift hors-ligne) et `apps/api` (Node 26, NestJS sur Fastify, Prisma 7.10, PostgreSQL 18 + pgvector, Redis, BullMQ, stockage S3-compatible type Cloudflare R2), Docker Compose. Contrat OpenAPI 3.1 qui fait foi (lint 0 erreur), validation générée depuis le contrat, erreurs RFC 9457, pagination par curseur. Pas de WebSockets au MVP. La règle de mutation est garantie **dans la base** par des triggers testés (cas valides, invalides, cycles ; banc de 40 201 tenues). Détourage on-device d'abord, serveur BiRefNet en repli. Périmètres de fichiers exclusifs par agent pour la vague 3. Voir ARCHITECTURE.md, DATABASE.md, docs/api/openapi.yaml.

## 9. Stratégie pour les 1 000 premiers utilisateurs

- **Les 100 premiers (3–4 semaines, < 200 €)** : ton école et 2–3 écoles de mode/design voisines, 1–2 serveurs Discord sneakers où tu es déjà membre ; onboarding en personne ; 10 « Founding Stylists » qui lancent les chaînes.
- **Jusqu'à 1 000 (2–3 mois, ~1 000–1 500 €)** : 10–15 ambassadeurs campus payés par utilisateur **actif à J30** (pas par inscription) ; 5 friperies partenaires avec QR en cabine et « Fripe Battle » mensuelle dont elles offrent le lot ; duels entre serveurs Discord négociés avec les modérateurs ; 2 événements (swap party, concours de fits) ; un TikTok quotidien où tu construis l'app en public.
- **Interdits** : faux comptes, spam, avis inventés. Les comptes de l'équipe sont badgés.
- **North Star** : nombre de créateurs distincts mutés par semaine (D-010).
- La recommandation de Growth de tester d'abord la mécanique à la main sur Instagram/TikTok pendant 4 semaines implique de publier à l'extérieur : **à toi de décider** (D-012).

## 10. Proposition de branding complète

- **Nom** : garder **MUTATION**, nom de store « MUTATION — Outfit DNA ». Plan B : **KEEP1**. Écartés après recherche web (non juridique) : GRAFT, MUTA, LINEAGE (conflits) ; ALLELE (trop savant). Recherche d'antériorité INPI/EUIPO/USPTO obligatoire avant tout dépôt.
- **Logo** : un M pochoir à trois jambes dont la jambe centrale est détachée et descend sous la ligne de base : c'est la pièce transmise. Trois lectures : un M, trois pièces, une généalogie. Le bouton MUTATE peut reprendre la jambe seule.
- **Vocabulaire maison** : Fashion DNA, Lignée, Keep 1, G0…Gn, « HÉRITÉE », Survivor.
- **Ton** : direct, joueur, jamais culpabilisant. Exemple : bouton « MUTATE », état vide « Personne n'a encore muté cette tenue. Sois le premier. »
- **Slogan** : « Create. Mutate. Influence. » conservé.
- Palette et typographies : selon la direction choisie (section 4).

---

## Ce qu'il faut de toi

1. **Choisir la direction artistique** A, B ou C (ou un mélange), après avoir joué avec les trois prototypes.
2. **Valider le MVP** ci-dessus, ou me dire ce que tu veux remettre dedans.
3. **Décider** si on teste la mécanique à la main sur Instagram/TikTok avant de coder (publication externe).

Ensuite, vague 3 : squelette Flutter et API, contrats gelés, puis la boucle publier → muter → ADN de bout en bout.
