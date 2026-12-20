# Direction E — AFTERHOURS LAB (70 % Afterhours · 30 % Specimen)

Choix de luca le 18/12/2026 (remplace la piste A×C du prototype D, archivé).
**Concept** : un labo génétique clandestin, la nuit. La photo au flash, le noir et le vert électrique de A donnent l'émotion (70 %) ; la rigueur du spécimen de B (étiquettes techniques, filets, repères d'impression, nomenclature, codes de lignée, traits qui se dessinent) donne l'identité « ADN » (30 %).

## Ce qui vient de A (dominant)
- Fond noir #080808, surfaces #121212 / #202020, filet #2C2C2A, texte #F5F5F0, secondaire #8E8E87.
- Accent unique **#C3FF00** (MUTATE, pièce héritée, génération active, succès). Texte sur accent #080808.
- Photo plein écran au flash (feed), ombre dure, vignettage, grain statique léger.
- Titres **Anton** (display, G-numéros), UI **Inter Tight**. Angles vifs (rayon 0), aucune carte arrondie.
- Rail d'actions à droite (D-022 : like, enregistrer, partager, ADN, MUTATE), MUTATE = carré vert 64 pt avec la jambe transmise qui dépasse.
- Motion nette : 120 / 200 / 320 ms, cubic-bezier(.3,0,0,1).

## Ce qui vient de B (signature génétique)
- **Système d'étiquettes techniques** en **IBM Plex Mono** (remplace JetBrains Mono) : `SPÉCIMEN MT-7K2Q·G3`, `BRANCHE 2/4`, `ÉCH. 1:8`, nomenclatures `N° | PIÈCE | CATÉG. | ORIGINE`.
- **Filets fins 1 px** qui cadrent les zones (la grille se voit dans les écrans « labo » : ADN, profil, fiche pièce, Battle), **croix de repérage** 8 px aux coins des zones photo (#2C2C2A sur noir, #F5F5F0 à 40 % sur photo).
- **Pièce héritée** : contour pointillé #C3FF00 (tirets 3/3) + repère numéroté `①` + libellé texte `HÉRITÉE · G2` (jamais la couleur seule).
- **Traits de lignée qui se dessinent** (strokeDashoffset 400 ms) ; mini-arbre de lignée dans la colonne de notes.
- **Éditorial** : **Newsreader** italique pour les légendes et citations (remplace Instrument Serif), avec parcimonie.
- **Cobalt #4C6BFF** (éclairci pour le fond noir) comme 2e accent uniquement pour les liens de lignée/branches et la sélection dans l'arbre. Jamais pour une action.
- Rouge #FF3D2E réservé à l'Arena/Battle (live, chrono) et aux erreurs.

## Règles de dosage
- Le **feed** est à 85 % A (immersion photo) : seules les étiquettes mono, les croix de repérage et la nomenclature compacte viennent de B.
- Les écrans **ADN, Passeport de pièce, fiche pièce, profil, résultats de Battle** sont à ~50/50 : fond noir, mais mise en page « planche de labo » avec filets et numérotation.
- Onboarding : ouverture A (flash, Anton géant), puis choix des styles présenté comme des « échantillons » étiquetés (B).

## Typographies (Google Fonts)
Anton · Inter Tight 400–700 · IBM Plex Mono 400–600 · Newsreader italique (opsz). Rien d'autre.

## Contrastes (à respecter)
#F5F5F0 sur #080808 ≈ 18:1 · #8E8E87 sur #080808 ≈ 6:1 · #080808 sur #C3FF00 ≈ 16:1 · #4C6BFF sur #080808 ≈ 4.6:1 (graphique et texte ≥ 14 px seulement).
