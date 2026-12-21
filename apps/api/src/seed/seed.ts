/**
 * Seed MVP : catalogue maison (photos CC0 et Commons, illustrations maison) +
 * DONNÉES DE DÉMONSTRATION marquées is_demo (utilisateurs fictifs, lignées du prototype E).
 * Idempotent : ne recrée rien de ce qui existe déjà.
 */
import 'reflect-metadata';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { createHash } from 'node:crypto';
import { PrismaService } from '../prisma.service';

const commons = {
  'glasses_shield.webp': ['PUBLIC_DOMAIN', 'Irisfz, Wikimedia Commons, domaine public'],
  'glasses_oval_tint.webp': ['CC_BY_4_0', 'Science Museum, London (Wellcome Collection), CC BY 4.0'],
  'backpack_black.webp': ['CC_BY_SA_4_0', 'Jassebosse, CC BY-SA 4.0 (modification sous la même licence)'],
} as const;

const FAMILY: Record<string, 'TOP' | 'OUTERWEAR' | 'BOTTOM' | 'FOOTWEAR' | 'ACCESSORY'> = {
  haut: 'TOP', couche: 'OUTERWEAR', bas: 'BOTTOM', chaussures: 'FOOTWEAR', secondaire: 'ACCESSORY',
};
/** Position par défaut sur le canvas 9:16 (le client recompose en flat lay à l'échelle réelle). */
const SLOT: Record<string, [number, number]> = { TOP: [0.5, 0.3], OUTERWEAR: [0.5, 0.3], BOTTOM: [0.5, 0.62], FOOTWEAR: [0.5, 0.9], ACCESSORY: [0.82, 0.12] };

export async function seed(db: PrismaService, opts: { demo: boolean } = { demo: true }) {
  const data = JSON.parse(readFileSync(join(__dirname, '..', '..', 'seed-data', 'catalog.json'), 'utf8'));
  const catFamily: Record<string, string> = {};
  for (const [i, c] of data.categories.entries()) {
    catFamily[c.id] = FAMILY[c.family];
    await db.category.upsert({ where: { slug: c.id }, update: {}, create: { slug: c.id, nameFr: c.label, nameEn: c.label, family: FAMILY[c.family], sortOrder: i } });
  }
  for (const [i, u] of data.universes.entries()) {
    await db.styleTag.upsert({ where: { slug: u.id }, update: {}, create: { slug: u.id, nameFr: u.label, nameEn: u.label, sortOrder: i } });
  }
  const cats = Object.fromEntries((await db.category.findMany()).map((c) => [c.slug, c.id]));
  const tags = Object.fromEntries((await db.styleTag.findMany()).map((t) => [t.slug, t.id]));
  const garmentId: Record<string, string> = {};
  for (const p of data.pieces) {
    const key = `garments/${p.file}`;
    const up = await db.upload.upsert({
      where: { storageKey: key }, update: {},
      create: { kind: 'GARMENT_CUTOUT', status: 'READY', storageKey: key, mimeType: p.file.endsWith('.png') ? 'image/png' : 'image/webp', width: p.file.endsWith('.png') ? 600 : 800, height: p.file.endsWith('.png') ? 600 : 800, readyAt: new Date() },
    });
    const attribution = commons[p.file as keyof typeof commons];
    const licenseSource = attribution?.[0] ?? (p.file.endsWith('.png') ? 'IN_HOUSE' : 'PUBLIC_DOMAIN');
    const licenseRef = p.file.endsWith('.png') ? 'Illustration maison MUTATION'
      : (attribution?.[1] ?? 'Clothing dataset (A. Grigorev), CC0 1.0') + ' — voir static/garments/CREDITS.md';
    let g = await db.garment.findFirst({ where: { imageUploadId: up.id } });
    if (!g) {
      g = await db.garment.create({
        data: {
          source: 'CATALOG', categoryId: cats[p.cat], name: p.name, colorPrimary: p.hex, colors: p.colors, fit: p.fit, seasonTag: p.season,
          imageUploadId: up.id, licenseSource, licenseRef,
          styleTags: { create: p.universes.filter((u: string) => tags[u]).map((u: string) => ({ styleTagId: tags[u] })) },
        },
      });
    }
    if (attribution && (g.licenseSource !== licenseSource || g.licenseRef !== licenseRef)) {
      await db.garment.update({ where: { id: g.id }, data: { licenseSource, licenseRef } });
    }
    garmentId[p.slug] = g.id;
  }
  if (!opts.demo) return { garments: Object.keys(garmentId).length, outfits: 0 };

  const userId: Record<string, string> = {};
  for (const u of data.users) {
    const existing = await db.profile.findUnique({ where: { handle: u.handle } });
    if (existing) { userId[u.handle] = existing.userId; continue; }
    const created = await db.user.create({
      data: {
        isDemo: true, birthDate: new Date('1998-01-01'), termsVersion: 'demo', termsAcceptedAt: new Date(),
        profile: { create: { handle: u.handle, displayName: u.name, bio: `${u.bio} · Données de démonstration`, countryCode: /^[A-Z]{2}$/.test(u.country ?? '') ? u.country : null, level: Math.min(Math.max(u.level, 1), 50) } },
      },
    });
    userId[u.handle] = created.id;
  }

  const outfitId: Record<string, string> = {};
  const already = await db.outfit.count({ where: { isDemo: true } });
  if (already > 0) return { garments: Object.keys(garmentId).length, outfits: already };
  const ordered = [...data.outfits].sort((a, b) => a.gen - b.gen || a.date.localeCompare(b.date));
  let created = 0;
  for (const o of ordered) {
    if (o.parent && !outfitId[o.parent]) continue;
    const parentItems = o.parent ? await db.outfitItem.findMany({ where: { outfitId: outfitId[o.parent] } }) : [];
    const pieces: string[] = o.items.filter((s: string) => garmentId[s]);
    const z: Record<string, number> = { BOTTOM: 1, TOP: 2, OUTERWEAR: 3, FOOTWEAR: 4, ACCESSORY: 5 };
    const fam = (s: string) => catFamily[data.pieces.find((p: any) => p.slug === s).cat];
    try {
      const row = await db.$transaction(async (tx) => {
        const r = await tx.outfit.create({
          data: {
            authorId: userId[o.author], parentId: o.parent ? outfitId[o.parent] : null, isDemo: true, origin: 'EDITORIAL',
            caption: o.caption, countryCode: /^[A-Z]{2}$/.test(o.country ?? '') ? o.country : null, publishedAt: new Date(`${o.date}T18:00:00Z`),
            likesCount: o.likes ?? 0, savesCount: o.saves ?? 0,
            garmentSetHash: createHash('sha256').update(pieces.map((s) => garmentId[s]).sort().join(',')).digest('hex'),
            styleTags: tags[o.style] ? { create: [{ styleTagId: tags[o.style], isPrimary: true }] } : undefined,
            items: {
              create: pieces.map((s) => ({
                garmentId: garmentId[s], posX: SLOT[fam(s)][0], posY: SLOT[fam(s)][1], zIndex: z[fam(s)],
                inheritedFromItemId: s === o.inherited ? parentItems.find((pi) => pi.garmentId === garmentId[s])?.id ?? null : null,
              })),
            },
          },
          select: { id: true, rootId: true, path: true },
        });
        await tx.outfit.updateMany({ where: { id: { in: r.path.slice(0, -1) } }, data: { descendantsCount: { increment: 1 } } });
        return r;
      });
      outfitId[o.id] = row.id;
      created++;
      if (!o.parent && /^MT-[0-9A-HJKMNP-TV-Z]{4,8}$/.test(o.code ?? '')) {
        await db.lineage.update({ where: { rootOutfitId: row.id }, data: { code: o.code } }).catch(() => undefined);
      }
    } catch (e) {
      console.warn(`tenue de démo ${o.id} ignorée :`, (e as Error).message.split('\n').pop());
    }
  }
  await db.$executeRaw`
    UPDATE lineages l SET node_count = s.n, max_generation = s.maxg, stylist_count = s.st, leaf_count = s.lv,
           country_count = s.cc, stats_computed_at = now()
      FROM (SELECT root_id, count(*)::int n, max(generation)::int maxg, count(DISTINCT author_id)::int st,
                   count(*) FILTER (WHERE children_count = 0)::int lv, count(DISTINCT country_code)::int cc
              FROM outfits GROUP BY root_id) s
     WHERE l.root_outfit_id = s.root_id`;
  return { garments: Object.keys(garmentId).length, outfits: created };
}

if (require.main === module) {
  const db = new PrismaService();
  seed(db, { demo: process.env.SEED_DEMO !== '0' })
    .then((r) => console.log('seed OK', r))
    .catch((e) => { console.error(e); process.exit(1); })
    .finally(() => db.$disconnect());
}
