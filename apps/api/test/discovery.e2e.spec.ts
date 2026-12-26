/** Sprint 5 : tenues en attente de relais, codes de lignée, jeu « Devine l'ancêtre ». Vraie base. */
import 'reflect-metadata';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { NestFastifyApplication } from '@nestjs/platform-fastify';
import { createRequire } from 'node:module';
import type { PrismaService as Db } from '../dist/prisma.service';
import type { Viewer } from '../dist/social/access';

process.env.RATE_LIMIT_FACTOR = '0';
let app: NestFastifyApplication;
let db: Db;
let awaiting: typeof import('../dist/outfits/awaiting-relay')['awaitingRelay'];
let G: any[] = [];
const run = Date.now().toString(36);
let n = 0;
/** Rangement : une lignée de test ne doit pas s'ajouter au jeu à chaque exécution. */
const after: (() => Promise<unknown>)[] = [];
type User = { id: string; token: string; handle: string };

async function call(method: string, url: string, token?: string, body?: unknown) {
  const res = await app.inject({ method: method as any, url: `/v1${url}`, payload: body as any, headers: token ? { authorization: `Bearer ${token}` } : {} });
  return { status: res.statusCode, body: res.body ? JSON.parse(res.body) : null };
}
const ok = (r: { status: number; body: any }, status = 201) => { expect(r.status, JSON.stringify(r.body)).toBe(status); return r.body; };
async function register(): Promise<User> {
  const handle = `d${++n}_${run}`;
  const r = ok(await call('POST', '/auth/register', undefined, { email: `${handle}@test.invalid`, handle, password: 'mot-de-passe-solide', birthDate: '2002-03-10', acceptedTermsVersion: '2026-12' }));
  return { id: r.me.user.id, token: r.tokens.accessToken, handle };
}
const many = async (k: number) => { const out: User[] = []; for (let i = 0; i < k; i++) out.push(await register()); return out; };
const fam = (f: string, i = 0) => (G.filter((g) => g.family === f)).at(i % 8)!.id as string;
const look = (i: number) => [fam('TOP', i), fam('BOTTOM', i), fam('FOOTWEAR', i)];
const items = (ids: string[]) => ids.map((garmentId, z) => ({ garmentId, transform: { x: 0.5, y: 0.5, scale: 1, rotation: 0, z } }));
/** `data` : réglages que l'app n'expose pas encore à la publication. */
const publish = async (u: User, i: number, data?: { visibility?: 'FOLLOWERS'; mutationPolicy?: 'CLOSED' }) => {
  const o = ok(await call('POST', '/outfits', u.token, { items: items(look(i)) }));
  if (data) await db.outfit.update({ where: { id: o.id }, data });
  return o;
};
/** Chaîne : la pièce `keep` passe d'un styliste au suivant. */
async function chain(users: User[], start: number) {
  const root = await publish(users[0], start);
  const keep = root.items.find((x: any) => x.garment.family === 'BOTTOM').garment.id;
  const out = [root];
  for (const [i, u] of users.slice(1).entries()) {
    const others = look(start + i + 1).filter((_, k) => k !== 1);
    out.push(ok(await call('POST', `/outfits/${out[i].id}/mutations`, u.token, { items: items([others[0], keep, others[1]]), inheritedGarmentId: keep })));
  }
  return out;
}
/** Publiée il y a `days` jours. La date est immuable en base : le déclencheur est suspendu pour cette seule écriture. */
const age = (id: string, days: number) => db.$transaction([
  db.$executeRaw`SET LOCAL session_replication_role = replica`,
  db.$executeRaw`UPDATE outfits SET published_at = now() - make_interval(days => ${days}::int) WHERE id = ${id}::uuid`,
]);
const viewer = (u?: User, blocked: User[] = []): Viewer => ({ id: u?.id, blocked: new Set(blocked.map((b) => b.id)), followees: new Set() });
const all = (v: Viewer, seen: { ids?: string[]; authorIds?: string[] } = {}) => awaiting(db, v, 5000, 0, { ids: [], authorIds: [], ...seen });

beforeAll(async () => {
  const load = createRequire(import.meta.url);
  const { createApp } = load('../dist/app.factory');
  app = await createApp(false);
  await app.init();
  await app.getHttpAdapter().getInstance().ready();
  db = app.get(load('../dist/prisma.service').PrismaService);
  awaiting = load('../dist/outfits/awaiting-relay').awaitingRelay;
  G = (await call('GET', '/catalog/garments?limit=200')).body.data;
});
afterAll(async () => { for (const f of after) await f(); await app?.close(); });

describe('En attente de relais', () => {
  it('ne propose que des tenues publiques, ouvertes, jamais mutées, de la veille au plus tôt', async () => {
    const [a, b, c, d, e, f, g, me] = await many(8);
    const [fresh, waiting, closed, reserved, old, mine, blocked] = await Promise.all([
      publish(a, 0), publish(b, 1), publish(c, 2, { mutationPolicy: 'CLOSED' }), publish(d, 3, { visibility: 'FOLLOWERS' }), publish(e, 4), publish(me, 5), publish(f, 6),
    ]);
    const [root, end] = await chain([g, a], 7);
    await Promise.all([waiting, closed, reserved, mine, blocked, root, end].map((o) => age(o.id, 2)));
    await age(old.id, 120);
    const ids = await all(viewer(me, [f]));
    expect(ids).toContain(waiting.id);
    expect(ids).toContain(end.id);
    for (const [name, o] of Object.entries({ fresh, closed, reserved, old, mine, blocked, root })) expect(ids, name).not.toContain(o.id);
    expect(await all(viewer(me), { authorIds: [b.id] })).not.toContain(waiting.id);
    expect(await all(viewer(me), { ids: [end.id] })).not.toContain(end.id);
    await db.user.update({ where: { id: b.id }, data: { status: 'SUSPENDED' } });
    expect(await all(viewer(me))).not.toContain(waiting.id);
  });

  it('au plus une carte sur dix dans « Pour toi », un auteur une seule fois, rien dans les autres fils', async () => {
    const authors = await many(12);
    for (const [i, u] of authors.entries()) await age((await publish(u, i)).id, 3 + i);
    const [me] = await many(1);
    const cards = (b: any) => b.data.filter((x: any) => x.reason === 'awaiting_relay');
    const first = ok(await call('GET', '/feed?limit=20', me.token), 200);
    expect(first.data).toHaveLength(22);
    expect(cards(first)).toHaveLength(2);
    expect(first.data.map((x: any) => x.position)).toEqual([...first.data.keys()]);
    expect([first.data[5].reason, first.data[16].reason]).toEqual(['awaiting_relay', 'awaiting_relay']);
    for (const { outfit } of cards(first)) {
      expect(outfit).toMatchObject({ visibility: 'public', counters: { children: 0 }, viewer: { canMutate: true } });
      expect(first.data.filter((x: any) => x.outfit.author.id === outfit.author.id)).toHaveLength(1);
    }
    expect(new Set(first.data.map((x: any) => x.outfit.id)).size).toBe(22);
    // La pagination normale n'est pas décalée, et la page suivante propose d'autres cartes.
    const second = ok(await call('GET', `/feed?limit=20&cursor=${first.page.nextCursor}`, me.token), 200);
    const plain = (b: any) => b.data.filter((x: any) => x.reason !== 'awaiting_relay').map((x: any) => x.outfit.id);
    expect(plain(second).filter((id: string) => plain(first).includes(id))).toEqual([]);
    expect(cards(second).map((x: any) => x.outfit.id)).not.toEqual(cards(first).map((x: any) => x.outfit.id));
    for (const url of ['/feed?limit=9', '/feed?limit=20&mode=following', '/feed?limit=20&mode=daily_drop']) expect(cards(ok(await call('GET', url, me.token), 200)), url).toEqual([]);
  });
});

describe('Codes de lignée', () => {
  it('ouvre la lignée avec ou sans préfixe, et ne révèle ni code inconnu ni lignée fermée', async () => {
    const [a, b, stranger] = await many(3);
    const [root] = await chain([a, b], 1);
    const code = (await db.lineage.findUniqueOrThrow({ where: { rootOutfitId: root.id } })).code;
    const short = code.slice(3);
    for (const typed of [code, code.toLowerCase(), short, `mt ${short}`, `MT${short}`, short.replace(/0/g, 'O').replace(/1/g, 'l')]) {
      expect(ok(await call('GET', `/lineages/${encodeURIComponent(typed)}`), 200), typed).toMatchObject({ lineageCode: code, rootOutfitId: root.id, outfitId: root.id, stats: { maxGeneration: 1, descendants: 1 } });
    }
    const unknown = await call('GET', '/lineages/MT-ZZZZZZZZ');
    expect(unknown.status).toBe(404);
    for (const bad of ['MT-', 'x', 'MT-UUUU', '%00', 'MT-7K2Q7K2Q7']) expect((await call('GET', `/lineages/${bad}`)).status, bad).toBe(404);
    // Racine masquée : la première tenue encore visible. Plus rien de visible : même réponse qu'un code inconnu.
    const closed = await publish(stranger, 3, { visibility: 'FOLLOWERS' });
    const secret = (await db.lineage.findUniqueOrThrow({ where: { rootOutfitId: closed.id } })).code;
    expect((await call('GET', `/lineages/${secret}`)).body).toEqual({ ...unknown.body, instance: `/v1/lineages/${secret}` });
    expect((await call('GET', `/lineages/${secret}`, stranger.token)).status).toBe(200);
    await call('PUT', `/users/${a.id}/block`, stranger.token);
    expect(ok(await call('GET', `/lineages/${code}`, stranger.token), 200).outfitId).not.toBe(root.id);
  });

  it('la page d\'une pièce donne le code et dit si l\'affiche est possible', async () => {
    const [a, b] = await many(2);
    const [root, end] = await chain([a, b], 2);
    const piece = end.items.find((x: any) => x.isInherited).originItemId;
    expect(ok(await call('GET', `/pieces/${piece}`), 200)).toMatchObject({ lineageCode: root.lineageCode, exportable: true });
  });
});

describe('Devine l\'ancêtre', () => {
  it('une tenue lointaine, quatre racines visibles, une seule bonne, aucun indice caché', async () => {
    const [me, ...users] = await many(6);
    const deep = await chain(users, 0);
    // Même famille (réelle ou démonstration) que celle que le jeu utilise en ce moment.
    const demo = ok(await call('GET', '/ancestor-quiz'), 200).isDemo as boolean;
    await db.$executeRaw`UPDATE lineages SET is_demo = ${demo} WHERE root_outfit_id = ${deep[0].id}::uuid`;
    await db.$executeRaw`UPDATE outfits SET is_demo = ${demo} WHERE root_id = ${deep[0].id}::uuid`;
    after.push(() => db.outfit.updateMany({ where: { rootId: deep[0].id }, data: { isDemo: false } }));
    after.push(() => db.outfit.update({ where: { id: deep[0].id }, data: { visibility: 'FOLLOWERS' } }));
    const seen: string[] = [];
    let mine: any;
    for (let i = 0; i < 50; i++) {
      const r = await call('GET', `/ancestor-quiz?exclude=${seen.join(',')}`, me.token);
      if (r.status === 404) break;
      const q = ok(r, 200);
      expect(q.outfit.generation).toBeGreaterThanOrEqual(4);
      expect(q.options).toHaveLength(4);
      expect(new Set(q.options.map((o: any) => o.id)).size).toBe(4);
      expect(q.isDemo).toBe(demo);
      expect(seen).not.toContain(q.outfit.id);
      const text = JSON.stringify(q);
      expect(text).not.toMatch(/MT-[0-9A-Z]{4}|rootId|lineageCode/);
      for (const o of [q.outfit, ...q.options]) {
        expect(o).toMatchObject({ status: 'published', visibility: 'public', parentId: null, childrenCount: 0, descendantsCount: 0 });
        expect(o.pieces.every((p: any) => p.originItemId === null)).toBe(true);
      }
      const { rootId } = await db.outfit.findUniqueOrThrow({ where: { id: q.outfit.id }, select: { rootId: true } });
      const kept = q.outfit.pieces.find((p: any) => p.isInherited)?.garment.id;
      for (const o of q.options) {
        expect(o.generation).toBe(0);
        if (o.id !== rootId) expect(o.pieces.some((p: any) => p.garment.id === kept), 'fausse piste avec la pièce héritée').toBe(false);
        const a = ok(await call('POST', '/ancestor-quiz/answers', me.token, { outfitId: q.outfit.id, rootOutfitId: o.id }), 200);
        expect(a).toMatchObject({ correct: o.id === rootId, rootOutfitId: rootId });
        expect(a.lineageCode).toMatch(/^MT-/);
      }
      expect(q.options.filter((o: any) => o.id === rootId)).toHaveLength(1);
      if (q.outfit.id === deep[4].id) mine = q;
      seen.push(q.outfit.id);
      if (mine) break;
    }
    expect(mine, 'la chaîne créée finit par sortir').toBeTruthy();
    // Origine bloquée : la tenue ne sert plus de question.
    await call('PUT', `/users/${users[0].id}/block`, me.token);
    for (let i = 0; i < 15; i++) {
      const r = await call('GET', '/ancestor-quiz', me.token);
      if (r.status === 200) expect([r.body.outfit.id, ...r.body.options.map((o: any) => o.id)]).not.toContain(deep[4].id);
    }
    expect((await call('POST', '/ancestor-quiz/answers', undefined, { outfitId: 'x' })).status).toBe(400);
    expect((await call('GET', '/ancestor-quiz?exclude=zzz')).status).toBe(400);
  });
});
