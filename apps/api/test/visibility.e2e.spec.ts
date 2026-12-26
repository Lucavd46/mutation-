/** B-080 et B-081 : ce que chaque lecteur voit d'un Drop et d'un ADN. Vraie base, aucun mock. */
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { Kit, User } from './kit';

const k = new Kit('v');
beforeAll(() => k.start());
afterAll(() => k.stop());

async function openDrop() {
  const look = await k.root(await k.register());
  const imposed = look.items.find((i: any) => i.garment.family === 'BOTTOM');
  const c = await k.db.challenge.create({ data: {
    market: 'FR', timezone: 'Europe/Paris', dropDate: new Date(Date.UTC(1960, 0, 1 + Math.floor(Math.random() * 9000))), title: 'Drop de test',
    startsAt: new Date(Date.now() - 60_000), endsAt: new Date(Date.now() + 3600_000), status: 'LIVE', rootOutfitId: look.id, imposedItemId: imposed.id,
  } });
  return {
    id: c.id, look, pieceId: imposed.id as string,
    get: async (u?: User) => (await k.call('GET', `/daily-drops/${c.id}`, u?.token)).body,
    archived: async (u?: User) => {
      for (let cursor = ''; ;) {
        const { body } = await k.call('GET', `/daily-drops?limit=50${cursor && `&cursor=${cursor}`}`, u?.token);
        const found = body.data.find((x: any) => x.id === c.id);
        if (found || !body.page.hasMore) return found;
        cursor = body.page.nextCursor;
      }
    },
    close: () => k.db.challenge.update({ where: { id: c.id }, data: { status: 'CLOSED', endsAt: new Date() } }),
  };
}

describe('Drop : bilan collectif stable, sélection propre à chaque lecteur (B-080, D-053)', () => {
  it('deux branches, la plus longue finit chez une personne masquée', async () => {
    const d = await openDrop();
    const [ann, ben, hidden, cleo, follower, stranger] = await k.crew(6);
    // Branche longue G1 ann → G2 ben → G3 hidden ; branche courte G1 cleo.
    const g1 = await k.mutate(ann, d.look), g2 = await k.mutate(ben, g1), g3 = await k.mutate(hidden, g2);
    await k.mutate(cleo, d.look);
    await k.call('PUT', `/users/${hidden.id}/follow`, follower.token);
    await k.block(stranger, hidden); // blocage par le lecteur
    await k.block(hidden, cleo); // blocage subi par le lecteur

    const check = async (closed: boolean, seesEnd: (User | undefined)[], masked: (User | undefined)[]) => {
      for (const u of [...seesEnd, ...masked]) {
        const sees = seesEnd.includes(u);
        for (const body of closed ? [await d.get(u), await d.archived(u)] : [await d.get(u)]) {
          // Un seul nombre pour tous : deux nombres différents trahissaient une participation cachée.
          expect(body.participantsCount).toBe(4);
          expect(body.chain).toEqual({ generations: 4, maxGeneration: 3, stylists: 4, endOutfitId: sees ? g3.id : g2.id, endGeneration: sees ? 3 : 2 });
          expect(body.recap).toEqual(closed ? body.chain : null);
          if (!sees) {
            expect(JSON.stringify(body)).not.toContain(g3.id);
            expect(JSON.stringify(body)).not.toContain(hidden.handle);
          }
          // Le lien donné s'ouvre toujours pour ce lecteur.
          expect((await k.call('GET', `/outfits/${body.chain.endOutfitId}`, u?.token)).status).toBe(200);
        }
        const replay = (await k.call('GET', `/pieces/${d.pieceId}?through=${sees ? g3.id : g2.id}`, u?.token)).body;
        expect(replay.steps.nodes.slice(0, sees ? 4 : 3).every((n: any) => n.status === 'published')).toBe(true);
        expect(JSON.stringify(replay).includes(hidden.handle)).toBe(sees);
      }
    };
    await check(false, [undefined, hidden, ann, follower], [stranger, cleo]);
    await d.close();
    await check(true, [undefined, hidden, ann, follower], [stranger, cleo]);
    // Compte privé : son abonné accepté voit encore la fin, plus le visiteur.
    await k.call('PATCH', '/me/profile', hidden.token, { isPrivate: true });
    await check(true, [hidden, follower], [undefined, ann, stranger, cleo]);
  }, 60_000);

  it('compte supprimé : le total ne bouge pas, le lien ne mène plus à lui ; tenue effacée : le bilan recule', async () => {
    const d = await openDrop();
    const [a, b] = await k.crew(2);
    const g1 = await k.mutate(a, d.look), g2 = await k.mutate(b, g1);
    await d.close();
    expect((await d.get()).recap).toMatchObject({ endOutfitId: g2.id, stylists: 2 });
    expect((await k.call('DELETE', '/me', b.token, { password: 'mot-de-passe-solide' })).status).toBe(202);
    expect(await d.get()).toMatchObject({ participantsCount: 2, recap: { generations: 3, stylists: 2, endOutfitId: g1.id, endGeneration: 1 } });
    await k.call('DELETE', `/outfits/${g1.id}`, a.token);
    // Plus aucun porteur consultable : le lien revient à la racine.
    expect(await d.get()).toMatchObject({ participantsCount: 1, recap: { stylists: 1, endOutfitId: d.look.id, endGeneration: 0 } });
  });

  it('fenêtre de 19 h à 19 h, heure de Paris, aux deux changements d’heure', async () => {
    const { dropWindow } = await import('../dist/outfits/daily-drops');
    const at = async (iso: string) => {
      const w = await dropWindow(k.db, new Date(iso));
      return [w.day.toISOString().slice(0, 10), w.start.toISOString(), w.end.toISOString(), (+w.end - +w.start) / 3600_000];
    };
    expect(await at('2026-10-25T00:30:00Z')).toEqual(['2026-10-24', '2026-10-24T17:00:00.000Z', '2026-10-25T18:00:00.000Z', 25]); // heure d'hiver
    expect(await at('2026-10-25T17:59:59Z')).toEqual(await at('2026-10-25T00:30:00Z'));
    expect((await at('2026-10-25T18:00:00Z')).slice(0, 2)).toEqual(['2026-10-25', '2026-10-25T18:00:00.000Z']);
    expect(await at('2027-03-28T10:00:00Z')).toEqual(['2027-03-27', '2027-03-27T18:00:00.000Z', '2027-03-28T17:00:00.000Z', 23]); // heure d'été
    expect((await at('2027-03-28T17:00:00Z')).slice(0, 2)).toEqual(['2027-03-28', '2027-03-28T17:00:00.000Z']);
  });
});

describe('ADN public à partir de trois créations (B-081, D-020)', () => {
  const dna = async (id: string, u?: User) => (await k.call('GET', `/users/${id}`, u?.token)).body.profile.styleDna;

  it('0, 2 puis 3 créations, suppression de la troisième, visiteur sans accès', async () => {
    const [a, visitor] = await k.crew(2);
    const looks: any[] = [];
    expect(await dna(a.id, visitor)).toEqual([]);
    for (let i = 0; i < 2; i++) looks.push(await k.root(a, ['TOP', 'BOTTOM', 'FOOTWEAR'].map((f) => k.other(f, [], i))));
    for (const u of [undefined, visitor, a]) expect(await dna(a.id, u)).toEqual([]);
    looks.push(await k.root(a, ['TOP', 'BOTTOM', 'FOOTWEAR'].map((f) => k.other(f, [], 2))));
    const full = await dna(a.id, visitor);
    expect(full.length).toBeGreaterThan(0);
    expect(await dna(a.id, a)).toEqual(full);
    await k.call('PATCH', '/me/profile', a.token, { isPrivate: true });
    expect(await dna(a.id, visitor)).toEqual([]);
    expect(await dna(a.id, a)).toEqual(full);
    await k.call('PATCH', '/me/profile', a.token, { isPrivate: false });
    await k.call('DELETE', `/outfits/${looks[2].id}`, a.token);
    expect(await dna(a.id, visitor)).toEqual([]);
  });

  it('le fil « Pour toi » garde son goût privé dès la première tenue', async () => {
    const [fan, author] = await k.crew(2);
    const universe = (u: string) => ['TOP', 'BOTTOM', 'FOOTWEAR'].map((f) => k.G.find((g) => g.family === f && g.universes.includes(u))?.id);
    const [mine, far] = ['workwear', 'sportswear', 'techwear', 'vintage', 'y2k', 'skate', 'minimal'].map(universe).filter((x) => x.every(Boolean));
    await k.root(author, mine);
    await k.root(author, far);
    await k.root(fan, mine); // une seule création : ADN public vide, goût déjà actif
    expect(await dna(fan.id, fan)).toEqual([]);
    const { data } = (await k.call('GET', '/feed?limit=20', fan.token)).body;
    expect(data.some((e: any) => e.reason === 'universe_match')).toBe(true);
  });

  it('pièce héritée : les deux calculs sur la même fixture (choix laissé à luca, calcul en vigueur conservé)', async () => {
    const [a, b] = await k.crew(2);
    const parent = await k.root(a);
    await k.mutate(b, parent);
    for (let i = 3; i < 5; i++) await k.root(b, ['TOP', 'BOTTOM', 'FOOTWEAR'].map((f) => k.other(f, [], i)));
    const count = (skipInherited: boolean) => k.db.$queryRawUnsafe<{ slug: string; n: number }[]>(`
      SELECT st.slug, count(*)::int n FROM outfit_items i JOIN outfits o ON o.id = i.outfit_id
        JOIN garment_style_tags gst ON gst.garment_id = i.garment_id JOIN style_tags st ON st.id = gst.style_tag_id
       WHERE o.author_id = '${b.id}' ${skipInherited ? 'AND i.inherited_from_item_id IS NULL' : ''} GROUP BY 1 ORDER BY n DESC, 1 LIMIT 6`);
    const share = (rows: { slug: string; n: number }[]) => rows.map((r) => [r.slug, Math.round((r.n * 100) / rows.reduce((s, x) => s + x.n, 0))]);
    const [withKept, without] = [share(await count(false)), share(await count(true))];
    expect((await dna(b.id)).map((d: any) => [d.universe, d.percent])).toEqual(withKept);
    expect(without).not.toEqual(withKept); // l'écart existe : voir DECISIONS.md, proposition P-1
  });
});
