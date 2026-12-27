/** Audit du 27/12 : sessions révoquées pour de bon (B-100), réactions vraiment anonymes (B-099), clé de signature jamais publique (B-101). */
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import * as argon2 from 'argon2';
import { Kit } from './kit';

const kit = new Kit('as');
const PASSWORD = 'mot-de-passe-solide';
beforeAll(() => kit.start());
afterAll(() => kit.stop());

/** Compte neuf, sans la session ouverte par l'inscription. */
const account = async () => {
  const u = await kit.register();
  await kit.db.session.deleteMany({ where: { userId: u.id } });
  return { ...u, email: `${u.handle}@test.invalid` };
};
const login = (email: string, password: string) => kit.call('POST', '/auth/login', undefined, { email, password });
const refresh = (refreshToken: string) => kit.call('POST', '/auth/refresh', undefined, { refreshToken });
const logout = (refreshToken: string) => kit.call('POST', '/auth/logout', undefined, { refreshToken });
const alive = (userId: string) => kit.db.session.count({ where: { userId, revokedAt: null } });

describe('Sessions', () => {
  it('B-100 : jeton présenté deux fois en même temps = vol détecté, aucune session de la famille ne survit', async () => {
    for (let i = 0; i < 12; i++) {
      const { id, email } = await account();
      const { tokens } = (await login(email, PASSWORD)).body;
      const both = await Promise.all([refresh(tokens.refreshToken), refresh(tokens.refreshToken)]);
      expect(both.map((r) => r.status).sort()).toEqual([200, 401]);
      expect(await alive(id), `essai ${i + 1}`).toBe(0);
    }
  });

  it('B-100 : déconnexion pendant un renouvellement : aucune session ne reste ouverte', async () => {
    for (let i = 0; i < 12; i++) {
      const { id, email } = await account();
      const { tokens } = (await login(email, PASSWORD)).body;
      await Promise.all([refresh(tokens.refreshToken), logout(tokens.refreshToken)]);
      expect(await alive(id), `essai ${i + 1}`).toBe(0);
    }
  });

  it('B-100 : connexion avec l\'ancien mot de passe pendant son changement : refusée, aucune session ouverte', async () => {
    const { id, email } = await account();
    const passwordHash = await argon2.hash('nouveau-mot-de-passe', { type: argon2.argon2id });
    let late!: ReturnType<typeof login>;
    // Même ordre que la réinitialisation : mot de passe, révocation, validation. La connexion arrive juste avant la validation.
    await kit.db.$transaction(async (tx) => {
      await tx.user.update({ where: { id }, data: { passwordHash } });
      await tx.session.updateMany({ where: { userId: id, revokedAt: null }, data: { revokedAt: new Date() } });
      late = login(email, PASSWORD);
      await new Promise((r) => setTimeout(r, 1500));
    }, { timeout: 10_000 });
    expect((await late).body.code).toBe('INVALID_CREDENTIALS');
    expect(await alive(id)).toBe(0);
    expect((await login(email, 'nouveau-mot-de-passe')).status).toBe(200);
  });

  it('B-100 : connexion pendant une demande de suppression du compte : aucune session ouverte', async () => {
    const { id, email } = await account();
    let late!: ReturnType<typeof login>;
    await kit.db.$transaction(async (tx) => {
      await tx.user.update({ where: { id }, data: { status: 'PENDING_DELETION', deletionRequestedAt: new Date(), deletionScheduledFor: new Date(Date.now() + 86400_000) } });
      await tx.session.updateMany({ where: { userId: id, revokedAt: null }, data: { revokedAt: new Date() } });
      late = login(email, PASSWORD);
      await new Promise((r) => setTimeout(r, 1500));
    }, { timeout: 10_000 });
    expect((await late).status).toBe(403);
    expect(await alive(id)).toBe(0);
  });
});

it('B-099 : l\'alerte de réaction compte les personnes sans jamais les nommer', async () => {
  const [author, a, b] = await kit.crew(3);
  const outfit = await kit.root(author);
  for (const u of [a, b]) expect((await kit.call('PUT', `/outfits/${outfit.id}/critiques`, u.token, { tags: ['palette'] })).status).toBe(200);
  const list = (await kit.call('GET', '/notifications', author.token)).body;
  const alert = list.data.find((x: any) => x.type === 'critique_received');
  expect(alert).toMatchObject({ groupCount: 2, actors: [], outfitId: outfit.id });
  expect(alert.deepLink).toBe(`mutation://outfits/${outfit.id}/lineage`);
  for (const u of [a, b]) { expect(JSON.stringify(list)).not.toContain(u.id); expect(JSON.stringify(list)).not.toContain(u.handle); }
});

describe('Clé de signature', () => {
  const read = async (env: Record<string, string | undefined>) => {
    const { jwtSecret } = await import('../dist/auth/secret');
    const before = { NODE_ENV: process.env.NODE_ENV, JWT_SECRET: process.env.JWT_SECRET };
    const set = (e: Record<string, string | undefined>) => { for (const [k, v] of Object.entries(e)) if (v === undefined) delete process.env[k]; else process.env[k] = v; };
    try { set(env); return jwtSecret(); } finally { set(before); }
  };
  it.each([undefined, 'development', 'production'])('B-101 : sans JWT_SECRET, NODE_ENV=%s : refus, avec la marche à suivre', async (NODE_ENV) => {
    await expect(read({ NODE_ENV, JWT_SECRET: undefined })).rejects.toThrow(/JWT_SECRET.*randomBytes/s);
    await expect(read({ NODE_ENV, JWT_SECRET: '' })).rejects.toThrow(/JWT_SECRET/);
  });
  it('B-101 : une vraie clé est acceptée partout', async () => {
    expect(await read({ NODE_ENV: undefined, JWT_SECRET: 'k'.repeat(48) })).toBe('k'.repeat(48));
  });
});
