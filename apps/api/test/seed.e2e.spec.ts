/** Relancer le seed met à jour les pièces du catalogue sans toucher aux tenues (constat 4-21). */
import 'reflect-metadata';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { PrismaService } from '../dist/prisma.service';
import { seed } from '../dist/seed/seed';

let db: PrismaService;
const outfits = async () => JSON.stringify(await db.outfitItem.findMany({ orderBy: { id: 'asc' }, select: { id: true, outfitId: true, garmentId: true, inheritedFromItemId: true } }));
const piece = (name: string) => db.garment.findFirstOrThrow({ where: { name, source: 'CATALOG' }, include: { image: true, category: true, styleTags: { include: { styleTag: true } } } });

beforeAll(async () => { db = new PrismaService(); await seed(db); });
afterAll(async () => { await seed(db); await db.$disconnect(); });

describe('seed relancé sur une base existante', () => {
  it('met à jour nom, catégorie, couleurs, univers et image en gardant identifiants et tenues', async () => {
    const before = await piece('Cargo beige');
    const count = await db.garment.count({ where: { source: 'CATALOG' } });
    const wrong = await db.category.findFirstOrThrow({ where: { slug: 'jogging' } });
    const tag = await db.styleTag.findFirstOrThrow({ where: { slug: 'football' } });
    await db.upload.update({ where: { id: before.imageUploadId! }, data: { storageKey: 'garments/cargo_beige.webp' } });
    await db.garment.update({
      where: { id: before.id },
      data: { name: 'Ancien nom', categoryId: wrong.id, colors: ['bleu bugatti'], styleTags: { deleteMany: {}, create: [{ styleTagId: tag.id }] } },
    });
    const items = await outfits();
    expect(items).toContain(before.id);

    await seed(db);

    const after = await piece('Cargo beige');
    expect(after.id).toBe(before.id);
    expect(after.imageUploadId).toBe(before.imageUploadId);
    expect(after.image!.storageKey).toBe('garments/cargo_beige_v2.webp');
    expect(after.category.slug).toBe('cargo');
    expect(after.colors).toEqual(['beige']);
    expect(after.styleTags.map((t) => t.styleTag.slug).sort()).toEqual(['gorpcore', 'streetwear', 'workwear']);
    expect(await outfits()).toBe(items);
    expect(await db.garment.count({ where: { source: 'CATALOG' } })).toBe(count);
  });

  it('ne réécrit rien quand le catalogue n’a pas changé', async () => {
    const stamp = async () => JSON.stringify(await db.garment.findMany({ where: { source: 'CATALOG' }, orderBy: { id: 'asc' }, select: { id: true, updatedAt: true } }));
    const before = await stamp();
    await seed(db);
    expect(await stamp()).toBe(before);
  });
});
