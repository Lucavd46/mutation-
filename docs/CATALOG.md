# Catalogue de pièces

Le premier lot du sprint 3 ajoute 28 photos originales distinctes aux 51 pièces existantes. Le deuxième lot ajoute 121 photos et porte le catalogue à 200 pièces, dont 195 WebP et 5 illustrations PNG. Les tenues existantes restent inchangées.

Le fichier `apps/api/seed-data/catalog.json` alimente le seed habituel de l’API. Les fichiers sont dans `apps/api/static/garments` et leurs sources dans `CREDITS.md`. Les 149 nouveaux visuels proviennent du Clothing dataset sous CC0 1.0. Les exceptions Wikimedia Commons du premier catalogue sont documentées individuellement dans les crédits.

## Vérification hors ligne

Depuis la racine du dépôt, avec Python ≥ 3.11 et Pillow, exécuter `python -B scripts/catalog/test_catalog.py`. Le test vérifie les références des tenues, l’existence des fichiers, les deux manifestes, les doublons, les crédits et le canal alpha. Les dépendances de traitement restent hors de l’API.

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
6. Valider le lot. La première commande ne modifie aucun fichier. Après revue, la seconde ajoute les WebP, les crédits et les fiches. L’import refuse les sources déjà créditées, les noms pris et les fichiers identiques.

```sh
python scripts/catalog/import_cc0.py ../cc0-clothing ../approved.psv ../cutouts
python scripts/catalog/import_cc0.py ../cc0-clothing ../approved.psv ../cutouts --apply
python -B scripts/catalog/test_catalog.py
```

Les deux manifestes sont déjà crédités. Leur réimport doit être refusé. Pour rendre le nouveau lot disponible dans une base de développement configurée, relancer le seed de l’API après compilation.
