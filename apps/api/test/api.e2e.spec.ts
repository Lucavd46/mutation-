/**
 * Tests d'intégration de bout en bout : Nest + Fastify (inject) + PostgreSQL réel avec les
 * triggers d'intégrité de l'agent 09. Prérequis : base migrée + catalogue seedé (DATABASE_URL).
 */
import 'reflect-metadata';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { NestFastifyApplication } from '@nestjs/platform-fastify';
import { createApp } from '../dist/app.factory';
import { PrismaService } from '../dist/prisma.service';

let app: NestFastifyApplication;
let db: PrismaService;
const run = Date.now().toString(36);

async function call(method: 'GET' | 'POST', url: string, body?: unknown, token?: string) {
  const res = await app.inject({
    method, url: `/v1${url}`, payload: body as object,
    headers: token ? { authorization: `Bearer ${token}` } : {},
  });
  return { status: res.statusCode, body: res.body ? JSON.parse(res.body) : null, headers: res.headers };
}

async function register(name: string) {
  const r = await call('POST', '/auth/register', {
    email: `${name}.${run}@test.invalid`, password: 'mot-de-passe-solide', handle: `${name}_${run}`.slice(0, 24),
    birthDate: '2004-05-17', acceptedTermsVersion: '2026-12', universes: ['workwear', 'archive'],
  });
  expect(r.status).toBe(201);
  return { token: r.body.tokens.accessToken as string, refresh: r.body.tokens.refreshToken as string, id: r.body.me.user.id as string, email: `${name}.${run}@test.invalid` };
}

let G: Record<string, { id: string; family: string }> = {};
const pick = (name: string) => { const g = Object.values(G).find((x: any) => x.name === name); if (!g) throw new Error(name); return g.id; };
const items = (...names: string[]) => names.map((n, i) => ({ garmentId: pick(n), transform: { x: 0.5, y: 0.2 + i * 0.2, scale: 1, rotation: 0, z: i } }));

beforeAll(async () => {
  db = new PrismaService();
  app = await createApp(false);
  await app.init();
  await app.getHttpAdapter().getInstance().ready();
  const cat = await call('GET', '/catalog/garments?limit=200');
  G = Object.fromEntries(cat.body.data.map((g: any) => [g.id, g]));
});
afterAll(async () => { await app?.close(); await db?.$disconnect(); });

describe('système', () => {
  it('GET /health répond avec la base', async () => {
    const r = await call('GET', '/health');
    expect(r.status).toBe(200);
    expect(r.body).toMatchObject({ status: 'ok', db: 'ok' });
  });
  it('rend le catalogue complet sur deux pages sans doublon et garde les filtres', async () => {
    const first = (await call('GET', '/catalog/garments')).body;
    expect(first.data).toHaveLength(100);
    expect(first.page.hasMore).toBe(true);
    const last = (await call('GET', '/catalog/garments?cursor=' + first.page.nextCursor)).body;
    expect(last.page).toEqual({ hasMore: false, nextCursor: null });
    const combined = [...first.data, ...last.data];
    expect(combined.map(g => g.id)).toEqual(Object.keys(G));
    expect(new Set(combined.map(g => g.id)).size).toBe(200);
    const shoes = (await call('GET', '/catalog/garments?family=FOOTWEAR&limit=3')).body;
    expect(shoes.data).toHaveLength(3);
    const page = (await call('GET', '/catalog/garments?family=FOOTWEAR&limit=3&cursor=' + shoes.page.nextCursor)).body;
    expect([...shoes.data, ...page.data].map(g => g.id)).toEqual(
      combined.filter(g => g.family === 'FOOTWEAR').slice(0, 6).map(g => g.id));
  });

  it('rejette une limite ou un curseur incorrect', async () => {
    for (const q of ['limit=201', 'limit=0', 'limit=1.5', 'cursor=incorrect']) {
      expect((await call('GET', '/catalog/garments?' + q)).status).toBe(400);
    }
  });

  it('sert les photos du catalogue', async () => {
    const g: any = Object.values(G)[0];
    const res = await app.inject({ method: 'GET', url: g.image.variants.medium });
    expect(res.statusCode).toBe(200);
    expect(res.headers['content-type']).toMatch(/image\//);
  });
});

describe('robustesse', () => {
  it('id non UUID → 404, pas 500', async () => {
    expect((await call('GET', '/outfits/abc/mutations')).status).toBe(404);
    expect((await call('GET', '/outfits/abc')).status).toBe(404);
  });
  it('/static ne sert que des images existantes', async () => {
    for (const url of ['/static/', '/static/garments', '/static/garments/CREDITS.md', '/static/../package.json']) {
      const res = await app.inject({ method: 'GET', url });
      expect(res.statusCode).toBe(404);
    }
  });
});

describe('comptes', () => {
  it('inscription, refus des doublons et des moins de 15 ans', async () => {
    const a = await register('ana');
    const me = await call('GET', '/me', undefined, a.token);
    expect(me.status).toBe(200);
    expect(me.body.user.handle).toBe(`ana_${run}`);
    expect(me.body.profile.universes).toEqual(['workwear', 'archive']);
    const dup = await call('POST', '/auth/register', { email: a.email, password: 'mot-de-passe-solide', handle: `other_${run}`, birthDate: '2000-01-01', acceptedTermsVersion: '2026-12' });
    expect(dup.status).toBe(409);
    expect(dup.body.code).toBe('EMAIL_TAKEN');
    const young = new Date(); young.setUTCFullYear(young.getUTCFullYear() - 14);
    const kid = await call('POST', '/auth/register', { email: `kid.${run}@test.invalid`, password: 'mot-de-passe-solide', handle: `kid_${run}`, birthDate: young.toISOString().slice(0, 10), acceptedTermsVersion: '2026-12' });
    expect(kid.status).toBe(422);
    expect(kid.body.code).toBe('AGE_BELOW_MINIMUM');
    expect(kid.headers['content-type']).toContain('application/problem+json');
  });

  it('connexion, mauvais mot de passe, rotation et réutilisation du refresh token', async () => {
    const a = await register('bob');
    expect((await call('POST', '/auth/login', { email: a.email, password: 'faux-mot-de-passe' })).status).toBe(401);
    const ok = await call('POST', '/auth/login', { email: a.email.toUpperCase(), password: 'mot-de-passe-solide' });
    expect(ok.status).toBe(200);
    const r1 = await call('POST', '/auth/refresh', { refreshToken: ok.body.tokens.refreshToken });
    expect(r1.status).toBe(200);
    const reuse = await call('POST', '/auth/refresh', { refreshToken: ok.body.tokens.refreshToken });
    expect(reuse.status).toBe(401);
    expect(reuse.body.code).toBe('REFRESH_TOKEN_REUSED');
    // la famille entière est révoquée
    expect((await call('POST', '/auth/refresh', { refreshToken: r1.body.refreshToken })).status).toBe(401);
  });

  it('deux rafraîchissements simultanés du même jeton : un seul réussit', async () => {
    const a = await register('race');
    const [r1, r2] = await Promise.all([
      call('POST', '/auth/refresh', { refreshToken: a.refresh }),
      call('POST', '/auth/refresh', { refreshToken: a.refresh }),
    ]);
    expect([r1.status, r2.status].sort()).toEqual([200, 401]);
  });

  it('refuse une date de naissance impossible', async () => {
    const r = await call('POST', '/auth/register', { email: `date.${run}@test.invalid`, password: 'mot-de-passe-solide', handle: `date_${run}`, birthDate: '2008-02-30', acceptedTermsVersion: '2026-12' });
    expect(r.status).toBe(400);
  });

  it('isMinor reste vrai jusqu\'à la fin du mois des 18 ans (seuls année et mois sont gardés)', async () => {
    const { AuthService } = await import('../dist/auth/auth.service');
    expect(AuthService.isMinor(new Date('2008-12-01'), new Date('2026-12-10'))).toBe(true);
    expect(AuthService.isMinor(new Date('2008-12-01'), new Date('2027-01-01'))).toBe(false);
    expect(AuthService.isMinor(new Date('2008-11-01'), new Date('2026-12-10'))).toBe(false);
  });

  it('refuse une publication sans jeton', async () => {
    const r = await call('POST', '/outfits', { items: [] });
    expect(r.status).toBe(401);
  });
});

describe('tenues, mutations et arbre généalogique (D-002, triggers SQL)', () => {
  let a: any, b: any, c: any, root: any, g1: any;

  beforeAll(async () => { a = await register('kofi'); b = await register('nadia'); c = await register('tomo'); });

  it('publie une tenue racine G0 avec un code de lignée', async () => {
    const before = await db.garment.findUniqueOrThrow({ where: { id: pick('Cargo beige') } });
    const r = await call('POST', '/outfits', { items: items('Veste de travail bleue', 'Cargo beige', 'Baskets montantes blanc et gris', 'Casquette 5-panel noire'), caption: 'Racine de test', styleTags: ['workwear'] }, a.token);
    expect(r.status).toBe(201);
    root = r.body;
    expect(root.generation).toBe(0);
    expect(root.parentId).toBeNull();
    expect(root.lineageCode).toMatch(/^MT-[0-9A-Z]{4,8}$/);
    expect(root.items).toHaveLength(4);
    expect(root.items.filter((i: any) => i.role === 'principal')).toHaveLength(3);
    // compteur tenu par le trigger : +1 exactement (pas de double comptage par l'API)
    const after = await db.garment.findUniqueOrThrow({ where: { id: pick('Cargo beige') } });
    expect(after.usesCount - before.usesCount).toBe(1);
  });

  it('refuse une composition sans chaussures (MU012)', async () => {
    const r = await call('POST', '/outfits', { items: items('T-shirt heavyweight blanc', 'Cargo beige', 'Jean évasé brut') }, a.token);
    expect(r.status).toBe(422);
    expect(r.body.code).toBe('OUTFIT_COMPOSITION_INVALID');
    expect(r.body.sqlState).toBe('MU012');
  });

  it('un autre utilisateur mute la racine en gardant exactement 1 pièce', async () => {
    const r = await call('POST', `/outfits/${root.id}/mutations`, { items: items('Hoodie heavyweight gris anthracite', 'Cargo beige', 'Runners argent et gris'), inheritedGarmentId: pick('Cargo beige') }, b.token);
    expect(r.status).toBe(201);
    g1 = r.body;
    expect(r.headers.location).toBe(`/v1/outfits/${g1.id}`);
    expect(g1.generation).toBe(1);
    expect(g1.parentId).toBe(root.id);
    expect(g1.rootId).toBe(root.id);
    expect(g1.lineageCode).toBe(root.lineageCode);
    expect(g1.inherited.garment.name).toBe('Cargo beige');
    expect(g1.inherited.fromAuthor.handle).toBe(`kofi_${run}`);
    expect(g1.items.find((i: any) => i.isInherited).survivalStreak).toBe(1);
  });

  it('1 mutation par utilisateur et par parent (409)', async () => {
    const r = await call('POST', `/outfits/${root.id}/mutations`, { items: items('Pull torsadé beige', 'Cargo beige', 'Derby en cuir marron'), inheritedGarmentId: pick('Cargo beige') }, b.token);
    expect(r.status).toBe(409);
    expect(r.body.code).toBe('MUTATION_ALREADY_EXISTS');
    const seen = await call('GET', `/outfits/${root.id}`, undefined, b.token);
    expect(seen.body.viewer).toMatchObject({ canMutate: false, myMutationId: g1.id, cannotMutateReason: 'own_limit_reached' });
  });

  it('refuse de garder 2 pièces principales du parent (MU024)', async () => {
    const r = await call('POST', `/outfits/${root.id}/mutations`, { items: items('Veste de travail bleue', 'Cargo beige', 'Derby en cuir marron'), inheritedGarmentId: pick('Cargo beige') }, c.token);
    expect(r.status).toBe(422);
    expect(r.body.code).toBe('MUTATION_TOO_MANY_INHERITED');
  });

  it('refuse de garder un accessoire', async () => {
    const r = await call('POST', `/outfits/${root.id}/mutations`, { items: items('Pull torsadé beige', 'Jean évasé brut', 'Derby en cuir marron', 'Casquette 5-panel noire'), inheritedGarmentId: pick('Casquette 5-panel noire') }, c.token);
    expect(r.status).toBe(422);
    expect(r.body.code).toBe('MUTATION_INHERITED_NOT_PRINCIPAL');
  });

  it('G2 : la pièce survit une génération de plus', async () => {
    const r = await call('POST', `/outfits/${g1.id}/mutations`, { items: items('Pull torsadé beige', 'Cargo beige', 'Derby en cuir marron'), inheritedGarmentId: pick('Cargo beige') }, c.token);
    expect(r.status).toBe(201);
    expect(r.body.generation).toBe(2);
    expect(r.body.items.find((i: any) => i.isInherited).survivalStreak).toBe(2);
  });

  it('arbre généalogique complet depuis la racine', async () => {
    const r = await call('GET', `/outfits/${root.id}/lineage`);
    expect(r.status).toBe(200);
    expect(r.body.focus.id).toBe(root.id);
    expect(r.body.ancestors).toEqual([]);
    expect(r.body.descendants.nodes.map((n: any) => n.generation)).toEqual([1, 2]);
    expect(r.body.descendants.nodes[1].parentId).toBe(g1.id);
    expect(r.body.stats).toMatchObject({ descendants: 2, maxGeneration: 2, distinctStylists: 3, branches: 1 });
    expect(r.body.stats.longestSurvivor.garment.name).toBe('Cargo beige');
    expect(r.body.stats.longestSurvivor.generations).toBe(3);
    const fromLeaf = await call('GET', `/outfits/${r.body.descendants.nodes[1].id}/lineage`);
    expect(fromLeaf.body.ancestors.map((n: any) => n.id)).toEqual([root.id, g1.id]);
    const counters = await call('GET', `/outfits/${root.id}`);
    expect(counters.body.counters).toMatchObject({ children: 1, descendants: 2 });
  });

  it('fil et tenues de l\'utilisateur', async () => {
    const feed = await call('GET', '/feed?limit=50');
    expect(feed.status).toBe(200);
    expect(feed.body.data.map((f: any) => f.outfit.id)).toContain(root.id);
    const page2 = feed.body.page.hasMore ? await call('GET', `/feed?limit=50&cursor=${feed.body.page.nextCursor}`) : null;
    if (page2) expect(page2.status).toBe(200);
    const mine = await call('GET', '/me/outfits', undefined, b.token);
    expect(mine.body.data.map((o: any) => o.id)).toEqual([g1.id]);
  });
});
