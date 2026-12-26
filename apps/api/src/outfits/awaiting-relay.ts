import { Prisma } from '../generated/prisma/client';
import type { PrismaService } from '../prisma.service';
import type { Viewer } from '../social/access';

/** Une tenue sur dix au plus. */
export const relaySlots = (pageLength: number) => Math.floor(pageLength / 10);

/**
 * Tenues publiques jamais mutées à glisser dans le fil (D-057) : à tour de rôle le bout d'une longue chaîne
 * et une première génération, d'abord celles des comptes récents. Ni tenue du jour (laissée au fil normal),
 * ni auteur déjà présent sur la page, ni pièce privée ou retirée. L'ordre change chaque jour et par lecteur.
 */
export async function awaitingRelay(db: PrismaService, viewer: Viewer, count: number, page: number, seen: { ids: string[]; authorIds: string[] }): Promise<string[]> {
  if (count < 1) return [];
  const seed = `${viewer.id ?? ''}:${new Date().toISOString().slice(0, 10)}`;
  const hidden = [...seen.authorIds, ...viewer.blocked, ...(viewer.id ? [viewer.id] : [])];
  const pick = (chains: boolean) => db.$queryRaw<{ id: string; author_id: string }[]>`
    SELECT o.id, o.author_id FROM outfits o JOIN users u ON u.id = o.author_id AND u.status = 'ACTIVE'
      ${chains ? Prisma.sql`JOIN outfit_items i ON i.outfit_id = o.id AND i.inherited_from_item_id IS NOT NULL
        JOIN garments g ON g.id = i.garment_id AND g.source = 'CATALOG' AND g.image_upload_id IS NOT NULL` : Prisma.empty}
     WHERE o.children_count = 0 AND o.status = 'PUBLISHED' AND o.deleted_at IS NULL AND o.visibility = 'PUBLIC' AND o.mutation_policy = 'OPEN'
       AND o.published_at BETWEEN now() - interval '90 days' AND now() - interval '1 day'
       AND o.generation ${chains ? Prisma.sql`> 0` : Prisma.sql`= 0`}
       AND NOT o.author_id = ANY(${hidden}::uuid[]) AND NOT o.id = ANY(${seen.ids}::uuid[])
     ORDER BY ${chains ? Prisma.sql`i.survival_generations >= 3` : Prisma.sql`u.created_at > now() - interval '30 days'`} DESC, md5(o.id::text || ${seed}), o.id
     LIMIT ${count * 3} OFFSET ${page * count}`;
  const pools = await Promise.all([pick(true), pick(false)]);
  const ids: string[] = [], authors = new Set<string>();
  for (let turn = 0; ids.length < count && pools.some((p) => p.length); turn++) {
    const next = pools[turn % 2].shift();
    if (!next || authors.has(next.author_id)) continue;
    authors.add(next.author_id);
    ids.push(next.id);
  }
  return ids;
}
