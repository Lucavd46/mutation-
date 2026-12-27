import { randomUUID } from 'node:crypto';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { Kit } from './kit';

/** Lot 05 : deux variantes, deux appareils, réponses perdues. Une seule mutation, une seule alerte. */
describe('variantes d\'une même mutation', () => {
  const kit = new Kit('var');
  beforeAll(() => kit.start(), 60_000);
  afterAll(() => kit.stop());

  const bodyOf = (root: any, skip: number) => {
    const used = root.items.map((i: any) => i.garment.id), kept = root.items.find((i: any) => i.garment.family === 'BOTTOM').garment.id;
    return { items: kit.items([kit.other('TOP', used, skip), kept, kit.other('FOOTWEAR', used, skip)]), inheritedGarmentId: kept };
  };
  const send = (token: string, root: any, skip: number, key: string) =>
    kit.call('POST', `/outfits/${root.id}/mutations`, token, bodyOf(root, skip), { 'idempotency-key': key });
  const alerts = async (token: string) => (await kit.call('GET', '/notifications', token)).body.data.filter((n: any) => n.type !== 'new_follower');

  it('A et B publiées au même instant depuis deux appareils : une seule passe, une seule alerte', async () => {
    const [author, me] = await kit.crew(2), root = await kit.root(author);
    const res = await Promise.all([send(me.token, root, 0, randomUUID()), send(me.token, root, 1, randomUUID())]);
    expect(res.map((r) => r.status).sort()).toEqual([201, 409]);
    expect(res.find((r) => r.status === 409)!.body.code).toBe('MUTATION_ALREADY_EXISTS');
    expect(await kit.db.outfit.count({ where: { parentId: root.id } })).toBe(1);
    const [alert, ...rest] = await alerts(author.token);
    expect(rest).toEqual([]);
    expect(alert.actorsCount ?? alert.actors.length).toBe(1);
  });

  it('réponse perdue puis renvois : la même tenue ; l\'autre variante sous la même clé est refusée', async () => {
    const [author, me] = await kit.crew(2), root = await kit.root(author), key = randomUUID();
    const res = await Promise.all(Array.from({ length: 6 }, () => send(me.token, root, 0, key)));
    expect(new Set(res.map((r) => r.body.id)).size).toBe(1);
    const other = await send(me.token, root, 1, key);
    expect([other.status, other.body.code]).toEqual([409, 'IDEMPOTENCY_KEY_REUSED']);
    expect(await alerts(author.token)).toHaveLength(1);
  });

  it('import supprimé pendant la composition : la pièce refusée est nommée', async () => {
    const [author, me] = await kit.crew(2), root = await kit.root(author), body = bodyOf(root, 0), gone = randomUUID();
    body.items[0].garmentId = gone;
    const r = await kit.call('POST', `/outfits/${root.id}/mutations`, me.token, body);
    expect([r.status, r.body.code, r.body.errors[0].code]).toEqual([422, 'GARMENT_NOT_FOUND', gone]);
  });
});
