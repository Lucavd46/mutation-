# Simulation : trouver une pièce à reprendre (D-069)

**Simulation sur des données fictives. Ce n'est pas une mesure d'usage.** 10, 50 puis 100 stylistes, garde-robes volontairement déséquilibrées : un sur dix publie cinq tenues, les autres une ou deux, une couche sur quatre tenues. Cinq pages lues par source.

| Stylistes | Source | Cartes | Auteurs différents | Cartes d'un auteur déjà vu | Auteurs dans les 12 premières | p95 |
|---|---|---|---|---|---|---|
| 10 | exploration BOTTOM | 17 | 10 | 7 | 10 | 21.6 ms |
| 10 | exploration OUTERWEAR | 6 | 5 | 1 | 5 | 8.9 ms |
| 10 | cartes du fil | 3 | 3 | 0 | 3 | 21.8 ms |
| 50 | exploration BOTTOM | 60 | 50 | 10 | 12 | 10.2 ms |
| 50 | exploration OUTERWEAR | 30 | 27 | 3 | 12 | 8.7 ms |
| 50 | cartes du fil | 10 | 9 | 1 | 9 | 13.4 ms |
| 100 | exploration BOTTOM | 60 | 60 | 0 | 12 | 14.4 ms |
| 100 | exploration OUTERWEAR | 60 | 55 | 5 | 12 | 9.2 ms |
| 100 | cartes du fil | 10 | 10 | 0 | 10 | 12.6 ms |

Lecture : avec 50 stylistes, l'exploration montre les 50 auteurs en cinq pages ; les cartes du fil, une pour dix tenues, en montrent 9. Elles ne servent pas au même usage : les cartes du fil restent rares exprès (D-057). Le p95 porte sur cinq lectures au plus par ligne : un ordre de grandeur, pas une garantie.

## Coût

11624 tenues, p95 de 20 lectures : 23.2 ms (HTTP compris, une seule personne à la fois). Avant la limite de 2 000 tenues, la requête lisait les 11 590 tenues ouvertes : 96 ms d'exécution. Extrait du plan retenu :

```
Limit  (cost=48987.50..48987.53 rows=13 width=68) (actual time=15.233..15.238 rows=13 loops=1)
              ->  WindowAgg  (cost=48876.82..48946.82 rows=2000 width=84) (actual time=14.688..15.083 rows=2000 loops=1)
                                ->  Limit  (cost=0.44..433.26 rows=2000 width=40) (actual time=0.045..3.302 rows=2000 loops=1)
                                                  ->  Index Scan using outfits_unmutated_idx on outfits o  (cost=0.29..2033.74 rows=11466 width=40) (actual time=0.038..1.662 rows=2000 loops=1)
                                ->  Limit  (cost=24.12..24.13 rows=1 width=34) (actual time=0.004..0.004 rows=1 loops=2000)
                                                  ->  Bitmap Heap Scan on outfit_items i  (cost=4.44..15.86 rows=1 width=34) (actual time=0.002..0.002 rows=1 loops=2000)
                                                  ->  Index Scan using garments_pkey on garments g  (cost=0.14..8.17 rows=1 width=16) (actual time=0.000..0.000 rows=1 loops=2000)
Planning Time: 0.926 ms
Execution Time: 15.289 ms
```

- **Index** : `outfits_unmutated_idx` existait déjà (D-057). Aucune migration.
- **Pagination** : par clé (rang chez l'auteur, tirage, identifiant). Pas de décalage, donc ni doublon ni saut si une tenue disparaît pendant la lecture.
- **Lectures** : une requête par page, aucune par carte.
- **Limite connue** : au-delà de 2 000 tenues ouvertes et sans mutation, les plus anciennes ne sont pas proposées.

Relancer : `SIMULATION=1 SIMULATION_OUT=/tmp/sim.txt npx vitest run relays.simulation`, sur une base jetable.
