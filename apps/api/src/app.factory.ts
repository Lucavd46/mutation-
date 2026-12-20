import { NestFactory } from '@nestjs/core';
import { FastifyAdapter, NestFastifyApplication } from '@nestjs/platform-fastify';
import { createReadStream, statSync } from 'node:fs';
import { join, normalize } from 'node:path';
import { AppModule } from './app.module';

export const STATIC_DIR = join(__dirname, '..', 'static');

export async function createApp(logger = true): Promise<NestFastifyApplication> {
  const app = await NestFactory.create<NestFastifyApplication>(AppModule, new FastifyAdapter({ trustProxy: true }), { logger: logger ? undefined : false });
  app.setGlobalPrefix('v1', { exclude: ['static/(.*)'] });
  app.enableCors({ origin: true });
  // Fichiers du catalogue maison (photos CC0 détourées) — remplacés par un CDN plus tard.
  const fastify = app.getHttpAdapter().getInstance();
  fastify.get('/static/*', (req, reply) => {
    const rel = normalize((req.params as Record<string, string>)['*']).replace(/^(\.\.[/\\])+/, '');
    const file = join(STATIC_DIR, rel);
    const isImage = /\.(webp|png)$/.test(file);
    const isFile = (() => { try { return statSync(file).isFile(); } catch { return false; } })();
    if (!file.startsWith(STATIC_DIR + '/') || !isImage || !isFile) return reply.code(404).send({ code: 'NOT_FOUND' });
    const type = file.endsWith('.webp') ? 'image/webp' : file.endsWith('.png') ? 'image/png' : 'application/octet-stream';
    return reply.header('content-type', type).header('cache-control', 'public, max-age=86400').send(createReadStream(file));
  });
  return app;
}
