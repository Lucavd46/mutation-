# API MUTATION — image de test local (pas de déploiement : D-0xx, aucune publication sans luca).
FROM node:22-bookworm-slim AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npx prisma generate && npm run build && npm prune --omit=dev

FROM node:22-bookworm-slim
WORKDIR /app
ENV NODE_ENV=development PORT=3000 UPLOAD_DIR=/data/uploads
COPY --from=build /app /app
EXPOSE 3000
# Migrations + catalogue (idempotent) puis démarrage.
CMD ["sh", "-c", "npx prisma migrate deploy && node dist/seed/seed.js && node dist/main.js"]
