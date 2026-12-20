import { defineConfig } from 'vitest/config';

// Les tests visent le code COMPILÉ par tsc (dist/) : NestJS a besoin des métadonnées de décorateurs
// (emitDecoratorMetadata), qu'esbuild n'émet pas. `npm test` compile donc d'abord.
export default defineConfig({
  test: { include: ['test/**/*.spec.ts'], testTimeout: 30000, hookTimeout: 60000, fileParallelism: false },
});
