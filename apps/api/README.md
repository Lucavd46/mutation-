# MUTATION — API (`apps/api`)

NestJS 12 (Fastify) + Prisma 7.10.1 (adaptateur `pg`) + PostgreSQL ≥ 16 avec pgvector.
La règle de mutation D-002 est **jugée par la base** (triggers de `integrity.sql`, codes `MU0xx`) ; l'API traduit les erreurs en RFC 9457.

## Démarrer en local

```bash
cd apps/api
cp .env.example .env            # DATABASE_URL
echo "JWT_SECRET=$(node -e "console.log(require('crypto').randomBytes(48).toString('hex'))")" >> .env   # une seule fois ; l'API refuse de démarrer sans (B-101)
set -a; . ./.env; set +a        # réglages lus par toutes les commandes qui suivent
npm ci
npx prisma generate
npx prisma migrate deploy       # schéma agent 09 + integrity.sql (triggers, CHECK, index partiels)
npm run build
node dist/seed/seed.js          # 51 pièces du catalogue maison + données de démonstration is_demo (SEED_DEMO=0 pour les exclure)
npm start                       # http://0.0.0.0:3000/v1  (images : /static/garments/*)
npm test                        # compile puis lance les tests d'intégration (vraie base)
```

Base : n'importe quel PostgreSQL ≥ 16 avec l'extension `vector` (paquet `postgresql-16-pgvector`, ou image Docker `pgvector/pgvector:pg18`). Le rôle doit pouvoir faire `CREATE EXTENSION vector` à la première migration.

## Routes implémentées (sous-ensemble de `docs/api/openapi.yaml`)

| Route | Rôle |
|---|---|
| `GET /v1/health` | santé + base |
| `POST /v1/auth/register` · `login` · `refresh` · `logout` | comptes e-mail (argon2id, JWT 15 min, refresh à rotation avec détection de réutilisation, âge ≥ 15 ans) |
| `GET /v1/me` | compte courant |
| `GET /v1/catalog/garments` · `categories` · `universes` | catalogue maison |
| `POST /v1/outfits` | publier une tenue racine (G0) |
| `GET /v1/outfits/{id}` | tenue + état du lecteur (`canMutate`, `myMutationId`) |
| `DELETE /v1/outfits/{id}` | suppression par l'auteur : physique, ou nœud fantôme s'il y a des mutations |
| `POST /v1/outfits/{id}/mutations` · `GET` | muter (garder exactement 1 pièce principale) · enfants directs |
| `GET /v1/outfits/{id}/lineage` | Fashion DNA : ancêtres, sous-arbre (`depth`, `limit`), statistiques |
| `GET /v1/feed` · `/v1/me/outfits` · `/v1/users/{id}/outfits` | fils paginés par curseur |

## Limites de débit et proxy

Compteurs **en mémoire** (`src/common/rate-limit.ts`) : une seule instance d'API, remis à zéro au redémarrage.

| Action | Limite |
|---|---|
| Inscription | 30 par heure et par adresse IP |
| Code d'inscription (`EMAIL_CONFIRMATION=on`) | envoi : 5 par quart d'heure et par e-mail, renvoi : 20 par quart d'heure et par IP ; saisie : 10 par quart d'heure et par IP, 5 essais par code |
| Connexion | 30 par minute et par IP ; 10 échecs par quart d'heure pour un même couple IP + e-mail |
| Code « mot de passe oublié » | demande : 5 par quart d'heure et 10 par jour (codes d'inscription compris), par e-mail ; saisie : 10 par quart d'heure et par IP, 5 essais par code |
| Suppression du compte | 5 par quart d'heure et par compte |
| Code de lignée | 30 par minute et par IP |
| Devine l'ancêtre (question, puis réponse) | 60 par minute et par IP, chacun |
| Refresh | 60 par minute et par IP |
| Publication et mutation (ensemble) | 20 par minute et par compte |
| Envoi de photo (ticket, puis contenu) | 30 par 10 minutes et par compte, chacun |
| Refaire une mutation supprimée | 10 minutes après la suppression |

- `RATE_LIMIT_FACTOR` multiplie les limites (défaut `1`, `10` = dix fois plus, `0` = désactivées, pour les tests et la CI).
- `TRUST_PROXY` : adresse(s) IP ou CIDR du proxy, séparées par des virgules (`loopback` accepté). Vide par défaut : `X-Forwarded-For` est ignoré. **À renseigner derrière un proxy**, sinon tous les clients partagent la même adresse et la même limite.
- `SMTP_URL`, `MAIL_FROM` : envoi des e-mails (D-060). Avec `docker compose`, Mailpit par défaut (http://localhost:8025) ; pour Brevo, voir `.env.example` à la racine. Lancée seule sans `SMTP_URL`, l'API écrit le message dans le journal en développement ; ailleurs, il n'est ni envoyé ni écrit, et une erreur est notée. Messages : `src/auth/mails.ts`.
- `EMAIL_CONFIRMATION` : `off` par défaut, `on` pour qu'un compte ne soit créé qu'avec un code reçu par e-mail (D-061). Hors développement, `on` sans `SMTP_URL` valide empêche l'API de démarrer.
- `UPLOAD_DIR` : dossier des photos importées.

## Règles d'écriture

Toute transaction qui touche une tenue prend ses verrous dans le même ordre : profil → lignée → tenues (par id) → pièces (par id). S'en écarter ramène les interblocages (`test/audit.e2e.spec.ts`, « concurrence »).

## Écarts connus avec le contrat

Voir `BUGS.md`. `PATCH /v1/outfits/{id}` et `GET /v1/catalog/garments/{id}` absents. Pas de rendu de couverture (`cover: null`), validation manuelle au lieu d'Ajv compilé depuis le contrat (D-017), worker de statistiques remplacé par une mise à jour synchrone, purge des envois abandonnés faite à l'envoi suivant du même compte.
