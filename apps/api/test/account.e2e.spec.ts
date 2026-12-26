/** Avant la bêta (B-046) : suppression du compte et mot de passe oublié. Vraie base, vrai échange SMTP local. */
import 'reflect-metadata';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { NestFastifyApplication } from '@nestjs/platform-fastify';
import { createRequire } from 'node:module';
import { existsSync, mkdtempSync, rmSync } from 'node:fs';
import { createServer, type AddressInfo, type Server } from 'node:net';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import sharp from 'sharp';
import type { PrismaService as Db } from '../dist/prisma.service';
import type { AccountPurge as Purge } from '../dist/auth/account';

const uploads = mkdtempSync(join(tmpdir(), 'mutation-uploads-'));
process.env.UPLOAD_DIR = uploads;
process.env.RATE_LIMIT_FACTOR = '0';
const PWD = 'mot-de-passe-solide';

let app: NestFastifyApplication;
let db: Db;
let purge: Purge;
let G: any[] = [];
let smtp: Server;
const mails: { to: string; subject: string; text: string; html: string; raw: string }[] = [];
const run = Date.now().toString(36);
let n = 0;
type User = { id: string; token: string; refresh: string; handle: string; email: string };

/** Ce qu'une messagerie affiche : objet et parties décodés. */
function parse(to: string, raw: string) {
  const bytes = (s: string) => s.replace(/=([0-9A-F]{2})/g, (_, h) => String.fromCharCode(parseInt(h, 16)));
  const utf8 = (s: string) => Buffer.from(s, 'latin1').toString('utf8');
  const part = (type: string) => {
    const m = new RegExp(`Content-Type: text/${type}[^]*?Content-Transfer-Encoding: (\\S+)\\n\\n([^]*?)\\n----`).exec(raw);
    if (!m) return '';
    return m[1] === 'base64' ? Buffer.from(m[2], 'base64').toString('utf8') : m[1] === 'quoted-printable' ? utf8(bytes(m[2].replace(/=\n/g, ''))) : m[2];
  };
  const subject = /^Subject: ([^]*?)\n(?! )/m.exec(raw)![1].replace(/\n /g, '')
    .replace(/=\?UTF-8\?B\?(.*?)\?=/gi, (_, x) => Buffer.from(x, 'base64').toString('utf8'))
    .replace(/=\?UTF-8\?Q\?(.*?)\?=/gi, (_, x) => utf8(bytes(x.replace(/_/g, ' '))));
  return { to, subject, text: part('plain'), html: part('html'), raw };
}
/** Serveur SMTP minimal : assez pour que le vrai client y dépose ses messages. */
function smtpServer() {
  return createServer((s) => {
    let to = '', data: string | null = null, buf = '';
    s.write('220 test\r\n');
    s.on('error', () => undefined);
    s.on('data', (chunk) => {
      buf += chunk;
      for (let i = buf.indexOf('\r\n'); i >= 0; i = buf.indexOf('\r\n')) {
        const line = buf.slice(0, i); buf = buf.slice(i + 2);
        if (data !== null) {
          if (line === '.') { mails.push(parse(to, data)); data = null; s.write('250 ok\r\n'); } else data += `${line}\n`;
        } else if (/^EHLO|^HELO/i.test(line)) s.write('250 test\r\n');
        else if (/^RCPT TO:<(.+)>/i.test(line)) { to = /<(.+?)>/.exec(line)![1]; s.write('250 ok\r\n'); }
        else if (/^DATA/i.test(line)) { data = ''; s.write('354 go\r\n'); }
        else if (/^QUIT/i.test(line)) { s.write('221 bye\r\n'); s.end(); }
        else s.write('250 ok\r\n');
      }
    });
  });
}
async function call(method: string, url: string, token?: string, body?: unknown, headers: Record<string, string> = {}) {
  const res = await app.inject({ method: method as any, url: `/v1${url}`, payload: body as any, headers: { ...(token ? { authorization: `Bearer ${token}` } : {}), ...headers } });
  let parsed: any = null;
  try { parsed = res.body ? JSON.parse(res.body) : null; } catch { parsed = res.body; }
  return { status: res.statusCode, body: parsed };
}
async function register(): Promise<User> {
  const handle = `a${++n}_${run}`; const email = `${handle}@test.invalid`;
  const r = await call('POST', '/auth/register', undefined, { email, handle, password: PWD, birthDate: '2002-03-10', acceptedTermsVersion: '2026-12' });
  expect(r.status).toBe(201);
  return { id: r.body.me.user.id, token: r.body.tokens.accessToken, refresh: r.body.tokens.refreshToken, handle, email };
}
const many = async (k: number) => { const out: User[] = []; for (let i = 0; i < k; i++) out.push(await register()); return out; };
const login = (u: User, password = PWD, extra = {}) => call('POST', '/auth/login', undefined, { email: u.email, password, ...extra });
const fam = (f: string, i = 0) => G.filter((g) => g.family === f)[i].id as string;
const items = (ids: string[]) => ids.map((garmentId, z) => ({ garmentId, transform: { x: 0.5, y: 0.5, scale: 1, rotation: 0, z } }));
const ok = (r: { status: number; body: any }, status = 201) => { expect(r.status, JSON.stringify(r.body)).toBe(status); return r.body; };
const publish = async (u: User, ids: string[]) => ok(await call('POST', '/outfits', u.token, { items: items(ids) }));
const mutate = async (u: User, parent: string, keep: string, ids: string[]) => ok(await call('POST', `/outfits/${parent}/mutations`, u.token, { items: items(ids), inheritedGarmentId: keep }));
async function photo(u: User, name: string) {
  const png = await sharp({ create: { width: 30, height: 30, channels: 3, background: '#335577' } }).png().toBuffer();
  const t = ok(await call('POST', '/uploads', u.token, { kind: 'garment_cutout', mimeType: 'image/png' }));
  ok(await call('PUT', t.url.slice(3), u.token, png, { 'content-type': 'image/png' }), 200);
  const g = ok(await call('POST', '/me/wardrobe', u.token, { uploadId: t.upload.id, name, category: 'tshirt', acceptedContentLicense: true }));
  return { id: g.id as string, media: `/media/${t.upload.id}`, file: join(uploads, 'u', u.id, `${t.upload.id}.webp`) };
}
const remove = (u: User, password = PWD) => call('DELETE', '/me', u.token, { password });
/** Le délai de 30 jours est passé. */
const expire = (u: User) => db.user.update({ where: { id: u.id }, data: { deletionScheduledFor: new Date(Date.now() - 1000) } });
async function mailTo(u: User, subject: string) {
  for (let i = 0; i < 100; i++) {
    const m = mails.filter((x) => x.to === u.email && x.subject === subject).pop();
    if (m) return m;
    await new Promise((r) => setTimeout(r, 30));
  }
  throw new Error(`Pas de message « ${subject} » pour ${u.email}`);
}
async function askCode(u: User) {
  mails.length = 0;
  ok(await call('POST', '/auth/password/forgot', undefined, { email: u.email.toUpperCase() }), 202);
  return /^([0-9A-Z]{4}-[0-9A-Z]{4})$/m.exec((await mailTo(u, 'Ton code MUTATION')).text)![1];
}
const reset = (email: string, code: string, newPassword = 'nouveau-mot-de-passe') => call('POST', '/auth/password/reset', undefined, { email, code, newPassword });

beforeAll(async () => {
  smtp = smtpServer();
  await new Promise<void>((r) => smtp.listen(0, '127.0.0.1', r));
  process.env.SMTP_URL = `smtp://127.0.0.1:${(smtp.address() as AddressInfo).port}/?ignoreTLS=true`;
  // Chargés comme le fait l'application : mêmes classes, donc mêmes jetons d'injection.
  const load = createRequire(import.meta.url);
  const { createApp } = load('../dist/app.factory');
  const { PrismaService } = load('../dist/prisma.service');
  const { AccountPurge } = load('../dist/auth/account');
  app = await createApp(false);
  await app.init();
  await app.getHttpAdapter().getInstance().ready();
  db = app.get(PrismaService);
  purge = app.get(AccountPurge);
  G = (await call('GET', '/catalog/garments?limit=200')).body.data;
});
afterAll(async () => {
  await app?.close();
  smtp?.close();
  delete process.env.SMTP_URL;
  rmSync(uploads, { recursive: true, force: true });
});

describe('Mot de passe oublié', () => {
  it('code reçu par e-mail : nouveau mot de passe, appareils déconnectés, code à usage unique', async () => {
    const u = await register();
    const code = await askCode(u);
    // Recopié à la main : minuscules, espaces, lettre O pour zéro.
    const typed = code.toLowerCase().replace('-', ' ').replace(/0/g, 'o').replace(/1/g, 'l');
    ok(await reset(u.email, typed), 204);
    expect((await login(u)).status).toBe(401);
    ok(await login(u, 'nouveau-mot-de-passe'), 200);
    expect((await call('POST', '/auth/refresh', undefined, { refreshToken: u.refresh })).status).toBe(401);
    expect((await reset(u.email, code, 'encore-un-autre-mdp')).body.code).toBe('RESET_CODE_INVALID');
    await mailTo(u, 'Ton mot de passe MUTATION a changé');
    expect((await db.passwordReset.count({ where: { userId: u.id } }))).toBe(0);
  });

  it('e-mail inconnu, code faux, périmé ou épuisé : même réponse, rien d\'envoyé à un inconnu', async () => {
    const u = await register();
    mails.length = 0;
    ok(await call('POST', '/auth/password/forgot', undefined, { email: `inconnu_${run}@test.invalid` }), 202);
    const code = await askCode(u);
    expect(mails.map((m) => m.to)).toEqual([u.email]);
    const strip = ({ instance: _i, ...rest }: any) => rest;
    const unknown = await reset(`inconnu_${run}@test.invalid`, code);
    const wrong = await reset(u.email, '0000-0000');
    expect(strip(unknown.body)).toEqual(strip(wrong.body));
    expect(unknown.status).toBe(422);
    // En base : jamais le code en clair.
    const row = await db.passwordReset.findUniqueOrThrow({ where: { userId: u.id } });
    expect(row.codeHash).not.toContain(code.replace('-', ''));
    // Cinq essais, même simultanés, puis le bon code ne marche plus.
    await Promise.all(Array.from({ length: 12 }, () => reset(u.email, '0000-0000')));
    expect((await reset(u.email, code)).body.code).toBe('RESET_CODE_INVALID');
    const second = await askCode(u);
    await db.passwordReset.update({ where: { userId: u.id }, data: { expiresAt: new Date(Date.now() - 1000) } });
    expect((await reset(u.email, second)).status).toBe(422);
    ok(await login(u), 200);
  });

  it('un nouveau code remplace l\'ancien ; deux envois simultanés du même code : un seul passe', async () => {
    const u = await register();
    const first = await askCode(u);
    const second = await askCode(u);
    expect((await reset(u.email, first)).status).toBe(422);
    const twice = await Promise.all([reset(u.email, second, 'premier-nouveau-mdp'), reset(u.email, second, 'second-nouveau-mdp')]);
    expect(twice.map((r) => r.status).sort()).toEqual([204, 422]);
    expect((await call('POST', '/auth/password/reset', undefined, { email: u.email, code: second, newPassword: 'court' })).status).toBe(400);
  });

  it('valable 15 minutes, pour son compte seulement, et plus jamais après un changement', async () => {
    const [u, other] = await many(2);
    const code = await askCode(u);
    const row = () => db.passwordReset.findUniqueOrThrow({ where: { userId: u.id } });
    expect(Math.round(((await row()).expiresAt.getTime() - Date.now()) / 60_000)).toBe(15);
    await askCode(other);
    expect((await reset(other.email, code)).body.code).toBe('RESET_CODE_INVALID');
    // Une seconde avant l'échéance il sert encore ; une seconde après, non.
    await db.passwordReset.update({ where: { userId: u.id }, data: { expiresAt: new Date(Date.now() - 1000) } });
    expect((await reset(u.email, code)).body.code).toBe('RESET_CODE_INVALID');
    ok(await login(u), 200);
    await db.passwordReset.update({ where: { userId: u.id }, data: { expiresAt: new Date(Date.now() + 1000) } });
    ok(await reset(u.email, code), 204);
    // Même en remettant la ligne en base à la main, le code consommé a disparu.
    expect(await db.passwordReset.count({ where: { userId: u.id } })).toBe(0);
    expect((await reset(u.email, code)).status).toBe(422);
    // Un code périmé est balayé avec la purge.
    await askCode(u);
    await db.passwordReset.update({ where: { userId: u.id }, data: { expiresAt: new Date(Date.now() - 1000) } });
    await purge.run();
    expect(await db.passwordReset.count({ where: { userId: u.id } })).toBe(0);
  });

  it('ni la réponse ni le temps de réponse ne disent si un e-mail a un compte', async () => {
    const u = await register();
    const raw = (url: string, body: unknown) => app.inject({ method: 'POST', url: `/v1${url}`, payload: body as any });
    const same = async (url: string, body: (email: string) => unknown) => {
      const [a, b] = [await raw(url, body(u.email)), await raw(url, body(`absent_${run}@test.invalid`))];
      const keep = (r: typeof a) => ({ status: r.statusCode, body: r.body, headers: Object.keys(r.headers).sort(), length: r.headers['content-length'] });
      expect(keep(a)).toEqual(keep(b));
      // Mesures alternées, médianes : l'écart doit rester sous le bruit d'un réseau local.
      const t: [number[], number[]] = [[], []];
      for (let i = 0; i < 40; i++) for (const [k, email] of [u.email, `absent${i}_${run}@test.invalid`].entries()) { const s = performance.now(); await raw(url, body(email)); t[k].push(performance.now() - s); }
      const median = (x: number[]) => x.sort((m, n) => m - n)[x.length >> 1];
      return Math.abs(median(t[0]) - median(t[1]));
    };
    const gaps = {
      demande: await same('/auth/password/forgot', (email) => ({ email })),
      code: await same('/auth/password/reset', (email) => ({ email, code: '0000-0000', newPassword: 'nouveau-mot-de-passe' })),
      connexion: await same('/auth/login', (email) => ({ email, password: 'pas-le-bon-mdp' })),
    };
    console.info('Écart médian (ms)', JSON.stringify(gaps));
    expect(gaps.demande).toBeLessThan(5);
    expect(gaps.code).toBeLessThan(5);
    expect(gaps.connexion).toBeLessThan(15); // argon2 des deux côtés
  });

  it('messages : aux couleurs de MUTATION, lisibles sans HTML, sans rien de distant ni code sur l\'écran verrouillé', async () => {
    const u = await register();
    const code = await askCode(u);
    const m = await mailTo(u, 'Ton code MUTATION');
    expect(m.html).toContain(code);
    expect(m.html).toContain('MUTATION');
    expect(m.html).not.toMatch(/https?:|src=|url\(|<a /i);
    expect(m.subject).not.toContain(code);
    expect(/<div style="display:none[^>]*>([^<]*)/.exec(m.html)![1]).not.toContain(code);
    expect(m.raw).toMatch(/^Auto-Submitted: auto-generated$/m);
    expect(m.text).toMatch(/15 minutes/);
  });

  it('SMTP_URL : chiffrement imposé hors de la machine, configuration refusée sans dévoiler la clé', () => {
    const { smtpOptions } = createRequire(import.meta.url)('../dist/auth/mailer');
    expect(smtpOptions('smtp://mail:1025')).toEqual({ url: 'smtp://mail:1025', host: 'mail:1025' });
    expect(smtpOptions('smtps://moi%40exemple.fr:cle@smtp-relay.brevo.com:465').host).toBe('smtp-relay.brevo.com:465');
    expect(smtpOptions('smtp://moi%40exemple.fr:cle@smtp-relay.brevo.com:587').url).toMatch(/requireTLS=true$/);
    for (const bad of ['smtp-relay.brevo.com', 'https://moi:cle-secrete@smtp-relay.brevo.com']) {
      let message = '';
      try { smtpOptions(bad); } catch (e) { message = (e as Error).message; }
      expect(message).toMatch(/SMTP_URL/);
      expect(message).not.toContain('cle-secrete');
    }
  });
});

describe('Suppression du compte', () => {
  it('mot de passe exigé ; invisible et déconnecté tout de suite ; rétabli à la connexion', async () => {
    const [u, other] = await many(2);
    const look = await publish(u, [fam('TOP'), fam('BOTTOM'), fam('FOOTWEAR')]);
    expect((await call('DELETE', '/me', undefined, { password: PWD })).status).toBe(401);
    expect((await remove(u, 'pas-le-bon')).body.code).toBe('PASSWORD_INCORRECT');
    expect((await call('GET', '/me', u.token)).status).toBe(200);
    mails.length = 0;
    const { scheduledFor } = ok(await remove(u), 202);
    expect(Math.round((new Date(scheduledFor).getTime() - Date.now()) / 86400000)).toBe(30);
    expect((await mailTo(u, 'Suppression de ton compte MUTATION')).text).toMatch(/connecte-toi/);
    expect((await call('GET', '/me', u.token)).status).toBe(401);
    expect((await call('GET', '/feed', u.token)).status).toBe(401);
    expect((await call('POST', '/auth/refresh', undefined, { refreshToken: u.refresh })).status).toBe(403);
    expect((await call('GET', `/users/${u.id}`, other.token)).status).toBe(404);
    expect((await call('GET', `/outfits/${look.id}`, other.token)).status).toBe(404);
    // Pas encore l'échéance : la purge n'y touche pas.
    await purge.run();
    expect((await login(u, 'pas-le-bon')).body.code).toBe('INVALID_CREDENTIALS');
    const pending = await login(u);
    expect([pending.status, pending.body.code, pending.body.scheduledFor]).toEqual([403, 'ACCOUNT_PENDING_DELETION', scheduledFor]);
    const back = ok(await login(u, PWD, { cancelDeletion: true }), 200);
    expect(back.me.pendingDeletionAt).toBeNull();
    await mailTo(u, 'Ton compte MUTATION est rétabli');
    ok(await call('GET', `/outfits/${look.id}`, other.token), 200);
    await purge.run();
    ok(await login(u), 200);
  });

  it('échéance passée : tout est effacé, les lignées des autres tiennent, les photos disparaissent', async () => {
    const [u, a, b, c] = await many(4);
    const worn = await photo(u, `Pull de Camille ${run}`); const unused = await photo(u, 'Jamais portée');
    // u introduit sa photo ; b l'hérite, puis c.
    const root = await publish(u, [worn.id, fam('BOTTOM'), fam('FOOTWEAR')]);
    const g1 = await mutate(b, root.id, worn.id, [worn.id, fam('BOTTOM', 1), fam('FOOTWEAR', 1)]);
    const g2 = await mutate(c, g1.id, worn.id, [worn.id, fam('BOTTOM', 2), fam('FOOTWEAR', 2)]);
    // u mute aussi une tenue de a (feuille), l'aime, s'abonne, réagit, signale.
    const other = await publish(a, [fam('TOP', 1), fam('BOTTOM'), fam('FOOTWEAR')]);
    const leaf = await mutate(u, other.id, fam('BOTTOM'), [fam('TOP', 2), fam('BOTTOM'), fam('FOOTWEAR', 1)]);
    ok(await call('PUT', `/outfits/${other.id}/like`, u.token), 204);
    ok(await call('PUT', `/outfits/${other.id}/like`, b.token), 204);
    ok(await call('PUT', `/users/${a.id}/follow`, u.token), 200);
    ok(await call('POST', '/reports', u.token, { targetType: 'outfit', targetId: other.id, reason: 'spam' }), 202);
    ok(await call('POST', '/me/collections', u.token, { title: 'Privée' }));
    ok(await call('GET', worn.media, b.token), 200);
    const mine = root.items.find((i: any) => i.garment.id === worn.id).originItemId;

    ok(await remove(u), 202);
    await expire(u);
    expect((await login(u, PWD, { cancelDeletion: true })).body.code).toBe('INVALID_CREDENTIALS'); // trop tard
    // Deux instances en même temps.
    mails.length = 0;
    await Promise.all([purge.run(), purge.run()]);
    await mailTo(u, 'Ton compte MUTATION est effacé');
    await new Promise((r) => setTimeout(r, 100));
    expect(mails.filter((m) => m.to === u.email)).toHaveLength(1); // un seul message, même à deux

    expect(await db.user.count({ where: { id: u.id } })).toBe(0);
    for (const f of [worn.file, unused.file, join(uploads, 'u', u.id)]) expect(existsSync(f)).toBe(false);
    expect((await call('GET', worn.media, b.token)).status).toBe(404);
    expect(await db.garment.count({ where: { id: unused.id } })).toBe(0);
    // Racine : fantôme anonyme. La feuille disparaît. Les tenues des autres restent.
    expect(ok(await call('GET', `/outfits/${root.id}`), 200)).toMatchObject({ status: 'ghost', author: null, caption: null });
    expect((await call('GET', `/outfits/${leaf.id}`)).status).toBe(404);
    const kept = ok(await call('GET', `/outfits/${g2.id}`, c.token), 200);
    expect(kept.inherited.garment).toMatchObject({ name: 'Pièce retirée', isWithdrawn: true, image: null });
    expect(ok(await call('GET', `/outfits/${other.id}`), 200).counters).toMatchObject({ likes: 1, children: 0, descendants: 0 });
    const life = ok(await call('GET', `/pieces/${mine}`, a.token), 200);
    expect(life.steps.nodes.map((s: any) => s.status)).toEqual(['ghost', 'published', 'published']);
    expect(life.end).toMatchObject({ canRelay: false, reason: 'withdrawn' });
    // Alertes de a : plus aucune trace de u, celle de b reste.
    const alerts = ok(await call('GET', '/notifications', a.token), 200).data;
    expect(alerts.map((x: any) => [x.type, x.groupCount, x.actors.map((y: any) => y.handle)])).toEqual([['likes_grouped', 1, [b.handle]]]);
    // Aucune ligne de la base ne porte encore l'identifiant, le pseudo ou l'e-mail (hors signalement reçu, sans auteur).
    const cols = await db.$queryRaw<{ t: string }[]>`SELECT DISTINCT table_name AS t FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE'`;
    for (const { t } of cols) {
      const [{ k }] = await db.$queryRawUnsafe<{ k: number }[]>(`SELECT count(*)::int AS k FROM "${t}" x WHERE x::text LIKE ANY ($1)`, [`%${u.id}%`, `%${u.handle}%`, `%Camille ${run}%`]);
      expect([t, k]).toEqual([t, 0]);
    }
    expect(await db.report.count({ where: { targetId: other.id, reporterId: null } })).toBe(1);
    // L'adresse et le pseudo redeviennent libres.
    ok(await call('POST', '/auth/register', undefined, { email: u.email, handle: u.handle, password: PWD, birthDate: '2002-03-10', acceptedTermsVersion: '2026-12' }));
  });

  it('chaîne de ses propres mutations et participation au Drop : effacées sans laisser de fantôme', async () => {
    const u = await register();
    const drop = ok(await call('GET', '/daily-drops/current'), 200);
    const keep = drop.imposedGarment;
    const taken = drop.rootOutfit.items.map((x: any) => x.garment.id);
    const free = (f: string, i: number) => G.filter((g) => g.family === f && !taken.includes(g.id))[i].id;
    const count = async () => (await db.challenge.findUniqueOrThrow({ where: { id: drop.id } })).participantsCount;
    const before = await count();
    const g1 = await mutate(u, drop.rootOutfit.id, keep.id, ['TOP', 'BOTTOM', 'FOOTWEAR'].map((f) => (keep.family === f ? keep.id : free(f, 0))));
    const g2 = await mutate(u, g1.id, keep.id, ['TOP', 'BOTTOM', 'FOOTWEAR'].map((f) => (keep.family === f ? keep.id : free(f, 1))));
    ok(await remove(u), 202);
    await expire(u);
    expect(await purge.run()).toBeGreaterThanOrEqual(1);
    expect(await db.outfit.count({ where: { id: { in: [g1.id, g2.id] } } })).toBe(0);
    expect(await count()).toBe(before);
    ok(await call('GET', `/outfits/${drop.rootOutfit.id}`), 200);
  });
});
