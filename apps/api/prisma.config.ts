import { defineConfig, env } from 'prisma/config';

// Prisma ≥ 7 : l'URL de connexion vit ici, pas dans schema.prisma (cf. en-tête du schéma).
export default defineConfig({
  schema: 'prisma/schema.prisma',
  migrations: { path: 'prisma/migrations' },
  datasource: { url: env('DATABASE_URL') },
});
