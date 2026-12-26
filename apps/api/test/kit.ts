/** Outils communs aux essais de la 0.9 : vraie API, vraie base jetable, comptes fictifs. */
import 'reflect-metadata';
import { expect } from 'vitest';
import type { NestFastifyApplication } from '@nestjs/platform-fastify';
import type { PrismaService as Db } from '../dist/prisma.service';

process.env.RATE_LIMIT_FACTOR = '0';
export type User = { id: string; token: string; handle: string };

export class Kit {
  app!: NestFastifyApplication;
  db!: Db;
  G: any[] = [];
  private n = 0;
  private readonly run = Date.now().toString(36);
  constructor(private readonly prefix: string) {}

  async start() {
    const { createApp } = await import('../dist/app.factory');
    const { PrismaService } = await import('../dist/prisma.service');
    this.db = new PrismaService();
    this.app = await createApp(false);
    await this.app.init();
    await this.app.getHttpAdapter().getInstance().ready();
    this.G = (await this.call('GET', '/catalog/garments?limit=200')).body.data;
  }
  async stop() { await this.app?.close(); await this.db?.$disconnect(); }

  async call(method: string, url: string, token?: string, body?: unknown, headers: Record<string, string> = {}) {
    const res = await this.app.inject({ method: method as any, url: `/v1${url}`, payload: body as any, headers: { ...(token ? { authorization: `Bearer ${token}` } : {}), ...headers } });
    return { status: res.statusCode, body: res.body ? JSON.parse(res.body) : null };
  }
  async register(universes: string[] = []): Promise<User> {
    const handle = `${this.prefix}${++this.n}_${this.run}`;
    const r = await this.call('POST', '/auth/register', undefined, { email: `${handle}@test.invalid`, handle, password: 'mot-de-passe-solide', birthDate: '2002-03-10', acceptedTermsVersion: '2026-12', universes });
    expect(r.status, JSON.stringify(r.body)).toBe(201);
    return { id: r.body.me.user.id, token: r.body.tokens.accessToken, handle };
  }
  crew(k: number) { return Promise.all(Array.from({ length: k }, () => this.register())); }

  /** Une pièce du catalogue de cette famille, hors `not` ; `skip` en écarte autant d'autres. */
  other(family: string, not: string[] = [], skip = 0) { return this.G.filter((g) => g.family === family && !not.includes(g.id))[skip].id as string; }
  items(ids: string[]) { return ids.map((garmentId, z) => ({ garmentId, transform: { x: 0.5, y: 0.5, scale: 1, rotation: 0, z } })); }
  async root(u: User, ids?: string[]) {
    const r = await this.call('POST', '/outfits', u.token, { items: this.items(ids ?? ['TOP', 'BOTTOM', 'FOOTWEAR'].map((f) => this.other(f))) });
    expect(r.status, JSON.stringify(r.body)).toBe(201);
    return r.body;
  }
  /** Mute `parent` en gardant la pièce de cette famille ; tout le reste change. */
  tryMutate(u: User, parent: any, family = 'BOTTOM', extra = {}, headers: Record<string, string> = {}) {
    const used = parent.items.map((i: any) => i.garment.id);
    const kept = parent.items.find((i: any) => i.garment.family === family).garment;
    const ids = ['TOP', 'BOTTOM', 'FOOTWEAR'].map((f) => (f === family ? kept.id : this.other(f, used)));
    if (family === 'OUTERWEAR') ids.push(kept.id);
    return this.call('POST', `/outfits/${parent.id}/mutations`, u.token, { items: this.items(ids), inheritedGarmentId: kept.id, ...extra }, headers);
  }
  async mutate(u: User, parent: any, family = 'BOTTOM') {
    const r = await this.tryMutate(u, parent, family);
    expect(r.status, JSON.stringify(r.body)).toBe(201);
    return r.body;
  }
  pieceOf(outfit: any, family = 'BOTTOM') { return outfit.items.find((i: any) => i.garment.family === family).originItemId as string; }
  block(a: User, b: User) { return this.call('PUT', `/users/${b.id}/block`, a.token); }
}
