import { Injectable } from '@nestjs/common';
import { createHash } from 'node:crypto';
import { PrismaService } from '../prisma.service';
import { Present } from '../common/present';
import { badRequest, fromDbError, Problem } from '../common/problem';
import { cursorDate, decodeCursor, encodeCursor, invalidCursor, queryInt, queryStr, SLUG_RE, UUID_RE, V } from '../common/validate';
import { RateLimiter } from '../common/rate-limit';
import { retryOnConflict, TX } from '../common/retry';
import { garmentInclude, nodeInclude, outfitInclude } from './includes';
import { Access, notFoundOutfit, Viewer } from '../social/access';
import { eraseFiles, releaseImported } from '../social/imported';
import { awaitingRelay, relaySlots } from './awaiting-relay';
import { findRelays, relayQuery } from './relays';
import { NotificationsService, pieceKey } from '../social/notifications';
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

const MAX_Z = 100;
const DNA_FROM = 3;
/** Champ de transform absent → valeur par défaut ; présent mais hors contrat → 400, jamais corrigé en silence. */
function parseTransform(raw: unknown, i: number, v: V) {
  const at = `items[${i}].transform`;
  if (raw !== undefined && raw !== null && (typeof raw !== 'object' || Array.isArray(raw))) v.add(at, 'TYPE');
  const t = (raw ?? {}) as Record<string, unknown>;
  const num = (k: string, min: number, max: number, dflt: number, integer = false) => {
    const n = t[k];
    if (n === undefined) return dflt;
    if (typeof n !== 'number' || !Number.isFinite(n) || (integer && !Number.isInteger(n))) { v.add(`${at}.${k}`, 'TYPE'); return dflt; }
    if (n < min || n > max) { v.add(`${at}.${k}`, 'OUT_OF_RANGE'); return dflt; }
    return n;
  };
  // z : l'app publiée incrémente le plan sans le renuméroter (canvas_state.dart `add`) et peut dépasser 100.
  return { x: num('x', -0.5, 1.5, 0.5), y: num('y', -0.5, 1.5, 0.5), scale: num('scale', 0.1, 4, 1),
    rotation: num('rotation', -180, 180, 0), z: num('z', 0, 32_767, i, true) };
}

/** Identifiant de tenue dérivé du compte et de `Idempotency-Key` : un rejeu retombe sur la même ligne,
 *  sans table ni cache. UUID version 8 (RFC 9562). */
function outfitIdFor(authorId: string, key: string) {
  const h = createHash('sha256').update(`outfit:${authorId}:${key.toLowerCase()}`).digest('hex');
  const variant = ((parseInt(h[16], 16) & 3) | 8).toString(16);
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-8${h.slice(13, 16)}-${variant}${h.slice(17, 20)}-${h.slice(20, 32)}`;
}

const garmentCheck = { id: true, status: true, source: true, ownerId: true, imageUploadId: true } as const;

@Injectable()
export class OutfitsService {
  constructor(private readonly db: PrismaService, private readonly present: Present, private readonly access: Access,
    private readonly notes: NotificationsService, private readonly drops: DailyDrops, private readonly progress: Progress,
    private readonly limiter: RateLimiter) {}

  /** Lecture + validation de la forme (la règle D-002 est jugée par la base, MU0xx). */
  parse(body: any, needInherited: boolean): OutfitIn & { inheritedGarmentId?: string } {
    const v = new V(body);
    const items: ItemIn[] = [];
    if (!Array.isArray(body?.items) || body.items.length < 3 || body.items.length > 10) v.add('items', 'COUNT_3_10');
    else body.items.forEach((it: any, i: number) => {
      if (typeof it?.garmentId !== 'string' || !UUID_RE.test(it.garmentId)) { v.add(`items[${i}].garmentId`, 'UUID'); return; }
      items.push({ garmentId: it.garmentId.toLowerCase(), ...parseTransform(it.transform, i, v) });
    });
    // Au-delà de 100, on garde l'ordre et on ramène les plans à 0…n-1 (contrat `Transform.z`).
    if (items.some((i) => i.z > MAX_Z)) [...items].sort((a, b) => a.z - b.z).forEach((it, rank) => { it.z = rank; });
    if (new Set(items.map((i) => i.garmentId)).size !== items.length) v.add('items', 'DUPLICATE_GARMENT');
    const caption = v.str('caption', { optional: true, max: 200 });
    const styleTags = Array.isArray(body?.styleTags) ? body.styleTags.filter((s: unknown) => typeof s === 'string' && SLUG_RE.test(s)).slice(0, 3) : [];
    let inheritedGarmentId: string | undefined;
    if (needInherited) {
      inheritedGarmentId = v.str('inheritedGarmentId', { pattern: UUID_RE })?.toLowerCase();
      if (inheritedGarmentId && !items.some((i) => i.garmentId === inheritedGarmentId)) v.add('inheritedGarmentId', 'NOT_IN_ITEMS');
    }
    const canvas = parseCanvas(body?.canvas, v);
    const dailyDropId = v.str('dailyDropId', { pattern: UUID_RE, optional: true })?.toLowerCase();
    if (dailyDropId && !needInherited) v.add('dailyDropId', 'MUTATION_REQUIRED');
    v.done();
    return { items, caption, styleTags, mutationsEnabled: body.mutationsEnabled !== false, canvas, inheritedGarmentId, dailyDropId };
  }

  async publish(authorId: string, input: OutfitIn & { inheritedGarmentId?: string }, parentIdRaw?: string, idempotencyKey?: unknown) {
    if (parentIdRaw && !UUID_RE.test(parentIdRaw)) throw notFoundOutfit();
    const parentId = parentIdRaw?.toLowerCase();
    if (idempotencyKey !== undefined && (typeof idempotencyKey !== 'string' || !UUID_RE.test(idempotencyKey))) {
      throw badRequest([{ field: 'Idempotency-Key', code: 'UUID' }]);
    }
    const garmentIds = input.items.map((i) => i.garmentId);
    const garmentSetHash = createHash('sha256').update([...garmentIds].sort().join(',')).digest('hex');
    const reservedId = idempotencyKey ? outfitIdFor(authorId, idempotencyKey) : undefined;
    /** Rejeu : la tenue déjà créée avec cette clé, ou 409 si la clé a servi à autre chose. */
    const replayed = async (db: Prisma.TransactionClient) => {
      const o = reservedId && await db.outfit.findUnique({ where: { id: reservedId }, select: { id: true, authorId: true, parentId: true, garmentSetHash: true, caption: true } });
      if (!o) return undefined;
      if (o.authorId !== authorId || o.parentId !== (parentId ?? null) || o.garmentSetHash !== garmentSetHash || o.caption !== (input.caption ?? null)) {
        throw new Problem(409, 'IDEMPOTENCY_KEY_REUSED', 'Cette publication a déjà servi pour une autre tenue');
      }
      return o.id;
    };
    const already = await replayed(this.db);
    if (already) return this.get(already, authorId);
    if (parentId) this.limiter.checkCooldown(authorId, parentId);

    // Dressing privé : une pièce importée n'est utilisable que par son propriétaire, ou par héritage
    // depuis une tenue parente qui la porte (la règle de transmission la rend alors publique dans la lignée).
    const checkGarments = (found: { id: string; status: string; source: string; ownerId: string | null; imageUploadId: string | null }[]) => {
      const missing = input.items.filter((i) => !found.some((g) => g.id === i.garmentId && g.status !== 'MODERATED'
        && (g.source === 'CATALOG' || (!!g.imageUploadId && (g.ownerId === authorId || (!!parentId && i.garmentId === input.inheritedGarmentId))))));
      if (missing.length) throw new Problem(422, 'GARMENT_NOT_FOUND', 'Pièce introuvable', undefined, missing.map((m) => ({ field: 'items', code: m.garmentId })));
    };
    checkGarments(await this.db.garment.findMany({ where: { id: { in: garmentIds } }, select: garmentCheck }));

    let inheritedFromItemId: string | undefined;
    let parentPath: string[] = [];
    if (parentId) {
      await this.access.visibleOutfit(parentId, authorId);
      const parent = await this.db.outfit.findUnique({ where: { id: parentId }, include: { items: true } });
      if (!parent) throw notFoundOutfit();
      const src = parent.items.find((i) => i.garmentId === input.inheritedGarmentId);
      if (!src) throw new Problem(422, 'MUTATION_INHERITED_NOT_IN_PARENT', 'La pièce gardée ne vient pas de la tenue d\'origine');
      if (!src.isMain) throw new Problem(422, 'MUTATION_INHERITED_NOT_PRINCIPAL', 'Seule une pièce principale peut être gardée');
      inheritedFromItemId = src.id;
      parentPath = parent.path;
    }
    const tags = (input.styleTags.length ? await this.db.styleTag.findMany({ where: { slug: { in: input.styleTags } } }) : [])
      .sort((a, b) => input.styleTags.indexOf(a.slug) - input.styleTags.indexOf(b.slug));

    let created = true;
    let id: string;
    try {
      id = await retryOnConflict(() => this.db.$transaction(async (tx) => {
        // Ordre des verrous, commun à publish et remove : profil → lignée → tenues (par id) → pièces (par id).
        // Sans lui, deux mutations d'une même tenue, ou deux tenues aux mêmes pièces, s'interbloquent.
        const { isPrivate } = await this.progress.lockActive(tx, authorId);
        const done = await replayed(tx);
        if (done) { created = false; return done; }
        if (parentId) {
          await tx.$queryRaw`SELECT 1 AS ok FROM lineages WHERE root_outfit_id = ${parentPath[0]}::uuid FOR UPDATE`;
          const path = await tx.$queryRaw<{ id: string; visibility: string }[]>`
            SELECT id, visibility::text FROM outfits WHERE id = ANY(${parentPath}::uuid[]) ORDER BY id FOR NO KEY UPDATE`;
          const parent = path.find((o) => o.id === parentId);
          if (!parent) throw notFoundOutfit();
          // D-041, jugé sous verrou : l'auteur du parent peut repasser en privé pendant l'édition.
          if (parent.visibility !== 'PUBLIC' && await tx.garment.count({
            where: { id: input.inheritedGarmentId, source: 'USER_UPLOAD', OR: [{ ownerId: null }, { ownerId: { not: authorId } }] },
          })) {
            throw new Problem(422, 'MUTATION_INHERITED_PRIVATE', 'Cette pièce vient d\'un dressing privé. Garde une autre pièce de la tenue.');
          }
        }
        await tx.$queryRaw`SELECT 1 AS ok FROM garments WHERE id = ANY(${garmentIds}::uuid[]) ORDER BY id FOR NO KEY UPDATE`;
        checkGarments(await tx.garment.findMany({ where: { id: { in: garmentIds } }, select: garmentCheck }));
        const challengeId = parentId
          ? await this.drops.entry(tx, authorId, parentPath[0], parentId, garmentIds, input.inheritedGarmentId, input.dailyDropId)
          : undefined;
        const o = await tx.outfit.create({
          data: {
            ...(reservedId ? { id: reservedId } : {}),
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
      }, TX));
    } catch (e) {
      throw fromDbError(e) ?? e;
    }
    if (parentId && created) {
      const child = await this.db.outfit.findUnique({ where: { id }, select: { generation: true, publishedAt: true, parent: { select: { authorId: true } }, items: { where: { inheritedFromItemId: { not: null } }, select: {
        originItemId: true, survivalGenerations: true, garment: { select: { name: true } }, origin: { select: { outfit: { select: { authorId: true } } } },
      } } } });
      await this.notes.mutated({
        recipientId: child?.parent?.authorId, actorId: authorId, outfitId: id, parentId,
        generation: child?.generation, garmentName: child?.items[0]?.garment.name ?? null,
      });
      const kept = child?.items[0];
      const introducer = kept?.origin?.outfit.authorId;
      // L'auteur du parent vient d'être prévenu par l'alerte ci-dessus.
      if (child && kept?.originItemId && introducer && introducer !== child.parent?.authorId) {
        await this.notes.pieceCarried({ recipientId: introducer, actorId: authorId, originItemId: kept.originItemId, outfitId: id,
          generation: child.generation, survival: kept.survivalGenerations, at: child.publishedAt });
      }
    }
    return this.get(id, authorId);
  }

  /**
   * Suppression par l'auteur : physique sans descendant, sinon nœud fantôme (SQL `outfit_delete`).
   * Un second appel répond 404 : la tenue n'existe plus pour personne, ou n'a plus d'auteur.
   */
  async remove(userId: string, idRaw: string) {
    if (!UUID_RE.test(idRaw)) throw notFoundOutfit();
    const id = idRaw.toLowerCase();
    const o = await this.db.outfit.findUnique({ where: { id }, select: { authorId: true } });
    if (o?.authorId !== userId) {
      await this.access.visibleOutfit(id, userId); // 404 si la tenue est invisible pour l'appelant
      throw new Problem(403, 'FORBIDDEN', 'Seul l\'auteur peut supprimer cette tenue');
    }
    const parentId = await this.erase(userId, id, 'AUTHOR_DELETED_OUTFIT');
    if (parentId === undefined) throw notFoundOutfit(); // suppression simultanée
    if (parentId) this.limiter.startCooldown(userId, parentId);
  }

  /** Effacement d'une tenue et de tous ses liens. Renvoie la tenue mutée (nulle pour une racine), ou undefined si elle a déjà disparu. */
  async erase(userId: string, id: string, reason: 'AUTHOR_DELETED_OUTFIT' | 'ACCOUNT_DELETED'): Promise<string | null | undefined> {
    const seen = await this.db.outfit.findUnique({ where: { id }, select: {
      authorId: true, rootId: true, path: true, parent: { select: { id: true, authorId: true } },
      items: { select: { id: true, originItemId: true, inheritedFromItemId: true, origin: { select: { outfit: { select: { authorId: true } } } } } },
    } });
    if (seen?.authorId !== userId) return undefined;
    const kept = seen.items.find((i) => i.inheritedFromItemId);
    const carried = kept?.originItemId && kept.origin?.outfit.authorId ? { recipientId: kept.origin.outfit.authorId, originItemId: kept.originItemId } : null;
    let parentId: string | null | undefined;
    const files = await retryOnConflict(() => this.db.$transaction(async (tx) => {
      if (seen.parent?.authorId) await this.notes.lockMutations(tx, seen.parent.authorId, seen.parent.id);
      if (carried) await this.notes.lockPiece(tx, carried.recipientId, carried.originItemId);
      // Un compte en cours d'effacement n'est plus actif.
      await (reason === 'ACCOUNT_DELETED' ? this.progress.lock(tx, userId) : this.progress.lockActive(tx, userId));
      await tx.$queryRaw`SELECT 1 AS ok FROM lineages WHERE root_outfit_id = ${seen.rootId}::uuid FOR UPDATE`;
      await tx.$queryRaw`SELECT 1 AS ok FROM outfits WHERE id = ANY(${seen.path}::uuid[]) ORDER BY id FOR UPDATE`;
      const o = await tx.outfit.findUnique({ where: { id }, select: { authorId: true, parentId: true } });
      parentId = undefined;
      if (o?.authorId !== userId) return [];
      parentId = o.parentId;
      // Les ancêtres fantômes devenus feuilles partent avec la tenue : leurs pièces sont verrouillées aussi.
      const items = await tx.outfitItem.findMany({
        where: { outfit: { OR: [{ id }, { id: { in: seen.path }, status: 'GHOST' }] } }, select: { garmentId: true },
      });
      const garmentIds = [...new Set(items.map((i) => i.garmentId))];
      await tx.$queryRaw`SELECT 1 AS ok FROM garments WHERE id = ANY(${garmentIds}::uuid[]) ORDER BY id FOR NO KEY UPDATE`;
      // Un fantôme garde sa ligne : ces liens, effacés en cascade pour une feuille, le sont ici pour les deux cas.
      await tx.challengeEntry.deleteMany({ where: { outfitId: id } });
      await tx.collectionItem.deleteMany({ where: { outfitId: id } });
      await tx.notification.deleteMany({ where: { outfitId: id } });
      if (o.parentId) await this.notes.retractMutation(tx, o.parentId, userId);
      if (carried) await this.notes.retractPiece(tx, carried.recipientId, carried.originItemId, id);
      // Pièces introduites par cette tenue : leur suite ne concerne plus son auteur.
      await tx.notification.deleteMany({ where: { recipientId: userId, groupKey: { in: seen.items.map((i) => pieceKey(i.id)) } } });
      const renders = await tx.$queryRaw<{ key: string }[]>`SELECT key FROM outfit_delete(${id}::uuid, ${reason}::ghost_reason) AS key`;
      // Sans effet si la lignée entière a disparu. Appels isolés : les triggers ont déjà ajusté les enfants directs.
      await tx.$executeRaw`SELECT lineage_refresh_descendants(${seen.rootId}::uuid)`;
      await tx.$executeRaw`SELECT lineage_refresh_stats(${seen.rootId}::uuid)`;
      return [...renders.map((r) => r.key), ...await releaseImported(tx, garmentIds)];
    }, TX));
    eraseFiles(files);
    return parentId;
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

  private viewerOf(f: Awaited<ReturnType<OutfitsService['viewerFlags']>>, v: Viewer, o: { id: string; parent: Parameters<Access['canSee']>[1] | null }) {
    return {
      authenticated: !!v.id, myMutationId: f.mine.get(o.id) ?? null, liked: f.likes.has(o.id), saved: f.saves.has(o.id),
      cooldown: !!v.id && this.limiter.coolingDown(v.id, o.id), seesParent: !!o.parent && this.access.canSee(v, o.parent),
    };
  }

  async get(id: string, viewerId?: string) {
    if (!UUID_RE.test(id)) throw notFoundOutfit();
    const [o, v] = await Promise.all([this.db.outfit.findUnique({ where: { id }, include: outfitInclude }), this.access.viewer(viewerId)]);
    // Fantôme d'une tenue publique : squelette visible par tous. Sinon, mêmes règles que le fil.
    if (!o || !(o.status === 'GHOST' ? o.visibility === 'PUBLIC' : this.access.canSee(v, o))) throw notFoundOutfit();
    return this.present.outfit(o, this.viewerOf(await this.viewerFlags(viewerId, [o.id]), v, o));
  }

  /** Tenues visibles par `viewerId` parmi `ids`, sans ordre garanti. */
  async byIds(ids: string[], viewerId?: string) {
    if (!ids.length) return [];
    const v = await this.access.viewer(viewerId);
    const [rows, f] = await Promise.all([
      this.db.outfit.findMany({ where: { AND: [{ id: { in: ids } }, this.access.whereFor(v)] }, include: outfitInclude }), this.viewerFlags(viewerId, ids),
    ]);
    return rows.map((o) => this.present.outfit(o, this.viewerOf(f, v, o)));
  }

  /** Page de tenues visibles par `viewerId` (filtre de visibilité commun + `where` spécifique). */
  async pageOf(where: Prisma.OutfitWhereInput, cursor: string | undefined, limitRaw: string | undefined, viewerId?: string) {
    const limit = queryInt('limit', limitRaw, 20, 1, 50);
    const c = decodeCursor(cursor);
    const v = await this.access.viewer(viewerId);
    const rows = await this.db.outfit.findMany({
      where: {
        AND: [where, this.access.whereFor(v),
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
      data: pageRows.map((o) => this.present.outfit(o, this.viewerOf(f, v, o))),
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

  /** ADN montré sur un profil : à partir de trois créations (D-020). Le classement du fil garde `taste`, privé. */
  async publicStyleDna(userId: string, creations: number) {
    return creations >= DNA_FROM ? this.styleDna(userId) : [];
  }

  /** Goût utilisé par le fil : l'ADN réel, ou les univers choisis à l'inscription tant qu'il est vide. */
  private async taste(userId: string): Promise<{ universe: string; percent: number }[]> {
    const dna = await this.styleDna(userId);
    if (dna.length) return dna;
    const chosen = await this.db.profileStyleTag.findMany({ where: { userId }, select: { styleTag: { select: { slug: true } } } });
    return chosen.map((c) => ({ universe: c.styleTag.slug, percent: Math.round(100 / chosen.length) }));
  }

  /** La pagination reste chronologique. Seul l'ordre interne des pages « Pour toi » varie. */
  async feed(cursor?: string, limit?: string, viewerId?: string, modeRaw?: string) {
    const mode = queryStr('mode', modeRaw) ?? 'for_you';
    if (!['for_you', 'following', 'daily_drop'].includes(mode)) throw badRequest([{ field: 'mode', code: 'ENUM' }]);
    if (mode === 'following' && !viewerId) throw new Problem(401, 'AUTH_REQUIRED', 'Connecte-toi pour voir tes abonnements');
    const followees = await this.access.followeeIds(viewerId);
    const where: Prisma.OutfitWhereInput = mode === 'following' && viewerId ? { authorId: { in: [...followees, viewerId] } } : {};
    if (mode === 'daily_drop') where.challengeEntry = { challengeId: (await this.drops.current(viewerId)).id };
    const personalize = !!viewerId && mode === 'for_you';
    const [p, dna] = await Promise.all([
      this.pageOf(where, cursor, limit, viewerId),
      personalize ? this.taste(viewerId) : [],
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
    const entries: { outfit: (typeof p.data)[number]; reason: string }[] = ranked.map(({ outfit, reason }) => ({ outfit, reason }));
    let nextCursor = p.page.nextCursor;
    if (mode === 'for_you') {
      // Le rang de la page voyage dans le curseur : les cartes de relais tournent sans répéter les précédentes.
      const pageNo = Number(/\|(\d{1,4})$/.exec(Buffer.from(cursor ?? '', 'base64url').toString())?.[1] ?? 0);
      if (nextCursor) nextCursor = Buffer.from(`${Buffer.from(nextCursor, 'base64url')}|${Math.min(pageNo + 1, 9999)}`).toString('base64url');
      const ids = await awaitingRelay(this.db, await this.access.viewer(viewerId), relaySlots(p.data.length), pageNo, {
        ids: p.data.map((o) => o.id), authorIds: p.data.flatMap((o) => o.author?.id ?? []),
      });
      const found = new Map((await this.byIds(ids, viewerId)).map((o) => [o.id, o]));
      ids.forEach((id, i) => {
        const outfit = found.get(id);
        if (outfit && outfit.viewer.cannotMutateReason !== 'cooldown') entries.splice(5 + i * 11, 0, { outfit, reason: 'awaiting_relay' });
      });
    }
    return {
      data: entries.map((e, position) => ({ ...e, position })),
      page: { ...p.page, nextCursor },
      feedRequestId: crypto.randomUUID(),
    };
  }

  /** « Trouver une pièce à reprendre » : exploration voulue, à part du fil. */
  async relays(family?: string, cursor?: string, limit?: string, viewerId?: string) {
    const q = relayQuery(family, cursor, limit), v = await this.access.viewer(viewerId);
    const { rows, nextCursor, alternatives } = await findRelays(this.db, v, q);
    const found = new Map((await this.byIds(rows.map((r) => r.id), viewerId)).map((o) => [o.id, o]));
    const data = rows.flatMap((r) => {
      const outfit = found.get(r.id);
      return outfit && outfit.viewer.cannotMutateReason !== 'cooldown' ? [{ outfit, garmentId: r.garment_id }] : [];
    });
    return { data, page: { nextCursor, hasMore: nextCursor !== null }, alternatives };
  }

  children(id: string, cursor?: string, limit?: string, viewerId?: string) {
    if (!UUID_RE.test(id)) throw notFoundOutfit();
    return this.pageOf({ parentId: id }, cursor, limit, viewerId);
  }

  byAuthor(authorId: string, cursor?: string, limit?: string, viewerId?: string) {
    if (!UUID_RE.test(authorId)) throw new Problem(404, 'USER_NOT_FOUND', 'Utilisateur introuvable');
    return this.pageOf({ authorId }, cursor, limit, viewerId);
  }

  node(o: any, v: Viewer) {
    const inh = o.items.find((i: any) => i.inheritedFromItemId);
    const ghost = o.status === 'GHOST';
    // Tenue que le lecteur ne peut pas ouvrir : squelette seul, avec la pièce héritée (contrat LineageNode).
    const masked = ghost ? o.visibility !== 'PUBLIC' : !this.access.canSee(v, o);
    const imported = o.items.some((i: any) => i.garment.source === 'USER_UPLOAD');
    return {
      id: o.id, parentId: o.parentId, generation: o.generation, visibility: o.visibility.toLowerCase(),
      author: masked ? null : this.present.author(o), thumbnail: null,
      // Une pièce de dressing n'est pas nommée sur un nœud verrouillé (D-041).
      inheritedGarment: inh && !(masked && inh.garment.source === 'USER_UPLOAD') ? this.present.garment(inh.garment, ghost) : null,
      survivalStreak: inh ? inh.survivalGenerations - 1 : 0,
      childrenCount: o.childrenCount, descendantsCount: o.descendantsCount,
      status: masked ? 'locked' : o.status.toLowerCase(), publishedAt: o.publishedAt.toISOString(),
      // Extension additive (pas de rendu de couverture au MVP) : pièces du nœud pour la vignette.
      freeLayout: !masked && o.canvas?.template != null,
      // Export d'image : tenue publiée et publique, sans photo de dressing (D-034, D-037).
      exportable: !masked && !ghost && o.visibility === 'PUBLIC' && !imported,
      pieces: masked ? [] : [...o.items].sort((a: any, b: any) => a.zIndex - b.zIndex).map((i: any) => ({
        garment: this.present.garment(i.garment, ghost), isInherited: !!i.inheritedFromItemId, originItemId: i.originItemId,
        transform: { x: i.posX, y: i.posY, scale: i.scale, rotation: i.rotationDeg, z: i.zIndex },
      })),
    };
  }

  /** Fashion DNA : ascendance complète + descendance en largeur (fenêtre `depth`, au plus `limit` nœuds). */
  async lineage(id: string, depthRaw?: string, limitRaw?: string, cursor?: string, viewerId?: string) {
    if (!UUID_RE.test(id)) throw new Problem(404, 'OUTFIT_NOT_FOUND', 'Tenue introuvable');
    const depth = queryInt('depth', depthRaw, 6, 1, 20);
    const limit = queryInt('limit', limitRaw, 200, 1, 500);
    const focus = await this.db.outfit.findUnique({ where: { id }, include: nodeInclude });
    if (!focus || focus.status === 'HIDDEN') throw new Problem(404, 'OUTFIT_NOT_FOUND', 'Tenue introuvable');
    // B-026 : ascendance bornée — la racine + les MAX_ANCESTORS plus proches, le milieu replié (CollapsedRange).
    const MAX_ANCESTORS = 20;
    const upPath = focus.path.slice(0, -1);
    const keep = upPath.length > MAX_ANCESTORS + 1 ? [upPath[0], ...upPath.slice(-MAX_ANCESTORS)] : upPath;
    const collapsedAncestors = upPath.length > keep.length ? [{ fromGeneration: 1, toGeneration: upPath.length - MAX_ANCESTORS - 1, count: upPath.length - keep.length }] : [];
    const ancestors = await this.db.outfit.findMany({ where: { id: { in: keep } }, include: nodeInclude, orderBy: { generation: 'asc' } });
    const v = await this.access.viewer(viewerId);
    // Curseur de descendance : (generation, published_at, id) du dernier nœud renvoyé.
    let after: { g: number; at: Date; id: string } | null = null;
    const rawCursor = queryStr('cursor', cursor);
    if (rawCursor) {
      const [g, at, cid] = Buffer.from(rawCursor, 'base64url').toString().split('|');
      if (!cid || !UUID_RE.test(cid) || !/^\d{1,5}$/.test(g)) throw invalidCursor();
      after = { g: Number(g), at: cursorDate(at), id: cid };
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
    const node = (o: any) => this.node(o, v);
    const lin = await this.db.lineage.findUnique({ where: { rootOutfitId: focus.rootId } });
    const top = await this.db.$queryRaw<{ garment_id: string; gens: number; from_gen: number }[]>`
      SELECT i.garment_id, i.survival_generations AS gens, (o.generation - i.survival_generations + 1) AS from_gen
        FROM outfit_items i JOIN outfits o ON o.id = i.outfit_id JOIN garments g ON g.id = i.garment_id
       WHERE o.root_id = ${focus.rootId}::uuid AND i.inherited_from_item_id IS NOT NULL
         -- Une pièce de dressing n'est nommée que si le lecteur peut ouvrir la tenue qui la porte.
         AND (g.source = 'CATALOG' OR ${this.access.sqlFor(v)})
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
