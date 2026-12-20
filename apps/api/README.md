# MUTATION — API (`apps/api`)

NestJS 12 (Fastify) + Prisma 7.10.1 (adaptateur `pg`) + PostgreSQL ≥ 16 avec pgvector.
La règle de mutation D-002 est **jugée par la base** (triggers de `integrity.sql`, codes `MU0xx`) ; l'API traduit les erreurs en RFC 9457.

## Démarrer en local

```bash
cd apps/api
cp .env.example .env            # DATABASE_URL (+ JWT_SECRET ≥ 32 caractères hors dev)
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
| `POST /v1/outfits/{id}/mutations` · `GET` | muter (garder exactement 1 pièce principale) · enfants directs |
| `GET /v1/outfits/{id}/lineage` | Fashion DNA : ancêtres, sous-arbre (`depth`, `limit`), statistiques |
| `GET /v1/feed` · `/v1/me/outfits` · `/v1/users/{id}/outfits` | fils paginés par curseur |

Écarts connus avec le contrat (voir `BUGS.md`) : pas encore d'upload ni de rendu de couverture (`coverUploadId` facultatif, `cover: null`), validation manuelle au lieu d'Ajv compilé depuis le contrat (D-017), pas d'`Idempotency-Key`, pas de rate limiting, worker de statistiques remplacé par une mise à jour synchrone.
