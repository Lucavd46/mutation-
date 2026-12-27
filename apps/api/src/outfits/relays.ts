import { Prisma } from '../generated/prisma/client';
import type { PrismaService } from '../prisma.service';
import { badRequest } from '../common/problem';
import { cursorDate, invalidCursor, queryInt, queryStr, UUID_RE } from '../common/validate';
import type { Viewer } from '../social/access';

const FAMILIES = ['TOP', 'OUTERWEAR', 'BOTTOM', 'FOOTWEAR'] as const;
export type RelayFamily = (typeof FAMILIES)[number];
interface Row { id: string; garment_id: string; rn: number; h: string }

export function relayQuery(familyRaw: unknown, cursorRaw: unknown, limitRaw: unknown) {
  const family = queryStr('family', familyRaw) as RelayFamily;
  if (!FAMILIES.includes(family)) throw badRequest([{ field: 'family', code: 'ENUM' }]);
  const cursor = queryStr('cursor', cursorRaw);
  let day = new Date().toISOString().slice(0, 10), after: { rn: number; h: string; id: string } | null = null;
  if (cursor) {
    // Le jour voyage dans le curseur : une exploration commencée avant minuit garde son ordre.
    const [d, rn, h, id] = Buffer.from(cursor, 'base64url').toString().split('|');
    if (!/^\d{4}-\d\d-\d\d$/.test(d) || !/^\d{1,3}$/.test(rn ?? '') || !/^[0-9a-f]{32}$/.test(h ?? '') || !UUID_RE.test(id ?? '')) throw invalidCursor();
    day = cursorDate(d).toISOString().slice(0, 10);
    after = { rn: Number(rn), h, id };
  }
  return { family, day, after, limit: queryInt('limit', limitRaw, 12, 1, 30) };
}

/** Tenues ouvertes que personne n'a mutées (mêmes exclusions que D-057), avec la pièce de `family` à reprendre. */
const candidates = (v: Viewer, family: Prisma.Sql) => Prisma.sql`
  FROM (
    -- Les plus récentes d'abord (index outfits_unmutated_idx) : le coût ne grandit plus avec le catalogue de tenues.
    SELECT o.id, o.author_id FROM outfits o JOIN users u ON u.id = o.author_id AND u.status = 'ACTIVE'
     WHERE o.children_count = 0 AND o.status = 'PUBLISHED' AND o.deleted_at IS NULL AND o.visibility = 'PUBLIC' AND o.mutation_policy = 'OPEN'
       AND o.published_at > now() - interval '90 days'
       AND NOT o.author_id = ANY(${[...v.blocked, ...(v.id ? [v.id] : [])]}::uuid[])
       -- La racine d'un Drop impose sa propre pièce : elle a déjà son écran.
       AND NOT EXISTS (SELECT 1 FROM challenges d WHERE d.root_outfit_id = o.id)
     ORDER BY o.published_at DESC LIMIT 2000
  ) o
  JOIN LATERAL (
    SELECT g.id AS garment_id FROM outfit_items i
      JOIN garments g ON g.id = i.garment_id AND g.source = 'CATALOG' AND g.image_upload_id IS NOT NULL AND g.status NOT IN ('MODERATED', 'VISUAL_WITHDRAWN')
     WHERE i.outfit_id = o.id AND i.is_main AND i.family = ${family}::garment_family
     ORDER BY i.survival_generations DESC, i.id LIMIT 1
  ) p ON true`;

/**
 * Exploration volontaire (D-069). Une tenue par auteur d'abord, puis la deuxième de chacun, trois au plus.
 * L'ordre est tiré une fois par jour et par lecteur, à part de celui du fil : explorer ne change rien au fil.
 */
export const relaysSql = (v: Viewer, q: ReturnType<typeof relayQuery>) => {
  const seed = `explore:${v.id ?? ''}:${q.day}`;
  return Prisma.sql`
    SELECT id, garment_id, rn, h FROM (
      SELECT id, garment_id, h, row_number() OVER (PARTITION BY author_id ORDER BY h, id)::int AS rn FROM (
        SELECT o.id, o.author_id, p.garment_id, md5(o.id::text || ${seed}) AS h ${candidates(v, Prisma.sql`${q.family}`)}
      ) c
    ) r
    WHERE rn <= 3 ${q.after ? Prisma.sql`AND (rn, h, id) > (${q.after.rn}::int, ${q.after.h}, ${q.after.id}::uuid)` : Prisma.empty}
    ORDER BY rn, h, id LIMIT ${q.limit + 1}`;
};

export async function findRelays(db: PrismaService, v: Viewer, q: ReturnType<typeof relayQuery>) {
  const rows = await db.$queryRaw<Row[]>(relaysSql(v, q));
  const page = rows.slice(0, q.limit), last = page.at(-1);
  const nextCursor = rows.length > q.limit && last ? Buffer.from([q.day, last.rn, last.h, last.id].join('|')).toString('base64url') : null;
  // Rien dans cette famille : dire lesquelles ont une offre, plutôt qu'un cul-de-sac.
  const alternatives = page.length || q.after ? [] : (await Promise.all(FAMILIES.filter((f) => f !== q.family).map(async (f) =>
    (await db.$queryRaw<unknown[]>`SELECT 1 AS ok ${candidates(v, Prisma.sql`${f}`)} LIMIT 1`).length ? f : null))).filter((f) => f !== null);
  return { rows: page, nextCursor, alternatives };
}
