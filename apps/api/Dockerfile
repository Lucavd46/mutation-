# API MUTATION — image de test local (pas de déploiement : D-0xx, aucune publication sans luca).
FROM node:22-bookworm-slim AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
# prisma.config.ts exige DATABASE_URL même pour `generate` : valeur fictive à la construction seulement.
# Pas de `npm prune` : la CLI Prisma (devDependency) sert aux migrations au démarrage.
RUN DATABASE_URL=postgresql://build:build@localhost:5432/build npx prisma generate && npm run build

FROM node:22-bookworm-slim
WORKDIR /app
ENV NODE_ENV=development PORT=3000 UPLOAD_DIR=/data/uploads
COPY --from=build /app /app
EXPOSE 3000
# Migrations + catalogue (idempotent) puis démarrage.
CMD ["sh", "-c", "npx prisma migrate deploy && node dist/seed/seed.js && node dist/main.js"]
