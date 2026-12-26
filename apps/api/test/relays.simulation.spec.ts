import { writeFileSync } from 'node:fs';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { Kit } from './kit';

/**
 * SIMULATION sur données fictives, jamais une mesure d'usage : 10, 50 puis 100 stylistes aux garde-robes déséquilibrées
 * (un sur dix publie cinq tenues, les autres une ou deux). Compare l'exploration (D-069) aux cartes du fil (D-057).
 * Lancer : SIMULATION=1 npx vitest run relays.simulation (base jetable). Résultat dans $SIMULATION_OUT.
 */
describe.skipIf(!process.env.SIMULATION)('simulation des relais', () => {
  const kit = new Kit('sim');
  beforeAll(async () => { await kit.start(); await kit.db.$executeRaw`UPDATE outfits SET mutation_policy = 'CLOSED' WHERE is_demo`; }, 60_000);
  afterAll(() => kit.stop());
  const out: any[] = [];
  const p95 = (t: number[]) => Math.round([...t].sort((a, b) => a - b)[Math.floor(t.length * 0.95)] * 10) / 10;

  it('couverture des auteurs, répétition, temps', async () => {
    const reader = await kit.register();
    let made = 0;
    for (const target of [10, 50, 100]) {
      const fresh = await Promise.all(Array.from({ length: target - made }, () => kit.register()));
      for (const [i, u] of fresh.entries()) {
        const n = (made + i) % 10 === 0 ? 5 : 1 + ((made + i) % 2);
        for (let k = 0; k < n; k++) {
          const ids = ['TOP', 'BOTTOM', 'FOOTWEAR'].map((f, j) => kit.other(f, [], (made + i * 3 + k * 5 + j) % 20));
          if ((made + i + k) % 4 === 0) ids.push(kit.other('OUTERWEAR', [], (i + k) % 10)); // une couche sur quatre
          await kit.root(u, ids);
        }
      }
      made = target;
      // Vieillir les tenues : le fil ne met en avant que celles d'au moins un jour.
      await kit.db.$transaction(async (tx) => {
        await tx.$executeRaw`SET LOCAL session_replication_role = replica`;
        await tx.$executeRaw`UPDATE outfits SET published_at = now() - interval '2 days' - random() * interval '20 days' WHERE published_at > now() - interval '1 day'`;
      });
      const read = async (url: (c: string) => string, pick: (b: any) => any[]) => {
        const authors: string[] = [], times: number[] = [];
        let cursor = '';
        for (let page = 0; page < 5; page++) {
          const at = performance.now(), r = await kit.call('GET', url(cursor), reader.token);
          times.push(performance.now() - at);
          expect(r.status).toBe(200);
          authors.push(...pick(r.body));
          if (!r.body.page.nextCursor) break;
          cursor = `&cursor=${r.body.page.nextCursor}`;
        }
        return { cartes: authors.length, auteurs: new Set(authors).size, dejaVus: authors.length - new Set(authors).size, dansLes12: new Set(authors.slice(0, 12)).size, p95ms: p95(times) };
      };
      for (const family of ['BOTTOM', 'OUTERWEAR']) {
        out.push({ stylistes: target, source: `exploration ${family}`, ...await read((c) => `/relays?family=${family}&limit=12${c}`, (b) => b.data.map((x: any) => x.outfit.author.id)) });
      }
      out.push({ stylistes: target, source: 'cartes du fil', ...await read((c) => `/feed?limit=20${c}`, (b) => b.data.filter((x: any) => x.reason === 'awaiting_relay').map((x: any) => x.outfit.author.id)) });
    }
    console.table(out);
  }, 120_000);

  it('plan de requête sur un gros volume fictif', async () => {
    const { relaysSql, relayQuery } = await import('../dist/outfits/relays');
    // Copies en masse, contrôles et compteurs coupés : volume seulement, jamais lu comme un état valide.
    await kit.db.$transaction(async (tx) => {
      await tx.$executeRaw`SET LOCAL session_replication_role = replica`;
      await tx.$executeRaw`CREATE TEMP TABLE vol ON COMMIT DROP AS SELECT o.id AS src, uuidv7_like AS id FROM outfits o CROSS JOIN LATERAL (SELECT gen_random_uuid() AS uuidv7_like FROM generate_series(1, 60) WHERE o.id IS NOT NULL) g WHERE o.mutation_policy = 'OPEN' AND o.parent_id IS NULL`;
      const cols = async (t: string, not: string[]) => (await tx.$queryRawUnsafe<{ c: string }[]>(`SELECT column_name AS c FROM information_schema.columns WHERE table_name = '${t}' AND is_generated = 'NEVER'`)).map((r) => r.c).filter((c) => !not.includes(c)).join(', ');
      const oc = await cols('outfits', ['id', 'root_id', 'path', 'published_at']);
      const q = (c: string, t: string) => c.split(', ').map((x) => `${t}.${x}`).join(', ');
      await tx.$executeRawUnsafe(`INSERT INTO outfits (id, root_id, path, published_at, ${oc}) SELECT v.id, v.id, ARRAY[v.id], now() - random() * interval '80 days', ${q(oc, 'o')} FROM vol v JOIN outfits o ON o.id = v.src`);
      const ic = await cols('outfit_items', ['id', 'outfit_id', 'origin_item_id']);
      await tx.$executeRawUnsafe(`INSERT INTO outfit_items (id, outfit_id, origin_item_id, ${ic}) SELECT gen_random_uuid(), v.id, i.id, ${q(ic, 'i')} FROM vol v JOIN outfit_items i ON i.outfit_id = v.src`);
    }, { timeout: 60_000 });
    await kit.db.$executeRaw`ANALYZE`;
    const [{ n }] = await kit.db.$queryRaw<{ n: number }[]>`SELECT count(*)::int n FROM outfits`;
    const reader = await kit.register(), q = relayQuery('BOTTOM', undefined, undefined);
    const sql = relaysSql({ id: reader.id, blocked: new Set(), followees: new Set() }, q);
    const plan = await kit.db.$queryRawUnsafe<any[]>(`EXPLAIN (ANALYZE, BUFFERS) ${sql.text}`, ...sql.values);
    const times: number[] = [];
    for (let i = 0; i < 20; i++) { const at = performance.now(); expect((await kit.call('GET', '/relays?family=BOTTOM', reader.token)).status).toBe(200); times.push(performance.now() - at); }
    const text = `${n} tenues, p95 de 20 lectures : ${p95(times)} ms\n${plan.map((r) => r['QUERY PLAN']).join('\n')}`;
    console.log(text);
    if (process.env.SIMULATION_OUT) writeFileSync(process.env.SIMULATION_OUT, `${JSON.stringify(out, null, 1)}\n${text}\n`);
  }, 120_000);
});
