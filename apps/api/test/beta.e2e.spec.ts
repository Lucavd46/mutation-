/** Défauts trouvés par l'audit de la bêta 0.8.0 (docs/AUDIT_BETA_080.md), sur l'API et la base réelles. */
import 'reflect-metadata';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { NestFastifyApplication } from '@nestjs/platform-fastify';
import sharp from 'sharp';

const uploads = mkdtempSync(join(tmpdir(), 'mutation-uploads-'));
process.env.UPLOAD_DIR = uploads;
process.env.RATE_LIMIT_FACTOR = '0';

let app: NestFastifyApplication, db: any, G: any[] = [], n = 0;
const run = Date.now().toString(36);
async function call(method: any, url: string, token?: string, body?: unknown, headers: Record<string, string> = {}) {
  const res = await app.inject({ method, url: `/v1${url}`, payload: body as any, headers: { ...(token ? { authorization: `Bearer ${token}` } : {}), ...headers } });
  let parsed: any = null;
  try { parsed = JSON.parse(res.body); } catch { /* image ou réponse vide */ }
  return { status: res.statusCode, body: parsed };
}
async function register() {
  const handle = `b${++n}_${run}`;
  const r = await call('POST', '/auth/register', undefined, { email: `${handle}@test.invalid`, handle, password: 'mot-de-passe-solide', birthDate: '2002-03-10', acceptedTermsVersion: '2026-12' });
  expect(r.status).toBe(201);
  return { id: r.body.me.user.id as string, token: r.body.tokens.accessToken as string, handle };
}
const fam = (f: string, i = 0) => G.filter((g) => g.family === f)[i].id as string;
const items = (...ids: string[]) => ids.map((garmentId, z) => ({ garmentId, transform: { x: 0.5, y: 0.5, scale: 1, rotation: 0, z } }));

beforeAll(async () => {
  const { createApp } = await import('../dist/app.factory');
  const { PrismaService } = await import('../dist/prisma.service');
  db = new PrismaService();
  app = await createApp(false);
  await app.init();
  await app.getHttpAdapter().getInstance().ready();
  G = (await call('GET', '/catalog/garments?limit=200')).body.data;
});
afterAll(async () => { await app?.close(); await db?.$disconnect(); rmSync(uploads, { recursive: true, force: true }); });

describe('Photos importées', () => {
  const pic = () => sharp({ create: { width: 60, height: 80, channels: 3, background: '#336699' } });
  const send = async (token: string, data: Buffer, type = 'image/webp') => {
    const t = await call('POST', '/uploads', token, { kind: 'garment_cutout', mimeType: type });
    return { id: t.body.upload.id as string, ...(await call('PUT', t.body.url.slice(3), token, data, { 'content-type': type })) };
  };

  it('B-071 : un autre format déguisé en WebP est refusé, les trois formats annoncés passent', async () => {
    const u = await register();
    const svg = Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" width="60" height="80"><rect width="60" height="80" fill="red"/></svg>');
    const gif = Buffer.from('R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7', 'base64');
    for (const bad of [svg, gif]) expect(await send(u.token, bad)).toMatchObject({ status: 422, body: { code: 'UPLOAD_INVALID_IMAGE' } });
    for (const [data, type] of [[await pic().jpeg().toBuffer(), 'image/jpeg'], [await pic().png().toBuffer(), 'image/png'], [await pic().webp().toBuffer(), 'image/webp']] as const) {
      expect((await send(u.token, data, type)).status).toBe(200);
    }
  });

  it('S-02 : une photo retirée par la modération ne sort plus, même par son adresse directe', async () => {
    const u = await register();
    const up = await send(u.token, await pic().webp().toBuffer());
    const g = await call('POST', '/me/wardrobe', u.token, { uploadId: up.id, name: 'Photo signalée', category: 'tshirt', acceptedContentLicense: true });
    expect((await call('POST', '/outfits', u.token, { items: items(g.body.id, fam('BOTTOM'), fam('FOOTWEAR')) })).status).toBe(201);
    expect((await call('GET', `/media/${up.id}`)).status).toBe(200);
    await db.garment.update({ where: { id: g.body.id }, data: { status: 'MODERATED' } });
    expect((await call('GET', `/media/${up.id}`)).status).toBe(404);
    expect((await call('GET', `/media/${up.id}`, u.token)).status).toBe(404);
  });
});

it('S-05 : le compte officiel du Drop ne peut pas être bloqué', async () => {
  const u = await register();
  const drop = await call('GET', '/daily-drops/current', u.token);
  expect(drop.status).toBe(200);
  const official = await db.user.findFirstOrThrow({ where: { role: 'OFFICIAL' }, select: { id: true } });
  expect(await call('PUT', `/users/${official.id}/block`, u.token)).toMatchObject({ status: 422, body: { code: 'BLOCK_OFFICIAL' } });
  // Un blocage enregistré avant la correction ne masque plus le Drop non plus.
  await db.block.create({ data: { blockerId: u.id, blockedId: official.id } });
  expect((await call('GET', '/daily-drops/current', u.token)).status).toBe(200);
});

it('S-14 : une tenue de démonstration n\'affiche aucun faux j\'aime', async () => {
  const rows = await db.$queryRaw`SELECT count(*)::int AS n FROM outfits o WHERE o.is_demo
    AND (o.likes_count <> (SELECT count(*) FROM likes WHERE outfit_id = o.id) OR o.saves_count <> (SELECT count(*) FROM saves WHERE outfit_id = o.id))`;
  expect(rows[0].n).toBe(0);
});

it('S-12 : une vraie tenue ne sert jamais de question « Démo »', async () => {
  const demo = await db.outfit.findFirstOrThrow({ where: { isDemo: true, generation: { gte: 4 }, status: 'PUBLISHED', deletedAt: null }, include: { items: { include: { garment: { include: { category: true } } } } } });
  const kept = demo.items.find((i: any) => i.garment.category.family !== 'ACCESSORY');
  const others = ['TOP', 'BOTTOM', 'FOOTWEAR'].filter((f) => f !== kept.garment.category.family).map((f) => G.find((g) => g.family === f && !demo.items.some((i: any) => i.garmentId === g.id)).id);
  const u = await register();
  const real = await call('POST', `/outfits/${demo.id}/mutations`, u.token, { inheritedGarmentId: kept.garmentId, items: items(kept.garmentId, ...others) });
  expect(real.status).toBe(201);
  const seen: string[] = [];
  for (;;) {
    const q = await call('GET', `/ancestor-quiz?exclude=${seen.join(',')}`, u.token);
    if (q.status === 404 || !q.body.isDemo || seen.length >= 50) break;
    seen.push(q.body.outfit.id);
  }
  expect(seen.length).toBeGreaterThan(0);
  expect(seen).not.toContain(real.body.id);
});

it('B-070 : un secret de signature trop court est refusé, un secret vide garde le réglage de développement', async () => {
  const { jwtSecret } = await import('../dist/auth/secret');
  const before = process.env.JWT_SECRET;
  try {
    process.env.JWT_SECRET = 'trop-court';
    expect(() => jwtSecret()).toThrow(/32 caractères/);
    delete process.env.JWT_SECRET;
    expect(jwtSecret().length).toBeGreaterThanOrEqual(32);
  } finally { if (before === undefined) delete process.env.JWT_SECRET; else process.env.JWT_SECRET = before; }
});
