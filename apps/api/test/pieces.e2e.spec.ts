/** Sprint 4 (D-049, D-050) : nouvelles d'une pièce, vie d'une pièce, Drop en relais. Vraie base, aucun mock. */
import 'reflect-metadata';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { NestFastifyApplication } from '@nestjs/platform-fastify';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import sharp from 'sharp';
import type { PrismaService as Db } from '../dist/prisma.service';

const uploads = mkdtempSync(join(tmpdir(), 'mutation-uploads-'));
process.env.UPLOAD_DIR = uploads;
process.env.RATE_LIMIT_FACTOR = '0';

let app: NestFastifyApplication;
let db: Db;
let G: any[] = [];
const run = Date.now().toString(36);
let n = 0;
type User = { id: string; token: string; handle: string };

async function call(method: string, url: string, token?: string, body?: unknown, headers: Record<string, string> = {}) {
  const res = await app.inject({ method: method as any, url: `/v1${url}`, payload: body as any, headers: { ...(token ? { authorization: `Bearer ${token}` } : {}), ...headers } });
  return { status: res.statusCode, body: res.body ? JSON.parse(res.body) : null };
}
async function register(): Promise<User> {
  const handle = `p${++n}_${run}`;
  const r = await call('POST', '/auth/register', undefined, { email: `${handle}@test.invalid`, handle, password: 'mot-de-passe-solide', birthDate: '2002-03-10', acceptedTermsVersion: '2026-12' });
  expect(r.status).toBe(201);
  return { id: r.body.me.user.id, token: r.body.tokens.accessToken, handle };
}
const crew = (k: number) => Promise.all(Array.from({ length: k }, register));
const other = (family: string, not: string[]) => G.find((g) => g.family === family && !not.includes(g.id)).id as string;
const items = (ids: string[]) => ids.map((garmentId, z) => ({ garmentId, transform: { x: 0.5, y: 0.5, scale: 1, rotation: 0, z } }));
const root = async (u: User, ids?: string[]) => {
  const r = await call('POST', '/outfits', u.token, { items: items(ids ?? [other('TOP', []), other('BOTTOM', []), other('FOOTWEAR', [])]) });
  expect(r.status).toBe(201);
  return r.body;
};
/** Mute `parent` en gardant `keep` (le bas par défaut) ; tout le reste change. */
function tryMutate(u: User, parent: any, keep?: string, extra = {}) {
  const used = parent.items.map((i: any) => i.garment.id);
  const kept = keep ? parent.items.find((i: any) => i.garment.id === keep).garment : parent.items.find((i: any) => i.garment.family === 'BOTTOM').garment;
  const ids = ['TOP', 'BOTTOM', 'FOOTWEAR'].map((f) => (kept.family === f ? kept.id : other(f, used)));
  return call('POST', `/outfits/${parent.id}/mutations`, u.token, { items: items(ids), inheritedGarmentId: kept.id, ...extra });
}
async function mutate(u: User, parent: any, keep?: string) {
  const r = await tryMutate(u, parent, keep);
  expect(r.status, JSON.stringify(r.body)).toBe(201);
  return r.body;
}
const pieceOf = (outfit: any, family = 'BOTTOM') => outfit.items.find((i: any) => i.garment.family === family).originItemId as string;
const alerts = async (u: User, type = 'piece_survival') => (await call('GET', '/notifications', u.token)).body.data.filter((x: any) => x.type === type);
const unread = async (u: User) => (await call('GET', '/notifications/unread-count', u.token)).body.count as number;
const life = async (id: string, u?: User, q = '') => (await call('GET', `/pieces/${id}${q}`, u?.token));
async function chain(users: User[]) {
  const out = [await root(users[0])];
  for (const u of users.slice(1)) out.push(await mutate(u, out[out.length - 1]));
  return out;
}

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

describe('nouvelles de ta pièce', () => {
  it('chaîne G0 → G5 à 6 comptes : une seule ligne à jour, sans doublon avec « a muté ta tenue »', async () => {
    const users = await crew(6);
    const looks = await chain(users);
    const news = await alerts(users[0]);
    expect(news).toHaveLength(1);
    expect(news[0]).toMatchObject({
      read: false, groupCount: 4, actors: [{ handle: users[5].handle }],
      data: { originItemId: pieceOf(looks[0]), generation: 5, record: true, garmentName: looks[0].items.find((i: any) => i.garment.family === 'BOTTOM').garment.name, lineageOutfitId: looks[5].id },
      deepLink: `mutation://pieces/${pieceOf(looks[0])}?through=${looks[5].id}`,
    });
    expect(news[0].thumbnail.variants.thumb).toContain('/static/garments/');
    expect(JSON.stringify(news[0])).not.toMatch(/steps|actorIds/);
    expect((await alerts(users[0], 'outfit_mutated')).map((x: any) => x.data.lineageOutfitId)).toEqual([looks[1].id]);
    expect(await unread(users[0])).toBe(2);
    // Les auteurs intermédiaires n'ont pas introduit la pièce : seulement l'alerte de leur propre tenue.
    for (const u of users.slice(1)) expect(await alerts(u)).toEqual([]);
    // Lue, la ligne reste ; la suite en ouvre une nouvelle. Une branche plus courte n'est pas annoncée comme un record.
    await call('POST', '/notifications/read', users[0].token, {});
    const late = await register();
    const fork = await mutate(late, looks[1]);
    const after = await alerts(users[0]);
    expect(after.map((x: any) => [x.read, x.data.generation, x.data.record])).toEqual([[false, 2, false], [true, 5, true]]);
    expect(after[0].data.lineageOutfitId).toBe(fork.id);
  });

  it('ni l’introducteur lui-même, ni une autre pièce de sa tenue abandonnée en route ne déclenchent d’alerte', async () => {
    const [a, b, c] = await crew(3);
    const g0 = await root(a);
    const g1 = await mutate(b, g0);
    await mutate(a, g1); // il reprend sa propre pièce
    await mutate(c, g1, g1.items.find((i: any) => i.garment.family === 'TOP').garment.id); // pièce introduite par b
    expect(await alerts(a)).toEqual([]);
    expect(await alerts(b)).toEqual([]); // b est l'auteur du parent : déjà prévenu
  });

  it('mutations simultanées : une seule ligne, tout le monde compté', async () => {
    const users = await crew(8);
    const [g0, g1] = await chain(users.slice(0, 2));
    expect((await Promise.all(users.slice(2).map((u) => tryMutate(u, g1)))).map((r) => r.status)).toEqual(Array(6).fill(201));
    const news = await alerts(users[0]);
    expect(news).toHaveLength(1);
    expect(news[0].groupCount).toBe(6);
    expect(news[0].data.originItemId).toBe(pieceOf(g0));
  });

  it('aucune alerte entre comptes bloqués, avant ou après coup ; pseudo masqué pour un compte privé', async () => {
    const [a, b, blocked, priv, d] = await crew(5);
    const [, g1] = await chain([a, b]);
    await call('PUT', `/users/${blocked.id}/block`, a.token);
    const hidden = await mutate(blocked, g1);
    expect(await alerts(a)).toEqual([]);
    expect(await unread(a)).toBe(1);
    await call('PATCH', '/me/profile', priv.token, { isPrivate: true });
    const secret = await mutate(priv, g1);
    const [news] = await alerts(a);
    expect(news.actors).toEqual([]);
    expect(news.data).toMatchObject({ generation: 2, lineageOutfitId: secret.id });
    expect(JSON.stringify(news)).not.toContain(priv.handle);
    // d reprend la pièce puis est bloqué : la ligne revient au dernier porteur encore montrable.
    await mutate(d, hidden);
    expect((await alerts(a))[0]).toMatchObject({ groupCount: 2, data: { generation: 3 }, actors: [{ handle: d.handle }] });
    await call('PUT', `/users/${d.id}/block`, a.token);
    expect((await alerts(a))[0]).toMatchObject({ groupCount: 1, data: { generation: 2 }, actors: [] });
    await call('PUT', `/users/${priv.id}/block`, a.token);
    expect(await alerts(a)).toEqual([]);
    expect(await unread(a)).toBe(1); // « a muté ta tenue »
  });

  it('suppression d’un porteur : la ligne recule puis disparaît ; l’introducteur qui supprime sa tenue n’est plus alerté', async () => {
    const users = await crew(5);
    const looks = await chain(users.slice(0, 4));
    await call('DELETE', `/outfits/${looks[3].id}`, users[3].token);
    expect((await alerts(users[0]))[0]).toMatchObject({ groupCount: 1, data: { generation: 2, lineageOutfitId: looks[2].id } });
    await call('DELETE', `/outfits/${looks[2].id}`, users[2].token);
    expect(await alerts(users[0])).toEqual([]);
    await mutate(users[4], looks[1]);
    expect(await alerts(users[0])).toHaveLength(1);
    expect((await call('DELETE', `/outfits/${looks[0].id}`, users[0].token)).status).toBe(204);
    expect(await alerts(users[0])).toEqual([]);
    await mutate(users[3], looks[1]);
    expect(await alerts(users[0])).toEqual([]);
  });

  it('réglage : coupe ces alertes sans toucher aux autres, refuse ce qui n’est pas appliqué', async () => {
    const [a, b, c, d] = await crew(4);
    expect((await call('GET', '/me/settings')).status).toBe(401);
    expect((await call('GET', '/me/settings', a.token)).body).toEqual({
      locale: 'fr', notifications: { outfitMutated: true, pieceSurvival: true, newFollower: true, likes: true }, privacy: { privateAccount: false },
    });
    expect((await call('PATCH', '/me/settings', a.token, { notifications: { pieceSurvival: false } })).body.notifications).toMatchObject({ pieceSurvival: false, outfitMutated: true });
    const [, , g2] = await chain([a, b, c]);
    expect(await alerts(a)).toEqual([]);
    expect(await alerts(a, 'outfit_mutated')).toHaveLength(1);
    await call('PATCH', '/me/settings', a.token, { notifications: { pieceSurvival: true } });
    await mutate(d, g2);
    expect(await alerts(a)).toHaveLength(1);
    for (const [body, field] of [
      [{ notifications: { pieceSurvival: 'non' } }, 'notifications.pieceSurvival'], [{ notifications: { push: true } }, 'notifications.push'],
      [{ notifications: { toString: true } }, 'notifications.toString'], [{ privacy: { showCity: true } }, 'privacy'],
    ] as const) {
      const r = await call('PATCH', '/me/settings', a.token, body);
      expect([r.status, r.body.errors[0].field]).toEqual([400, field]);
    }
  });
});

describe('la vie d’une pièce', () => {
  it('26 générations : entière et dans l’ordre, en une page ou par pages', async () => {
    const users = await crew(6);
    const looks = await chain(Array.from({ length: 26 }, (_, i) => users[i % 6]));
    const id = pieceOf(looks[0]);
    expect(looks.every((o) => pieceOf(o) === id)).toBe(true);
    const all = (await life(id)).body;
    expect(all.steps.nodes.map((s: any) => s.id)).toEqual(looks.map((o) => o.id));
    expect(all).toMatchObject({
      id, stats: { generations: 26, stylists: 6, wearers: 26, branches: 1 }, introducedBy: { generation: 0, author: { handle: users[0].handle } },
      end: { outfitId: looks[25].id, generation: 25, canRelay: false, reason: 'not_authenticated' }, steps: { page: { hasMore: false, nextCursor: null } },
    });
    expect(all.steps.nodes.every((s: any) => s.pieces.some((p: any) => p.originItemId === id))).toBe(true);
    const seen: string[] = [];
    let cursor = '';
    do {
      const p = (await life(id, undefined, `?limit=10${cursor && `&cursor=${cursor}`}`)).body;
      seen.push(...p.steps.nodes.map((s: any) => s.id));
      cursor = p.steps.page.nextCursor ?? '';
    } while (cursor);
    expect(seen).toEqual(looks.map((o) => o.id));
    // Le même vêtement choisi par quelqu'un d'autre est une autre pièce.
    const twin = await root(users[1]);
    expect((await life(pieceOf(twin))).body.stats).toEqual({ generations: 1, stylists: 1, wearers: 1, branches: 1 });
  }, 60_000);

  it('bifurcations : la plus longue par défaut, choix d’une branche, héritiers paginés', async () => {
    const users = await crew(7);
    const [g0, g1, g2, g3] = await chain(users.slice(0, 4));
    const id = pieceOf(g0);
    const [x, y] = [await mutate(users[4], g1), await mutate(users[5], g1)];
    await mutate(users[6], g1, g1.items.find((i: any) => i.garment.family === 'TOP').garment.id); // garde une autre pièce : pas un héritier
    const main = (await life(id)).body;
    expect(main.steps.nodes.map((s: any) => [s.id, s.heirsCount])).toEqual([[g0.id, 1], [g1.id, 3], [g2.id, 1], [g3.id, 0]]);
    expect(main.stats).toEqual({ generations: 4, stylists: 6, wearers: 6, branches: 3 });
    const branch = (await life(id, users[0], `?through=${y.id}`)).body;
    expect(branch.steps.nodes.map((s: any) => s.id)).toEqual([g0.id, g1.id, y.id]);
    expect(branch.end).toMatchObject({ outfitId: y.id, author: { handle: users[5].handle }, canRelay: true, reason: null });
    expect((await life(id, undefined, `?through=${g2.id}`)).body.end.outfitId).toBe(g3.id);
    const p1 = (await call('GET', `/pieces/${id}/heirs/${g1.id}?limit=2`)).body;
    const p2 = (await call('GET', `/pieces/${id}/heirs/${g1.id}?limit=2&cursor=${p1.page.nextCursor}`)).body;
    expect(p1.data[0]).toMatchObject({ outfitId: g2.id, reachesGeneration: 3 });
    expect([...p1.data, ...p2.data].map((h: any) => h.outfitId).sort()).toEqual([g2.id, x.id, y.id].sort());
    expect(p2.page).toEqual({ hasMore: false, nextCursor: null });
  });

  it('porteurs privé, bloqué et supprimé : leur place reste, sans pseudo ni contenu', async () => {
    const users = await crew(6);
    const [viewer, , priv, gone, blocked] = users;
    const looks = await chain(users);
    await call('PATCH', '/me/profile', priv.token, { isPrivate: true });
    await call('DELETE', `/outfits/${looks[3].id}`, gone.token);
    await call('PUT', `/users/${blocked.id}/block`, viewer.token);
    const { body } = await life(pieceOf(looks[0]), viewer);
    expect(body.steps.nodes.map((s: any) => [s.generation, s.status])).toEqual([[0, 'published'], [1, 'published'], [2, 'locked'], [3, 'ghost'], [4, 'locked'], [5, 'published']]);
    for (const s of body.steps.nodes.slice(2, 5)) expect(s).toMatchObject({ author: null, pieces: [], exportable: false });
    for (const u of [priv, gone, blocked]) expect(JSON.stringify(body)).not.toContain(u.handle);
    const heirs = (await call('GET', `/pieces/${pieceOf(looks[0])}/heirs/${looks[1].id}`, viewer.token)).body.data;
    expect(heirs).toEqual([{ outfitId: looks[2].id, generation: 2, author: null, reachesGeneration: 5 }]);
  });

  it('bout de branche masqué ou fermé : la reprise est refusée avec sa raison', async () => {
    const [a, b, c] = await crew(3);
    const g0 = await root(a);
    const g1 = await mutate(b, g0);
    await call('PATCH', '/me/profile', b.token, { isPrivate: true });
    expect((await life(pieceOf(g0), a)).body.end).toMatchObject({ outfitId: g1.id, author: null, canRelay: false, reason: 'private' });
    await call('PATCH', '/me/profile', b.token, { isPrivate: false });
    await mutate(c, g1, g1.items.find((i: any) => i.garment.family === 'TOP').garment.id);
    expect((await life(pieceOf(g0), c)).body.end).toMatchObject({ canRelay: false, reason: 'own_limit_reached' });
  });

  it('pièce importée : visible par ceux qui voient une tenue qui la porte, introuvable pour les autres', async () => {
    const [owner, follower, stranger] = await crew(3);
    await call('PATCH', '/me/profile', owner.token, { isPrivate: true });
    await call('PUT', `/users/${owner.id}/follow`, follower.token);
    await call('POST', `/me/follow-requests/${follower.id}/accept`, owner.token);
    const png = await sharp({ create: { width: 60, height: 80, channels: 4, background: { r: 30, g: 60, b: 160, alpha: 1 } } }).png().toBuffer();
    const t = await call('POST', '/uploads', owner.token, { kind: 'garment_cutout', mimeType: 'image/png' });
    expect((await call('PUT', t.body.url.slice(3), owner.token, png, { 'content-type': 'image/png' })).status).toBe(200);
    const g = await call('POST', '/me/wardrobe', owner.token, { uploadId: t.body.upload.id, name: 'Chemise de mamie', category: 'tshirt', acceptedContentLicense: true });
    const look = await root(owner, [g.body.id, other('BOTTOM', []), other('FOOTWEAR', [])]);
    const id = pieceOf(look, 'TOP');
    for (const u of [undefined, stranger]) {
      const r = await life(id, u);
      expect([r.status, r.body.code]).toEqual([404, 'PIECE_NOT_FOUND']);
      expect(JSON.stringify(r.body)).not.toContain('mamie');
      expect((await call('GET', `/pieces/${id}/heirs/${look.id}`, u?.token)).status).toBe(404);
    }
    // Un abonné la voit mais ne peut pas la transmettre (D-041) ; son propriétaire, si.
    expect((await life(id, follower)).body).toMatchObject({ garment: { name: 'Chemise de mamie' }, end: { canRelay: false, reason: 'private' } });
    expect((await life(id, owner)).body.end).toMatchObject({ canRelay: true, reason: null });
    expect(JSON.stringify((await life(id, follower)).body)).not.toMatch(/wardrobe|ownerId/);
  });

  it('entrées invalides : 404 ou 400, jamais 500', async () => {
    const look = await root(await register());
    const id = pieceOf(look);
    const elsewhere = await root(await register());
    const g1 = await mutate(await register(), look);
    const status = async (url: string) => (await call('GET', url)).status;
    expect(await status('/pieces/pas-un-uuid')).toBe(404);
    expect(await status(`/pieces/${crypto.randomUUID()}`)).toBe(404);
    expect(await status(`/pieces/${g1.items.find((i: any) => i.isInherited).id}`)).toBe(404); // une transmission n'est pas une origine
    expect(await status(`/pieces/${id}?through=${elsewhere.id}`)).toBe(404);
    expect(await status(`/pieces/${id}?through=x`)).toBe(404);
    expect(await status(`/pieces/${id}?cursor=x`)).toBe(400);
    expect(await status(`/pieces/${id}?cursor=${Buffer.from(`0|${elsewhere.id}`).toString('base64url')}`)).toBe(400);
    expect(await status(`/pieces/${id}/heirs/${elsewhere.id}`)).toBe(404);
  });
});

describe('le Drop en relais', () => {
  /** Drop ouvert réservé à ce test, à une date passée : celui du jour n'est pas touché. */
  async function openDrop() {
    const editor = await register();
    const look = await root(editor);
    const imposed = look.items.find((i: any) => i.garment.family === 'BOTTOM');
    const c = await db.challenge.create({ data: {
      market: 'FR', timezone: 'Europe/Paris', dropDate: new Date(Date.UTC(1990, 0, 1 + Math.floor(Math.random() * 9000))), title: 'Drop de test',
      startsAt: new Date(Date.now() - 60_000), endsAt: new Date(Date.now() + 3600_000), status: 'LIVE', rootOutfitId: look.id, imposedItemId: imposed.id,
    } });
    const get = async (u?: User) => (await call('GET', `/daily-drops/${c.id}`, u?.token)).body;
    return { id: c.id, look, imposed, get, close: () => db.challenge.update({ where: { id: c.id }, data: { status: 'CLOSED', endsAt: new Date() } }) };
  }
  const relays = async (id: string, u?: User) => (await call('GET', `/daily-drops/${id}/relays`, u?.token));

  it('propose trois bouts de chaîne reprenables, jamais les siens ni une tenue inaccessible', async () => {
    const d = await openDrop();
    const users = await crew(8);
    expect((await relays(d.id)).body).toEqual({ data: [] });
    expect(await d.get()).toMatchObject({ chain: { generations: 1, maxGeneration: 0, stylists: 0, endOutfitId: d.look.id }, recap: null, imposedPieceId: d.imposed.id });
    const a1 = await mutate(users[0], d.look);
    const a2 = await mutate(users[1], a1);
    const a3 = await mutate(users[2], a2); // la plus longue
    const waiting = await mutate(users[3], d.look); // attend depuis le plus longtemps
    const b1 = await mutate(users[4], d.look);
    const b2 = await mutate(users[5], b1);
    const secret = await mutate(users[6], d.look);
    await call('PATCH', '/me/profile', users[6].token, { isPrivate: true });
    const found = (await relays(d.id, users[7])).body.data;
    expect(found.map((r: any) => [r.outfit.id, r.reason])).toEqual([[a3.id, 'longest'], [waiting.id, 'waiting'], [b2.id, 'longest']]);
    expect(found.every((r: any) => r.outfit.viewer.canMutate)).toBe(true);
    const own = (await relays(d.id, users[2])).body.data.map((r: any) => r.outfit.id);
    expect(own).not.toContain(a3.id);
    expect(own).not.toContain(secret.id);
    expect(await d.get(users[1])).toMatchObject({ chain: { generations: 4, maxGeneration: 3, stylists: 7, endOutfitId: a3.id }, myParticipationOutfitId: a2.id, myParticipationGeneration: 2 });
    expect((await relays('x')).status).toBe(404);
  });

  it('deux relais simultanés sur le même bout sont acceptés tous les deux', async () => {
    const d = await openDrop();
    const [a, b, c] = await crew(3);
    const g1 = await mutate(a, d.look);
    const res = await Promise.all([b, c].map((u) => tryMutate(u, g1, d.imposed.garment.id, { dailyDropId: d.id })));
    expect(res.map((r) => [r.status, r.body.generation])).toEqual([[201, 2], [201, 2]]);
    for (const [u, r] of [[b, res[0]], [c, res[1]]] as const) expect((await d.get(u)).myParticipationOutfitId).toBe(r.body.id);
  });

  it('récapitulatif : nul en cours, puis identique à chaque relecture et au calcul SQL, même si l’arbre continue', async () => {
    const d = await openDrop();
    const users = await crew(6);
    const looks = [d.look];
    for (const u of users.slice(0, 4)) looks.push(await mutate(u, looks[looks.length - 1]));
    await mutate(users[4], d.look);
    expect((await d.get()).recap).toBeNull();
    await d.close();
    const first = await d.get();
    expect(first).toMatchObject({ status: 'closed', recap: { generations: 5, maxGeneration: 4, stylists: 5, endOutfitId: looks[4].id } });
    await mutate(users[5], looks[4]); // hors délai : l'arbre grandit, pas le résultat
    await call('PATCH', '/me/profile', users[1].token, { isPrivate: true });
    for (const u of [undefined, users[0], users[5]]) expect((await d.get(u)).recap).toEqual(first.recap);
    const [sql] = await db.$queryRaw<any[]>`
      WITH RECURSIVE life AS (
        SELECT i.id, i.outfit_id, 1 AS n FROM outfit_items i JOIN challenges c ON c.imposed_item_id = i.id WHERE c.id = ${d.id}::uuid
        UNION ALL SELECT i.id, i.outfit_id, l.n + 1 FROM outfit_items i JOIN life l ON i.inherited_from_item_id = l.id)
      SELECT max(l.n)::int AS generations, (SELECT count(*)::int FROM challenge_entries WHERE challenge_id = ${d.id}::uuid) AS stylists
        FROM life l JOIN challenge_entries e ON e.outfit_id = l.outfit_id`;
    expect(sql).toEqual({ generations: first.recap.generations, stylists: first.recap.stylists });
    const archived = (await call('GET', '/daily-drops?limit=50')).body.data.find((x: any) => x.id === d.id);
    if (archived) expect(archived.recap).toEqual(first.recap);
    expect((await relays(d.id)).body.code).toBe('DAILY_DROP_CLOSED');
    // Le replay de la chaîne : la vie de la pièce imposée, arrêtée au bout récompensé.
    const replay = (await life(d.imposed.id, undefined, `?through=${first.recap.endOutfitId}`)).body.steps.nodes.slice(0, first.recap.generations);
    expect(replay.map((s: any) => s.id)).toEqual(looks.map((o) => o.id));
  });
});
