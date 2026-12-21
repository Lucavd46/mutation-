import { Injectable } from '@nestjs/common';
import { createHash } from 'node:crypto';
import { PrismaService } from '../prisma.service';
import { Present } from '../common/present';
import { fromDbError, Problem } from '../common/problem';
import { UUID_RE, V } from '../common/validate';
import { authorInclude, garmentInclude, outfitInclude } from './includes';
import { Access, notFoundOutfit } from '../social/access';
import { NotificationsService } from '../social/notifications';
import { Prisma } from '../generated/prisma/client';
import { DailyDrops } from './daily-drops';
import { Progress } from './progress';

const HEX = /^#[0-9a-fA-F]{6}$/;
const RATIOS = ['9:16', '4:5', '1:1'];
/** B-027 : le canvas est un petit objet de forme connue (pas de JSON arbitraire stocké). */
export function parseCanvas(c: unknown, v: V) {
  if (c === undefined || c === null) return undefined;
  const ok = typeof c === 'object' && !Array.isArray(c) && JSON.stringify(c).length <= 1024;
  const o = (ok ? c : {}) as Record<string, any>;
  const bg = o.background ?? { kind: 'solid', color: '#121212' };
  if (!ok || (o.schemaVersion ?? 1) !== 1 || !RATIOS.includes(o.aspectRatio ?? '9:16')
    || typeof bg !== 'object' || bg.kind !== 'solid' || !HEX.test(String(bg.color))) { v.add('canvas', 'CANVAS_INVALID'); return undefined; }
  const crop = o.crop && typeof o.crop === 'object' ? o.crop : null;
  const c01 = (x: unknown, d: number) => (typeof x === 'number' && x >= 0 && x <= 1 ? x : d);
  return {
    schemaVersion: 1, aspectRatio: o.aspectRatio ?? '9:16', background: { kind: 'solid', color: String(bg.color).toUpperCase() },
    ...(crop ? { crop: { x: c01(crop.x, 0), y: c01(crop.y, 0), w: c01(crop.w, 1), h: c01(crop.h, 1) } } : {}),
    ...(typeof o.template === 'string' && /^[a-z0-9-]{1,30}$/.test(o.template) ? { template: o.template } : {}),
  };
}

interface ItemIn { garmentId: string; x: number; y: number; scale: number; rotation: number; z: number }
export interface OutfitIn { items: ItemIn[]; caption?: string; styleTags: string[]; mutationsEnabled: boolean; canvas?: unknown; dailyDropId?: string }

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
  constructor(private readonly db: PrismaService, private readonly present: Present, private readonly access: Access,
    private readonly notes: NotificationsService, private readonly drops: DailyDrops, private readonly progress: Progress) {}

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
    const canvas = parseCanvas(body?.canvas, v);
    const dailyDropId = v.str('dailyDropId', { pattern: UUID_RE, optional: true })?.toLowerCase();
    if (dailyDropId && !needInherited) v.add('dailyDropId', 'MUTATION_REQUIRED');
    v.done();
    return { items, caption, styleTags, mutationsEnabled: body.mutationsEnabled !== false, canvas, inheritedGarmentId, dailyDropId };
  }

  async publish(authorId: string, input: OutfitIn & { inheritedGarmentId?: string }, parentId?: string) {
    const garments = await this.db.garment.findMany({ where: { id: { in: input.items.map((i) => i.garmentId) } }, select: { id: true, status: true, source: true, ownerId: true } });
    // Dressing privé : une pièce importée n'est utilisable que par son propriétaire, ou par héritage
    // depuis une tenue parente qui la porte (la règle de transmission la rend alors publique dans la lignée).
    const missing = input.items.filter((i) => !garments.some((g) => g.id === i.garmentId && g.status !== 'MODERATED'
      && (g.source === 'CATALOG' || g.ownerId === authorId || (!!parentId && i.garmentId === input.inheritedGarmentId))));
    if (missing.length) throw new Problem(422, 'GARMENT_NOT_FOUND', 'Pièce introuvable', undefined, missing.map((m) => ({ field: 'items', code: m.garmentId })));

    let inheritedFromItemId: string | undefined;
    let parentRoot: string | undefined;
    if (parentId && !UUID_RE.test(parentId)) throw new Problem(404, 'OUTFIT_NOT_FOUND', 'Tenue introuvable');
    if (parentId) {
      await this.access.visibleOutfit(parentId, authorId);
      const parent = await this.db.outfit.findUnique({ where: { id: parentId }, include: { items: true } });
      if (!parent || parent.deletedAt || parent.status === 'HIDDEN') throw new Problem(404, 'OUTFIT_NOT_FOUND', 'Tenue introuvable');
      const src = parent.items.find((i) => i.garmentId === input.inheritedGarmentId);
      if (!src) throw new Problem(422, 'MUTATION_INHERITED_NOT_IN_PARENT', 'La pièce gardée ne vient pas de la tenue d\'origine');
      if (!src.isMain) throw new Problem(422, 'MUTATION_INHERITED_NOT_PRINCIPAL', 'Seule une pièce principale peut être gardée');
      inheritedFromItemId = src.id;
      parentRoot = parent.rootId;
    }
    const tags = (input.styleTags.length ? await this.db.styleTag.findMany({ where: { slug: { in: input.styleTags } } }) : [])
      .sort((a, b) => input.styleTags.indexOf(a.slug) - input.styleTags.indexOf(b.slug));
    const garmentSetHash = createHash('sha256').update([...input.items.map((i) => i.garmentId)].sort().join(',')).digest('hex');

    let id: string | undefined;
    for (let attempt = 1; !id; attempt++) try {
      id = await this.db.$transaction(async (tx) => {
        const { isPrivate } = await this.progress.lock(tx, authorId);
        const challengeId = parentId && parentRoot
          ? await this.drops.entry(tx, authorId, parentRoot, parentId.toLowerCase(), input.items.map(i => i.garmentId),
            input.inheritedGarmentId, input.dailyDropId)
          : undefined;
        const o = await tx.outfit.create({
          data: {
            authorId, parentId: parentId ?? null, caption: input.caption ?? null, garmentSetHash,
            origin: challengeId ? 'DAILY_DROP' : 'ORGANIC',
            visibility: isPrivate ? 'FOLLOWERS' : 'PUBLIC',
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
        if (challengeId) await tx.challengeEntry.create({ data: { challengeId, userId: authorId, outfitId: o.id } });
        await this.progress.publish(tx, authorId, o.id, !!parentId, garmentSetHash, challengeId);
        return o.id;
      });
    } catch (e) {
      // 40P01 (interblocage) / 40001 : deux mutations simultanées du même parent → on rejoue (2 fois max).
      if (attempt < 3 && /\b(40P01|40001)\b|deadlock/i.test(String((e as Error)?.message) + JSON.stringify((e as any)?.meta ?? {}))) continue;
      throw fromDbError(e) ?? e;
    }
    if (parentId) {
      const child = await this.db.outfit.findUnique({ where: { id }, select: { generation: true, parent: { select: { authorId: true } }, items: { where: { inheritedFromItemId: { not: null } }, select: { garment: { select: { name: true } } } } } });
      await this.notes.notify({
        recipientId: child?.parent?.authorId, actorId: authorId, type: 'OUTFIT_MUTATED', outfitId: id,
        data: { generation: child?.generation, garmentName: child?.items[0]?.garment.name ?? null, parentId, lineageOutfitId: id },
      });
    }
    return this.get(id, authorId);
  }

  private async viewerFlags(viewerId: string | undefined, ids: string[]) {
    if (!viewerId || !ids.length) return { likes: new Set<string>(), saves: new Set<string>(), mine: new Map<string, string>() };
    const [likes, saves, mine] = await Promise.all([
      this.db.like.findMany({ where: { userId: viewerId, outfitId: { in: ids } }, select: { outfitId: true } }),
      this.db.save.findMany({ where: { userId: viewerId, outfitId: { in: ids } }, select: { outfitId: true } }),
      this.db.outfit.findMany({ where: { authorId: viewerId, parentId: { in: ids } }, select: { id: true, parentId: true } }),
    ]);
    return { likes: new Set(likes.map((l) => l.outfitId)), saves: new Set(saves.map((l) => l.outfitId)), mine: new Map(mine.map((m) => [m.parentId!, m.id])) };
  }

  private viewerOf(f: Awaited<ReturnType<OutfitsService['viewerFlags']>>, viewerId: string | undefined, id: string) {
    return { authenticated: !!viewerId, myMutationId: f.mine.get(id) ?? null, liked: f.likes.has(id), saved: f.saves.has(id) };
  }

  async get(id: string, viewerId?: string) {
    if (!UUID_RE.test(id)) throw notFoundOutfit();
    const o = await this.db.outfit.findUnique({ where: { id }, include: outfitInclude });
    if (!o || o.status === 'HIDDEN' || (o.deletedAt && o.status !== 'GHOST')) throw notFoundOutfit();
    // Fantômes : squelette visible ; sinon mêmes règles que le fil (blocages, comptes privés).
    if (o.status !== 'GHOST') await this.access.visibleOutfit(id, viewerId);
    return this.present.outfit(o, this.viewerOf(await this.viewerFlags(viewerId, [id]), viewerId, id));
  }

  /** Page de tenues visibles par `viewerId` (filtre de visibilité commun + `where` spécifique). */
  async pageOf(where: Prisma.OutfitWhereInput, cursor: string | undefined, limitRaw: string | undefined, viewerId?: string) {
    const limit = Math.min(Math.max(Number(limitRaw) || 20, 1), 50);
    const c = decodeCursor(cursor);
    const rows = await this.db.outfit.findMany({
      where: {
        AND: [where, await this.access.outfitWhere(viewerId),
          c ? { OR: [{ publishedAt: { lt: c.at } }, { publishedAt: c.at, id: { lt: c.id } }] } : {}],
      },
      include: outfitInclude,
      orderBy: [{ publishedAt: 'desc' }, { id: 'desc' }],
      take: limit + 1,
    });
    const hasMore = rows.length > limit;
    const pageRows = rows.slice(0, limit);
    const f = await this.viewerFlags(viewerId, pageRows.map((r) => r.id));
    const last = pageRows[pageRows.length - 1];
    return {
      data: pageRows.map((o) => this.present.outfit(o, this.viewerOf(f, viewerId, o.id))),
      page: { nextCursor: hasMore && last ? encodeCursor(last.publishedAt, last.id) : null, hasMore },
    };
  }

  /** ADN de style calculé : répartition des univers des pièces publiées (sans stockage dénormalisé). */
  async styleDna(userId: string) {
    const rows = await this.db.$queryRaw<{ slug: string; name: string; n: number }[]>`
      SELECT st.slug, st.name_fr AS name, count(*)::int n
        FROM outfit_items i
        JOIN outfits o ON o.id = i.outfit_id
        JOIN garment_style_tags gst ON gst.garment_id = i.garment_id
        JOIN style_tags st ON st.id = gst.style_tag_id
       WHERE o.author_id = ${userId}::uuid AND o.status = 'PUBLISHED' AND o.deleted_at IS NULL
       GROUP BY st.slug, st.name_fr ORDER BY n DESC, st.slug LIMIT 6`;
    const total = rows.reduce((s, r) => s + r.n, 0) || 1;
    return rows.map((r) => ({ universe: r.slug, name: r.name, percent: Math.round((r.n * 100) / total) }));
  }

  /** La pagination reste chronologique. Seul l'ordre interne des pages « Pour toi » varie. */
  async feed(cursor?: string, limit?: string, viewerId?: string, mode?: string) {
    const followees = await this.access.followeeIds(viewerId);
    const where: Prisma.OutfitWhereInput = mode === 'following' && viewerId ? { authorId: { in: [...followees, viewerId] } } : {};
    if (mode === 'daily_drop') where.challengeEntry = { challengeId: (await this.drops.current(viewerId)).id };
    const personalize = !!viewerId && (!mode || mode === 'for_you');
    const [p, dna] = await Promise.all([
      this.pageOf(where, cursor, limit, viewerId),
      personalize ? this.styleDna(viewerId) : [],
    ]);
    const fset = new Set(followees);
    const weights = new Map(dna.map(d => [d.universe, d.percent]));
    const ranked = p.data.map((outfit, index) => {
      const following = !!outfit.author && fset.has(outfit.author.id);
      // Même source que l'ADN du profil, sans se fier aux tags saisis par l'auteur.
      // La moyenne évite de privilégier mécaniquement les looks à dix pièces.
      let affinity = 0;
      if (weights.size && outfit.author?.id !== viewerId) {
        const tags: string[] = outfit.items.flatMap(i => i.garment.universes);
        affinity = tags.reduce((sum, tag) => sum + (weights.get(tag) ?? 0), 0) / (tags.length || 1);
      }
      const reason = following ? 'following' : affinity ? 'universe_match' : outfit.isDemo ? 'discovery' : 'fresh';
      const score = !cursor && index === 0 ? Infinity : (following ? 101 : 0) + affinity;
      return { outfit, reason, score };
    });
    // Tri stable : à égalité, conserver l'ordre published_at puis id, sans toucher au curseur.
    if (personalize) ranked.sort((a, b) => b.score - a.score);
    return {
      data: ranked.map(({ outfit, reason }, position) => ({ outfit, reason, position })),
      page: p.page,
      feedRequestId: crypto.randomUUID(),
    };
  }

  children(id: string, cursor?: string, limit?: string, viewerId?: string) {
    if (!UUID_RE.test(id)) throw notFoundOutfit();
    return this.pageOf({ parentId: id }, cursor, limit, viewerId);
  }

  byAuthor(authorId: string, cursor?: string, limit?: string, viewerId?: string) {
    if (!UUID_RE.test(authorId)) throw new Problem(404, 'USER_NOT_FOUND', 'Utilisateur introuvable');
    return this.pageOf({ authorId }, cursor, limit, viewerId);
  }

  private node(o: any, hidden: Set<string> = new Set()) {
    const inh = o.items.find((i: any) => i.inheritedFromItemId);
    // Nœud masqué (modération) ou non public : squelette seul, la pièce héritée reste visible (contrat LineageNode).
    const masked = o.status === 'HIDDEN' || o.visibility !== 'PUBLIC' || (o.deletedAt && o.status !== 'GHOST') || hidden.has(o.authorId);
    return {
      id: o.id, parentId: o.parentId, generation: o.generation, visibility: o.visibility.toLowerCase(),
      author: masked ? null : this.present.author(o), thumbnail: null,
      inheritedGarment: inh ? this.present.garment(inh.garment) : null,
      survivalStreak: inh ? inh.survivalGenerations - 1 : 0,
      childrenCount: o.childrenCount, descendantsCount: o.descendantsCount,
      status: masked ? 'locked' : o.status.toLowerCase(), publishedAt: o.publishedAt.toISOString(),
      // Extension additive (pas de rendu de couverture au MVP) : pièces du nœud pour la vignette.
      freeLayout: !masked && o.canvas?.template != null,
      pieces: masked ? [] : [...o.items].sort((a: any, b: any) => a.zIndex - b.zIndex).map((i: any) => ({
        garment: this.present.garment(i.garment), isInherited: !!i.inheritedFromItemId,
        transform: { x: i.posX, y: i.posY, scale: i.scale, rotation: i.rotationDeg, z: i.zIndex },
      })),
    };
  }

  /** Fashion DNA : ascendance complète + descendance en largeur (fenêtre `depth`, au plus `limit` nœuds). */
  async lineage(id: string, depthRaw?: string, limitRaw?: string, cursor?: string, viewerId?: string) {
    if (!UUID_RE.test(id)) throw new Problem(404, 'OUTFIT_NOT_FOUND', 'Tenue introuvable');
    const depth = Math.min(Math.max(Number(depthRaw) || 6, 1), 20);
    const limit = Math.min(Math.max(Number(limitRaw) || 200, 1), 500);
    const nodeInclude = { author: authorInclude, items: { include: { garment: { include: garmentInclude } } } } as const;
    const focus = await this.db.outfit.findUnique({ where: { id }, include: nodeInclude });
    if (!focus || focus.status === 'HIDDEN') throw new Problem(404, 'OUTFIT_NOT_FOUND', 'Tenue introuvable');
    // B-026 : ascendance bornée — la racine + les MAX_ANCESTORS plus proches, le milieu replié (CollapsedRange).
    const MAX_ANCESTORS = 20;
    const upPath = focus.path.slice(0, -1);
    const keep = upPath.length > MAX_ANCESTORS + 1 ? [upPath[0], ...upPath.slice(-MAX_ANCESTORS)] : upPath;
    const collapsedAncestors = upPath.length > keep.length ? [{ fromGeneration: 1, toGeneration: upPath.length - MAX_ANCESTORS - 1, count: upPath.length - keep.length }] : [];
    const ancestors = await this.db.outfit.findMany({ where: { id: { in: keep } }, include: nodeInclude, orderBy: { generation: 'asc' } });
    const hidden = new Set(await this.access.blockedIds(viewerId));
    // Curseur de descendance : (generation, published_at, id) du dernier nœud renvoyé.
    let after: { g: number; at: Date; id: string } | null = null;
    if (cursor) {
      const [g, at, cid] = Buffer.from(cursor, 'base64url').toString().split('|');
      const d = new Date(at);
      if (!cid || !UUID_RE.test(cid) || Number.isNaN(d.getTime()) || !/^\d+$/.test(g)) throw new Problem(400, 'CURSOR_INVALID', 'Curseur invalide');
      after = { g: Number(g), at: d, id: cid };
    }
    // Sous-arbre : root_id + generation + path[g+1] = focus (index (root_id, generation), DATABASE.md §5.2).
    const ids = await this.db.$queryRaw<{ id: string }[]>`
      SELECT id FROM outfits
       WHERE root_id = ${focus.rootId}::uuid AND generation > ${focus.generation}
         AND generation <= ${focus.generation + depth}
         AND path[${focus.generation + 1}] = ${focus.id}::uuid AND status <> 'HIDDEN'
         AND (${after === null}::boolean OR (generation, published_at, id) > (${after?.g ?? 0}::int, ${after?.at ?? new Date(0)}::timestamptz, ${after?.id ?? '00000000-0000-0000-0000-000000000000'}::uuid))
       ORDER BY generation, published_at, id LIMIT ${limit + 1}`;
    const hasMore = ids.length > limit;
    const desc = await this.db.outfit.findMany({ where: { id: { in: ids.slice(0, limit).map((r) => r.id) } }, include: nodeInclude, orderBy: [{ generation: 'asc' }, { publishedAt: 'asc' }, { id: 'asc' }] });
    const lastD = desc[desc.length - 1];
    const nextCursor = hasMore && lastD ? Buffer.from(`${lastD.generation}|${lastD.publishedAt.toISOString()}|${lastD.id}`).toString('base64url') : null;
    const node = (o: any) => this.node(o, hidden);
    const lin = await this.db.lineage.findUnique({ where: { rootOutfitId: focus.rootId } });
    const top = await this.db.$queryRaw<{ garment_id: string; gens: number; from_gen: number }[]>`
      SELECT i.garment_id, i.survival_generations AS gens, (o.generation - i.survival_generations + 1) AS from_gen
        FROM outfit_items i JOIN outfits o ON o.id = i.outfit_id
       WHERE o.root_id = ${focus.rootId}::uuid AND i.inherited_from_item_id IS NOT NULL
       ORDER BY i.survival_generations DESC, o.published_at LIMIT 1`;
    const topGarment = top[0] ? await this.db.garment.findUnique({ where: { id: top[0].garment_id }, include: garmentInclude }) : null;
    return {
      focus: node(focus), rootId: focus.rootId, lineageCode: lin?.code ?? null,
      ancestors: ancestors.map(node), collapsedAncestors,
      descendants: { nodes: desc.map(node), page: { nextCursor, hasMore } },
      stats: {
        descendants: Math.max((lin?.nodeCount ?? 1) - 1, 0), maxGeneration: lin?.maxGeneration ?? 0,
        distinctStylists: lin?.stylistCount ?? 1, countries: lin?.countryCount ?? 0, branches: lin?.leafCount ?? 1,
        longestSurvivor: topGarment ? { garment: this.present.garment(topGarment), generations: top[0].gens, fromGeneration: top[0].from_gen } : null,
        mutationsLast24h: lin?.mutations24h ?? 0, computedAt: (lin?.statsComputedAt ?? lin?.createdAt ?? new Date()).toISOString(),
      },
    };
  }
}
