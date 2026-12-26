/** Confirmation de l'e-mail à l'inscription (D-061, B-065). Vraie base, vrai échange SMTP local. */
import 'reflect-metadata';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import type { NestFastifyApplication } from '@nestjs/platform-fastify';
import { spawnSync } from 'node:child_process';
import { createRequire } from 'node:module';
import type { AddressInfo } from 'node:net';
import { join } from 'node:path';
import type { PrismaService as Db } from '../dist/prisma.service';
import type { AccountPurge as Purge } from '../dist/auth/account';
import { smtpServer } from './smtp';

process.env.RATE_LIMIT_FACTOR = '0';
const PWD = 'mot-de-passe-solide';
const CODE = 'Ton code d\'inscription MUTATION';
const KNOWN = 'Tu as déjà un compte MUTATION';
const load = createRequire(import.meta.url);
const { server: smtp, mails } = smtpServer();
const run = Date.now().toString(36);
let n = 0;
let app: NestFastifyApplication;
let off: NestFastifyApplication;
let db: Db;
let purge: Purge;

/** Une application par réglage : l'interrupteur est lu au démarrage. */
async function start(env: Record<string, string | undefined>) {
  const before = Object.fromEntries(Object.keys(env).map((k) => [k, process.env[k]]));
  const set = (e: Record<string, string | undefined>) => { for (const [k, v] of Object.entries(e)) if (v === undefined) delete process.env[k]; else process.env[k] = v; };
  set(env);
  try {
    const a: NestFastifyApplication = await load('../dist/app.factory').createApp(false);
    await a.init();
    await a.getHttpAdapter().getInstance().ready();
    return a;
  } finally { set(before); }
}
const raw = (url: string, body: unknown, a = app, ip = '127.0.0.1') => a.inject({ method: 'POST', url: `/v1/auth${url}`, payload: body as any, remoteAddress: ip });
async function call(url: string, body: unknown, a = app, ip?: string) {
  const r = await raw(url, body, a, ip);
  return { status: r.statusCode, body: r.body ? JSON.parse(r.body) : null };
}
const form = (extra = {}) => { const handle = `s${++n}_${run}`; return { email: `${handle}@test.invalid`, handle, password: PWD, birthDate: '2002-03-17', acceptedTermsVersion: '2026-12', universes: ['workwear', 'archive'], ...extra }; };
type Form = ReturnType<typeof form>;
const pending = (f: Form) => db.pendingSignup.findUnique({ where: { email: f.email } });
const users = (f: Form) => db.user.count({ where: { email: f.email } });
async function mailTo(email: string, subject: string) {
  for (let i = 0; i < 100; i++) {
    const m = mails.filter((x) => x.to === email && x.subject === subject).pop();
    if (m) return m;
    await new Promise((r) => setTimeout(r, 30));
  }
  throw new Error(`Pas de message « ${subject} » pour ${email}`);
}
const quiet = () => new Promise((r) => setTimeout(r, 250));
const codeIn = (text: string) => /^([0-9A-Z]{4}-[0-9A-Z]{4})$/m.exec(text)![1];
/** Demande puis lecture du code dans la boîte de réception. */
async function ask(f: Form, url = '/register') {
  mails.length = 0;
  const r = await call(url, url === '/register' ? f : { email: f.email });
  expect([r.status, r.body]).toEqual([202, { confirmationRequired: true }]);
  return codeIn((await mailTo(f.email, CODE)).text);
}
const confirm = (f: Form, code: string, extra = {}) => call('/register/confirm', { email: f.email, password: f.password, code, ...extra });
async function member() { const f = form(); expect((await call('/register', f, off)).status).toBe(201); return f; }
const INVALID = [422, 'SIGNUP_CODE_INVALID'];
const out = (r: { status: number; body: any }) => [r.status, r.body.code];

beforeAll(async () => {
  await new Promise<void>((r) => smtp.listen(0, '127.0.0.1', r));
  process.env.SMTP_URL = `smtp://127.0.0.1:${(smtp.address() as AddressInfo).port}/?ignoreTLS=true`;
  app = await start({ EMAIL_CONFIRMATION: 'on' });
  off = await start({ EMAIL_CONFIRMATION: undefined });
  db = app.get(load('../dist/prisma.service').PrismaService);
  purge = app.get(load('../dist/auth/account').AccountPurge);
});
afterAll(async () => {
  await app?.close(); await off?.close();
  smtp.close();
  delete process.env.SMTP_URL;
});
beforeEach(() => { mails.length = 0; });

describe('Inscription avec confirmation', () => {
  it('aucun compte avant le code ; puis compte complet, adresse confirmée et session habituelle', async () => {
    const f = form();
    expect((await call('/register', { ...f, email: f.email.toUpperCase() })).status).toBe(202);
    const code = codeIn((await mailTo(f.email, CODE)).text);
    expect(await users(f)).toBe(0);
    expect(await db.profile.count({ where: { handle: f.handle } })).toBe(0);
    expect((await call('/login', { email: f.email, password: PWD })).body.code).toBe('INVALID_CREDENTIALS');
    // En attente : ni mot de passe ni code en clair, et le jour de naissance n'est pas gardé (D-030).
    const row = (await pending(f))!;
    expect(row.passwordHash).toMatch(/^\$argon2id\$/);
    expect(JSON.stringify(row)).not.toContain(PWD);
    expect(row.codeHash).toMatch(/^[0-9a-f]{64}$/);
    expect(row.birthDate.toISOString().slice(0, 10)).toBe('2002-03-01');
    expect(Math.round((row.codeExpiresAt.getTime() - Date.now()) / 60_000)).toBe(15);

    // Recopié à la main : minuscules, espace, lettre O pour zéro.
    const r = await confirm(f, code.toLowerCase().replace('-', ' ').replace(/0/g, 'o').replace(/1/g, 'l'));
    expect(r.status, JSON.stringify(r.body)).toBe(201);
    expect(Object.keys(r.body).sort()).toEqual(['me', 'tokens']);
    expect(r.body.me).toMatchObject({ email: f.email, emailVerified: true, user: { handle: f.handle }, profile: { universes: ['workwear', 'archive'] } });
    const me = await app.inject({ method: 'GET', url: '/v1/me', headers: { authorization: `Bearer ${r.body.tokens.accessToken}` } });
    expect(me.statusCode).toBe(200);
    const user = await db.user.findUniqueOrThrow({ where: { email: f.email }, include: { identities: true } });
    expect(user.birthDate.toISOString().slice(0, 10)).toBe('2002-03-01');
    expect(user.termsVersion).toBe('2026-12');
    expect(user.termsAcceptedAt).toEqual(row.createdAt); // conditions acceptées à l'inscription, pas à la confirmation
    expect(user.identities).toHaveLength(1);
    expect(await pending(f)).toBeNull();
    expect((await call('/login', { email: f.email, password: PWD })).status).toBe(200);
    expect(out(await confirm(f, code))).toEqual(INVALID); // usage unique
  });

  it('adresse libre, en attente ou déjà prise : même réponse, message différent, sans code pour le propriétaire', async () => {
    const taken = await member(); const waiting = form(); await ask(waiting);
    mails.length = 0;
    const seen: unknown[] = [];
    for (const email of [form().email, waiting.email, taken.email]) {
      const r = await raw('/register', { ...form(), email });
      seen.push({ status: r.statusCode, body: r.body, headers: Object.keys(r.headers).sort(), length: r.headers['content-length'] });
    }
    expect(seen[0]).toMatchObject({ status: 202, body: '{"confirmationRequired":true}' });
    expect(seen[1]).toEqual(seen[0]);
    expect(seen[2]).toEqual(seen[0]);
    const m = await mailTo(taken.email, KNOWN);
    expect(m.text + m.html).not.toMatch(/[0-9A-Z]{4}-[0-9A-Z]{4}/);
    await quiet();
    expect(mails.filter((x) => x.to === taken.email)).toHaveLength(1);
    expect(await pending(taken)).toBeNull();
    // Le compte existant n'a pas bougé.
    expect((await call('/login', { email: taken.email, password: PWD })).status).toBe(200);
    // Le renvoi et un code faux ne le disent pas non plus.
    const again = await Promise.all([raw('/register/resend', { email: taken.email }), raw('/register/resend', { email: form().email })]);
    expect(again.map((r) => [r.statusCode, r.body])).toEqual([[202, '{"confirmationRequired":true}'], [202, '{"confirmationRequired":true}']]);
    const strip = ({ instance: _i, ...rest }: any) => rest;
    const bad = [];
    for (const f of [taken, waiting, form()]) bad.push(strip((await confirm(f as Form, '0000-0000')).body));
    expect(bad[1]).toEqual(bad[0]);
    expect(bad[2]).toEqual(bad[0]);
  });

  it('le temps de réponse ne dit rien non plus', async () => {
    const taken = await member();
    const median = (x: number[]) => x.sort((a, b) => a - b)[x.length >> 1];
    const gap = async (send: (k: number) => Promise<unknown>) => {
      const t: number[][] = [[], []];
      for (let i = 0; i < 24; i++) for (const k of i % 2 ? [0, 1] : [1, 0]) {
        const s = performance.now(); await send(k); t[k].push(performance.now() - s);
        await new Promise((r) => setTimeout(r, 25)); // le travail d'arrière-plan du précédent est fini
      }
      return Math.abs(median(t[0]) - median(t[1]));
    };
    const waiting = form(); await ask(waiting);
    const gaps = {
      inscription: await gap((k) => raw('/register', { ...form(), ...(k ? { email: taken.email } : {}) })),
      renvoi: await gap((k) => raw('/register/resend', { email: k ? taken.email : waiting.email })),
      code: await gap((k) => raw('/register/confirm', { email: k ? taken.email : waiting.email, password: PWD, code: '0000-0000' })),
    };
    console.info('Écart médian (ms)', JSON.stringify(gaps));
    expect(gaps.inscription).toBeLessThan(15); // argon2 des deux côtés
    expect(gaps.renvoi).toBeLessThan(5);
    expect(gaps.code).toBeLessThan(5);
  });

  it('cinq essais, même simultanés, puis le bon code ne marche plus ; un renvoi en donne un neuf', async () => {
    const f = form(); const code = await ask(f);
    const tries = await Promise.all(Array.from({ length: 12 }, () => confirm(f, '0000-0000')));
    expect(tries.every((r) => r.body.code === 'SIGNUP_CODE_INVALID')).toBe(true);
    expect((await pending(f))!.attempts).toBe(0);
    expect(out(await confirm(f, code))).toEqual(INVALID);
    const second = await ask(f, '/register/resend');
    expect(out(await confirm(f, code))).toEqual(INVALID); // l'ancien est mort
    expect((await confirm(f, second)).status).toBe(201);
  });

  it('même code envoyé plusieurs fois en même temps : un seul compte, une seule session', async () => {
    const f = form(); const code = await ask(f);
    const all = await Promise.all(Array.from({ length: 5 }, () => confirm(f, code)));
    expect(all.filter((r) => r.status === 201)).toHaveLength(1);
    expect(all.filter((r) => r.status === 422)).toHaveLength(4);
    expect(await users(f)).toBe(1);
    expect(await db.session.count({ where: { user: { email: f.email } } })).toBe(1);
  });

  it('code valable 15 minutes et pour son adresse seulement ; le renvoi marche après', async () => {
    const [f, other] = [form(), form()];
    const code = await ask(f); await ask(other);
    expect(out(await confirm(other, code))).toEqual(INVALID);
    const at = (ms: number) => db.pendingSignup.update({ where: { email: f.email }, data: { codeExpiresAt: new Date(Date.now() + ms) } });
    await at(-1000);
    expect(out(await confirm(f, code))).toEqual(INVALID);
    expect(await users(f)).toBe(0);
    const fresh = await ask(f, '/register/resend');
    expect((await confirm(f, fresh)).status).toBe(201);
  });

  it('inscription abandonnée : ni code ni renvoi après son échéance, et la purge l\'efface', async () => {
    const [f, kept] = [form(), form()]; const code = await ask(f); await ask(kept);
    const left = (await pending(f))!.expiresAt.getTime() - Date.now();
    expect(Math.round(left / 3_600_000)).toBe(24);
    await db.pendingSignup.update({ where: { email: f.email }, data: { expiresAt: new Date(Date.now() - 1000) } });
    expect(out(await confirm(f, code))).toEqual(INVALID);
    mails.length = 0;
    expect((await call('/register/resend', { email: f.email })).status).toBe(202);
    await quiet();
    expect(mails).toHaveLength(0);
    await purge.run();
    expect(await pending(f)).toBeNull();
    expect(await pending(kept)).not.toBeNull();
    expect((await confirm(f, await ask(f))).status).toBe(201); // l'adresse reste libre
  });

  it('recommencer avec la même adresse remplace l\'inscription et son code', async () => {
    const f = form(); const first = await ask(f);
    const again = { ...f, handle: form().handle, password: 'un-autre-mot-de-passe' };
    const second = await ask(again);
    expect(out(await confirm(again, first))).toEqual(INVALID);
    const r = await confirm(again, second);
    expect([r.status, r.body.me.user.handle]).toEqual([201, again.handle]);
  });

  it('quelqu\'un d\'autre s\'inscrit avec mon adresse : mon code n\'ouvre pas un compte à son mot de passe', async () => {
    const f = form(); await ask(f);
    const code = await ask({ ...f, handle: form().handle, password: 'mot-de-passe-intrus' }); // reçu dans MA boîte
    expect(out(await confirm(f, code))).toEqual([409, 'SIGNUP_REPLACED']);
    expect(await users(f)).toBe(0);
    expect((await confirm(f, await ask(f))).status).toBe(201);
    expect((await call('/login', { email: f.email, password: PWD })).status).toBe(200);
  });

  it('pseudo : signalé s\'il est pris, revérifié à la confirmation, remplaçable avec le même code', async () => {
    const taken = await member();
    expect(out(await call('/register', { ...form(), handle: taken.handle }))).toEqual([409, 'HANDLE_TAKEN']);
    const f = form(); const code = await ask(f);
    expect((await call('/register', { ...form(), handle: f.handle }, off)).status).toBe(201); // pris entre-temps
    for (let i = 0; i < 6; i++) expect(out(await confirm(f, code))).toEqual([409, 'HANDLE_TAKEN']); // ne coûte pas d'essai
    expect(await users(f)).toBe(0);
    expect((await confirm(f, code, { handle: 'Pas Valide' })).status).toBe(400);
    const other = form().handle;
    const r = await confirm(f, code, { handle: other });
    expect([r.status, r.body.me?.user.handle]).toEqual([201, other]);
  });

  it('deux inscriptions pour le même pseudo, confirmées en même temps : un seul l\'obtient', async () => {
    const a = form(); const b = form({ handle: a.handle });
    const [x, y] = [await ask(a), await ask(b)];
    const r = await Promise.all([confirm(a, x), confirm(b, y)]);
    expect(r.map((q) => q.status).sort()).toEqual([201, 409]);
    expect(await users(a) + await users(b)).toBe(1);
  });

  it('compte créé entre-temps avec cette adresse : la confirmation le dit à qui a le code', async () => {
    const f = form(); const code = await ask(f);
    expect((await call('/register', { ...f, handle: form().handle }, off)).status).toBe(201);
    expect(out(await confirm(f, code))).toEqual([409, 'EMAIL_TAKEN']);
    expect(await pending(f)).toBeNull();
  });

  it('champs et âge contrôlés avant tout stockage, comme aujourd\'hui', async () => {
    const young = new Date(); young.setUTCFullYear(young.getUTCFullYear() - 14);
    const kid = form({ birthDate: young.toISOString().slice(0, 10) });
    expect(out(await call('/register', kid))).toEqual([422, 'AGE_BELOW_MINIMUM']);
    for (const bad of [{ email: 'pas-un-email' }, { password: 'court' }, { handle: 'É!' }, { handle: 'a..b' }, { birthDate: '2010-02-30' }, { acceptedTermsVersion: undefined }]) {
      const f = form(bad);
      const [on, was] = [await call('/register', f), await call('/register', f, off)];
      expect(out(on), JSON.stringify(bad)).toEqual([400, 'VALIDATION_FAILED']);
      expect(on.body).toEqual(was.body);
    }
    for (const bad of [{ code: 'AB' }, { code: 12345678 }, { password: undefined }]) expect((await confirm(form(), '0000-0000', bad)).status).toBe(400);
    await quiet();
    expect(await pending(kid)).toBeNull();
    expect(mails).toHaveLength(0);
  });

  it('messages : aux couleurs de MUTATION, sans rien de distant ni code dans l\'aperçu', async () => {
    const f = form(); const code = await ask(f);
    const m = await mailTo(f.email, CODE);
    const { email } = await member();
    await call('/register', { ...form(), email });
    expect(m.html).toContain(code);
    expect(m.text).toMatch(/15 minutes/);
    for (const x of [m, await mailTo(email, KNOWN)]) {
      expect(x.html).toContain('CREATE. MUTATE. INFLUENCE.');
      expect(x.html).not.toMatch(/https?:|src=|url\(|<a /i);
      expect(x.subject).not.toContain(code);
      expect(/<div style="display:none[^>]*>([^<]*)/.exec(x.html)![1]).not.toContain(code);
    }
  });
});

describe('Limites', () => {
  it('par adresse e-mail, inscription et renvoi confondus, la même qu\'il y ait un compte ou non ; par IP pour les codes', async () => {
    const a = await start({ EMAIL_CONFIRMATION: 'on', RATE_LIMIT_FACTOR: '1' });
    try {
      const taken = await member();
      for (const f of [form(), taken]) {
        const got: number[] = [];
        // Une adresse IP différente à chaque fois : c'est bien l'e-mail qui est protégé.
        for (let i = 0; i < 6; i++) got.push((await call(i % 2 ? '/register/resend' : '/register', i % 2 ? { email: f.email } : { ...form(), email: f.email }, a, `10.0.${n % 250}.${i}`)).status);
        expect(got).toEqual([202, 202, 202, 202, 202, 429]);
      }
      const f = form(); const got: number[] = [];
      for (let i = 0; i < 11; i++) got.push((await call('/register/confirm', { email: f.email, password: PWD, code: '0000-0000' }, a, '10.9.9.9')).status);
      expect(got.slice(0, 10).every((s) => s === 422)).toBe(true);
      expect(got[10]).toBe(429);
    } finally { await a.close(); }
  });

  it('dix codes par jour et par adresse, tous messages confondus (D-060)', async () => {
    const a = await start({ EMAIL_CONFIRMATION: 'on', RATE_LIMIT_FACTOR: '1' });
    const { RateLimiter } = load('../dist/common/rate-limit');
    try {
      const f = form(); const hits: Map<string, { resetAt: number }> = (a.get(RateLimiter) as any).hits;
      const got: number[] = [];
      for (let i = 0; i < 11; i++) {
        got.push((await call(i % 3 ? '/register/resend' : '/password/forgot', { email: f.email }, a, `10.1.0.${i}`)).status);
        for (const k of hits.keys()) if (!k.includes('day')) hits.delete(k); // le quart d'heure est passé
      }
      expect(got).toEqual([...Array(10).fill(202), 429]);
    } finally { await a.close(); }
  });
});

describe('Interrupteur EMAIL_CONFIRMATION', () => {
  it('absent ou off : inscription immédiate inchangée, routes de confirmation fermées, aucun message', async () => {
    const explicit = await start({ EMAIL_CONFIRMATION: 'off', SMTP_URL: undefined });
    try {
      for (const a of [off, explicit]) {
        const f = form(); const r = await call('/register', f, a);
        expect([r.status, r.body.me.emailVerified, r.body.me.user.handle]).toEqual([201, false, f.handle]);
        expect(out(await call('/register', { ...form(), email: f.email }, a))).toEqual([409, 'EMAIL_TAKEN']);
        expect(await pending(f)).toBeNull();
        expect(out(await call('/register/resend', { email: f.email }, a))).toEqual([404, 'NOT_FOUND']);
        expect(out(await call('/register/confirm', { email: f.email, password: PWD, code: '0000-0000' }, a))).toEqual([404, 'NOT_FOUND']);
      }
      await quiet();
      expect(mails).toHaveLength(0);
    } finally { await explicit.close(); }
  });

  it('comptes créés avant : rien à confirmer, connexion inchangée', async () => {
    const f = await member();
    const r = await call('/login', { email: f.email, password: PWD });
    expect([r.status, r.body.me.emailVerified]).toEqual([200, false]);
  });

  it('on sans de quoi envoyer : l\'API refuse de démarrer et dit pourquoi', () => {
    const boot = (env: Record<string, string>) => {
      const r = spawnSync(process.execPath, [join(__dirname, '..', 'dist', 'main.js')], {
        env: { PATH: process.env.PATH, DATABASE_URL: process.env.DATABASE_URL, JWT_SECRET: 'x'.repeat(40), PORT: '0', HOST: '127.0.0.1', ...env }, encoding: 'utf8', timeout: 4000,
      });
      return { code: r.status, signal: r.signal, text: r.stdout + r.stderr };
    };
    const none = boot({ NODE_ENV: 'production', EMAIL_CONFIRMATION: 'on' });
    expect(none.text).toMatch(/EMAIL_CONFIRMATION=on demande SMTP_URL/);
    expect(none.code).toBe(1);
    const typo = boot({ NODE_ENV: 'production', EMAIL_CONFIRMATION: 'oui' });
    expect(typo.text).toMatch(/EMAIL_CONFIRMATION doit valoir on ou off/);
    expect(typo.code).toBe(1);
    const bad = boot({ NODE_ENV: 'production', EMAIL_CONFIRMATION: 'on', SMTP_URL: 'https://moi:cle-secrete@exemple.fr' });
    expect(bad.text).toMatch(/SMTP_URL doit commencer/);
    expect(bad.text).not.toContain('cle-secrete');
    // Démarrages acceptés : arrêtés par le délai du test, pas par une erreur.
    for (const env of [{ NODE_ENV: 'production' }, { NODE_ENV: 'development', EMAIL_CONFIRMATION: 'on' }]) expect(boot(env).text).toMatch(/MUTATION API sur/);
  }, 30_000);
});
