/**
 * Sprint 3 « Social & création » — parcours Luca → Enzo → Yuki sur l'API et la base réelles :
 * dressing privé, import de pièce, abonnements, likes, favoris, collections, réactions,
 * notifications persistantes, blocage, signalement, brouillons, comptes privés.
 */
import 'reflect-metadata';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { NestFastifyApplication } from '@nestjs/platform-fastify';
import sharp from 'sharp';
import { createApp } from '../dist/app.factory';

let app: NestFastifyApplication;
const run = Date.now().toString(36);
type Method = 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE';

async function call(method: Method, url: string, body?: unknown, token?: string, headers: Record<string, string> = {}) {
  const res = await app.inject({
    method, url: `/v1${url}`, payload: body as any,
    headers: { ...(token ? { authorization: `Bearer ${token}` } : {}), ...headers },
  });
  let parsed: any = null;
  try { parsed = res.body ? JSON.parse(res.body) : null; } catch { parsed = res.body; }
  return { status: res.statusCode, body: parsed, raw: res.rawPayload, headers: res.headers };
}

async function register(name: string) {
  const r = await call('POST', '/auth/register', {
    email: `${name}.${run}@test.invalid`, password: 'mot-de-passe-solide', handle: `${name}_${run}`.slice(0, 24),
    birthDate: '2003-03-10', acceptedTermsVersion: '2026-12',
  });
  expect(r.status).toBe(201);
  return { token: r.body.tokens.accessToken as string, id: r.body.me.user.id as string, handle: r.body.me.user.handle as string };
}

let G: any[] = [];
const pick = (name: string) => { const g = G.find((x) => x.name === name); if (!g) throw new Error(name); return g.id as string; };
const at = (id: string, i: number) => ({ garmentId: id, transform: { x: 0.3 + i * 0.1, y: 0.2 + i * 0.2, scale: 1.1, rotation: i * 5, z: i } });

async function importPiece(token: string, name: string, category: string) {
  const png = await sharp({ create: { width: 900, height: 1200, channels: 4, background: { r: 30, g: 60, b: 160, alpha: 1 } } }).png().toBuffer();
  const t = await call('POST', '/uploads', { kind: 'garment_cutout', mimeType: 'image/png', bytes: png.length }, token);
  expect(t.status).toBe(201);
  const put = await call('PUT', t.body.url.replace(/^\/v1/, ''), png, token, { 'content-type': 'image/png' });
  expect(put.status).toBe(200);
  expect(put.body).toMatchObject({ status: 'ready', width: 768, height: 1024 });
  const g = await call('POST', '/me/wardrobe', { uploadId: t.body.upload.id, name, category, colors: ['blue'], acceptedContentLicense: true }, token);
  expect(g.status).toBe(201);
  expect(g.body.isPrivate).toBe(true);
  return g.body;
}

beforeAll(async () => {
  app = await createApp(false);
  await app.init();
  await app.getHttpAdapter().getInstance().ready();
  G = (await call('GET', '/catalog/garments?limit=200')).body.data;
});
afterAll(async () => { await app?.close(); });

it('Pour toi : priorise les abonnements et l’ADN réel sans déplacer la nouveauté ni changer les pages', async () => {
  const viewer = await register('lecteur');
  const followed = await register('suivi');
  const other = await register('autre');
  const y2k = ['Baby tee argenté', 'Jean taille basse délavé', 'Baskets plateformes blanches'];
  const neutral = ['T-shirt heavyweight blanc', 'Jean évasé brut', 'Baskets basses blanches'];
  const publish = async (token: string, names: string[]) => {
    const r = await call('POST', '/outfits', { items: names.map((name, i) => at(pick(name), i)) }, token);
    expect(r.status).toBe(201);
    return r.body.id;
  };
  await publish(viewer.token, y2k);
  await call('PUT', `/users/${followed.id}/follow`, undefined, viewer.token);
  const sub = await publish(followed.token, neutral);
  const match = await publish(other.token, y2k);
  const older = await publish(other.token, neutral);
  const newer = await publish(other.token, neutral);
  const latest = await publish(other.token, neutral);
  const feed = async (query: string, token?: string) => (await call('GET', '/feed?limit=5' + query, undefined, token)).body;
  const ids = (page: any) => page.data.map((row: any) => row.outfit.id);
  const anon = await feed('');
  expect(ids(anon)).toEqual([latest, newer, older, match, sub]);
  const page = await feed('&mode=for_you', viewer.token);
  expect(ids(page)).toEqual([latest, sub, match, newer, older]);
  expect(ids(await feed('', viewer.token))).toEqual(ids(page));
  expect(page.data.map((row: any) => row.position)).toEqual([0, 1, 2, 3, 4]);
  expect(page.data[1].reason).toBe('following');
  expect(page.data[2].reason).toBe('universe_match');
  expect(page.page).toEqual(anon.page);
  const next = await feed('&cursor=' + page.page.nextCursor, viewer.token);
  expect(ids(next).some((id: string) => ids(page).includes(id))).toBe(false);
  expect(ids(await feed('&mode=following', viewer.token))[0]).toBe(sub);
});

describe('parcours Luca → Enzo → Yuki', () => {
  let luca: any, enzo: any, yuki: any, piece: any, secret: any, g0: any, g1: any, g2: any, coll: any;
  const PANTS = 'Cargo beige';

  beforeAll(async () => { luca = await register('luca'); enzo = await register('enzo'); yuki = await register('yuki'); });

  it('Luca importe une pièce dans son dressing privé', async () => {
    piece = await importPiece(luca.token, 'Chemise bleue importée', 'tshirt');
    secret = await importPiece(luca.token, 'Veste jamais publiée', 'veste');
    const w = await call('GET', '/me/wardrobe', undefined, luca.token);
    expect(w.body.data.map((g: any) => g.id)).toEqual(expect.arrayContaining([piece.id, secret.id]));
    // Le propriétaire voit sa photo, personne d'autre, et le catalogue public ne la liste pas.
    expect((await call('GET', piece.image.variants.medium.replace(/^\/v1/, ''), undefined, luca.token)).status).toBe(200);
    expect((await call('GET', piece.image.variants.medium.replace(/^\/v1/, ''), undefined, enzo.token)).status).toBe(404);
    expect((await call('GET', piece.image.variants.medium.replace(/^\/v1/, ''))).status).toBe(404);
    expect(G.some((g) => g.id === piece.id)).toBe(false);
  });

  it('Luca publie G0 avec la pièce importée et un pantalon transmissible', async () => {
    const r = await call('POST', '/outfits', {
      items: [at(piece.id, 0), at(pick(PANTS), 1), at(pick('Baskets montantes blanc et gris'), 2)], caption: 'G0 Luca',
      canvas: { schemaVersion: 1, aspectRatio: '9:16', background: { kind: 'solid', color: '#121212' }, crop: { x: 0, y: 0.05, w: 1, h: 0.9 } },
    }, luca.token);
    expect(r.status).toBe(201);
    g0 = r.body;
    expect(g0.generation).toBe(0);
    expect(g0.canvas.crop.y).toBe(0.05);
    expect(g0.items[1].transform).toMatchObject({ x: 0.4, scale: 1.1, rotation: 5 });
    // Une fois publiée, la photo de la pièce devient visible (et seulement celle-là).
    expect((await call('GET', piece.image.variants.medium.replace(/^\/v1/, ''), undefined, enzo.token)).status).toBe(200);
    expect((await call('GET', secret.image.variants.medium.replace(/^\/v1/, ''), undefined, enzo.token)).status).toBe(404);
  });

  it('refuse un canvas invalide (B-027)', async () => {
    const r = await call('POST', '/outfits', { items: [at(pick('T-shirt heavyweight blanc'), 0), at(pick('Jean évasé brut'), 1), at(pick('Runners argent et gris'), 2)], canvas: { schemaVersion: 1, background: { kind: 'image', url: 'http://x' }, junk: 'x'.repeat(5000) } }, luca.token);
    expect(r.status).toBe(400);
    expect(r.body.errors[0].code).toBe('CANVAS_INVALID');
  });

  it('le dressing privé de Luca reste inaccessible à Enzo', async () => {
    expect((await call('GET', `/users/${luca.id}/wardrobe`, undefined, enzo.token)).status).toBe(403);
    expect((await call('GET', `/users/${luca.id}/wardrobe`)).status).toBe(403);
    // Enzo ne peut pas utiliser directement une pièce importée par Luca (hors héritage).
    const r = await call('POST', '/outfits', { items: [at(secret.id, 0), at(pick('Jean évasé brut'), 1), at(pick('Runners argent et gris'), 2), at(pick('T-shirt heavyweight blanc'), 3)] }, enzo.token);
    expect(r.status).toBe(422);
    expect(r.body.code).toBe('GARMENT_NOT_FOUND');
  });

  it('Enzo suit Luca, aime, enregistre, range dans une collection et réagit — sans doublon', async () => {
    expect((await call('PUT', `/users/${luca.id}/follow`, undefined, enzo.token)).body.status).toBe('accepted');
    expect((await call('PUT', `/users/${luca.id}/follow`, undefined, enzo.token)).body.status).toBe('accepted');
    expect((await call('PUT', `/users/${enzo.id}/follow`, undefined, enzo.token)).status).toBe(422);
    for (let i = 0; i < 2; i++) {
      expect((await call('PUT', `/outfits/${g0.id}/like`, undefined, enzo.token)).status).toBe(204);
      expect((await call('PUT', `/outfits/${g0.id}/save`, undefined, enzo.token)).status).toBe(204);
    }
    const o = await call('GET', `/outfits/${g0.id}`, undefined, enzo.token);
    expect(o.body.counters).toMatchObject({ likes: 1, saves: 1 });
    expect(o.body.viewer).toMatchObject({ liked: true, saved: true, canMutate: true });
    expect((await call('GET', `/outfits/${g0.id}`, undefined, yuki.token)).body.viewer).toMatchObject({ liked: false, saved: false });

    coll = (await call('POST', '/me/collections', { title: 'Inspis cargo' }, enzo.token)).body;
    expect(coll.visibility).toBe('private');
    expect((await call('POST', '/me/collections', { title: 'inspis CARGO' }, enzo.token)).status).toBe(409);
    expect((await call('PUT', `/me/collections/${coll.id}/outfits/${g0.id}`, undefined, enzo.token)).status).toBe(204);
    expect((await call('PUT', `/me/collections/${coll.id}/outfits/${g0.id}`, undefined, enzo.token)).status).toBe(204);
    const c = await call('GET', `/collections/${coll.id}`, undefined, enzo.token);
    expect(c.body.collection.itemsCount).toBe(1);
    expect(c.body.outfits.data[0].id).toBe(g0.id);
    // Collection privée : invisible pour Luca ; elle ne peut pas être modifiée par un autre.
    expect((await call('GET', `/collections/${coll.id}`, undefined, luca.token)).status).toBe(404);
    expect((await call('PUT', `/me/collections/${coll.id}/outfits/${g0.id}`, undefined, luca.token)).status).toBe(404);
    expect((await call('GET', '/me/saves', undefined, enzo.token)).body.data.map((x: any) => x.id)).toContain(g0.id);

    expect((await call('PUT', `/outfits/${g0.id}/critiques`, { tags: ['silhouette', 'palette'] }, enzo.token)).body).toMatchObject({ total: 1, mine: ['silhouette', 'palette'] });
    expect((await call('PUT', `/outfits/${g0.id}/critiques`, { tags: ['audace'] }, enzo.token)).body.total).toBe(1);
    expect((await call('PUT', `/outfits/${g0.id}/critiques`, { tags: ['texte libre'] }, enzo.token)).status).toBe(400);
    expect((await call('PUT', `/outfits/${g0.id}/critiques`, { tags: ['audace'] }, luca.token)).status).toBe(403);

    const p = await call('GET', `/users/${luca.id}`, undefined, enzo.token);
    expect(p.body.stats).toMatchObject({ followers: 1, outfits: 1, rootsStarted: 1 });
    expect(p.body.viewer.follow).toBe('accepted');
    expect((await call('GET', `/handles/${luca.handle}`)).body.user.id).toBe(luca.id);
  });

  it('Enzo crée G1 en gardant uniquement le même pantalon', async () => {
    const bad = await call('POST', `/outfits/${g0.id}/mutations`, { items: [at(piece.id, 0), at(pick(PANTS), 1), at(pick('Runners argent et gris'), 2)], inheritedGarmentId: pick(PANTS) }, enzo.token);
    expect(bad.status).toBe(422);
    const r = await call('POST', `/outfits/${g0.id}/mutations`, { items: [at(pick('Hoodie heavyweight gris anthracite'), 0), at(pick(PANTS), 1), at(pick('Runners argent et gris'), 2)], inheritedGarmentId: pick(PANTS) }, enzo.token);
    expect(r.status).toBe(201);
    g1 = r.body;
    expect(g1.generation).toBe(1);
    expect(g1.inherited.garment.name).toBe(PANTS);
    expect(g1.items.filter((i: any) => i.isInherited)).toHaveLength(1);
  });

  it('Yuki crée G2 en gardant le même pantalon', async () => {
    const r = await call('POST', `/outfits/${g1.id}/mutations`, { items: [at(pick('T-shirt heavyweight blanc'), 0), at(pick(PANTS), 1), at(pick('Baskets montantes blanc et gris'), 2)], inheritedGarmentId: pick(PANTS) }, yuki.token);
    expect(r.status).toBe(201);
    g2 = r.body;
    expect(g2.generation).toBe(2);
    expect(g2.items.find((i: any) => i.isInherited).survivalStreak).toBe(2);
  });

  it('Luca retrouve ses notifications, l\'arbre et les liens parent/enfant', async () => {
    expect((await call('GET', '/notifications/unread-count', undefined, luca.token)).body.count).toBe(5);
    const n = await call('GET', '/notifications', undefined, luca.token);
    const types = n.body.data.map((x: any) => x.type);
    expect(types).toEqual(expect.arrayContaining(['new_follower', 'likes_grouped', 'critique_received', 'outfit_mutated', 'piece_survival']));
    // Sprint 4 : son pantalon est passé en G2 chez Yuki, qui n'a pas muté sa tenue à lui.
    expect(n.body.data.find((x: any) => x.type === 'piece_survival')).toMatchObject({ actors: [{ handle: yuki.handle }], data: { generation: 2, garmentName: PANTS, lineageOutfitId: g2.id } });
    const mutated = n.body.data.find((x: any) => x.type === 'outfit_mutated');
    expect(mutated.outfitId).toBe(g1.id);
    expect(mutated.deepLink).toBe(`mutation://outfits/${g1.id}/lineage`);
    expect(mutated.data).toMatchObject({ generation: 1, garmentName: PANTS, parentId: g0.id });
    expect(mutated.actors[0].handle).toBe(enzo.handle);
    // Enzo est notifié de la mutation de Yuki ; Yuki n'a rien reçu.
    expect((await call('GET', '/notifications', undefined, enzo.token)).body.data.map((x: any) => x.type)).toEqual(['outfit_mutated']);
    expect((await call('GET', '/notifications/unread-count', undefined, yuki.token)).body.count).toBe(0);

    const tree = await call('GET', `/outfits/${g0.id}/lineage`, undefined, luca.token);
    expect(tree.body.descendants.nodes.map((x: any) => [x.id, x.parentId])).toEqual([[g1.id, g0.id], [g2.id, g1.id]]);
    expect(tree.body.descendants.nodes[1].inheritedGarment.name).toBe(PANTS);
    expect(tree.body.stats.longestSurvivor.generations).toBe(3);

    expect((await call('POST', '/notifications/read', { ids: [mutated.id] }, luca.token)).status).toBe(204);
    expect((await call('GET', '/notifications/unread-count', undefined, luca.token)).body.count).toBe(4);
    await call('POST', '/notifications/read', {}, luca.token);
    expect((await call('GET', '/notifications/unread-count', undefined, luca.token)).body.count).toBe(0);
  });

  it('pagination de la descendance par curseur (B-026)', async () => {
    const p1 = await call('GET', `/outfits/${g0.id}/lineage?limit=1`);
    expect(p1.body.descendants.page.hasMore).toBe(true);
    const p2 = await call('GET', `/outfits/${g0.id}/lineage?limit=1&cursor=${p1.body.descendants.page.nextCursor}`);
    expect(p2.body.descendants.nodes.map((x: any) => x.id)).toEqual([g2.id]);
    expect(p2.body.descendants.page.hasMore).toBe(false);
  });

  it('fil des abonnements', async () => {
    const f = await call('GET', '/feed?mode=following', undefined, enzo.token);
    const ids = f.body.data.map((x: any) => x.outfit.id);
    expect(ids).toEqual(expect.arrayContaining([g0.id, g1.id]));
    expect(ids).not.toContain(g2.id);
    expect(f.body.data.find((x: any) => x.outfit.id === g0.id).reason).toBe('following');
  });

  it('blocage : invisibles des deux côtés, abonnement supprimé ; signalement sans doublon', async () => {
    expect((await call('PUT', `/users/${luca.id}/follow`, undefined, yuki.token)).status).toBe(200);
    expect((await call('PUT', `/users/${luca.id}/block`, undefined, yuki.token)).status).toBe(204);
    expect((await call('GET', `/users/${yuki.id}`, undefined, luca.token)).status).toBe(404);
    expect((await call('GET', `/outfits/${g2.id}`, undefined, luca.token)).status).toBe(404);
    expect((await call('PUT', `/outfits/${g0.id}/like`, undefined, yuki.token)).status).toBe(404);
    const feed = await call('GET', '/feed?limit=50', undefined, yuki.token);
    expect(feed.body.data.some((x: any) => x.outfit.author?.id === luca.id)).toBe(false);
    const tree = await call('GET', `/outfits/${g1.id}/lineage`, undefined, luca.token);
    expect(tree.body.descendants.nodes[0].status).toBe('locked');
    expect((await call('GET', `/users/${luca.id}`, undefined, enzo.token)).body.stats.followers).toBe(1);
    await call('DELETE', `/users/${luca.id}/block`, undefined, yuki.token);
    expect((await call('GET', `/outfits/${g2.id}`, undefined, luca.token)).status).toBe(200);

    const r1 = await call('POST', '/reports', { targetType: 'outfit', targetId: g0.id, reason: 'spam' }, yuki.token);
    expect(r1.status).toBe(202);
    const r2 = await call('POST', '/reports', { targetType: 'outfit', targetId: g0.id, reason: 'spam' }, yuki.token);
    expect(r2.body).toMatchObject({ reportId: r1.body.reportId, duplicate: true });
    expect((await call('POST', '/reports', { targetType: 'outfit', targetId: g0.id, reason: 'pas-une-raison' }, yuki.token)).status).toBe(400);
  });

  it('compte privé : demande d\'abonnement, contenu réservé, acceptation', async () => {
    const priv = await register('priv');
    await call('PATCH', '/me/profile', { isPrivate: true, bio: 'secret' }, priv.token);
    const o = await call('POST', '/outfits', { items: [at(pick('T-shirt heavyweight blanc'), 0), at(pick('Jean évasé brut'), 1), at(pick('Runners argent et gris'), 2)] }, priv.token);
    expect(o.body.visibility).toBe('followers');
    expect((await call('GET', `/outfits/${o.body.id}`, undefined, enzo.token)).status).toBe(404);
    expect((await call('GET', `/users/${priv.id}/outfits`, undefined, enzo.token)).status).toBe(403);
    expect((await call('GET', `/users/${priv.id}`, undefined, enzo.token)).body.profile.bio).toBeNull();
    expect((await call('PUT', `/users/${priv.id}/follow`, undefined, enzo.token)).body.status).toBe('pending');
    expect((await call('GET', `/users/${priv.id}`, undefined, enzo.token)).body.stats.followers).toBe(0);
    const req = await call('GET', '/me/follow-requests', undefined, priv.token);
    expect(req.body.data[0].user.id).toBe(enzo.id);
    expect((await call('POST', `/me/follow-requests/${enzo.id}/accept`, undefined, priv.token)).status).toBe(204);
    expect((await call('GET', `/outfits/${o.body.id}`, undefined, enzo.token)).status).toBe(200);
    expect((await call('GET', `/users/${priv.id}/outfits`, undefined, enzo.token)).body.data).toHaveLength(1);
    expect((await call('GET', `/outfits/${o.body.id}`, undefined, yuki.token)).status).toBe(404);
  });

  it('brouillons persistants, privés à leur auteur', async () => {
    const payload = { schemaVersion: 1, items: [{ garmentId: pick(PANTS), x: 0.5, y: 0.5, scale: 1, rotation: 0, z: 0, locked: true }], caption: 'wip' };
    const d = await call('POST', '/me/drafts', { parentOutfitId: g2.id, inheritedGarmentId: pick(PANTS), payload }, luca.token);
    expect(d.status).toBe(201);
    expect(d.body).toMatchObject({ parentOutfitId: g2.id, inheritedGarmentId: pick(PANTS), parentAvailable: true });
    const u = await call('PUT', `/me/drafts/${d.body.id}`, { parentOutfitId: g2.id, payload: { ...payload, caption: 'wip 2' } }, luca.token);
    expect(u.body.payload.caption).toBe('wip 2');
    expect((await call('GET', `/me/drafts/${d.body.id}`, undefined, enzo.token)).status).toBe(404);
    expect((await call('GET', '/me/drafts', undefined, luca.token)).body.data.map((x: any) => x.id)).toContain(d.body.id);
    expect((await call('POST', '/me/drafts', { payload: { items: [] } }, luca.token)).status).toBe(400);
    expect((await call('DELETE', `/me/drafts/${d.body.id}`, undefined, luca.token)).status).toBe(204);
    expect((await call('GET', `/me/drafts/${d.body.id}`, undefined, luca.token)).status).toBe(404);
  });

  it('import : refuse un fichier qui n\'est pas une image', async () => {
    const t = await call('POST', '/uploads', { kind: 'garment_cutout', mimeType: 'image/png', bytes: 10 }, luca.token);
    const put = await call('PUT', t.body.url.replace(/^\/v1/, ''), Buffer.from('pas une image'), luca.token, { 'content-type': 'image/png' });
    expect(put.status).toBe(422);
    expect((await call('PUT', t.body.url.replace(/^\/v1/, ''), Buffer.from('x'), enzo.token, { 'content-type': 'image/png' })).status).toBe(404);
  });
});
