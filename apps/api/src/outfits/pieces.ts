import { Controller, Get, Header, Injectable, Param, Query } from '@nestjs/common';
import { Prisma } from '../generated/prisma/client';
import { PrismaService } from '../prisma.service';
import { AuthUser, CurrentUser, Public } from '../auth/auth.guard';
import { Present } from '../common/present';
import { Problem } from '../common/problem';
import { invalidCursor, queryInt, queryStr, UUID_RE } from '../common/validate';
import { Access, notFoundOutfit } from '../social/access';
import { DailyDrops } from './daily-drops';
import { garmentInclude, nodeInclude } from './includes';
import { OutfitsService } from './outfits.service';

const notFoundPiece = () => new Problem(404, 'PIECE_NOT_FOUND', 'Pièce introuvable');
const RELAYS = 3;

/** Curseur opaque (nombre, identifiant de tenue). */
const encode = (n: number, id: string) => Buffer.from(`${n}|${id}`).toString('base64url');
function decode(raw: unknown): { n: number; id: string } | null {
  const s = queryStr('cursor', raw);
  if (!s) return null;
  const [n, id] = Buffer.from(s, 'base64url').toString().split('|');
  if (!/^\d{1,5}$/.test(n) || !id || !UUID_RE.test(id)) throw invalidCursor();
  return { n: Number(n), id };
}

/**
 * La vie d'une pièce : une pièce est identifiée par l'`outfit_item` où elle est entrée dans la lignée
 * (`origin_item_id`), pas par sa fiche du catalogue. Une transmission est continue, donc le chemin d'une
 * tenue qui la porte, à partir de l'introduction, donne tous ses porteurs successifs.
 */
@Injectable()
export class Pieces {
  constructor(private readonly db: PrismaService, private readonly present: Present, private readonly access: Access,
    private readonly outfits: OutfitsService, private readonly drops: DailyDrops) {}

  /** Pièce lisible : au moins un de ses porteurs est une tenue que l'appelant peut ouvrir. */
  private async load(idRaw: string, viewerId?: string) {
    if (!UUID_RE.test(idRaw)) throw notFoundPiece();
    const id = idRaw.toLowerCase();
    const [origin, viewer] = await Promise.all([
      this.db.outfitItem.findUnique({ where: { id }, include: { garment: { include: garmentInclude }, outfit: { include: nodeInclude } } }),
      this.access.viewer(viewerId),
    ]);
    if (!origin || origin.originItemId !== id
      || !await this.db.outfitItem.findFirst({ where: { originItemId: id, outfit: this.access.whereFor(viewer) }, select: { id: true } })) throw notFoundPiece();
    return { id, origin, viewer };
  }

  /** Tenue qui porte la pièce, sinon 404. */
  private async wearer(id: string, outfitId: string) {
    if (!UUID_RE.test(outfitId)) throw notFoundOutfit();
    const i = await this.db.outfitItem.findFirst({ where: { originItemId: id, outfitId }, select: { id: true, outfit: { select: { id: true, generation: true } } } });
    if (!i) throw notFoundOutfit();
    return { itemId: i.id, ...i.outfit };
  }

  /** Bout de la branche la plus longue (la première à y être arrivée), en passant par `through` s'il est donné. */
  private async end(id: string, through?: { id: string; generation: number }) {
    const [row] = await this.db.$queryRaw<{ id: string; path: string[] }[]>`
      SELECT o.id, o.path FROM outfit_items i JOIN outfits o ON o.id = i.outfit_id
       WHERE i.origin_item_id = ${id}::uuid
         ${through ? Prisma.sql`AND o.path[${through.generation + 1}::int] = ${through.id}::uuid` : Prisma.empty}
       ORDER BY i.survival_generations DESC, o.published_at, o.id LIMIT 1`;
    return row;
  }

  async life(idRaw: string, viewerId?: string, throughRaw?: string, cursorRaw?: string, limitRaw?: string) {
    const limit = queryInt('limit', limitRaw, 30, 1, 100);
    const cursor = decode(cursorRaw);
    const throughId = queryStr('through', throughRaw);
    const { id, origin, viewer } = await this.load(idRaw, viewerId);
    const intro = origin.outfit;
    // La suite d'une page reste sur la même branche, même si une autre devient plus longue entre-temps.
    let end: { id: string; path: string[] } | null;
    if (cursor) {
      end = await this.db.outfit.findFirst({ where: { id: cursor.id, items: { some: { originItemId: id } } }, select: { id: true, path: true } });
      if (!end) throw invalidCursor();
    } else {
      end = await this.end(id, throughId ? await this.wearer(id, throughId) : undefined);
    }
    const branch = end.path.slice(intro.generation);
    const from = cursor?.n ?? 0;
    const ids = branch.slice(from, from + limit);
    const [rows, [stats], last, lineage] = await Promise.all([
      this.db.outfit.findMany({ where: { id: { in: ids } }, include: nodeInclude, orderBy: { generation: 'asc' } }),
      this.db.$queryRaw<{ generations: number; stylists: number; wearers: number; branches: number }[]>`
        SELECT max(i.survival_generations)::int AS generations, count(DISTINCT o.author_id)::int AS stylists, count(*)::int AS wearers,
               count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM outfit_items n WHERE n.inherited_from_item_id = i.id))::int AS branches
          FROM outfit_items i JOIN outfits o ON o.id = i.outfit_id WHERE i.origin_item_id = ${id}::uuid`,
      this.relay(end.id, id, origin.garment, viewerId),
      this.db.lineage.findUnique({ where: { rootOutfitId: intro.rootId }, select: { code: true } }),
    ]);
    const itemOf = (o: { items: { id: string; originItemId: string | null }[] }) => o.items.find((i) => i.originItemId === id)!.id;
    const heirs = new Map((await this.db.outfitItem.groupBy({
      by: ['inheritedFromItemId'], where: { inheritedFromItemId: { in: rows.map(itemOf) } }, _count: true,
    })).map((h) => [h.inheritedFromItemId, h._count]));
    const next = from + limit;
    return {
      id, garment: this.present.garment(origin.garment), rootId: intro.rootId, lineageCode: lineage?.code ?? null,
      // Affiche (D-058) : ni photo de dressing, ni pièce retirée.
      exportable: origin.garment.source === 'CATALOG' && !!origin.garment.imageUploadId,
      introducedBy: { outfitId: intro.id, generation: intro.generation, author: this.access.canSee(viewer, intro) ? this.present.author(intro) : null },
      stats,
      steps: {
        nodes: rows.map((o) => {
          const node = this.outfits.node(o, viewer);
          // Porteur supprimé : sa place reste dans la ligne, sans le contenu de sa tenue.
          return { ...node, pieces: node.status === 'ghost' ? [] : node.pieces, heirsCount: heirs.get(itemOf(o)) ?? 0 };
        }),
        page: { hasMore: next < branch.length, nextCursor: next < branch.length ? encode(next, end.id) : null },
      },
      end: last,
    };
  }

  /** Dernier porteur de la branche : peut-on en reprendre la pièce, et sinon pourquoi. */
  private async relay(outfitId: string, originItemId: string, garment: { id: string; source: string; ownerId: string | null; imageUploadId: string | null }, viewerId?: string) {
    const o = await this.outfits.get(outfitId, viewerId).catch((e) => {
      if (e instanceof Problem && e.getStatus() === 404) return null; // masquée pour ce lecteur
      throw e;
    });
    const base = { outfitId, garmentId: garment.id, originItemId };
    if (!o) return { ...base, generation: null, author: null, canRelay: false, reason: 'private', myMutationId: null };
    // Compte effacé : sa photo de dressing n'existe plus, la pièce ne peut plus être posée sur une tenue.
    if (!garment.imageUploadId) return { ...base, generation: o.generation, author: o.author, canRelay: false, reason: 'withdrawn', myMutationId: o.viewer.myMutationId };
    // D-041 : la photo importée d'une tenue non publique ne se transmet que par son propriétaire.
    const reserved = garment.source === 'USER_UPLOAD' && o.visibility !== 'public' && garment.ownerId !== viewerId;
    return {
      ...base, generation: o.generation, author: o.author, canRelay: o.viewer.canMutate && !reserved,
      reason: o.viewer.cannotMutateReason ?? (reserved ? 'private' : null), myMutationId: o.viewer.myMutationId,
    };
  }

  /** Bifurcation : ceux qui ont gardé la pièce juste après `outfitId`, la branche la plus longue d'abord. */
  async heirs(idRaw: string, outfitId: string, viewerId?: string, cursorRaw?: string, limitRaw?: string) {
    const limit = queryInt('limit', limitRaw, 20, 1, 50);
    const after = decode(cursorRaw);
    const { id, origin, viewer } = await this.load(idRaw, viewerId);
    const at = await this.wearer(id, outfitId);
    const rows = await this.db.$queryRaw<{ id: string; reach: number }[]>`
      SELECT * FROM (
        SELECT o.path[${at.generation + 2}::int] AS id, max(i.survival_generations)::int AS reach
          FROM outfit_items i JOIN outfits o ON o.id = i.outfit_id
         WHERE i.origin_item_id = ${id}::uuid AND o.generation > ${at.generation} AND o.path[${at.generation + 1}::int] = ${at.id}::uuid
         GROUP BY 1) h
       WHERE ${after === null}::boolean OR reach < ${after?.n ?? 0}::int OR (reach = ${after?.n ?? 0}::int AND id > ${after?.id ?? at.id}::uuid)
       ORDER BY reach DESC, id LIMIT ${limit + 1}`;
    const page = rows.slice(0, limit);
    const last = page[page.length - 1];
    const found = new Map((await this.db.outfit.findMany({
      where: { id: { in: page.map((r) => r.id) } }, include: { author: nodeInclude.author },
    })).map((o) => [o.id, o]));
    return {
      data: page.flatMap((r) => {
        const o = found.get(r.id);
        return o ? [{ outfitId: o.id, generation: o.generation, author: this.access.canSee(viewer, o) ? this.present.author(o) : null, reachesGeneration: origin.outfit.generation + r.reach - 1 }] : [];
      }),
      page: { hasMore: rows.length > limit, nextCursor: rows.length > limit ? encode(last.reach, last.id) : null },
    };
  }

  /**
   * Bouts de chaîne à reprendre dans le Drop en cours : la plus longue, celle qui attend depuis le plus
   * longtemps, puis la suivante en longueur. Seulement des tenues que l'appelant peut vraiment muter.
   */
  async relays(dropId: string, viewerId?: string) {
    const drop = await this.drops.live(dropId);
    const viewer = await this.access.viewer(viewerId);
    const where: Prisma.OutfitWhereInput = {
      AND: [this.access.whereFor(viewer)], rootId: drop.rootOutfitId, parentId: { not: null }, mutationPolicy: 'OPEN',
      items: { some: { originItemId: drop.imposedItemId, inheritedBy: { none: {} } } },
      ...(viewerId ? { NOT: { authorId: viewerId }, children: { none: { authorId: viewerId } } } : {}),
    };
    const [longest, waiting] = await Promise.all([
      this.db.outfit.findMany({ where, select: { id: true }, take: RELAYS, orderBy: [{ generation: 'desc' }, { publishedAt: 'asc' }, { id: 'asc' }] }),
      this.db.outfit.findMany({ where, select: { id: true }, take: RELAYS, orderBy: [{ childrenCount: 'asc' }, { publishedAt: 'asc' }, { id: 'asc' }] }),
    ]);
    const chosen = new Map<string, 'longest' | 'waiting'>();
    const take = (from: { id: string }[], reason: 'longest' | 'waiting') => {
      const o = from.find((e) => !chosen.has(e.id));
      if (o) chosen.set(o.id, reason);
    };
    take(longest, 'longest'); take(waiting, 'waiting'); take(longest, 'longest');
    const shown = new Map((await this.outfits.byIds([...chosen.keys()], viewerId)).map((o) => [o.id, o]));
    return {
      data: [...chosen].flatMap(([id, reason]) => {
        const outfit = shown.get(id);
        return outfit && outfit.viewer.cannotMutateReason !== 'cooldown' ? [{ outfit, reason }] : [];
      }),
    };
  }
}

@Controller()
export class PiecesController {
  constructor(private readonly pieces: Pieces) {}

  @Public() @Get('pieces/:id') @Header('cache-control', 'no-store')
  life(@Param('id') id: string, @Query('through') through?: string, @Query('cursor') c?: string, @Query('limit') l?: string, @CurrentUser() u?: AuthUser) {
    return this.pieces.life(id, u?.id, through, c, l);
  }

  @Public() @Get('pieces/:id/heirs/:outfitId') @Header('cache-control', 'no-store')
  heirs(@Param('id') id: string, @Param('outfitId') outfitId: string, @Query('cursor') c?: string, @Query('limit') l?: string, @CurrentUser() u?: AuthUser) {
    return this.pieces.heirs(id, outfitId, u?.id, c, l);
  }

  @Public() @Get('daily-drops/:id/relays') @Header('cache-control', 'no-store')
  relays(@Param('id') id: string, @CurrentUser() u?: AuthUser) {
    return this.pieces.relays(id, u?.id);
  }
}
