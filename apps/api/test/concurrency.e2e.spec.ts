/** B-047 : interblocages, doublons simultanés, heure du Drop lue sur PostgreSQL, index de image_upload_id. */
import 'reflect-metadata';
import { afterAll, afterEach, beforeAll, describe, expect, it, vi } from 'vitest';
import type { NestFastifyApplication } from '@nestjs/platform-fastify';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import sharp from 'sharp';
import type { PrismaService as Db } from '../dist/prisma.service';

const uploads = mkdtempSync(join(tmpdir(), 'mutation-uploads-'));
process.env.UPLOAD_DIR = uploads; // lu au chargement de dist/
process.env.RATE_LIMIT_FACTOR = '0';

let app: NestFastifyApplication;
let db: Db;
const run = Date.now().toString(36);
let n = 0;

type User = { id: string; token: string };
async function call(method: string, url: string, token?: string, body?: unknown, headers: Record<string, string> = {}) {
  const res = await app.inject({ method: method as any, url: `/v1${url}`, payload: body as any, headers: { ...(token ? { authorization: `Bearer ${token}` } : {}), ...headers } });
  let parsed: any = null;
  try { parsed = res.body ? JSON.parse(res.body) : null; } catch { parsed = res.body; }
  return { status: res.statusCode, body: parsed };
}
async function register(): Promise<User> {
  const handle = `c${++n}_${run}`;
  const r = await call('POST', '/auth/register', undefined, { email: `${handle}@test.invalid`, handle, password: 'mot-de-passe-solide', birthDate: '2002-03-10', acceptedTermsVersion: '2026-12' });
  expect(r.status).toBe(201);
  return { id: r.body.me.user.id, token: r.body.tokens.accessToken };
}
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));
/** Attend que `count` requêtes de cette base soient bloquées sur un verrou. */
async function blocked(count: number) {
  for (let i = 0; i < 100; i++) {
    const [{ k }] = await db.$queryRaw<{ k: number }[]>`SELECT count(*)::int AS k FROM pg_stat_activity WHERE datname = current_database() AND wait_event_type = 'Lock'`;
    if (k >= count) return;
    await sleep(20);
  }
  throw new Error('aucune attente de verrou observée');
}
/** Retient les deux profils, lance les écritures, puis relâche tout d'un coup : l'ordre des verrous décide seul de l'issue. */
async function together<T>(ids: string[], start: () => Promise<T>[]) {
  let pending: Promise<PromiseSettledResult<T>[]>;
  await db.$transaction(async (tx) => {
    await tx.$queryRaw`SELECT 1 AS ok FROM profiles WHERE user_id = ANY(${ids}::uuid[]) FOR UPDATE`;
    const jobs = start();
    pending = Promise.allSettled(jobs);
    await blocked(jobs.length);
  }, { timeout: 15_000 });
  return pending!;
}
const counts = async (id: string) => db.profile.findUniqueOrThrow({ where: { userId: id }, select: { followersCount: true, followingCount: true } });

beforeAll(async () => {
  const { createApp } = await import('../dist/app.factory');
  const { PrismaService } = await import('../dist/prisma.service');
  db = new PrismaService();
  app = await createApp(false);
  await app.init();
  await app.getHttpAdapter().getInstance().ready();
});
afterEach(() => { vi.useRealTimers(); });
afterAll(async () => { await app?.close(); await db?.$disconnect(); rmSync(uploads, { recursive: true, force: true }); });

describe('abonnements croisés', () => {
  it('A suit B pendant que B suit A, puis l\'inverse : aucun interblocage, compteurs exacts', async () => {
    const [a, b] = [await register(), await register()];
    const pair = [{ followerId: a.id, followeeId: b.id }, { followerId: b.id, followeeId: a.id }];
    // Écriture directe, sans la relance de l'API : seul l'ordre des verrous évite l'interblocage.
    const on = await together([a.id, b.id], () => pair.map(async (data) => { await db.follow.create({ data }); }));
    expect(on.map((r) => r.status)).toEqual(['fulfilled', 'fulfilled']);
    expect([await counts(a.id), await counts(b.id)]).toEqual(Array(2).fill({ followersCount: 1, followingCount: 1 }));
    const off = await together([a.id, b.id], () => pair.map(async (where) => { await db.follow.deleteMany({ where }); }));
    expect(off.map((r) => r.status)).toEqual(['fulfilled', 'fulfilled']);
    expect([await counts(a.id), await counts(b.id)]).toEqual(Array(2).fill({ followersCount: 0, followingCount: 0 }));
  }, 30_000);

  it('repasser en public pendant qu\'une demande est retirée réussit des deux côtés', async () => {
    const [low, high] = [await register(), await register()].sort((x, y) => (x.id < y.id ? -1 : 1));
    // Le compte privé a le plus grand id : il verrouille son profil avant celui, plus petit, du demandeur.
    await call('PATCH', '/me/profile', high.token, { isPrivate: true });
    await db.follow.createMany({ data: [{ followerId: low.id, followeeId: high.id, status: 'PENDING' }, { followerId: high.id, followeeId: low.id }] });
    await db.profile.updateMany({ where: { userId: { in: [low.id, high.id] } }, data: { followersCount: 1, followingCount: 1 } });
    const res = await together([low.id], () => [
      call('DELETE', `/users/${low.id}/follow`, high.token),
      call('PATCH', '/me/profile', high.token, { isPrivate: false }),
    ]);
    expect(res.map((r) => (r.status === 'fulfilled' ? r.value.status : r.reason))).toEqual([204, 200]);
  }, 30_000);
});

describe('doublons simultanés', () => {
  it('10 signalements identiques en même temps : un seul enregistré, même numéro rendu', async () => {
    const [a, b] = [await register(), await register()];
    const res = await Promise.all(Array.from({ length: 10 }, () => call('POST', '/reports', a.token, { targetType: 'user', targetId: b.id, reason: 'SPAM' })));
    expect(res.map((r) => r.status)).toEqual(Array(10).fill(202));
    expect(await db.report.count({ where: { reporterId: a.id } })).toBe(1);
    expect(new Set(res.map((r) => r.body.reportId)).size).toBe(1);
    expect(res.filter((r) => !r.body.duplicate)).toHaveLength(1);
  });

  it('10 collections du même nom en même temps : une seule créée, les autres refusées', async () => {
    const a = await register();
    const res = await Promise.all(Array.from({ length: 10 }, (_, i) => call('POST', '/me/collections', a.token, { title: i % 2 ? 'Été 100%' : 'été 100%' })));
    expect(res.map((r) => r.status).sort()).toEqual([201, ...Array(9).fill(409)]);
    expect(await db.collection.count({ where: { ownerId: a.id } })).toBe(1);
  });

  it('deux collections renommées pareil en même temps : une seule prend le nom', async () => {
    const a = await register();
    const ids: string[] = [];
    for (const title of ['un', 'deux', 'trois', 'quatre']) ids.push((await call('POST', '/me/collections', a.token, { title })).body.id);
    const res = await Promise.all(ids.map((id) => call('PATCH', `/me/collections/${id}`, a.token, { title: 'Hiver' })));
    expect(res.map((r) => r.status).sort()).toEqual([200, 409, 409, 409]);
  });

  it('la limite de 100 collections tient sous des créations simultanées', async () => {
    const a = await register();
    await db.collection.createMany({ data: Array.from({ length: 98 }, (_, i) => ({ ownerId: a.id, title: `c${i}` })) });
    const res = await Promise.all(Array.from({ length: 8 }, (_, i) => call('POST', '/me/collections', a.token, { title: `n${i}` })));
    expect(res.filter((r) => r.status === 201)).toHaveLength(2);
    expect(await db.collection.count({ where: { ownerId: a.id } })).toBe(100);
  });

  it('« % » et « _ » dans un nom sont des caractères, pas des jokers', async () => {
    const a = await register();
    for (const title of ['100 looks', 'a-b', '100%', 'a_b']) expect((await call('POST', '/me/collections', a.token, { title })).status).toBe(201);
    expect((await call('POST', '/me/collections', a.token, { title: 'A_B' })).status).toBe(409);
  });

  it('une photo importée ne devient qu\'une seule pièce', async () => {
    const a = await register();
    const png = await sharp({ create: { width: 60, height: 80, channels: 4, background: { r: 30, g: 60, b: 160, alpha: 1 } } }).png().toBuffer();
    const t = await call('POST', '/uploads', a.token, { kind: 'garment_cutout', mimeType: 'image/png' });
    expect((await call('PUT', t.body.url.slice(3), a.token, png, { 'content-type': 'image/png' })).status).toBe(200);
    const res = await Promise.all(Array.from({ length: 6 }, () => call('POST', '/me/wardrobe', a.token, { uploadId: t.body.upload.id, name: 'Chemise', category: 'tshirt', acceptedContentLicense: true })));
    expect(res.map((r) => r.status).sort()).toEqual([201, ...Array(5).fill(409)]);
  });
});

describe('heure du Drop', () => {
  it.each([[-3], [3]])('une horloge d\'API décalée de %i jours ne change ni le Drop ni ses relais', async (days) => {
    const before = (await call('GET', '/daily-drops/current')).body;
    vi.useFakeTimers({ toFake: ['Date'], now: Date.now() + days * 86_400_000 });
    const now = await call('GET', '/daily-drops/current');
    const relays = await call('GET', `/daily-drops/${before.id}/relays`);
    const byId = await call('GET', `/daily-drops/${before.id}`);
    vi.useRealTimers();
    expect([now.status, relays.status, byId.status]).toEqual([200, 200, 200]);
    expect(now.body).toMatchObject({ id: before.id, status: 'live' });
    expect(byId.body.status).toBe('live');
    expect(Math.abs(Date.parse(now.body.serverNow) - Date.now())).toBeLessThan(60_000);
  });
});

describe('index', () => {
  it('image_upload_id est indexé, et l\'index HNSW existe toujours', async () => {
    const rows = await db.$queryRaw<{ indexname: string }[]>`SELECT indexname::text FROM pg_indexes WHERE indexname IN ('garments_image_upload_id_idx', 'outfit_features_style_hnsw', 'garments_colors_gin') ORDER BY 1`;
    expect(rows.map((r) => r.indexname)).toEqual(['garments_colors_gin', 'garments_image_upload_id_idx', 'outfit_features_style_hnsw']);
  });
});
