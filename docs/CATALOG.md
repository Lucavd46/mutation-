# Catalogue de pièces

Le premier lot du sprint 3 ajoute 28 photos originales distinctes aux 51 pièces existantes. Le deuxième lot ajoute 121 photos et porte le catalogue à 200 pièces, dont 195 WebP et 5 illustrations PNG. Les tenues existantes restent inchangées.

Le 24/12/2026 (audit 4), les 200 images ont été revues une par une : 95 ont été corrigées, dont 27 avec une autre photo du même jeu CC0. Le total reste de 200 pièces et les identifiants (`slug`) n’ont pas changé.

Le fichier `apps/api/seed-data/catalog.json` alimente le seed habituel de l’API. Les fichiers sont dans `apps/api/static/garments` et leurs sources dans `CREDITS.md`. Les 149 nouveaux visuels proviennent du Clothing dataset sous CC0 1.0. Les exceptions Wikimedia Commons du premier catalogue sont documentées individuellement dans les crédits.

## Vérification hors ligne

Depuis la racine du dépôt, avec Python ≥ 3.11, Pillow et NumPy, exécuter `python -B scripts/catalog/test_catalog.py`. Le test vérifie les références des tenues, l’existence des fichiers, les deux manifestes, les doublons, les crédits, le canal alpha, le vocabulaire des couleurs, les bords droits (≥ 100 px), la semi-transparence (> 12 %) et les silhouettes identiques, miroir compris. Un bord droit peut être légitime (ourlet, jambe) : après examen en taille réelle, ajouter le fichier à `REVIEWED` avec le motif. Les dépendances de traitement restent hors de l’API.

## Champs utiles à la recherche

`colors` contient une à trois valeurs, la dominante en premier, prises dans cette liste fermée. Ce sont les libellés français des 17 valeurs `ColorName` du contrat.

| Valeur | Contrat | Regroupe |
|---|---|---|
| noir | black | noir délavé |
| blanc | white | blanc cassé |
| gris | grey | gris chiné, anthracite |
| beige | beige | écru, crème, ivoire, sable |
| marron | brown | brun, taupe |
| rouge | red | bordeaux |
| orange | orange | rouille, corail |
| jaune | yellow | |
| vert | green | menthe, sauge, turquoise |
| kaki | khaki | olive |
| bleu | blue | bleu clair, indigo, turquoise |
| marine | navy | bleu nuit |
| violet | purple | prune, lilas |
| rose | pink | framboise |
| argent | silver | |
| or | gold | aucune pièce pour l’instant |
| multicolore | multicolor | tie-dye, irisé |

La nuance précise reste dans le nom de la pièce. `universes` contient deux ou trois identifiants de la liste `universes` du catalogue. Catégories du bas : `jean` pour les jeans et pantalons droits, évasés ou ajustés, `baggy` pour les coupes larges, `jogging` pour la maille et les leggings.

## Modifier une pièce existante

Le `slug` ne change jamais, même si le nom affiché change. Une image dont le contenu change prend un nouveau nom, `<slug>_v2.webp` puis `<slug>_v3.webp`, car `/static` est mis en cache un jour. L’ancien fichier est supprimé. Relancer le seed met à jour nom, catégorie, couleurs, univers, coupe, saison, licence et image en gardant l’identifiant : les tenues, dressings et brouillons restent valides. Une photo de remplacement doit garder le type de vêtement et la couleur dominante.

`scripts/catalog/revisions.json` décrit chaque image refaite : photo source, polygones et retouches en millièmes de l’image. Les entrées `"base": "v1"` partent du fichier du commit `6f5761c`, qui doit être dans l’historique Git. Pour les rejouer avec le jeu de données et le modèle décrits plus bas :

```sh
python -m pip install opencv-python-headless==5.1.0
python scripts/catalog/revise.py ../cc0-clothing ../isnet-general-use.onnx ../revised [slug …]
```

## Préparer un nouveau lot

1. Télécharger le [Clothing dataset](https://github.com/alexeygrigorev/clothing-dataset/tree/7ed86a9cc56763b6acb35e41cb35184e43a5d218) hors du dépôt, ici dans `../cc0-clothing`. Vérifier sa licence CC0. Conserver `images.csv` et `images/<uuid>.jpg`.
2. Télécharger [isnet-general-use.onnx](https://github.com/danielgatis/rembg/releases/download/v0.0.0/isnet-general-use.onnx) dans le dossier parent. Le script contrôle le SHA-256 du modèle avant chargement. Utiliser un environnement Python isolé. Le lot initial a été produit sur CPU avec Python 3.14, Pillow 12.2.0, NumPy 2.4.4 et ONNX Runtime 1.32.0.
3. Examiner les photos hors catalogue, en excluant les références enfant, marques, étiquettes lisibles et logos. Créer `../selection.txt` avec un UUID par ligne. Pour reproduire le premier ou le deuxième lot, passer directement `scripts/catalog/sprint3.psv` ou `scripts/catalog/sprint3_200.psv` à la place du fichier texte.
4. Lancer les commandes suivantes depuis la racine. Utiliser un dossier de rendu vide pour recalculer tous les détourages. Le script réutilise les images déjà présentes.

```sh
python -m pip install Pillow==12.2.0 numpy==2.4.4 onnxruntime==1.32.0
python scripts/catalog/render.py ../cc0-clothing ../isnet-general-use.onnx ../selection.txt ../cutouts
```

5. Examiner les WebP sur fonds clair et sombre. Écarter les logos, les restes de décor, les pièces tronquées et les vues différentes d’un même article. Garder seulement les UUID approuvés dans un nouveau manifeste `../approved.psv` selon le format de `scripts/catalog/sprint3.psv`. Utiliser les catégories et univers existants. Séparer plusieurs couleurs ou univers par des virgules.
6. Valider le lot. La première commande ne modifie aucun fichier. L’import refuse une couleur hors liste ; un bord droit ou une forte transparence demande `--reviewed <slug>` après examen. Après revue, la seconde ajoute les WebP, les crédits et les fiches. L’import refuse les sources déjà créditées, les noms pris et les fichiers identiques.

```sh
python scripts/catalog/import_cc0.py ../cc0-clothing ../approved.psv ../cutouts
python scripts/catalog/import_cc0.py ../cc0-clothing ../approved.psv ../cutouts --apply
python -B scripts/catalog/test_catalog.py
```

Les deux manifestes sont déjà crédités. Leur réimport doit être refusé. Pour rendre le nouveau lot disponible dans une base de développement configurée, relancer le seed de l’API après compilation.
