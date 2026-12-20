import { Injectable } from '@nestjs/common';
import { createHash } from 'node:crypto';
import { PrismaService } from '../prisma.service';
import { Present } from '../common/present';
import { fromDbError, Problem } from '../common/problem';
import { UUID_RE, V } from '../common/validate';
import { authorInclude, garmentInclude, outfitInclude } from './includes';

interface ItemIn { garmentId: string; x: number; y: number; scale: number; rotation: number; z: number }
export interface OutfitIn { items: ItemIn[]; caption?: string; styleTags: string[]; mutationsEnabled: boolean; canvas?: unknown }

const num = (v: unknown, min: number, max: number, dflt: number) =>
  typeof v === 'number' && Number.isFinite(v) && v >= min && v <= max ? v : dflt;

/** Curseur opaque (published_at, id), stable pour un tri décroissant. */
const encodeCursor = (d: Date, id: string) => Buffer.from(`${d.toISOString()}|${id}`).toString('base64url');
function decodeCursor(c?: string): { at: Date; id: string } | null {
  if (!c) return null;
  const [at, id] = Buffer.from(c, 'base64url').toString().split('|');
  const d = new Date(at);
  if (!id || !UUID_RE.test(id) || Number.isNaN(d.getTime())) throw new Problem(400, 'CURSOR_INVALID', 'Curseur invalide');
  return { at: d, id };
}

@Injectable()
export class OutfitsService {
  constructor(private readonly db: PrismaService, private readonly present: Present) {}

  /** Lecture + validation de la forme (la règle D-002 est jugée par la base, MU0xx). */
  parse(body: any, needInherited: boolean): OutfitIn & { inheritedGarmentId?: string } {
    const v = new V(body);
    const items: ItemIn[] = [];
    if (!Array.isArray(body?.items) || body.items.length < 3 || body.items.length > 10) v.add('items', 'COUNT_3_10');
    else body.items.forEach((it: any, i: number) => {
      if (typeof it?.garmentId !== 'string' || !UUID_RE.test(it.garmentId)) { v.add(`items[${i}].garmentId`, 'UUID'); return; }
      const t = it.transform ?? {};
      items.push({ garmentId: it.garmentId, x: num(t.x, -0.5, 1.5, 0.5), y: num(t.y, -0.5, 1.5, 0.5),
        scale: num(t.scale, 0.1, 4, 1), rotation: num(t.rotation, -180, 180, 0), z: Math.round(num(t.z, 0, 100, i)) });
    });
    if (new Set(items.map((i) => i.garmentId)).size !== items.length) v.add('items', 'DUPLICATE_GARMENT');
    const caption = v.str('caption', { optional: true, max: 200 });
    const styleTags = Array.isArray(body?.styleTags) ? body.styleTags.filter((s: unknown) => typeof s === 'string').slice(0, 3) : [];
    let inheritedGarmentId: string | undefined;
    if (needInherited) {
      inheritedGarmentId = v.str('inheritedGarmentId', { pattern: UUID_RE });
      if (inheritedGarmentId && !items.some((i) => i.garmentId === inheritedGarmentId)) v.add('inheritedGarmentId', 'NOT_IN_ITEMS');
    }
    v.done();
    return { items, caption, styleTags, mutationsEnabled: body.mutationsEnabled !== false, canvas: body.canvas, inheritedGarmentId };
  }

  async publish(authorId: string, input: OutfitIn & { inheritedGarmentId?: string }, parentId?: string) {
    const garments = await this.db.garment.findMany({ where: { id: { in: input.items.map((i) => i.garmentId) } }, select: { id: true, status: true } });
    const missing = input.items.filter((i) => !garments.some((g) => g.id === i.garmentId && g.status !== 'MODERATED'));
    if (missing.length) throw new Problem(422, 'GARMENT_NOT_FOUND', 'Pièce introuvable', undefined, missing.map((m) => ({ field: 'items', code: m.garmentId })));

    let inheritedFromItemId: string | undefined;
    if (parentId && !UUID_RE.test(parentId)) throw new Problem(404, 'OUTFIT_NOT_FOUND', 'Tenue introuvable');
    if (parentId) {
      const parent = await this.db.outfit.findUnique({ where: { id: parentId }, include: { items: true } });
      if (!parent || parent.deletedAt || parent.status === 'HIDDEN') throw new Problem(404, 'OUTFIT_NOT_FOUND', 'Tenue introuvable');
      const src = parent.items.find((i) => i.garmentId === input.inheritedGarmentId);
      if (!src) throw new Problem(422, 'MUTATION_INHERITED_NOT_IN_PARENT', 'La pièce gardée ne vient pas de la tenue d\'origine');
      if (!src.isMain) throw new Problem(422, 'MUTATION_INHERITED_NOT_PRINCIPAL', 'Seule une pièce principale peut être gardée');
      inheritedFromItemId = src.id;
    }
    const tags = (input.styleTags.length ? await this.db.styleTag.findMany({ where: { slug: { in: input.styleTags } } }) : [])
      .sort((a, b) => input.styleTags.indexOf(a.slug) - input.styleTags.indexOf(b.slug));
    const garmentSetHash = createHash('sha256').update([...input.items.map((i) => i.garmentId)].sort().join(',')).digest('hex');

    let id: string | undefined;
    for (let attempt = 1; !id; attempt++) try {
      id = await this.db.$transaction(async (tx) => {
        const o = await tx.outfit.create({
          data: {
            authorId, parentId: parentId ?? null, caption: input.caption ?? null, garmentSetHash,
            mutationPolicy: input.mutationsEnabled ? 'OPEN' : 'CLOSED',
            canvas: (input.canvas as object) ?? undefined,
            styleTags: { create: tags.map((t, i) => ({ styleTagId: t.id, isPrimary: i === 0 })) },
            items: {
              create: input.items.map((it) => ({
                garmentId: it.garmentId, posX: it.x, posY: it.y, scale: it.scale, rotationDeg: it.rotation, zIndex: it.z,
                inheritedFromItemId: parentId && it.garmentId === input.inheritedGarmentId ? inheritedFromItemId : null,
              })),
            },
          },
          select: { id: true, parentId: true, rootId: true, path: true, generation: true, authorId: true },
        });
        // uses_count / inherited_count : tenus par le trigger outfit_items_counters_aid (pas de double comptage).
        if (o.parentId) {
          // Le worker asynchrone (DATABASE.md §6) n'existe pas encore : mise à jour synchrone des ancêtres et de la lignée.
          const ancestors = o.path.slice(0, -1);
          await tx.outfit.updateMany({ where: { id: { in: ancestors } }, data: { descendantsCount: { increment: 1 } } });
          await tx.$executeRaw`
            UPDATE lineages l SET
              node_count = s.n, max_generation = s.maxg, stylist_count = s.stylists, leaf_count = s.leaves,
              mutations_24h = s.m24, stats_computed_at = now()
            FROM (
              SELECT count(*)::int n, max(generation)::int maxg, count(DISTINCT author_id)::int stylists,
                     count(*) FILTER (WHERE children_count = 0)::int leaves,
                     count(*) FILTER (WHERE parent_id IS NOT NULL AND published_at > now() - interval '24 hours')::int m24
              FROM outfits WHERE root_id = ${o.rootId}::uuid
            ) s WHERE l.root_outfit_id = ${o.rootId}::uuid`;
        }
        return o.id;
      });
    } catch (e) {
      // 40P01 (interblocage) / 40001 : deux mutations simultanées du même parent → on rejoue (2 fois max).
      if (attempt < 3 && /\b(40P01|40001)\b|deadlock/i.test(String((e as Error)?.message) + JSON.stringify((e as any)?.meta ?? {}))) continue;
      throw fromDbError(e) ?? e;
    }
    return this.get(id, authorId);
  }

  private async myMutation(viewerId: string | undefined, outfitId: string) {
    if (!viewerId) return null;
    const m = await this.db.outfit.findFirst({ where: { parentId: outfitId, authorId: viewerId }, select: { id: true } });
    return m?.id ?? null;
  }

  async get(id: string, viewerId?: string) {
    if (!UUID_RE.test(id)) throw new Problem(404, 'OUTFIT_NOT_FOUND', 'Tenue introuvable');
    const o = await this.db.outfit.findUnique({ where: { id }, include: outfitInclude });
    if (!o || o.status === 'HIDDEN' || (o.deletedAt && o.status !== 'GHOST')) throw new Problem(404, 'OUTFIT_NOT_FOUND', 'Tenue introuvable');
    if (o.visibility !== 'PUBLIC' && o.authorId !== viewerId) throw new Problem(404, 'OUTFIT_NOT_FOUND', 'Tenue introuvable');
    return this.present.outfit(o, { authenticated: !!viewerId, myMutationId: await this.myMutation(viewerId, id) });
  }

  private async page(where: object, cursor: string | undefined, limitRaw: string | undefined, viewerId?: string) {
    const limit = Math.min(Math.max(Number(limitRaw) || 20, 1), 50);
    const c = decodeCursor(cursor);
    const rows = await this.db.outfit.findMany({
      where: {
        AND: [where, { status: 'PUBLISHED', deletedAt: null },
          c ? { OR: [{ publishedAt: { lt: c.at } }, { publishedAt: c.at, id: { lt: c.id } }] } : {}],
      },
      include: outfitInclude,
      orderBy: [{ publishedAt: 'desc' }, { id: 'desc' }],
      take: limit + 1,
    });
    const hasMore = rows.length > limit;
    const pageRows = rows.slice(0, limit);
    const mine = viewerId && pageRows.length
      ? await this.db.outfit.findMany({ where: { authorId: viewerId, parentId: { in: pageRows.map((r) => r.id) } }, select: { id: true, parentId: true } })
      : [];
    const last = pageRows[pageRows.length - 1];
    return {
      data: pageRows.map((o) => this.present.outfit(o, { authenticated: !!viewerId, myMutationId: mine.find((m) => m.parentId === o.id)?.id ?? null })),
      page: { nextCursor: hasMore && last ? encodeCursor(last.publishedAt, last.id) : null, hasMore },
    };
  }

  async feed(cursor?: string, limit?: string, viewerId?: string) {
    const p = await this.page({ visibility: 'PUBLIC' }, cursor, limit, viewerId);
    return {
      data: p.data.map((outfit, i) => ({ outfit, reason: outfit.isDemo ? 'discovery' : 'fresh', position: i })),
      page: p.page,
      feedRequestId: crypto.randomUUID(),
    };
  }

  children(id: string, cursor?: string, limit?: string, viewerId?: string) {
    if (!UUID_RE.test(id)) throw new Problem(404, 'OUTFIT_NOT_FOUND', 'Tenue introuvable');
    return this.page({ parentId: id, visibility: 'PUBLIC' }, cursor, limit, viewerId);
  }

  byAuthor(authorId: string, cursor?: string, limit?: string, viewerId?: string) {
    if (!UUID_RE.test(authorId)) throw new Problem(404, 'USER_NOT_FOUND', 'Utilisateur introuvable');
    // Ses propres tenues : toutes ; celles d'un autre : publiques seulement (comptes privés : V1).
    return this.page(viewerId === authorId ? { authorId } : { authorId, visibility: 'PUBLIC' }, cursor, limit, viewerId);
  }

  private node(o: any) {
    const inh = o.items.find((i: any) => i.inheritedFromItemId);
    // Nœud masqué (modération) ou non public : squelette seul, la pièce héritée reste visible (contrat LineageNode).
    const masked = o.status === 'HIDDEN' || o.visibility !== 'PUBLIC' || (o.deletedAt && o.status !== 'GHOST');
    return {
      id: o.id, parentId: o.parentId, generation: o.generation, visibility: o.visibility.toLowerCase(),
      author: masked ? null : this.present.author(o), thumbnail: null,
      inheritedGarment: inh ? this.present.garment(inh.garment) : null,
      survivalStreak: inh ? inh.survivalGenerations - 1 : 0,
      childrenCount: o.childrenCount, descendantsCount: o.descendantsCount,
      status: masked ? 'locked' : o.status.toLowerCase(), publishedAt: o.publishedAt.toISOString(),
      // Extension additive (pas de rendu de couverture au MVP) : pièces du nœud pour la vignette.
      pieces: masked ? [] : [...o.items].sort((a: any, b: any) => a.zIndex - b.zIndex).map((i: any) => ({
        garment: this.present.garment(i.garment), isInherited: !!i.inheritedFromItemId,
        transform: { x: i.posX, y: i.posY, scale: i.scale, rotation: i.rotationDeg, z: i.zIndex },
      })),
    };
  }

  /** Fashion DNA : ascendance complète + descendance en largeur (fenêtre `depth`, au plus `limit` nœuds). */
  async lineage(id: string, depthRaw?: string, limitRaw?: string) {
    if (!UUID_RE.test(id)) throw new Problem(404, 'OUTFIT_NOT_FOUND', 'Tenue introuvable');
    const depth = Math.min(Math.max(Number(depthRaw) || 6, 1), 20);
    const limit = Math.min(Math.max(Number(limitRaw) || 200, 1), 500);
    const nodeInclude = { author: authorInclude, items: { include: { garment: { include: garmentInclude } } } } as const;
    const focus = await this.db.outfit.findUnique({ where: { id }, include: nodeInclude });
    if (!focus || focus.status === 'HIDDEN') throw new Problem(404, 'OUTFIT_NOT_FOUND', 'Tenue introuvable');
    const ancestors = await this.db.outfit.findMany({ where: { id: { in: focus.path.slice(0, -1) } }, include: nodeInclude, orderBy: { generation: 'asc' } });
    // Sous-arbre : root_id + generation + path[g+1] = focus (index (root_id, generation), DATABASE.md §5.2).
    const ids = await this.db.$queryRaw<{ id: string }[]>`
      SELECT id FROM outfits
       WHERE root_id = ${focus.rootId}::uuid AND generation > ${focus.generation}
         AND generation <= ${focus.generation + depth}
         AND path[${focus.generation + 1}] = ${focus.id}::uuid AND status <> 'HIDDEN'
       ORDER BY generation, published_at, id LIMIT ${limit + 1}`;
    const hasMore = ids.length > limit;
    const desc = await this.db.outfit.findMany({ where: { id: { in: ids.slice(0, limit).map((r) => r.id) } }, include: nodeInclude, orderBy: [{ generation: 'asc' }, { publishedAt: 'asc' }] });
    const lin = await this.db.lineage.findUnique({ where: { rootOutfitId: focus.rootId } });
    const top = await this.db.$queryRaw<{ garment_id: string; gens: number; from_gen: number }[]>`
      SELECT i.garment_id, i.survival_generations AS gens, (o.generation - i.survival_generations + 1) AS from_gen
        FROM outfit_items i JOIN outfits o ON o.id = i.outfit_id
       WHERE o.root_id = ${focus.rootId}::uuid AND i.inherited_from_item_id IS NOT NULL
       ORDER BY i.survival_generations DESC, o.published_at LIMIT 1`;
    const topGarment = top[0] ? await this.db.garment.findUnique({ where: { id: top[0].garment_id }, include: garmentInclude }) : null;
    return {
      focus: this.node(focus), rootId: focus.rootId, lineageCode: lin?.code ?? null,
      ancestors: ancestors.map((a) => this.node(a)), collapsedAncestors: [],
      descendants: { nodes: desc.map((d) => this.node(d)), page: { nextCursor: null, hasMore } },
      stats: {
        descendants: Math.max((lin?.nodeCount ?? 1) - 1, 0), maxGeneration: lin?.maxGeneration ?? 0,
        distinctStylists: lin?.stylistCount ?? 1, countries: lin?.countryCount ?? 0, branches: lin?.leafCount ?? 1,
        longestSurvivor: topGarment ? { garment: this.present.garment(topGarment), generations: top[0].gens, fromGeneration: top[0].from_gen } : null,
        mutationsLast24h: lin?.mutations24h ?? 0, computedAt: (lin?.statsComputedAt ?? lin?.createdAt ?? new Date()).toISOString(),
      },
    };
  }
}
