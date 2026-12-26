# Modérer la bêta privée

L'application enregistre les signalements, mais **personne n'est prévenu** : aucune page ni alerte n'existe encore. Avant d'inviter quelqu'un, nommer une personne qui lance la commande ci-dessous chaque jour. L'application accepte les comptes dès 15 ans : le motif `MINOR_SAFETY` passe en premier.

## Lire

Depuis la racine du dépôt, sur la machine du serveur :

```
bash scripts/ops/signalements.sh
```

Lecture seule. La sortie contient des données personnelles : ne pas la publier ni la coller dans un ticket public.

## Agir

Ouvrir la base : `docker compose exec db psql -U mutation mutation`. Faire une sauvegarde d'abord (`scripts/ops/sauvegarde.sh`). Remplacer `IDENTIFIANT` par celui que donne le script.

| But | Commande | Effet vérifié |
|---|---|---|
| Retirer une tenue | `UPDATE outfits SET status = 'HIDDEN' WHERE id = 'IDENTIFIANT';` | Invisible, même pour l'auteur, qui n'est pas prévenu. Les mutations restent |
| Retirer une photo importée | `UPDATE garments SET status = 'MODERATED' WHERE id = 'IDENTIFIANT';` | Pièce retirée des tenues et image refusée (404), même par son adresse directe |
| Suspendre un compte | `UPDATE users SET status = 'SUSPENDED' WHERE id = 'IDENTIFIANT';` | Compte masqué, connexion refusée |
| Clore un signalement traité | `UPDATE reports SET status = 'ACTIONED', resolution = 'ce qui a été fait', resolved_at = now() WHERE id = 'IDENTIFIANT';` | Ne s'affiche plus |
| Clore un signalement sans suite | la même avec `status = 'DISMISSED'` | Ne s'affiche plus |

Pour revenir en arrière : `PUBLISHED`, `ACTIVE`, `ACTIVE` et `OPEN`.

## Pas encore décidé

Délai de réponse, message à l'auteur, recours, conservation des copies de signalement, et signalement aux autorités : à fixer avec l'avocat. Une page de modération est proposée en P0 de la 0.8.0.
