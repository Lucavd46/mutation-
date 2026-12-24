import { NestFactory } from '@nestjs/core';
import { FastifyAdapter, NestFastifyApplication } from '@nestjs/platform-fastify';
import { createReadStream, statSync } from 'node:fs';
import { join, normalize, sep } from 'node:path';
import { AppModule } from './app.module';

export const STATIC_DIR = join(__dirname, '..', 'static');

/** Derrière un proxy, TRUST_PROXY = adresse(s) ou CIDR du proxy, séparés par des virgules. Absent : X-Forwarded-For est
 *  ignoré, sinon n'importe qui falsifierait son adresse et contournerait les limites de débit. */
export function trustProxy(raw = process.env.TRUST_PROXY): boolean | string {
  const v = raw?.trim();
  if (!v || v === 'false') return false;
  return v === 'true' ? true : v;
}

export async function createApp(logger = true): Promise<NestFastifyApplication> {
  const app = await NestFactory.create<NestFastifyApplication>(AppModule, new FastifyAdapter({ trustProxy: trustProxy() }), { logger: logger ? undefined : false });
  app.setGlobalPrefix('v1', { exclude: ['static/(.*)'] });
  app.enableCors({ origin: true });
  // Fichiers du catalogue maison (photos CC0 détourées) — remplacés par un CDN plus tard.
  const fastify = app.getHttpAdapter().getInstance();
  // Photos importées (PUT /v1/uploads/{id}/content) : corps binaire brut, 8 Mo max.
  fastify.addContentTypeParser(['image/jpeg', 'image/png', 'image/webp'], { parseAs: 'buffer', bodyLimit: 8 * 1024 * 1024 }, (_req, body, done) => done(null, body));
  fastify.get('/static/*', (req, reply) => {
    const rel = normalize((req.params as Record<string, string>)['*']).replace(/^(\.\.[/\\])+/, '');
    const file = join(STATIC_DIR, rel);
    const isImage = /\.(webp|png)$/.test(file);
    const isFile = (() => { try { return statSync(file).isFile(); } catch { return false; } })();
    if (!file.startsWith(STATIC_DIR + sep) || !isImage || !isFile) return reply.code(404).send({ code: 'NOT_FOUND' });
    const type = file.endsWith('.webp') ? 'image/webp' : file.endsWith('.png') ? 'image/png' : 'application/octet-stream';
    return reply.header('content-type', type).header('cache-control', 'public, max-age=86400').send(createReadStream(file));
  });
  return app;
}
