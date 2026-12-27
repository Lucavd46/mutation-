import { randomUUID } from 'node:crypto';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { Kit, User } from './kit';

/**
 * Lot 08 : jeu de référence du rapport privé (D-071). Tous les nombres attendus sont calculés à la main dans
 * docs/MESURES.md, jamais relus depuis le script. Mesure du 10/04/2026 à 14 h, heure de Paris.
 */
describe('rapport privé', () => {
  const kit = new Kit('mes');
  const NOW = new Date('2026-04-10T12:00:00.000Z'), FROM = new Date('2026-03-01T00:00:00.000Z');
  let R: any, md: string, people: User[], build: (o?: any) => Promise<any>;

  beforeAll(async () => {
    await kit.start();
    const lib = await import('../dist/report/report');
    build = (o = {}) => lib.buildReport(kit.db, { from: FROM, to: NOW, testDomains: ['test.invalid'], ...o });
    people = await kit.crew(9);
    const [a, b, c, d, e, f, tester, demo, off] = people;
    const at = new Map<string, string>(), closed: string[] = [];
    const put = (o: any, when: string, shut = false) => { at.set(o.id, when); if (shut) closed.push(o.id); return o; };

    // Cinq tenues ouvertes : quatre observées 72 h, une trop récente.
    const p1 = put(await kit.root(a), '2026-03-27T12:00:00.000Z');
    const p2 = put(await kit.root(a), '2026-03-28T10:00:00.000Z');
    const p3 = put(await kit.root(b), '2026-04-01T08:00:00.000Z');
    const p4 = put(await kit.root(c), '2026-04-01T09:00:00.000Z');
    const p5 = put(await kit.root(d), '2026-04-07T12:00:00.001Z'); // 71 h 59 min 59,999 s
    // Les mutations sont fermées : elles comptent comme reprises, jamais comme tenues éligibles.
    put(await kit.mutate(c, p1), '2026-03-27T13:00:00.000Z', true);
    put(await kit.mutate(d, p1), '2026-03-29T22:30:00.000Z', true); // dimanche à Greenwich, lundi 0 h 30 à Paris
    put(await kit.mutate(b, p1), '2026-03-30T12:00:00.000Z', true); // 72 h pile, à travers le passage à l'heure d'été
    put(await kit.mutate(f, p2), '2026-03-31T10:00:00.001Z', true); // 72 h et 1 ms
    put(await kit.mutate(b, p3), '2026-04-02T08:00:00.000Z', true); // sa propre tenue
    put(await kit.mutate(tester, p4), '2026-04-01T10:00:00.000Z', true); // compte de test
    put(await kit.mutate(a, p5), '2026-04-08T12:00:00.000Z', true);
    // Drop clos : racine officielle G0, C en G1, D en G2. Second Drop clos sans participation. Troisième en cours.
    const r1 = put(await kit.root(off), '2026-03-30T17:00:00.000Z'), r2 = put(await kit.root(off), '2026-03-31T17:00:00.000Z'), r3 = put(await kit.root(off), '2026-04-09T17:00:00.000Z');
    const x1 = put(await kit.mutate(c, r1), '2026-03-30T20:00:00.000Z', true), x2 = put(await kit.mutate(d, x1), '2026-03-31T08:00:00.000Z', true);
    // Démonstration mutée par une vraie personne : hors calcul. Tenue retirée gardée comme nœud. Feuille effacée.
    put(await kit.mutate(e, put(await kit.root(demo), '2026-03-20T10:00:00.000Z')), '2026-04-08T09:00:00.000Z', true);
    const gone = put(await kit.root(a), '2026-03-28T11:00:00.000Z');
    put(await kit.mutate(b, gone), '2026-03-28T12:00:00.000Z', true);
    expect((await kit.call('DELETE', `/outfits/${gone.id}`, a.token)).status).toBe(204);
    const leaf = await kit.root(f, ['TOP', 'BOTTOM', 'FOOTWEAR'].map((x) => kit.other(x, [], 7)));
    expect((await kit.call('DELETE', `/outfits/${leaf.id}`, f.token)).status).toBe(204);

    const joined = ['2026-03-20T23:30:00Z', '2026-03-25T10:00:00Z', '2026-03-20T10:00:00Z', '2026-04-05T10:00:00Z', '2026-03-20T10:00:00Z', '2026-03-01T10:00:00Z'];
    await kit.db.$transaction(async (tx) => {
      await tx.$executeRaw`SET LOCAL session_replication_role = replica`;
      for (const [id, when] of at) await tx.$executeRaw`UPDATE outfits SET published_at = ${when}::timestamptz WHERE id = ${id}::uuid`;
      await tx.$executeRaw`UPDATE outfits SET mutation_policy = 'CLOSED' WHERE id = ANY(${closed}::uuid[])`;
      for (const [i, when] of joined.entries()) await tx.$executeRaw`UPDATE users SET email = ${`${randomUUID()}@reference.example`}, created_at = ${when}::timestamptz WHERE id = ${people[i].id}::uuid`;
      await tx.$executeRaw`UPDATE users SET email = gen_random_uuid() || '@reference.example', is_demo = (id = ${demo.id}::uuid), role = (CASE WHEN id = ${off.id}::uuid THEN 'OFFICIAL' ELSE 'USER' END)::user_role WHERE id IN (${demo.id}::uuid, ${off.id}::uuid)`;
      await tx.$executeRaw`UPDATE xp_events SET created_at = '2026-04-01T00:00:00Z' WHERE user_id = ANY(${people.map((p) => p.id)}::uuid[])`;
      for (const [root, start] of [[r1, '2026-03-30T17:00:00Z'], [r2, '2026-03-31T17:00:00Z'], [r3, '2026-04-09T17:00:00Z']] as const) {
        const id = randomUUID();
        await tx.$executeRaw`INSERT INTO challenges (id, market, timezone, drop_date, title, root_outfit_id, imposed_item_id, starts_at, ends_at, status)
          VALUES (${id}::uuid, 'XX', 'Europe/Paris', ${start}::timestamptz::date, 'Drop de référence', ${root.id}::uuid, ${root.items[0].id}::uuid, ${start}::timestamptz, ${start}::timestamptz + interval '1 day', 'CLOSED')`;
        if (root === r1) for (const [o, u] of [[x1, c], [x2, d]] as const) await tx.$executeRaw`INSERT INTO challenge_entries (challenge_id, outfit_id, user_id, created_at) VALUES (${id}::uuid, ${o.id}::uuid, ${u.id}::uuid, now())`;
      }
      await tx.$executeRaw`INSERT INTO follows (follower_id, followee_id, status, created_at) VALUES (${b.id}::uuid, ${a.id}::uuid, 'ACCEPTED', '2026-04-09T10:00:00Z')`;
    });
    R = await build();
    md = (await import('../dist/report/report')).toMarkdown(R);
  }, 60_000);
  afterAll(() => kit.stop());

  it('1 · auteurs repris par semaine de Paris, ses propres reprises à part', () => {
    expect(R.weekly).toEqual([
      { week: '2026-03-23', reusedAuthors: 1, ownReuseAuthors: 0 }, // A
      { week: '2026-03-30', reusedAuthors: 2, ownReuseAuthors: 1 }, // A et C ; B se reprend
      { week: '2026-04-06', reusedAuthors: 1, ownReuseAuthors: 0 }, // D
    ]);
  });
  it('2 · quatre éligibles, une seule reprise trois fois : 1/4, soit 25 % ; la cinquième est trop récente', () => {
    expect(R.cohort72h).toMatchObject({ eligible: 4, mutated: 1, rate: 0.25, immature: 1 });
    expect(md).toContain('1/4, soit 25 %');
  });
  it('2 · les retraits sont comptés, jamais perdus en silence', () => {
    expect(R.cohort72h).toMatchObject({ uncertain: 0, notOpen: 10, withdrawnKept: 1, erasedAtLeast: 1 });
  });
  it('3 · Drop, lien enregistré, reste indéterminé ; invitations inconnues', () => {
    expect(R.paths).toEqual({ total: 7, drop: 2, followRecorded: 1, undetermined: 4, invitations: null });
    expect(md).toContain('4/7, soit 57,1 %');
  });
  it('4 · entonnoir, retours et profondeur des Drops clos', () => {
    expect(R.funnel).toEqual({ signups: 6, opened: null, pieceChosen: null, studioOpened: null, published: 6 });
    // J7 : A (28/03, inscription le 21 à Paris), B (01/04) et C (27/03) sur cinq personnes observées ; D est trop récente.
    expect(R.return7).toEqual({ mature: 5, returned: 3, rate: 0.6, immature: 1 });
    expect(R.return30).toEqual({ mature: 1, returned: 1, rate: 1, immature: 5 });
    expect(R.drops).toEqual({ closed: 2, medianDepth: 1 });
  });
  it('dénominateur nul : « non mesurable », jamais 0 %', async () => {
    const lib = await import('../dist/report/report');
    const empty = await build({ from: new Date('2020-01-01'), to: new Date('2020-02-01') });
    expect(empty.cohort72h).toMatchObject({ eligible: 0, mutated: 0, rate: null });
    expect(empty.drops).toEqual({ closed: 0, medianDepth: null });
    expect(lib.toMarkdown(empty)).toContain('non mesurable');
    expect(lib.toMarkdown(empty)).not.toMatch(/(^|[^\d,])0 %/);
  });
  it('aucun identifiant, aucun pseudo, aucun e-mail', () => {
    for (const text of [md, JSON.stringify(R)]) {
      expect(text).not.toMatch(/[0-9a-f]{8}-[0-9a-f]{4}|@/);
      for (const p of people) expect(text).not.toContain(p.handle);
    }
  });
});
