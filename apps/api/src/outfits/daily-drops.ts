import { Injectable } from '@nestjs/common';
import { createHash } from 'node:crypto';
import { Prisma } from '../generated/prisma/client';
import { PrismaService } from '../prisma.service';
import { Present } from '../common/present';
import { RateLimiter } from '../common/rate-limit';
import { Problem } from '../common/problem';
import { cursorDate, queryInt, queryStr, UUID_RE } from '../common/validate';
import { Access, Viewer } from '../social/access';
import { outfitInclude } from './includes';

const market = 'FR';
const timezone = 'Europe/Paris';
const noDrop = () => new Problem(404, 'DAILY_DROP_NOT_FOUND', 'Daily Drop introuvable');
const closed = () => new Problem(409, 'DAILY_DROP_CLOSED', 'Ce Daily Drop est terminé');
const required = () => new Problem(422, 'DAILY_DROP_GARMENT_REQUIRED', 'Conserve la pièce imposée du Drop');
const duplicate = () => new Problem(409, 'DAILY_DROP_ALREADY_ENTERED', 'Tu as déjà participé à ce Drop');
type Tx = Prisma.TransactionClient;

/** Fenêtre [19 h, 19 h le lendemain[ en heure civile de Paris : 23 h ou 25 h aux changements d'heure. `at` : essais. */
export async function dropWindow(db: Pick<PrismaService, '$queryRaw'>, at: Date | null = null) {
  const [window] = await db.$queryRaw<{ now: Date; day: Date; start: Date; end: Date }[]>`
    SELECT now, d::date AS day, (d + interval '19 hours') AT TIME ZONE 'Europe/Paris' AS start,
      (d + interval '43 hours') AT TIME ZONE 'Europe/Paris' AS end
    FROM (SELECT now, date_trunc('day', (now AT TIME ZONE 'Europe/Paris') - interval '19 hours') AS d
            FROM (SELECT coalesce(${at}::timestamptz, now()) AS now) t) local_day`;
  return window;
}

@Injectable()
export class DailyDrops {
  constructor(private readonly db: PrismaService, private readonly access: Access, private readonly present: Present,
    private readonly limiter: RateLimiter) {}

  /** Heure de PostgreSQL, qui fixe aussi `published_at` : l'horloge d'un serveur d'API peut dériver. */
  private async clock() {
    const [{ now }] = await this.db.$queryRaw<{ now: Date }[]>`SELECT now() AS now`;
    return now;
  }

  private async ensureCurrent() {
    const window = await dropWindow(this.db);
    const where = { kind_market_dropDate: { kind: 'DAILY_DROP' as const, market, dropDate: window.day } };
    const existing = await this.db.challenge.findUnique({ where });
    if (existing?.status === 'LIVE') return { id: existing.id, now: window.now };

    const id = await this.db.$transaction(async tx => {
      // Plusieurs instances peuvent recevoir la première requête en même temps.
      await tx.$executeRaw`SELECT pg_advisory_xact_lock(190019, 33)`;
      await tx.challenge.updateMany({
        where: { kind: 'DAILY_DROP', market, status: 'LIVE', endsAt: { lte: window.now } },
        data: { status: 'CLOSED' },
      });
      const scheduled = await tx.challenge.findUnique({ where });
      if (scheduled) {
        if (scheduled.status === 'SCHEDULED' && scheduled.startsAt <= window.now && scheduled.endsAt > window.now) {
          await tx.challenge.update({ where: { id: scheduled.id }, data: { status: 'LIVE' } });
        }
        return scheduled.id;
      }

      // En l'absence de programmation éditoriale, rotation du catalogue maison.
      const pieces = await tx.garment.findMany({
        where: { source: 'CATALOG', status: 'ACTIVE', isDemo: false, image: { status: 'READY' } },
        select: { id: true, name: true, category: { select: { family: true } } },
        orderBy: { id: 'asc' },
      });
      const n = window.day.getTime() / 86400000;
      const chosen = ['TOP', 'BOTTOM', 'FOOTWEAR'].map(family => {
        const pool = pieces.filter(p => p.category.family === family);
        if (!pool.length) throw noDrop();
        return pool[n % pool.length];
      });
      const imposed = chosen[n % chosen.length];
      const title = imposed.name.slice(0, 80);
      // UUID réservé à l'éditeur sans identifiants. Un pseudo pris ne confère aucun privilège.
      const id = '01944b40-0000-7000-8000-000000000019';
      const taken = await tx.profile.findUnique({ where: { handle: 'daily.drop' } });
      const editor = await tx.user.upsert({
        where: { id }, update: {}, create: {
          id, role: 'OFFICIAL', birthDate: new Date('2000-01-01'), termsVersion: 'editorial', termsAcceptedAt: new Date(),
          profile: { create: { handle: taken ? 'drop_' + crypto.randomUUID().slice(0, 10).replace('-', '') : 'daily.drop', displayName: 'Daily Drop' } },
        },
      });
      if (editor.role !== 'OFFICIAL' || editor.status !== 'ACTIVE') throw noDrop();
      const root = await tx.outfit.create({
        data: {
          authorId: id, origin: 'DAILY_DROP', caption: 'Daily Drop · ' + title, publishedAt: window.start, countryCode: market,
          garmentSetHash: createHash('sha256').update(chosen.map(g => g.id).sort().join(',')).digest('hex'),
          items: { create: chosen.map((g, i) => ({ garmentId: g.id, posX: 0.5, posY: [0.26, 0.59, 0.87][i], zIndex: [2, 1, 3][i] })) },
        },
        select: { id: true, items: true },
      });
      const drop = await tx.challenge.create({ data: {
        market, timezone, dropDate: window.day, title, startsAt: window.start, endsAt: window.end, status: 'LIVE',
        rootOutfitId: root.id, imposedItemId: root.items.find(i => i.garmentId === imposed.id)!.id,
      } });
      return drop.id;
    });
    return { id, now: window.now };
  }

  private async visible(viewer: Viewer) {
    const viewerId = viewer.id, visibility = this.access.whereFor(viewer);
    return {
      where: { kind: 'DAILY_DROP', market, root: visibility } as Prisma.ChallengeWhereInput,
      include: {
        root: { include: {
          ...outfitInclude,
          likes: { where: viewerId ? { userId: viewerId } : { OR: [] }, select: { userId: true } },
          saves: { where: viewerId ? { userId: viewerId } : { OR: [] }, select: { userId: true } },
          children: { where: viewerId ? { authorId: viewerId } : { OR: [] }, select: { id: true }, take: 1 },
        } },
        entries: { where: viewerId ? { userId: viewerId } : { OR: [] }, select: { outfitId: true, outfit: { select: { generation: true } } } },
      },
    };
  }

  /** Bilan collectif sur les participations seules : mêmes nombres pour tout le monde, stables après la fermeture
   *  (D-053). Seul le lien de fin dépend du lecteur : le bout le plus long qu'il peut ouvrir, sinon la racine (B-080). */
  private async chains(ids: string[], viewer: Viewer) {
    // IS NOT DISTINCT FROM écarte l'index par origine : sinon PostgreSQL relit tous les porteurs pour chaque participation.
    const rows = ids.length ? await this.db.$queryRaw<{ id: string; stylists: number; generations: number | null; end: string | null; end_generation: number | null }[]>`
      SELECT e.challenge_id AS id, count(*)::int AS stylists, max(i.survival_generations)::int AS generations,
             (array_agg(o.id ORDER BY i.survival_generations DESC, o.published_at, o.id) FILTER (WHERE i.id IS NOT NULL AND ${this.access.sqlFor(viewer)}))[1] AS end,
             (max(i.survival_generations) FILTER (WHERE ${this.access.sqlFor(viewer)}))::int AS end_generation
        FROM challenge_entries e
        JOIN challenges c ON c.id = e.challenge_id
        JOIN outfits o ON o.id = e.outfit_id
        LEFT JOIN outfit_items i ON i.outfit_id = o.id AND i.origin_item_id IS NOT DISTINCT FROM c.imposed_item_id
       WHERE e.challenge_id = ANY(${ids}::uuid[]) GROUP BY e.challenge_id` : [];
    const found = new Map(rows.map(r => [r.id, r]));
    return (id: string, rootId: string) => {
      const r = found.get(id);
      const generations = r?.generations ?? 1; // la racine seule
      return { generations, maxGeneration: generations - 1, stylists: r?.stylists ?? 0, endOutfitId: r?.end ?? rootId, endGeneration: (r?.end_generation ?? 1) - 1 };
    };
  }

  /** Drop en cours, pour en proposer les relais. */
  async live(id: string) {
    const now = await this.clock();
    const drop = UUID_RE.test(id) ? await this.db.challenge.findFirst({ where: { id, kind: 'DAILY_DROP', market, startsAt: { lte: now } } }) : null;
    if (!drop) throw noDrop();
    if (drop.status !== 'LIVE' || drop.endsAt <= now) throw closed();
    return drop;
  }

  private render(d: Prisma.ChallengeGetPayload<{ include: Awaited<ReturnType<DailyDrops['visible']>>['include'] }>, now: Date, chainOf: Awaited<ReturnType<DailyDrops['chains']>>, viewerId?: string) {
    const rootOutfit = this.present.outfit(d.root, {
      authenticated: !!viewerId, myMutationId: d.root.children[0]?.id ?? null,
      liked: !!d.root.likes.length, saved: !!d.root.saves.length,
      cooldown: !!viewerId && this.limiter.coolingDown(viewerId, d.root.id),
    });
    const imposed = rootOutfit.items.find(i => i.id === d.imposedItemId);
    if (!imposed) throw noDrop();
    const chain = chainOf(d.id, d.rootOutfitId);
    const over = d.endsAt <= now;
    return {
      id: d.id, market: 'fr', date: d.dropDate.toISOString().slice(0, 10), title: d.title,
      startsAt: d.startsAt.toISOString(), endsAt: d.endsAt.toISOString(), serverNow: now.toISOString(),
      status: over ? 'closed' : 'live', rootOutfit, imposedGarment: imposed.garment, imposedPieceId: d.imposedItemId,
      participantsCount: chain.stylists, myParticipationOutfitId: d.entries[0]?.outfitId ?? null,
      myParticipationGeneration: d.entries[0]?.outfit.generation ?? null, chain, recap: over ? chain : null,
    };
  }

  async current(viewerId?: string, requestedMarket = 'fr') {
    if (requestedMarket !== 'fr') throw new Problem(400, 'MARKET_INVALID', 'Marché invalide');
    const { id, now } = await this.ensureCurrent();
    return this.get(id, viewerId, now);
  }

  /** `liveAt` : heure déjà lue, et seul un Drop en cours à cette heure est rendu. */
  async get(id: string, viewerId?: string, liveAt?: Date) {
    if (!UUID_RE.test(id)) throw noDrop();
    const now = liveAt ?? await this.clock();
    const viewer = await this.access.viewer(viewerId);
    const { where, include } = await this.visible(viewer);
    const d = await this.db.challenge.findFirst({
      where: { ...where, id, startsAt: { lte: now }, OR: [
        { status: 'LIVE', endsAt: { gt: now } },
        ...(!liveAt ? [{ status: { in: ['CLOSED' as const, 'LIVE' as const] }, endsAt: { lte: now } }] : []),
      ] }, include,
    });
    if (!d) throw noDrop();
    return this.render(d, now, await this.chains([d.id], viewer), viewerId);
  }

  async archives(viewerId?: string, cursor?: string, rawLimit?: string) {
    const now = await this.clock();
    const limit = queryInt('limit', rawLimit, 20, 1, 50);
    const c = queryStr('cursor', cursor);
    const before = c ? cursorDate(Buffer.from(c, 'base64url').toString()) : undefined;
    const viewer = await this.access.viewer(viewerId);
    const { where, include } = await this.visible(viewer);
    const rows = await this.db.challenge.findMany({
      where: { ...where, status: { in: ['LIVE', 'CLOSED'] }, endsAt: { lte: now }, dropDate: { lt: before } },
      orderBy: { dropDate: 'desc' }, take: limit + 1, include,
    });
    const hasMore = rows.length > limit;
    const chainOf = await this.chains(rows.slice(0, limit).map(d => d.id), viewer);
    return {
      data: rows.slice(0, limit).map(d => this.render(d, now, chainOf, viewerId)),
      page: { hasMore, nextCursor: hasMore ? Buffer.from(rows[limit - 1].dropDate.toISOString()).toString('base64url') : null },
    };
  }

  /** D-015 : la première mutation éligible entre automatiquement. L'intention explicite
   *  interdit de publier hors concours si le défi se termine pendant l'édition. */
  async entry(tx: Tx, userId: string, rootId: string, parentId: string, items: string[], inherited: string | undefined, requested?: string) {
    const drop = await tx.challenge.findUnique({ where: { rootOutfitId: rootId }, include: { imposedItem: true } });
    const [{ now }] = await tx.$queryRaw<{ now: Date }[]>`SELECT now() AS now`;
    if (!drop || drop.kind !== 'DAILY_DROP' || drop.market !== market || drop.status !== 'LIVE'
        || drop.startsAt > now || drop.endsAt <= now || (requested && requested !== drop.id)) {
      if (requested) throw closed();
      return;
    }
    const direct = parentId === rootId;
    if (!items.includes(drop.imposedItem.garmentId) || (direct && inherited !== drop.imposedItem.garmentId)) {
      if (requested || direct) throw required();
      return;
    }
    if (await tx.challengeEntry.findUnique({ where: { challengeId_userId: { challengeId: drop.id, userId } } })) {
      if (requested || direct) throw duplicate();
      return;
    }
    return drop.id;
  }
}
