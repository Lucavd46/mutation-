import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { Kit, User } from './kit';

/** Lot 06 : exploration volontaire des pièces à reprendre (D-069). */
describe('trouver une pièce à reprendre', () => {
  const kit = new Kit('rel');
  let reader: User, crew: User[], roots: any[];
  beforeAll(async () => {
    await kit.start();
    // Les tenues de démonstration et celles des autres fichiers de test ne comptent pas dans ces essais.
    await kit.db.$executeRaw`UPDATE outfits SET mutation_policy = 'CLOSED'`;
    [reader, ...crew] = await kit.crew(7);
    roots = [];
    for (const u of crew) { roots.push(await kit.root(u)); roots.push(await kit.root(u, ['TOP', 'BOTTOM', 'FOOTWEAR'].map((f) => kit.other(f, [], 1)))); }
  }, 90_000);
  afterAll(() => kit.stop());

  const page = async (query: string, u: User | null = reader) => {
    const r = await kit.call('GET', `/relays?${query}`, u?.token);
    expect(r.status, JSON.stringify(r.body)).toBe(200);
    return r.body as { data: any[]; page: any; alternatives: string[] };
  };
  const all = async (family: string, u: User | null = reader, limit = 4) => {
    const out: any[] = [];
    for (let cursor = ''; ;) {
      const p = await page(`family=${family}&limit=${limit}${cursor}`, u);
      out.push(...p.data);
      if (!p.page.nextCursor) return out;
      cursor = `&cursor=${p.page.nextCursor}`;
    }
  };

  it('chaque carte porte une pièce de la famille demandée, sur une tenue ouverte que personne n\'a mutée', async () => {
    for (const family of ['TOP', 'BOTTOM', 'FOOTWEAR']) {
      const cards = await all(family);
      expect(cards).toHaveLength(12);
      for (const c of cards) {
        const item = c.outfit.items.find((i: any) => i.garment.id === c.garmentId);
        expect(item.garment.family).toBe(family);
        expect(c.outfit.viewer.canMutate).toBe(true);
        expect(c.outfit.counters.children).toBe(0);
      }
    }
  });

  it('pages sans doublon ; tous les auteurs passent avant qu\'un seul revienne', async () => {
    const cards = await all('BOTTOM');
    expect(new Set(cards.map((c) => c.outfit.id)).size).toBe(12);
    expect(new Set(cards.slice(0, 6).map((c) => c.outfit.author.id)).size).toBe(6);
  });

  it('ordre stable dans la journée, propre à chaque lecteur', async () => {
    const ids = (cards: any[]) => cards.map((c) => c.outfit.id).join();
    const mine = ids(await all('BOTTOM'));
    expect(ids(await all('BOTTOM'))).toBe(mine);
    const [another] = await kit.crew(1);
    expect(ids(await all('BOTTOM', another))).not.toBe(mine);
    expect(await all('BOTTOM', null)).toHaveLength(12);
  });

  it('explorer ne change rien au fil : même contenu, une carte pour dix au plus', async () => {
    const feed = async () => (await kit.call('GET', '/feed?limit=20', reader.token)).body.data.map((e: any) => [e.outfit.id, e.reason]);
    const before = await feed();
    await all('TOP'); await all('BOTTOM');
    expect(await feed()).toEqual(before);
    expect(before.filter((e: any) => e[1] === 'awaiting_relay').length).toBeLessThanOrEqual(2);
  });

  it('jamais la sienne, ni celle d\'un compte bloqué, privé, fermé, ou déjà mutée', async () => {
    const gone = async (id: string) => expect((await all('BOTTOM')).map((c) => c.outfit.id)).not.toContain(id);
    const [a, b, c, d] = crew;
    const mine = await kit.root(reader);
    await gone(mine.id);
    await kit.block(b, reader);
    await gone(roots[2].id);
    await kit.call('PATCH', '/me/profile', c.token, { isPrivate: true });
    await kit.db.outfit.updateMany({ where: { authorId: c.id }, data: { visibility: 'FOLLOWERS' } });
    await gone(roots[4].id);
    await kit.db.outfit.update({ where: { id: roots[6].id }, data: { mutationPolicy: 'CLOSED' } });
    await gone(roots[6].id);
    const [heir] = await kit.crew(1);
    await kit.mutate(heir, roots[0]);
    await gone(roots[0].id);
    expect([a.id, d.id]).toHaveLength(2);
  });

  it('bloqué entre l\'affichage et le choix : la mutation est refusée comme si la tenue n\'existait pas', async () => {
    const card = (await all('BOTTOM')).find((c) => c.outfit.author.id === crew[5].id);
    await kit.block(crew[5], reader);
    const r = await kit.tryMutate(reader, card.outfit);
    expect([r.status, r.body.code]).toEqual([404, 'OUTFIT_NOT_FOUND']);
  });

  it('famille sans offre : page vide, et les familles où il y en a', async () => {
    const p = await page('family=OUTERWEAR');
    expect(p.data).toEqual([]);
    expect(p.alternatives).toEqual(expect.arrayContaining(['TOP', 'BOTTOM', 'FOOTWEAR']));
    expect((await page('family=BOTTOM')).alternatives).toEqual([]);
  });

  it('paramètres refusés', async () => {
    for (const q of ['family=ACCESSORY', 'family=', '', 'family=TOP&cursor=x', 'family=TOP&limit=x']) expect((await kit.call('GET', `/relays?${q}`, reader.token)).status, q).toBe(400);
  });
});
