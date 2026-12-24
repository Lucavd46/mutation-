import { Body, Controller, Get, HttpCode, Injectable, Logger, Post, Query } from '@nestjs/common';
import { NotificationType, Prisma } from '../generated/prisma/client';
import { PrismaService } from '../prisma.service';
import { Present } from '../common/present';
import { TX } from '../common/retry';
import { decodeCursor, encodeCursor, queryInt, UUID_RE } from '../common/validate';
import { AuthUser, CurrentUser } from '../auth/auth.guard';
import { Access } from './access';

/** Personnes regroupées, gardées dans `payload` et jamais renvoyées au client. */
const MAX_GROUP_ACTORS = 500;
const actorsOf = (n: { actorId: string | null; payload: unknown }): string[] =>
  ((n.payload as { actorIds?: string[] } | null)?.actorIds) ?? (n.actorId ? [n.actorId] : []);
const HOUR = 3600_000;
const SINGLES_PER_HOUR = 3;

interface Note { recipientId: string | null | undefined; actorId: string; type: NotificationType; outfitId?: string | null; groupKey?: string; data?: Record<string, unknown> }

/** Notifications internes persistantes (pas de push au MVP du sprint 3). */
@Injectable()
export class NotificationsService {
  private readonly log = new Logger('Notifications');
  constructor(private readonly db: PrismaService, private readonly present: Present, private readonly access: Access) {}

  /**
   * Crée une notification, ou complète celle non lue de même `groupKey`
   * (« 3 personnes ont aimé ta tenue ») : une personne n'y compte qu'une fois. Jamais à soi-même.
   * L'action notifiée est déjà enregistrée : un échec ici est journalisé, jamais renvoyé.
   */
  async notify(n: Note) {
    await this.guarded(n, (tx) => this.write(tx, n));
  }

  /** Mutation reçue : une alerte chacune, puis regroupement par tenue au-delà de 3 par heure (contrat `groupCount`). */
  async mutated(m: { recipientId: string | null | undefined; actorId: string; outfitId: string; parentId: string; generation?: number; garmentName: string | null }) {
    const base = { recipientId: m.recipientId, actorId: m.actorId, type: 'OUTFIT_MUTATED' as const };
    const groupKey = `mutated:${m.parentId}`;
    await this.guarded({ ...base, groupKey }, async (tx) => {
      const singles = await tx.notification.count({
        where: { recipientId: m.recipientId!, type: 'OUTFIT_MUTATED', groupKey: null, createdAt: { gte: new Date(Date.now() - HOUR) }, payload: { path: ['parentId'], equals: m.parentId } },
      });
      // Le groupe ouvre la tenue mutée, il survit à la suppression d'une des mutations.
      await this.write(tx, singles < SINGLES_PER_HOUR
        ? { ...base, outfitId: m.outfitId, data: { generation: m.generation, garmentName: m.garmentName, parentId: m.parentId, lineageOutfitId: m.outfitId } }
        : { ...base, groupKey, outfitId: m.parentId, data: { generation: m.generation, garmentName: null, parentId: m.parentId, lineageOutfitId: m.parentId } });
    });
  }

  /** Sans ce verrou, des likes ou des mutations simultanés créent chacun leur ligne. */
  private lock(tx: Prisma.TransactionClient, recipientId: string, groupKey: string) {
    return tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtextextended(${`${recipientId}:${groupKey}`}, 0))`;
  }

  /** À prendre avant tout verrou de ligne : `guarded` tient ce verrou quand il attend la ligne de la tenue. */
  lockMutations(tx: Prisma.TransactionClient, recipientId: string, parentId: string) {
    return this.lock(tx, recipientId, `mutated:${parentId}`);
  }

  private async guarded(n: Note, run: (tx: Prisma.TransactionClient) => Promise<void>) {
    if (!n.recipientId || n.recipientId === n.actorId) return;
    try {
      await this.db.$transaction(async (tx) => {
        if (n.groupKey) await this.lock(tx, n.recipientId!, n.groupKey);
        const pref = await tx.notificationPreference.findUnique({ where: { userId_type: { userId: n.recipientId!, type: n.type } } });
        if (pref?.inApp !== false) await run(tx);
      }, TX);
    } catch (e) { this.log.error(`Notification ${n.type} non enregistrée : ${(e as Error).message}`); }
  }

  private async write(tx: Prisma.TransactionClient, n: Note) {
    const open = n.groupKey
      ? await tx.notification.findFirst({ where: { recipientId: n.recipientId!, groupKey: n.groupKey, readAt: null }, orderBy: { createdAt: 'desc' } })
      : null;
    const actorIds = open ? actorsOf(open) : [];
    if (actorIds.includes(n.actorId)) return;
    const payload = { ...n.data, ...(n.groupKey ? { actorIds: [...actorIds, n.actorId].slice(-MAX_GROUP_ACTORS) } : {}) } as object;
    if (open) await tx.notification.update({ where: { id: open.id }, data: { groupCount: { increment: 1 }, actorId: n.actorId, createdAt: new Date(), payload } });
    else await tx.notification.create({ data: { recipientId: n.recipientId!, actorId: n.actorId, type: n.type, outfitId: n.outfitId ?? null, groupKey: n.groupKey ?? null, payload } });
  }

  /** Mutation supprimée : son auteur sort de l'alerte groupée du parent. */
  async retractMutation(tx: Prisma.TransactionClient, parentId: string, actorId: string) {
    const groups = await tx.notification.findMany({ where: { outfitId: parentId, groupKey: `mutated:${parentId}` } });
    for (const g of groups) {
      const rest = actorsOf(g).filter((a) => a !== actorId);
      if (rest.length === actorsOf(g).length) continue;
      if (!rest.length) await tx.notification.delete({ where: { id: g.id } });
      else await tx.notification.update({ where: { id: g.id }, data: { groupCount: Math.max(1, g.groupCount - 1), actorId: rest[rest.length - 1], payload: { ...(g.payload as object), actorIds: rest } } });
    }
  }

  /** Alertes sans celles d'une personne bloquée. Un groupe reste : ses autres membres sont comptés à part. */
  private whereVisible(userId: string, blocked: string[]): Prisma.NotificationWhereInput {
    return { recipientId: userId, ...(blocked.length ? { OR: [{ actorId: null }, { actorId: { notIn: blocked } }, { groupCount: { gt: 1 } }] } : {}) };
  }

  async list(userId: string, cursor?: string, limitRaw?: string) {
    const limit = queryInt('limit', limitRaw, 30, 1, 50);
    const c = decodeCursor(cursor);
    const blocked = await this.access.blockedIds(userId);
    const rows = await this.db.notification.findMany({
      where: { AND: [this.whereVisible(userId, blocked), c ? { OR: [{ createdAt: { lt: c.at } }, { createdAt: c.at, id: { lt: c.id } }] } : {}] },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: limit + 1,
    });
    const hasMore = rows.length > limit;
    const page = rows.slice(0, limit);
    const last = page[page.length - 1];
    const shown = page.map((n) => {
      const all = actorsOf(n);
      const kept = all.filter((a) => !blocked.includes(a));
      return { n, gone: all.length > 0 && !kept.length, actorId: kept[kept.length - 1], count: Math.max(1, n.groupCount - (all.length - kept.length)) };
    }).filter((x) => !x.gone);
    const users = new Map((await this.db.user.findMany({
      where: { id: { in: shown.flatMap((x) => x.actorId ?? []) }, status: 'ACTIVE' }, select: { id: true, role: true, profile: true },
    })).map((u) => [u.id, u]));
    return {
      data: shown.map(({ n, actorId, count }) => {
        const { actorIds: _internal, ...data } = (n.payload ?? {}) as Record<string, unknown>;
        const lineageOf = (data.lineageOutfitId as string | undefined) ?? n.outfitId;
        const actor = actorId ? users.get(actorId) : undefined;
        return {
          id: n.id, type: n.type.toLowerCase(), createdAt: n.createdAt.toISOString(), read: !!n.readAt, groupCount: count,
          actors: actor?.profile ? [this.present.user(actor, actor.profile)] : [],
          outfitId: n.outfitId, thumbnail: null, data,
          deepLink: n.type === 'NEW_FOLLOWER' || n.type === 'FOLLOW_REQUEST'
            ? `mutation://users/${n.actorId}`
            : lineageOf ? `mutation://outfits/${lineageOf}/lineage` : 'mutation://notifications',
        };
      }),
      page: { nextCursor: hasMore && last ? encodeCursor(last.createdAt, last.id) : null, hasMore },
    };
  }

  async unreadCount(userId: string) {
    const blocked = await this.access.blockedIds(userId);
    const count = await this.db.notification.count({ where: { ...this.whereVisible(userId, blocked), readAt: null } });
    if (!blocked.length) return { count };
    // Groupes dont tous les membres sont bloqués : absents de la liste, donc du compteur.
    const groups = await this.db.notification.findMany({ where: { recipientId: userId, readAt: null, groupCount: { gt: 1 }, actorId: { in: blocked } }, select: { actorId: true, payload: true } });
    return { count: count - groups.filter((g) => actorsOf(g).every((a) => blocked.includes(a))).length };
  }

  async markRead(userId: string, ids?: unknown) {
    const list = Array.isArray(ids) ? ids.filter((i): i is string => typeof i === 'string' && UUID_RE.test(i)).slice(0, 200) : undefined;
    await this.db.notification.updateMany({ where: { recipientId: userId, readAt: null, ...(list ? { id: { in: list } } : {}) }, data: { readAt: new Date() } });
  }
}

@Controller('notifications')
export class NotificationsController {
  constructor(private readonly n: NotificationsService) {}
  @Get() list(@CurrentUser() u: AuthUser, @Query('cursor') c?: string, @Query('limit') l?: string) { return this.n.list(u.id, c, l); }
  @Get('unread-count') unread(@CurrentUser() u: AuthUser) { return this.n.unreadCount(u.id); }
  @Post('read') @HttpCode(204) read(@CurrentUser() u: AuthUser, @Body() b: any) { return this.n.markRead(u.id, b?.ids); }
}
