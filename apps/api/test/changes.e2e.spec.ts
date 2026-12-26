import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { Kit, User } from './kit';

/** Lot 07 : « Depuis ta dernière visite » (D-070). Récit Sam → Lou → Eden, puis une branche où le jean vit jusqu'en G3. */
describe('depuis ta dernière visite', () => {
  const kit = new Kit('chg');
  beforeAll(() => kit.start(), 60_000);
  afterAll(() => kit.stop());

  const changes = async (u: User) => { const r = await kit.call('GET', '/notifications/changes', u.token); expect(r.status, JSON.stringify(r.body)).toBe(200); return r.body.data as any[]; };
  const seen = async (u: User, outfitIds: string[]) => expect((await kit.call('POST', '/notifications/seen', u.token, { outfitIds })).status).toBe(204);
  const unread = async (u: User) => (await kit.call('GET', '/notifications/unread-count', u.token)).body.count as number;
  const ids = (b: any) => b.steps.map((s: any) => s.outfitId);
  const dump = (u: User) => Promise.all(['/notifications/changes', '/notifications'].map((p) => kit.call('GET', p, u.token))).then((r) => JSON.stringify(r));

  /** Sam G0 ─ Lou G1 ─ Eden G2 (garde le haut : le jean s'arrête) ; Sam ─ Mia G1 ─ Noa G2 ─ Ugo G3 (le jean vit). */
  const story = async () => {
    const [sam, lou, eden, mia, noa, ugo] = await kit.crew(6);
    const g0 = await kit.root(sam), jean = kit.pieceOf(g0);
    const l1 = await kit.mutate(lou, g0), e2 = await kit.mutate(eden, l1, 'TOP');
    return { sam, lou, eden, mia, noa, ugo, g0, jean, l1, e2 };
  };

  it('le jean s\'arrête chez Eden ; la branche sœur vit jusqu\'en G3 et reste séparée', async () => {
    const s = await story();
    let [card, ...rest] = await changes(s.sam);
    expect(rest).toEqual([]);
    expect(card).toMatchObject({ originItemId: s.jean, count: 1 });
    expect(card.branches).toHaveLength(1);
    expect(card.branches[0]).toMatchObject({ lastSeen: { id: s.g0.id }, latest: { id: s.l1.id }, stopped: true });
    expect(ids(card.branches[0])).toEqual([s.l1.id]); // Eden ne porte pas le jean : jamais annoncé comme sa suite
    const m1 = await kit.mutate(s.mia, s.g0), n2 = await kit.mutate(s.noa, m1), u3 = await kit.mutate(s.ugo, n2);
    [card] = await changes(s.sam);
    expect(card.count).toBe(4);
    expect(card.branches.map(ids)).toEqual([[m1.id, n2.id, u3.id], [s.l1.id]]);
    expect(card.branches[0]).toMatchObject({ lastSeen: { id: s.g0.id }, latest: { id: u3.id }, stopped: false });
    expect(card.branches[0].steps.map((x: any) => x.generation)).toEqual([1, 2, 3]);
    // Aucune alerte de plus que celles de D-051 : deux mutations reçues, une ligne pour la pièce.
    expect(await unread(s.sam)).toBe(3);
    expect(card.alertIds).toHaveLength(3);
  });

  it('point de lecture : par étape, monotone sur deux appareils, une arrivée pendant la lecture reste à voir', async () => {
    const s = await story(), m1 = await kit.mutate(s.mia, s.g0), n2 = await kit.mutate(s.noa, m1);
    await changes(s.sam); // appareil 1 affiche tout
    const u3 = await kit.mutate(s.ugo, n2); // arrive pendant la lecture, dans la même alerte de pièce
    await seen(s.sam, [m1.id, n2.id]);
    let [card] = await changes(s.sam);
    expect(card.branches.map(ids).sort()).toEqual([[u3.id], [s.l1.id]].sort()); // la branche sœur n'est pas perdue
    expect(card.branches.find((b: any) => b.latest.id === u3.id).lastSeen.id).toBe(n2.id);
    // Appareil 2, en retard, renvoie un point plus ancien : rien ne recule.
    await Promise.all([seen(s.sam, [m1.id]), seen(s.sam, [u3.id]), seen(s.sam, [s.l1.id])]);
    expect(await changes(s.sam)).toEqual([]);
    expect(await unread(s.sam)).toBe(0);
    await seen(s.sam, [m1.id]);
    expect(await changes(s.sam)).toEqual([]);
  });

  it('lire tout jusqu\'à une date ne lit pas ce qui est arrivé après', async () => {
    const s = await story(), upTo = (await kit.call('GET', '/notifications', s.sam.token)).body.data[0].createdAt;
    const m1 = await kit.mutate(s.mia, s.g0);
    expect((await kit.call('POST', '/notifications/read', s.sam.token, { upTo })).status).toBe(204);
    const [card] = await changes(s.sam);
    expect(card.branches.map(ids)).toEqual([[m1.id]]);
    expect((await kit.call('POST', '/notifications/read', s.sam.token, { upTo: 'hier' })).status).toBe(400);
  });

  it('porteur supprimé, bloqué ou passé en privé : ni tenue, ni nom, ni vignette', async () => {
    const s = await story(), m1 = await kit.mutate(s.mia, s.g0), n2 = await kit.mutate(s.noa, m1), u3 = await kit.mutate(s.ugo, n2);
    expect((await kit.call('DELETE', `/outfits/${n2.id}`, s.noa.token)).status).toBe(204);
    let [card] = await changes(s.sam);
    expect(card.branches.map(ids)).toEqual([[m1.id, u3.id], [s.l1.id]]);
    // Il ne reste que le lien de parenté du nœud fantôme, déjà public dans l'arbre (D-054).
    expect((await dump(s.sam)).replace(new RegExp(`"(parentId|fromOutfitId)":"${n2.id}"`, 'g'), '')).not.toContain(n2.id);
    expect(await dump(s.sam)).not.toContain(s.noa.handle);
    await kit.block(s.ugo, s.sam);
    [card] = await changes(s.sam);
    expect(card.branches.map(ids)).toEqual(expect.arrayContaining([[m1.id], [s.l1.id]]));
    const after = JSON.stringify(await changes(s.sam));
    expect(after).not.toContain(u3.id);
    expect(after).not.toContain(s.ugo.handle);
    // Déjà vue puis cachée : « avant » recule à la dernière tenue que Sam peut encore ouvrir.
    await seen(s.sam, [m1.id, s.l1.id]);
    expect(await changes(s.sam)).toEqual([]);
  });

  it('dernière tenue vue devenue inaccessible : la précédente la remplace', async () => {
    const s = await story(), m1 = await kit.mutate(s.mia, s.g0);
    await seen(s.sam, [m1.id, s.l1.id]);
    const n2 = await kit.mutate(s.noa, m1);
    await kit.block(s.sam, s.mia);
    const [card] = await changes(s.sam);
    expect(card.branches).toHaveLength(1);
    expect(card.branches[0]).toMatchObject({ lastSeen: { id: s.g0.id }, latest: { id: n2.id } });
  });

  it('plus de trois reprises en une heure : l\'alerte groupée se lit tenue par tenue', async () => {
    const [sam, ...crew] = await kit.crew(6), g0 = await kit.root(sam), kids = [];
    for (const u of crew) kids.push(await kit.mutate(u, g0));
    const [card] = await changes(sam);
    expect(card.count).toBe(5);
    expect(card.branches).toHaveLength(5);
    await seen(sam, kids.slice(0, 4).map((k) => k.id));
    expect((await changes(sam))[0].branches.map(ids)).toEqual([[kids[4].id]]);
    await seen(sam, [kids[4].id]);
    expect(await changes(sam)).toEqual([]);
    expect(await unread(sam)).toBe(0);
  });

  it('réglage de silence respecté, rien pour un autre compte, session exigée, corps contrôlé', async () => {
    const [sam, lou, eden] = await kit.crew(3), g0 = await kit.root(sam);
    expect(await changes(sam)).toEqual([]);
    expect((await kit.call('PATCH', '/me/settings', sam.token, { notifications: { pieceSurvival: false } })).status).toBe(200);
    const l1 = await kit.mutate(lou, g0), e2 = await kit.mutate(eden, l1);
    const [card] = await changes(sam);
    expect(ids(card.branches[0])).toEqual([l1.id]); // la suite de la pièce est coupée, pas « a muté ta tenue »
    expect(JSON.stringify(card)).not.toContain(e2.id);
    expect(await changes(eden)).toEqual([]);
    await seen(eden, [l1.id]); // les alertes d'un autre ne bougent pas
    expect(await unread(sam)).toBe(1);
    expect((await kit.call('GET', '/notifications/changes')).status).toBe(401);
    expect((await kit.call('POST', '/notifications/seen', sam.token, { outfitIds: 'x' })).status).toBe(400);
  });
});
