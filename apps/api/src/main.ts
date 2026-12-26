import 'reflect-metadata';
import { createApp } from './app.factory';

async function bootstrap() {
  const app = await createApp();
  app.enableShutdownHooks(); // `docker compose stop` : arrêt propre, sans attendre 10 s
  const port = Number(process.env.PORT ?? 3000);
  await app.listen({ port, host: process.env.HOST ?? '0.0.0.0' });
  console.log(`MUTATION API sur http://0.0.0.0:${port}/v1`);
}
void bootstrap();
