import 'reflect-metadata';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { NestFastifyApplication } from '@nestjs/platform-fastify';
import { createApp } from '../dist/app.factory';

let app: NestFastifyApplication;
let catalog: any[];
const run = Date.now().toString(36);

async function call(method: 'GET' | 'POST' | 'PATCH' | 'PUT', path: string, token?: string, payload?: object) {
  const res = await app.inject({
    method, url: '/v1' + path, payload, headers: token ? { authorization: 'Bearer ' + token } : {},
  });
  return { status: res.statusCode, body: res.body ? JSON.parse(res.body) : null };
}

async function register(name: string) {
  const res = await call('POST', '/auth/register', undefined, {
    email: `${name}.${run}@test.invalid`, handle: `${name}_${run}`, password: 'mot-de-passe-solide',
    birthDate: '2002-03-10', acceptedTermsVersion: '2026-12',
  });
  expect(res.status).toBe(201);
  return { token: res.body.tokens.accessToken, id: res.body.me.user.id };
}

function mutation(parent: any, keep: any) {
  const other = (family: string) => catalog.find(g => g.family === family && !parent.items.some((i: any) => i.garment.id === g.id));
  const items = ['TOP', 'BOTTOM', 'FOOTWEAR'].map(f => ({ garmentId: (keep.family === f ? keep : other(f)).id }));
  return { items, inheritedGarmentId: keep.id };
}

beforeAll(async () => {
  app = await createApp(false);
  await app.init();
  await app.getHttpAdapter().getInstance().ready();
  catalog = (await call('GET', '/catalog/garments?limit=200')).body.data;
});
afterAll(async () => { await app?.close(); });

describe('Daily Drop et progression', () => {
  it('partage la racine, impose la pièce et inscrit une seule fois même avec deux requêtes simultanées', async () => {
    const [a, b] = await Promise.all([call('GET', '/daily-drops/current'), call('GET', '/daily-drops/current')]);
    expect(a.status).toBe(200);
    const d = a.body;
    expect(b.body.id).toBe(d.id);
    expect(d.rootOutfit.author.isOfficial).toBe(true);
    expect(d.rootOutfit.generation).toBe(0);
    expect(Date.parse(d.startsAt)).toBeLessThanOrEqual(Date.parse(d.serverNow));
    expect(Date.parse(d.endsAt)).toBeGreaterThan(Date.parse(d.serverNow));
    const alice = await register('dropalice');
    const url = `/outfits/${d.rootOutfit.id}/mutations`;
    const wrong = d.rootOutfit.items.find((i: any) => i.garment.id !== d.imposedGarment.id).garment;
    expect((await call('POST', url, alice.token, mutation(d.rootOutfit, wrong))).body.code).toBe('DAILY_DROP_GARMENT_REQUIRED');
    const payload = { ...mutation(d.rootOutfit, d.imposedGarment), dailyDropId: d.id };
    expect((await call('POST', url, alice.token, { ...payload, dailyDropId: crypto.randomUUID() })).body.code).toBe('DAILY_DROP_CLOSED');
    expect((await call('GET', '/me/progress', alice.token)).body.xp).toBe(0);
    const attempts = await Promise.all([call('POST', url, alice.token, payload), call('POST', url, alice.token, payload)]);
    expect(attempts.map(r => r.status).sort()).toEqual([201, 409]);
    expect(attempts.find(r => r.status === 409)?.body.code).toBe('DAILY_DROP_ALREADY_ENTERED');
    const g1 = attempts.find(r => r.status === 201)!.body;
    expect((await call('GET', '/daily-drops/' + d.id, alice.token)).body.myParticipationOutfitId).toBe(g1.id);
    expect((await call('GET', '/daily-drops/current')).body.myParticipationOutfitId).toBeNull();
    const progress = (await call('GET', '/me/progress', alice.token)).body;
    expect(progress).toMatchObject({ xp: 220, xpToday: 220, xpDailyCap: 400, level: 3, missions: [{ status: 'completed' }] });
    expect(progress.badges).toHaveLength(3);

    // D-015 : G2 est éligible sans paramètre client. Une tenue privée reste invisible dans le fil public.
    const bob = await register('dropbob');
    await call('PATCH', '/me/profile', bob.token, { isPrivate: true });
    const child = await call('POST', `/outfits/${g1.id}/mutations`, bob.token, mutation(g1, d.imposedGarment));
    expect(child.status).toBe(201);
    expect((await call('GET', '/daily-drops/current', bob.token)).body.myParticipationOutfitId).toBe(child.body.id);
    const feed = async (token?: string) => (await call('GET', '/feed?mode=daily_drop&limit=50', token)).body.data.map((f: any) => f.outfit.id);
    expect(await feed()).toContain(g1.id);
    expect(await feed()).not.toContain(child.body.id);
    expect(await feed(bob.token)).toContain(child.body.id);
    await call('PUT', `/users/${alice.id}/block`, bob.token);
    expect(await feed(bob.token)).not.toContain(g1.id);
  });

  it('réserve la progression au compte et plafonne les crédits sur les créations réellement nouvelles', async () => {
    expect((await call('GET', '/me/progress')).status).toBe(401);
    const { token } = await register('dropcap');
    const read = async () => (await call('GET', '/me/progress', token)).body;
    expect(await read()).toMatchObject({ xp: 0, level: 1, xpForNextLevel: 60, missions: [{ status: 'active' }], badges: [] });
    const garment = (family: string, n = 0) => ({ garmentId: catalog.filter(g => g.family === family)[n].id });
    const look = (i: number) => [garment('TOP', i), garment('BOTTOM'), garment('FOOTWEAR')];
    for (let i = 0; i < 4; i++) {
      expect((await call('POST', '/outfits', token, { items: look(i), xp: 9999 })).status).toBe(201);
      if (i === 0) {
        expect((await call('POST', '/outfits', token, { items: look(i).reverse() })).status).toBe(201);
        expect((await read()).xp).toBe(160);
      }
    }
    expect(await read()).toMatchObject({ xp: 200, xpToday: 200, missions: [{ progress: 1 }], badges: [{ slug: 'premier-look' }] });
    expect((await call('GET', '/daily-drops')).body.page).toBeDefined();
    expect((await call('GET', '/daily-drops/not-a-uuid')).status).toBe(404);
  });
});
