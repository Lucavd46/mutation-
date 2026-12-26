/** Un fil pèse 110 Ko et un grand arbre 840 Ko en JSON : les réponses voyagent compressées. */
import 'reflect-metadata';
import { afterAll, beforeAll, expect, it } from 'vitest';
import { gunzipSync } from 'node:zlib';
import type { NestFastifyApplication } from '@nestjs/platform-fastify';

let app: NestFastifyApplication;
beforeAll(async () => {
  const { createApp } = await import('../dist/app.factory');
  app = await createApp(false);
  await app.init();
  await app.getHttpAdapter().getInstance().ready();
});
afterAll(async () => { await app?.close(); });
const get = (url: string, encoding?: string) => app.inject({ method: 'GET', url, headers: encoding ? { 'accept-encoding': encoding, origin: 'https://exemple.test' } : {} });

it('compresse une grande réponse JSON, contenu identique, sans perdre Vary: Origin', async () => {
  const plain = await get('/v1/catalog/garments');
  const zipped = await get('/v1/catalog/garments', 'gzip, deflate');
  expect(plain.headers['content-encoding']).toBeUndefined();
  expect(zipped.headers['content-encoding']).toBe('gzip');
  expect(String(zipped.headers.vary).toLowerCase()).toMatch(/origin.*accept-encoding/);
  expect(Number(zipped.headers['content-length'])).toBe(zipped.rawPayload.length);
  expect(gunzipSync(zipped.rawPayload).toString()).toBe(plain.body);
  expect(zipped.rawPayload.length).toBeLessThan(plain.rawPayload.length / 4);
});

it('laisse tels quels les petites réponses, les refus de gzip et les images', async () => {
  expect((await get('/v1/health', 'gzip')).headers['content-encoding']).toBeUndefined();
  expect((await get('/v1/catalog/garments', 'gzip;q=0')).headers['content-encoding']).toBeUndefined();
  const image = JSON.parse((await get('/v1/catalog/garments?limit=1')).body).data[0].image;
  const r = await get(image.variants.thumb, 'gzip');
  expect(r.statusCode).toBe(200);
  expect(r.headers['content-encoding']).toBeUndefined();
});
