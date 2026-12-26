# Mesurer ce qui donne envie de revenir (D-071)

Rapport privé, en lecture seule, à partir de lignes déjà écrites par le jeu. Aucune nouvelle collecte, aucun envoi, aucun identifiant dans le résultat.

```
cd apps/api && npm run build
DATABASE_URL=postgresql://… node dist/report/main.js --depuis 2026-12-01
```

Options : `--au` (date ISO), `--domaines` (adresses d'essai à exclure), `--json`. Avec Docker : `docker compose exec api node dist/report/main.js`.

## Règles

- **Éligible** : tenue publique, ouverte aux mutations, d'une vraie personne. **Observée** : 72 h écoulées au moment du rapport.
- **Reprise valide** : mutation en ligne, d'un autre compte réel, au plus tard 72 h après, borne comprise. Durée écoulée : le changement d'heure ne l'allonge pas.
- **Semaine et jours** : calendrier de Paris, semaine du lundi.
- **Retour actif** : action volontaire datée, le 7e ou le 30e jour exact. Une alerte du serveur ne compte pas.
- **Sans cas observé** : « non mesurable », jamais 0 %.

## Ce qui manque, et la donnée nécessaire

| Question | Aujourd'hui | Il faudrait |
|---|---|---|
| Ouvertures, choix, entrée dans le studio | inconnu | trois événements datés, avec l'accord de luca et une information aux joueurs |
| Invitations | inconnu | un code d'invitation à l'inscription |
| Deux personnes se connaissaient-elles ? | indéterminé | rien : l'absence d'abonnement n'est pas une preuve |
| Ouvrir l'application sans agir | inconnu | les renouvellements de session le diraient en partie, mais ils servent à la sécurité. Changer leur usage est une décision de luca |
| Tenues effacées | minimum | un compteur d'effacements, sans contenu |

Suppression d'un compte : la personne et ses actions sortent aussi des mesures passées. Un rapport relancé plus tard peut donc changer.

## Jeu de référence

`test/report.e2e.spec.ts`. Mesure le 10/04/2026 à 14 h, heure de Paris. Six vraies personnes (A à F), un compte d'essai, une démonstration, un compte officiel.

| Tenue | Publiée (UTC) | Reprises | Compte |
|---|---|---|---|
| P1 de A | 27/03 12:00 | C à 1 h, D à 58 h 30, B à 72 h pile | reprise |
| P2 de A | 28/03 10:00 | F à 72 h et 1 ms | non reprise |
| P3 de B | 01/04 08:00 | B elle-même | non reprise |
| P4 de C | 01/04 09:00 | compte d'essai | non reprise |
| P5 de D | 07/04 12:00:00,001 | A à 24 h | trop récente |

- **72 h** : 1 sur 4, soit **25 %**. P1 a trois descendants et compte une fois.
- **Semaines** : 23/03, A (C a repris P1). 30/03, A et C (D reprend P1 le lundi à 0 h 30 à Paris, D reprend la tenue de C dans le Drop) ; B se reprend. 06/04, D.
- **Provenance** : 7 reprises. Drop 2, abonnement enregistré 1 (B suit A), indéterminé 4, soit 57,1 %.
- **J7** : A revient le 28/03 (inscription le 21/03 à 0 h 30 à Paris), B le 01/04, C le 27/03 ; E et F non ; D trop récente. 3 sur 5, soit 60 %. **J30** : F le 31/03, 1 sur 1.
- **Drops clos** : profondeurs 2 et 0, médiane 1. Le troisième est en cours.
- **Retraits** : une tenue gardée comme nœud, une effacée. Dix tenues fermées.

## Lire les cibles

30 % à 72 h, 30 % à J7, 15 % à J30 et une profondeur de 6 sont des hypothèses. Sous 10 % à 72 h, sur au moins 30 tenues observées, le rapport propose d'abord une expérience sur la première mutation : comparer le bandeau du premier essai (D-065) avec et sans les trois looks ouverts d'office.
