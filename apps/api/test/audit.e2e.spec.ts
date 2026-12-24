/** Régressions de l'audit du 24/12 : concurrence, confidentialité, suppression, limites, entrées invalides. */
import 'reflect-metadata';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import type { NestFastifyApplication } from '@nestjs/platform-fastify';
import { JwtService } from '@nestjs/jwt';
import { existsSync, mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import sharp from 'sharp';
import type { PrismaService as Db } from '../dist/prisma.service';

const uploads = mkdtempSync(join(tmpdir(), 'mutation-uploads-'));
process.env.UPLOAD_DIR = uploads; // lu au chargement de dist/
process.env.RATE_LIMIT_FACTOR = '0';
let createApp: typeof import('../dist/app.factory').createApp;

let app: NestFastifyApplication;
let db: Db;
let G: any[] = [];
let png: Buffer;
const run = Date.now().toString(36);
let n = 0;

type User = { id: string; token: string; handle: string; email: string };
async function call(method: string, url: string, token?: string, body?: unknown, headers: Record<string, string> = {}, target = app) {
  const res = await target.inject({ method: method as any, url: `/v1${url}`, payload: body as any, headers: { ...(token ? { authorization: `Bearer ${token}` } : {}), ...headers } });
  let parsed: any = null;
  try { parsed = res.body ? JSON.parse(res.body) : null; } catch { parsed = res.body; }
  return { status: res.statusCode, body: parsed, headers: res.headers };
}
async function register(universes?: string[], target = app): Promise<User> {
  const handle = `u${++n}_${run}`; const email = `${handle}@test.invalid`;
  const r = await call('POST', '/auth/register', undefined, { email, handle, password: 'mot-de-passe-solide', birthDate: '2002-03-10', acceptedTermsVersion: '2026-12', ...(universes ? { universes } : {}) }, {}, target);
  expect(r.status).toBe(201);
  return { id: r.body.me.user.id, token: r.body.tokens.accessToken, handle, email };
}
const many = async (k: number) => { const out: User[] = []; for (let i = 0; i < k; i++) out.push(await register()); return out; };
const fam = (family: string, i = 0) => G.filter((g) => g.family === family)[i].id as string;
const items = (...ids: string[]) => ids.map((garmentId, z) => ({ garmentId, transform: { x: 0.5, y: 0.5, scale: 1, rotation: 0, z } }));
const publish = async (u: User, ids: string[]) => { const r = await call('POST', '/outfits', u.token, { items: items(...ids) }); expect(r.status).toBe(201); return r.body; };
const mutate = (u: User, parent: string, keep: string, ids: string[], headers = {}) => call('POST', `/outfits/${parent}/mutations`, u.token, { items: items(...ids), inheritedGarmentId: keep }, headers);
async function piece(u: User) {
  const t = await call('POST', '/uploads', u.token, { kind: 'garment_cutout', mimeType: 'image/png' });
  expect((await call('PUT', t.body.url.slice(3), u.token, png, { 'content-type': 'image/png' })).status).toBe(200);
  const g = await call('POST', '/me/wardrobe', u.token, { uploadId: t.body.upload.id, name: 'Chemise de mamie', category: 'tshirt', acceptedContentLicense: true });
  expect(g.status).toBe(201);
  return { id: g.body.id as string, media: `/media/${t.body.upload.id}`, file: join(uploads, 'u', u.id, `${t.body.upload.id}.webp`) };
}
const setPrivate = async (u: User, isPrivate = true) => expect((await call('PATCH', '/me/profile', u.token, { isPrivate })).status).toBe(200);
async function acceptedFollower(owner: User) {
  const u = await register();
  await call('PUT', `/users/${owner.id}/follow`, u.token);
  await call('POST', `/me/follow-requests/${u.id}/accept`, owner.token);
  return u;
}

beforeAll(async () => {
  ({ createApp } = await import('../dist/app.factory'));
  const { PrismaService } = await import('../dist/prisma.service');
  db = new PrismaService();
  app = await createApp(false);
  await app.init();
  await app.getHttpAdapter().getInstance().ready();
  G = (await call('GET', '/catalog/garments?limit=200')).body.data;
  png = await sharp({ create: { width: 60, height: 80, channels: 4, background: { r: 30, g: 60, b: 160, alpha: 1 } } }).png().toBuffer();
});
afterAll(async () => { await app?.close(); await db?.$disconnect(); rmSync(uploads, { recursive: true, force: true }); });

describe('concurrence (P0-1, P1-3)', () => {
  it('20 mutations simultanées de la même tenue réussissent, compteurs exacts', async () => {
    const root = await publish(await register(), [fam('TOP'), fam('BOTTOM'), fam('FOOTWEAR')]);
    const users = await many(20);
    const res = await Promise.all(users.map((u, i) => mutate(u, root.id, fam('BOTTOM'), [fam('TOP', 1 + (i % 5)), fam('BOTTOM'), fam('FOOTWEAR', 1 + (i % 4))])));
    expect(res.map((r) => r.status)).toEqual(Array(20).fill(201));
    expect((await call('GET', `/outfits/${root.id}`)).body.counters).toMatchObject({ children: 20, descendants: 20 });
    expect((await call('GET', `/outfits/${root.id}/lineage?depth=1`)).body.stats).toMatchObject({ descendants: 20, distinctStylists: 21, branches: 20 });
  }, 60_000);

  it('20 tenues avec les mêmes pièces dans des ordres différents réussissent, usages exacts', async () => {
    const ids = [fam('TOP', 7), fam('OUTERWEAR', 7), fam('BOTTOM', 7), fam('FOOTWEAR', 7), fam('ACCESSORY', 7), fam('ACCESSORY', 8)];
    const uses = async () => (await db.garment.findMany({ where: { id: { in: ids } }, orderBy: { id: 'asc' } })).map((g) => g.usesCount);
    const before = await uses();
    const users = await many(20);
    const res = await Promise.all(users.map((u, i) => {
      const turned = [...ids.slice(i % 6), ...ids.slice(0, i % 6)];
      return call('POST', '/outfits', u.token, { items: items(...(i % 2 ? turned.reverse() : turned)) });
    }));
    expect(res.map((r) => r.status)).toEqual(Array(20).fill(201));
    expect(await uses()).toEqual(before.map((x) => x + 20));
  }, 60_000);

  it('mutations, suppressions et passage en privé simultanés : aucune erreur 500, compteurs exacts', async () => {
    const author = await register();
    const root = await publish(author, [fam('TOP'), fam('BOTTOM'), fam('FOOTWEAR')]);
    const users = await many(12);
    const go = (u: User, i: number) => mutate(u, root.id, fam('BOTTOM'), [fam('TOP', 1 + i), fam('BOTTOM'), fam('FOOTWEAR', 1)]);
    const first = await Promise.all(users.slice(0, 6).map(go));
    const res = await Promise.all([
      ...first.map((r, i) => call('DELETE', `/outfits/${r.body.id}`, users[i].token)),
      ...users.slice(6).map((u, i) => go(u, i + 6)),
      call('PATCH', '/me/profile', author.token, { isPrivate: true }),
    ]);
    expect(res.filter((r) => r.status >= 500)).toEqual([]);
    expect(res.slice(0, 6).map((r) => r.status)).toEqual(Array(6).fill(204));
    const left = await db.outfit.count({ where: { parentId: root.id } });
    expect((await call('GET', `/outfits/${root.id}`, author.token)).body.counters).toMatchObject({ children: left, descendants: left });
  }, 60_000);
});

describe('photo importée et compte privé (P0-2, D-041)', () => {
  it('un abonné ne peut pas transmettre la pièce importée d’un compte privé, mais garde une pièce du catalogue', async () => {
    const a = await register(); await setPrivate(a);
    const p = await piece(a);
    const look = await publish(a, [p.id, fam('BOTTOM'), fam('FOOTWEAR')]);
    expect(look.visibility).toBe('followers');
    const b = await acceptedFollower(a);
    const stranger = await register();
    const media = async () => [(await call('GET', p.media)).status, (await call('GET', p.media, stranger.token)).status, (await call('GET', p.media, b.token)).status, (await call('GET', p.media, a.token)).status];
    expect(await media()).toEqual([404, 404, 200, 200]);
    const no = await mutate(b, look.id, p.id, [p.id, fam('BOTTOM', 1), fam('FOOTWEAR', 1)]);
    expect(no.status).toBe(422);
    expect(no.body).toMatchObject({ code: 'MUTATION_INHERITED_PRIVATE', title: expect.stringContaining('dressing privé') });
    expect(await media()).toEqual([404, 404, 200, 200]);
    // Garder une pièce du catalogue reste permis ; l'auteur privé n'est montré qu'à qui peut ouvrir sa tenue.
    const ok = await mutate(b, look.id, fam('BOTTOM'), [fam('TOP', 1), fam('BOTTOM'), fam('FOOTWEAR', 1)]);
    expect(ok.status).toBe(201);
    expect(ok.body.inherited.fromAuthor.handle).toBe(a.handle);
    for (const token of [undefined, stranger.token]) expect((await call('GET', `/outfits/${ok.body.id}`, token)).body.inherited.fromAuthor).toBeNull();
    // L'auteur peut transmettre sa propre pièce.
    expect((await mutate(a, look.id, p.id, [p.id, fam('BOTTOM', 2), fam('FOOTWEAR', 2)])).status).toBe(201);
    expect(await media()).toEqual([404, 404, 200, 200]);
    // Son nom n'apparaît pas non plus dans l'arbre lu par un tiers.
    expect(JSON.stringify((await call('GET', `/outfits/${ok.body.id}/lineage`)).body)).not.toContain('mamie');
    expect(JSON.stringify((await call('GET', `/outfits/${look.id}/lineage`)).body)).not.toContain('mamie');
    // Blocage : l'accès à la photo disparaît.
    await call('PUT', `/users/${b.id}/block`, a.token);
    expect(await media()).toEqual([404, 404, 404, 200]);
  });

  it('compte repassé en privé : la photo se ferme si personne n’en a hérité, et n’est plus transmissible', async () => {
    const a = await register();
    const [kept, alone] = [await piece(a), await piece(a)];
    const o1 = await publish(a, [kept.id, fam('BOTTOM'), fam('FOOTWEAR')]);
    await publish(a, [alone.id, fam('BOTTOM'), fam('FOOTWEAR')]);
    const [b, c, d] = await many(3);
    const o2 = await mutate(b, o1.id, kept.id, [kept.id, fam('BOTTOM', 1), fam('FOOTWEAR', 1)]);
    expect(o2.status).toBe(201);
    expect((await call('GET', alone.media)).status).toBe(200);
    await call('PUT', `/users/${a.id}/follow`, c.token);
    await setPrivate(a);
    expect((await call('GET', alone.media)).status).toBe(404);
    expect((await call('GET', kept.media)).status).toBe(200); // héritée quand la tenue était publique
    expect((await mutate(c, o1.id, kept.id, [kept.id, fam('BOTTOM', 1), fam('FOOTWEAR', 1)])).body.code).toBe('MUTATION_INHERITED_PRIVATE');
    expect((await mutate(d, o1.id, kept.id, [kept.id, fam('BOTTOM', 1), fam('FOOTWEAR', 1)])).status).toBe(404);
    expect((await call('GET', `/outfits/${o2.body.id}`)).body.inherited.fromAuthor).toBeNull();
  });

  it('lignée d’un compte privé : normale pour l’auteur et l’abonné, verrouillée pour un tiers', async () => {
    const a = await register(); await setPrivate(a);
    const look = await publish(a, [fam('TOP'), fam('BOTTOM'), fam('FOOTWEAR')]);
    const b = await acceptedFollower(a);
    const pending = await register(); await call('PUT', `/users/${a.id}/follow`, pending.token);
    const focus = async (token?: string) => (await call('GET', `/outfits/${look.id}/lineage`, token)).body.focus;
    for (const token of [a.token, b.token]) {
      const f = await focus(token);
      expect(f).toMatchObject({ status: 'published', visibility: 'followers', exportable: false, author: { handle: a.handle } });
      expect(f.pieces).toHaveLength(3);
    }
    for (const token of [undefined, pending.token]) expect(await focus(token)).toMatchObject({ status: 'locked', author: null, pieces: [], exportable: false });
    const open = await publish(b, [fam('TOP'), fam('BOTTOM'), fam('FOOTWEAR')]);
    expect((await call('GET', `/outfits/${open.id}/lineage`)).body.focus.exportable).toBe(true);
    const imported = await publish(b, [(await piece(b)).id, fam('BOTTOM'), fam('FOOTWEAR')]);
    expect((await call('GET', `/outfits/${imported.id}/lineage`)).body.focus.exportable).toBe(false);
  });

  it('collection publique d’un compte privé : fermée aux tiers ; retirer un like ou un favori reste possible', async () => {
    const [a, b] = await many(2);
    const look = await publish(a, [fam('TOP'), fam('BOTTOM'), fam('FOOTWEAR')]);
    const c = (await call('POST', '/me/collections', a.token, { title: 'Vitrine', visibility: 'public' })).body;
    expect((await call('GET', `/collections/${c.id}`)).status).toBe(200);
    for (const k of ['like', 'save']) expect((await call('PUT', `/outfits/${look.id}/${k}`, b.token)).status).toBe(204);
    await setPrivate(a);
    expect((await call('GET', `/collections/${c.id}`)).status).toBe(404);
    expect((await call('GET', `/collections/${c.id}`, a.token)).status).toBe(200);
    for (const k of ['like', 'save']) expect((await call('DELETE', `/outfits/${look.id}/${k}`, b.token)).status).toBe(204);
    expect((await call('GET', `/outfits/${look.id}`, a.token)).body.counters).toMatchObject({ likes: 0, saves: 0 });
  });
});

describe('session et statut du compte', () => {
  it('jeton invalide sur une route publique → 401, ignoré sur /auth et /health', async () => {
    const u = await register();
    const jwt = app.get(JwtService, { strict: false });
    const expired = await jwt.signAsync({ sub: u.id, typ: 'access' }, { expiresIn: -10 });
    const wrongType = await jwt.signAsync({ sub: u.id, typ: 'refresh' }, { expiresIn: 60 });
    for (const token of [expired, wrongType, 'nimporte-quoi']) {
      for (const url of ['/feed', '/catalog/garments', `/users/${u.id}`]) expect((await call('GET', url, token)).body.code).toBe('TOKEN_EXPIRED');
    }
    expect((await call('GET', '/health', expired)).status).toBe(200);
    // Photos : jamais 401 (une image publique ne doit pas disparaître quand le jeton expire).
    expect((await call('GET', '/media/00000000-0000-4000-8000-000000000000', expired)).status).toBe(404);
    expect((await call('POST', '/auth/login', expired, { email: u.email, password: 'mot-de-passe-solide' })).status).toBe(200);
    expect((await call('GET', '/feed')).status).toBe(200);
    expect((await call('GET', '/feed?mode=following')).status).toBe(401);
    expect((await call('GET', '/feed?mode=following', u.token)).status).toBe(200);
  });

  it('compte suspendu : absent du fil, écriture refusée tout de suite ; compte supprimé → 401', async () => {
    const [u, other] = await many(2);
    const look = await publish(u, [fam('TOP'), fam('BOTTOM'), fam('FOOTWEAR')]);
    const child = (await mutate(other, look.id, fam('BOTTOM'), [fam('TOP', 1), fam('BOTTOM'), fam('FOOTWEAR', 1)])).body;
    const inFeed = async () => (await call('GET', '/feed?limit=50')).body.data.some((f: any) => f.outfit.id === look.id);
    expect(await inFeed()).toBe(true);
    await db.user.update({ where: { id: u.id }, data: { status: 'SUSPENDED' } });
    expect(await inFeed()).toBe(false);
    expect((await call('GET', `/outfits/${look.id}`)).status).toBe(404);
    expect((await call('GET', `/outfits/${child.id}`)).body.inherited.fromAuthor).toBeNull();
    expect((await call('GET', `/outfits/${child.id}/lineage`)).body.ancestors[0]).toMatchObject({ status: 'locked', author: null });
    const r = await call('POST', '/outfits', u.token, { items: items(fam('TOP'), fam('BOTTOM'), fam('FOOTWEAR')) });
    expect([r.status, r.body.code]).toEqual([403, 'ACCOUNT_SUSPENDED']);
    const gone = await register();
    await db.user.delete({ where: { id: gone.id } });
    expect((await call('GET', '/me/progress', gone.token)).status).toBe(401);
    expect((await call('PUT', `/outfits/${child.id}/like`, gone.token)).status).toBe(401);
  });
});

describe('DELETE /outfits/{id}', () => {
  it('feuille : disparaît avec ses liens ; tiers 403, invisible 404, second appel 404', async () => {
    const [a, b] = await many(2);
    const root = await publish(a, [fam('TOP'), fam('BOTTOM'), fam('FOOTWEAR')]);
    const child = (await mutate(b, root.id, fam('BOTTOM'), [fam('TOP', 1), fam('BOTTOM'), fam('FOOTWEAR', 1)])).body;
    expect((await call('GET', '/notifications', a.token)).body.data).toHaveLength(1);
    expect((await call('DELETE', `/outfits/${child.id}`)).status).toBe(401);
    expect((await call('DELETE', `/outfits/${child.id}`, a.token)).body.code).toBe('FORBIDDEN');
    const twice = await Promise.all([1, 2].map(() => call('DELETE', `/outfits/${child.id}`, b.token)));
    expect(twice.map((r) => r.status).sort()).toEqual([204, 404]);
    expect((await call('DELETE', `/outfits/${child.id}`, b.token)).status).toBe(404);
    expect((await call('GET', `/outfits/${child.id}`)).status).toBe(404);
    expect((await call('GET', '/notifications', a.token)).body.data).toEqual([]);
    expect((await call('GET', `/outfits/${root.id}`)).body.counters).toMatchObject({ children: 0, descendants: 0 });
    expect((await call('GET', `/outfits/${root.id}/lineage`)).body.stats).toMatchObject({ descendants: 0, maxGeneration: 0, distinctStylists: 1, branches: 1 });
    expect((await call('GET', '/me', b.token)).body.stats).toMatchObject({ outfits: 0, mutations: 0 });
    // Privée : un tiers n'apprend pas qu'elle existe. Racine seule : la lignée part avec elle.
    await setPrivate(a);
    expect((await call('DELETE', `/outfits/${root.id}`, b.token)).status).toBe(404);
    expect((await call('DELETE', `/outfits/${root.id}`, a.token)).status).toBe(204);
    expect(await db.lineage.count({ where: { rootOutfitId: root.id } })).toBe(0);
  });

  it('nœud interne : fantôme sans auteur ni photo de dressing, enfants gardés, fichier effacé, fantôme ramassé', async () => {
    const [a, b, c] = await many(3);
    const p = await piece(b);
    const root = await publish(a, [fam('TOP'), fam('BOTTOM'), fam('FOOTWEAR')]);
    const mid = (await mutate(b, root.id, fam('BOTTOM'), [p.id, fam('BOTTOM'), fam('FOOTWEAR', 1)])).body;
    const leaf = (await mutate(c, mid.id, fam('BOTTOM'), [fam('TOP', 2), fam('BOTTOM'), fam('FOOTWEAR', 2)])).body;
    const coll = (await call('POST', '/me/collections', c.token, { title: 'À garder' })).body;
    await call('PUT', `/me/collections/${coll.id}/outfits/${mid.id}`, c.token);
    await call('PUT', `/outfits/${mid.id}/like`, c.token);
    // Pièce retirée du dressing mais encore portée : la photo reste.
    expect((await call('DELETE', `/me/wardrobe/${p.id}`, b.token)).status).toBe(204);
    expect((await call('GET', p.media)).status).toBe(200);
    expect(existsSync(p.file)).toBe(true);

    expect((await call('DELETE', `/outfits/${mid.id}`, b.token)).status).toBe(204);
    const ghost = await call('GET', `/outfits/${mid.id}`, b.token);
    expect(ghost.body).toMatchObject({ status: 'ghost', author: null, caption: null, viewer: { canMutate: false, cannotMutateReason: 'ghost' }, counters: { children: 1, likes: 0 } });
    expect(JSON.stringify(ghost.body)).not.toContain('mamie');
    expect(JSON.stringify((await call('GET', `/outfits/${mid.id}/lineage`)).body)).not.toContain('mamie');
    expect((await call('GET', p.media, b.token)).status).toBe(404);
    expect(existsSync(p.file)).toBe(false);
    expect((await call('GET', `/collections/${coll.id}`, c.token)).body.collection.itemsCount).toBe(0);
    expect((await call('GET', '/notifications', b.token)).body.data.map((x: any) => x.type)).toEqual(['outfit_mutated']);
    expect((await call('GET', `/outfits/${leaf.id}`)).body).toMatchObject({ parentId: mid.id, generation: 2, inherited: { fromAuthor: null } });
    expect((await call('GET', `/outfits/${root.id}/lineage`)).body.descendants.nodes.map((x: any) => x.status)).toEqual(['ghost', 'published']);
    expect((await call('DELETE', `/outfits/${mid.id}`, b.token)).status).toBe(404);
    expect((await mutate(a, mid.id, fam('BOTTOM'), [fam('TOP', 3), fam('BOTTOM'), fam('FOOTWEAR', 3)])).status).toBe(404);

    expect((await call('DELETE', `/outfits/${leaf.id}`, c.token)).status).toBe(204);
    expect(await db.outfit.count({ where: { id: mid.id } })).toBe(0);
    expect((await call('GET', `/outfits/${root.id}`)).body.counters).toMatchObject({ children: 0, descendants: 0 });
  });

  it('participation au Drop retirée, y compris quand la tenue devient fantôme', async () => {
    const [a, b] = await many(2);
    const drop = (await call('GET', '/daily-drops/current')).body;
    const keep = drop.imposedGarment;
    const other = (f: string, i: number) => G.filter((g) => g.family === f && !drop.rootOutfit.items.some((x: any) => x.garment.id === g.id))[i].id;
    const look = (i: number) => ['TOP', 'BOTTOM', 'FOOTWEAR'].map((f) => (keep.family === f ? keep.id : other(f, i)));
    const g1 = await mutate(a, drop.rootOutfit.id, keep.id, look(0));
    expect(g1.status).toBe(201);
    expect((await mutate(b, g1.body.id, keep.id, look(1))).status).toBe(201);
    const count = async () => (await db.challenge.findUniqueOrThrow({ where: { id: drop.id } })).participantsCount;
    const before = await count();
    expect((await call('DELETE', `/outfits/${g1.body.id}`, a.token)).status).toBe(204);
    expect(await count()).toBe(before - 1);
    expect((await call('GET', '/daily-drops/current', a.token)).body.myParticipationOutfitId).toBeNull();
    expect((await call('GET', '/daily-drops/current', b.token)).body.myParticipationOutfitId).not.toBeNull();
  });

  it('pièce importée : supprimée du disque dès que plus rien ne l’utilise', async () => {
    const [a, b] = await many(2);
    const [unused, worn] = [await piece(a), await piece(a)];
    expect(existsSync(unused.file)).toBe(true);
    expect((await call('DELETE', `/me/wardrobe/${unused.id}`, a.token)).status).toBe(204);
    expect(existsSync(unused.file)).toBe(false);
    expect((await call('GET', unused.media, a.token)).status).toBe(404);
    const o = await publish(a, [worn.id, fam('BOTTOM'), fam('FOOTWEAR')]);
    const heir = (await mutate(b, o.id, worn.id, [worn.id, fam('BOTTOM', 1), fam('FOOTWEAR', 1)])).body;
    await call('DELETE', `/me/wardrobe/${worn.id}`, a.token);
    await call('DELETE', `/outfits/${o.id}`, a.token);
    expect((await call('GET', worn.media)).status).toBe(200); // encore portée par la mutation de b
    await call('DELETE', `/outfits/${heir.id}`, b.token);
    expect(existsSync(worn.file)).toBe(false);
    expect(await db.garment.count({ where: { id: worn.id } })).toBe(0);
  });
});

describe('Idempotency-Key', () => {
  it('rejoue la même publication, y compris en simultané, et refuse une clé réutilisée', async () => {
    const [a, b] = await many(2);
    const h = { 'idempotency-key': crypto.randomUUID() };
    const body = { items: items(fam('TOP'), fam('BOTTOM'), fam('FOOTWEAR')) };
    const res = await Promise.all([1, 2, 3].map(() => call('POST', '/outfits', a.token, body, h)));
    expect(res.map((r) => r.status)).toEqual([201, 201, 201]);
    expect(new Set(res.map((r) => r.body.id)).size).toBe(1);
    expect((await call('GET', '/me/outfits', a.token)).body.data).toHaveLength(1);
    const other = await call('POST', '/outfits', a.token, { items: items(fam('TOP', 1), fam('BOTTOM'), fam('FOOTWEAR')) }, h);
    expect([other.status, other.body.code]).toEqual([409, 'IDEMPOTENCY_KEY_REUSED']);
    // La même clé chez un autre compte est indépendante.
    expect((await call('POST', '/outfits', b.token, body, h)).body.id).not.toBe(res[0].body.id);
    const k = { 'idempotency-key': crypto.randomUUID() };
    const look = [fam('TOP', 1), fam('BOTTOM'), fam('FOOTWEAR', 1)];
    const m1 = await mutate(b, res[0].body.id, fam('BOTTOM'), look, k);
    const m2 = await mutate(b, res[0].body.id, fam('BOTTOM'), look, k);
    expect([m1.status, m2.status]).toEqual([201, 201]);
    expect(m2.body.id).toBe(m1.body.id);
    expect((await call('GET', '/notifications', a.token)).body.data).toHaveLength(1);
    expect((await call('POST', '/outfits', a.token, body, { 'idempotency-key': 'abc' })).status).toBe(400);
  });
});

describe('notifications', () => {
  it('une personne qui aime en boucle compte une fois ; des likes simultanés font un seul groupe', async () => {
    const [a, b, ...fans] = await many(12);
    const look = await publish(a, [fam('TOP'), fam('BOTTOM'), fam('FOOTWEAR')]);
    for (let i = 0; i < 4; i++) { await call('PUT', `/outfits/${look.id}/like`, b.token); await call('DELETE', `/outfits/${look.id}/like`, b.token); }
    for (let i = 0; i < 3; i++) { await call('PUT', `/users/${a.id}/follow`, b.token); await call('DELETE', `/users/${a.id}/follow`, b.token); }
    const list = async () => (await call('GET', '/notifications', a.token)).body.data;
    expect((await list()).map((x: any) => [x.type, x.groupCount])).toEqual([['new_follower', 1], ['likes_grouped', 1]]);
    await Promise.all(fans.map((f) => call('PUT', `/outfits/${look.id}/like`, f.token)));
    const likes = (await list()).filter((x: any) => x.type === 'likes_grouped');
    expect(likes.map((x: any) => x.groupCount)).toEqual([11]);
    expect(likes[0].data.actorIds).toBeUndefined();
    // Bloqué : ses alertes disparaissent, le groupe reste sans lui.
    await call('PUT', `/users/${b.id}/block`, a.token);
    const after = await list();
    expect(after.map((x: any) => [x.type, x.groupCount])).toEqual([['likes_grouped', 10]]);
    expect(after[0].actors[0].id).not.toBe(b.id);
    expect((await call('GET', '/notifications/unread-count', a.token)).body.count).toBe(1);
    for (const f of fans) await call('PUT', `/users/${f.id}/block`, a.token);
    expect(await list()).toEqual([]);
    expect((await call('GET', '/notifications/unread-count', a.token)).body.count).toBe(0);
  });

  it('au-delà de 3 mutations par heure, les suivantes sont regroupées (E8)', async () => {
    const [a, ...us] = await many(6);
    const look = await publish(a, [fam('TOP'), fam('BOTTOM'), fam('FOOTWEAR')]);
    const kids: any[] = [];
    for (const [i, u] of us.entries()) kids.push((await mutate(u, look.id, fam('BOTTOM'), [fam('TOP', 1 + i), fam('BOTTOM'), fam('FOOTWEAR', 1)])).body);
    const list = async () => (await call('GET', '/notifications', a.token)).body.data.map((x: any) => [x.groupCount, x.outfitId]);
    expect(await list()).toEqual([[2, look.id], [1, kids[2].id], [1, kids[1].id], [1, kids[0].id]]);
    await call('DELETE', `/outfits/${kids[4].id}`, us[4].token);
    expect((await list())[0]).toEqual([1, look.id]);
  });

  it('suppressions et mutations simultanées : le groupe reste juste (B-053)', async () => {
    const [a, ...us] = await many(11);
    const look = await publish(a, [fam('TOP'), fam('BOTTOM'), fam('FOOTWEAR')]);
    const go = (u: User, i: number) => mutate(u, look.id, fam('BOTTOM'), [fam('TOP', 1 + i), fam('BOTTOM'), fam('FOOTWEAR', 1)]);
    const kids: any[] = [];
    for (const [i, u] of us.slice(0, 7).entries()) kids.push((await go(u, i)).body);
    const res = await Promise.all([
      ...us.slice(7).map((u, i) => go(u, 7 + i)), // 3 de plus dans le groupe
      ...[3, 4].map((i) => call('DELETE', `/outfits/${kids[i].id}`, us[i].token)), // 2 de moins
    ]);
    expect(res.map((r) => r.status)).toEqual([201, 201, 201, 204, 204]);
    const group = await db.notification.findFirstOrThrow({ where: { recipientId: a.id, groupKey: `mutated:${look.id}` } });
    expect([group.groupCount, new Set((group.payload as any).actorIds).size]).toEqual([5, 5]);
  });
});

it('Pour toi : utilise les univers choisis tant que l’ADN est vide (1.16)', async () => {
  const [author, plain] = await many(2);
  const slug = G.find((g) => g.universes.length)!.universes[0];
  const pick = (f: string, yes: boolean) => G.find((g) => g.family === f && g.universes.includes(slug) === yes)?.id;
  const match = ['TOP', 'BOTTOM', 'FOOTWEAR'].map((f) => pick(f, true) ?? fam(f));
  const neutral = ['TOP', 'BOTTOM', 'FOOTWEAR'].map((f) => pick(f, false)!);
  const wanted = await publish(author, match);
  await publish(author, neutral); await publish(author, neutral);
  const fan = await register([slug]);
  const page = async (u: User) => (await call('GET', '/feed?limit=3', u.token)).body.data;
  expect((await page(plain)).every((f: any) => f.reason !== 'universe_match')).toBe(true);
  const mine = await page(fan);
  expect(mine[1]).toMatchObject({ reason: 'universe_match', outfit: { id: wanted.id } });
  expect((await call('GET', `/users/${fan.id}`, fan.token)).body.profile.styleDna).toEqual([]);
});

describe('envois abandonnés (P1-7)', () => {
  it('30 tickets expirés ne bloquent plus l’import, et sont purgés après 24 h', async () => {
    const u = await register();
    const ask = () => call('POST', '/uploads', u.token, { kind: 'garment_cutout', mimeType: 'image/png' });
    for (let i = 0; i < 30; i++) expect((await ask()).status).toBe(201);
    expect((await ask()).status).toBe(429);
    const age = (h: number) => db.upload.updateMany({ where: { ownerId: u.id }, data: { createdAt: new Date(Date.now() - h * 3600_000) } });
    await age(1);
    const t = await ask();
    expect(t.status).toBe(201);
    await call('PUT', t.body.url.slice(3), u.token, png, { 'content-type': 'image/png' }); // reçue, jamais devenue une pièce
    const file = join(uploads, 'u', u.id, `${t.body.upload.id}.webp`);
    const worn = await piece(u);
    expect(existsSync(file)).toBe(true);
    await age(25);
    expect((await ask()).status).toBe(201);
    expect(await db.upload.count({ where: { ownerId: u.id } })).toBe(2); // la pièce du dressing et le nouvel envoi
    expect([existsSync(file), existsSync(worn.file)]).toEqual([false, true]);
  });
});

describe('entrées invalides (4-18 à 4-20)', () => {
  let u: User;
  beforeAll(async () => { u = await register(); });
  const base = () => items(fam('TOP'), fam('BOTTOM'), fam('FOOTWEAR'));

  it('transform hors bornes → 400 ; tout ce que l’app émet → 201', async () => {
    for (const t of [{ x: 9 }, { y: -0.6 }, { scale: 5 }, { scale: 0 }, { rotation: 181 }, { z: -1 }, { z: 1.5 }, { z: 99999 }, { x: '0.5' }, { x: null }]) {
      const it0 = base(); Object.assign(it0[0].transform, t);
      const r = await call('POST', '/outfits', u.token, { items: it0 });
      expect([t, r.status]).toEqual([t, 400]);
      expect(r.body.errors[0].field).toBe(`items[0].transform.${Object.keys(t)[0]}`);
    }
    // Bornes de Placement.toItemJson, et plans non renumérotés après de nombreux remplacements.
    const wide = base();
    Object.assign(wide[0].transform, { x: -0.5, y: 1.5, scale: 0.1, rotation: -180, z: 500 });
    Object.assign(wide[1].transform, { x: 1.2, y: -0.2, scale: 4, rotation: 179.999, z: 3 });
    Object.assign(wide[2].transform, { z: 120 });
    const ok = await call('POST', '/outfits', u.token, { items: wide });
    expect(ok.status).toBe(201);
    expect(ok.body.items.map((i: any) => [i.garment.id, i.transform.z])).toEqual([[fam('BOTTOM'), 0], [fam('FOOTWEAR'), 1], [fam('TOP'), 2]]);
    expect((await call('POST', '/outfits', u.token, { items: base().map(({ garmentId }) => ({ garmentId })) })).status).toBe(201);
  });

  it('aucune erreur 500 sur des paramètres ou des textes mal formés', async () => {
    const at = (s: string) => Buffer.from(s).toString('base64url');
    const id = crypto.randomUUID();
    const look = await publish(u, [fam('TOP'), fam('BOTTOM'), fam('FOOTWEAR')]);
    const far = at(`+275760-09-13T00:00:00.000Z|${id}`);
    const gets = ['/catalog/garments?q=a&q=b', '/catalog/garments?q=%00', '/catalog/garments?family=TOP&family=BOTTOM', '/catalog/garments?family=XXX', '/catalog/garments?category=a&category=b', '/catalog/garments?category=%00',
      '/feed?limit=1.5', '/feed?limit=1&limit=2', '/feed?mode=zzz', '/feed?cursor=a&cursor=b', `/feed?cursor=${far}`, `/notifications?cursor=${far}`, '/notifications?limit=x',
      `/outfits/${look.id}/lineage?depth=1.5`, `/outfits/${look.id}/lineage?limit=1.5`, `/outfits/${look.id}/lineage?cursor=${at(`99999999999|2026-01-01|${id}`)}`, `/outfits/${look.id}/lineage?cursor=${far}`,
      `/users/${u.id}/followers?cursor=${far}`, `/users/${u.id}/followers?cursor=99999999999999999999`, `/daily-drops?cursor=${at('+275760-09-13T00:00:00.000Z')}`, '/daily-drops?limit=1.5'];
    for (const url of gets) expect([url, (await call('GET', url, u.token)).status]).toEqual([url, 400]);
    const nul = 'a\u0000b';
    const posts: [string, string, any][] = [
      ['POST', '/outfits', { items: base(), caption: nul }], ['POST', '/me/collections', { title: nul }], ['POST', '/me/collections', { title: '   ' }],
      ['POST', '/reports', { targetType: 'outfit', targetId: look.id, reason: 'spam', details: nul }],
      ['POST', '/auth/login', { email: nul, password: 'x' }], ['PATCH', '/me/profile', { bio: nul }], ['PATCH', '/me/profile', { displayName: '   ' }],
      ['POST', '/me/drafts', { payload: { schemaVersion: 1, caption: nul } }], ['POST', '/me/drafts', { parentOutfitId: id, payload: { schemaVersion: 1 } }],
    ];
    for (const [m, url, body] of posts) expect([url, body, (await call(m, url, u.token, body)).status]).toEqual([url, body, 400]);
    // Tags illisibles : ignorés comme les tags inconnus.
    expect((await call('POST', '/outfits', u.token, { items: base(), styleTags: [nul] })).status).toBe(201);
    // Un texte qui contient littéralement \u0000 est valide.
    expect((await call('POST', '/me/drafts', u.token, { payload: { schemaVersion: 1, caption: 'a\\u0000b' } })).status).toBe(201);
    const bad = await app.inject({ method: 'POST', url: '/v1/auth/login', payload: '{"email":', headers: { 'content-type': 'application/json' } });
    expect(bad.statusCode).toBe(400);
  });

  it('recherche : % et _ sont des caractères ordinaires ; renommer avec des espaces → 400', async () => {
    for (const q of ['%25', '_', '%5C']) expect((await call('GET', `/catalog/garments?limit=200&q=${q}`)).body.data).toEqual([]);
    expect((await call('GET', '/catalog/garments?q=cargo')).body.data.length).toBeGreaterThan(0);
    const p = await piece(u);
    expect((await call('PATCH', `/me/wardrobe/${p.id}`, u.token, { name: '   ' })).status).toBe(400);
    expect((await call('PATCH', `/me/wardrobe/${p.id}`, u.token, { name: '  Chemise  ' })).body.name).toBe('Chemise');
  });

  it('abonnés : pages stables quand quelqu’un arrive entre deux', async () => {
    const [star, ...fans] = await many(6);
    for (const f of fans.slice(0, 4)) await call('PUT', `/users/${star.id}/follow`, f.token);
    const page = async (c = '') => (await call('GET', `/users/${star.id}/followers?limit=2${c}`)).body;
    const p1 = await page();
    await call('PUT', `/users/${star.id}/follow`, fans[4].token);
    const p2 = await page(`&cursor=${p1.page.nextCursor}`);
    expect([...p1.data, ...p2.data].map((x: any) => x.id)).toEqual([fans[3], fans[2], fans[1], fans[0]].map((f) => f.id));
    expect(p2.page.hasMore).toBe(false);
  });
});

describe('limites de débit', () => {
  const apps: NestFastifyApplication[] = [];
  async function limited(factor?: string, proxy?: string) {
    if (factor === undefined) delete process.env.RATE_LIMIT_FACTOR; else process.env.RATE_LIMIT_FACTOR = factor;
    if (proxy === undefined) delete process.env.TRUST_PROXY; else process.env.TRUST_PROXY = proxy;
    try {
      const a = await createApp(false); await a.init(); await a.getHttpAdapter().getInstance().ready(); apps.push(a); return a;
    } finally { process.env.RATE_LIMIT_FACTOR = '0'; delete process.env.TRUST_PROXY; }
  }
  beforeEach(() => { expect(process.env.RATE_LIMIT_FACTOR).toBe('0'); });
  afterAll(async () => { for (const a of apps) await a.close(); });

  it('connexion : 11e échec → 429 avec Retry-After, X-Forwarded-For ne contourne pas ; un succès remet à zéro', async () => {
    const a = await limited();
    const u = await register(undefined, a);
    const login = (password: string, ip: string) => call('POST', '/auth/login', undefined, { email: u.email, password }, { 'x-forwarded-for': ip }, a);
    for (let i = 0; i < 9; i++) expect((await login('faux-mot-de-passe', `10.0.0.${i}`)).status).toBe(401);
    expect((await login('mot-de-passe-solide', '10.0.1.1')).status).toBe(200);
    for (let i = 0; i < 10; i++) expect((await login('faux-mot-de-passe', `10.0.2.${i}`)).status).toBe(401);
    const no = await login('mot-de-passe-solide', '10.0.3.1');
    expect([no.status, no.body.code]).toEqual([429, 'RATE_LIMITED']);
    expect(Number(no.headers['retry-after'])).toBeGreaterThan(0);
    expect(no.headers['ratelimit']).toMatch(/^"login-failures";r=0;t=\d+$/);
  });

  it('proxy déclaré : l’adresse transmise distingue les clients', async () => {
    const a = await limited('0.04', '127.0.0.1'); // 30/h × 0,04 → 1 inscription par adresse
    const reg = (ip: string) => call('POST', '/auth/register', undefined, {}, { 'x-forwarded-for': ip }, a);
    expect([(await reg('10.0.0.1')).status, (await reg('10.0.0.1')).status, (await reg('10.0.0.2')).status]).toEqual([400, 429, 400]);
  });

  it('publication par compte, refaire une mutation supprimée après 10 min', async () => {
    const a = await limited('0.15'); // 20/min × 0,15 → 3
    const [author, u] = [await register(), await register()];
    const root = await publish(author, [fam('TOP'), fam('BOTTOM'), fam('FOOTWEAR')]);
    const body = { items: items(fam('TOP', 1), fam('BOTTOM'), fam('FOOTWEAR', 1)), inheritedGarmentId: fam('BOTTOM') };
    const again = () => call('POST', `/outfits/${root.id}/mutations`, u.token, body, {}, a);
    const first = await again();
    expect(first.status).toBe(201);
    expect((await call('DELETE', `/outfits/${first.body.id}`, u.token, undefined, {}, a)).status).toBe(204);
    expect((await again()).body.code).toBe('MUTATION_COOLDOWN');
    expect((await call('GET', `/outfits/${root.id}`, u.token, undefined, {}, a)).body.viewer).toMatchObject({ canMutate: false, cannotMutateReason: 'cooldown' });
    await again();
    expect((await again()).body.code).toBe('RATE_LIMITED');
    // Le Drop l'annonce aussi : « Participer » ne mène pas à un refus après composition.
    const v = await register();
    const drop = async () => (await call('GET', '/daily-drops/current', v.token, undefined, {}, a)).body;
    const d = await drop();
    const kept = d.imposedGarment.id;
    const other = (f: string) => d.imposedGarment.family === f ? kept : G.find((g) => g.family === f && !d.rootOutfit.items.some((x: any) => x.garment.id === g.id))!.id;
    const entry = await call('POST', `/outfits/${d.rootOutfit.id}/mutations`, v.token, { items: items(other('TOP'), other('BOTTOM'), other('FOOTWEAR')), inheritedGarmentId: kept }, {}, a);
    expect(entry.status).toBe(201);
    expect((await call('DELETE', `/outfits/${entry.body.id}`, v.token, undefined, {}, a)).status).toBe(204);
    expect((await drop()).rootOutfit.viewer).toMatchObject({ canMutate: false, cannotMutateReason: 'cooldown' });
    expect((await call('POST', '/outfits', author.token, { items: items(fam('TOP'), fam('BOTTOM'), fam('FOOTWEAR')) }, {}, a)).status).toBe(201);
  });
});
