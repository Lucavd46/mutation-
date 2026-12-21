import { Body, Controller, Get, HttpCode, Injectable, Post, Query } from '@nestjs/common';
import { NotificationType } from '../generated/prisma/client';
import { PrismaService } from '../prisma.service';
import { Present } from '../common/present';
import { Problem } from '../common/problem';
import { UUID_RE } from '../common/validate';
import { AuthUser, CurrentUser } from '../auth/auth.guard';

const cursorOf = (d: Date, id: string) => Buffer.from(`${d.toISOString()}|${id}`).toString('base64url');
function parseCursor(c?: string) {
  if (!c) return null;
  const [at, id] = Buffer.from(c, 'base64url').toString().split('|');
  const d = new Date(at);
  if (!id || !UUID_RE.test(id) || Number.isNaN(d.getTime())) throw new Problem(400, 'CURSOR_INVALID', 'Curseur invalide');
  return { at: d, id };
}

/** Notifications internes persistantes (pas de push au MVP du sprint 3). */
@Injectable()
export class NotificationsService {
  constructor(private readonly db: PrismaService, private readonly present: Present) {}

  /**
   * Crée une notification, ou regroupe avec la dernière non lue de même `groupKey`
   * (ex. « 3 personnes ont aimé ta tenue »). Jamais de notification à soi-même.
   */
  async notify(n: { recipientId: string | null | undefined; actorId: string; type: NotificationType; outfitId?: string | null; groupKey?: string; data?: Record<string, unknown> }) {
    if (!n.recipientId || n.recipientId === n.actorId) return;
    const pref = await this.db.notificationPreference.findUnique({ where: { userId_type: { userId: n.recipientId, type: n.type } } }).catch(() => null);
    if (pref && pref.inApp === false) return;
    if (n.groupKey) {
      const updated = await this.db.notification.updateMany({
        where: { recipientId: n.recipientId, groupKey: n.groupKey, readAt: null },
        data: { groupCount: { increment: 1 }, actorId: n.actorId, createdAt: new Date() },
      });
      if (updated.count) return;
    }
    await this.db.notification.create({
      data: { recipientId: n.recipientId, actorId: n.actorId, type: n.type, outfitId: n.outfitId ?? null, groupKey: n.groupKey ?? null, payload: (n.data ?? {}) as object },
    });
  }

  async list(userId: string, cursor?: string, limitRaw?: string) {
    const limit = Math.min(Math.max(Number(limitRaw) || 30, 1), 50);
    const c = parseCursor(cursor);
    const rows = await this.db.notification.findMany({
      where: { recipientId: userId, ...(c ? { OR: [{ createdAt: { lt: c.at } }, { createdAt: c.at, id: { lt: c.id } }] } : {}) },
      include: { actor: { select: { id: true, role: true, status: true, profile: true } } },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: limit + 1,
    });
    const hasMore = rows.length > limit;
    const page = rows.slice(0, limit);
    const last = page[page.length - 1];
    return {
      data: page.map((n) => {
        const data = (n.payload ?? {}) as Record<string, unknown>;
        const lineageOf = (data.lineageOutfitId as string | undefined) ?? n.outfitId;
        return {
          id: n.id, type: n.type.toLowerCase(), createdAt: n.createdAt.toISOString(), read: !!n.readAt, groupCount: n.groupCount,
          actors: n.actor?.profile && n.actor.status === 'ACTIVE' ? [this.present.user(n.actor, n.actor.profile)] : [],
          outfitId: n.outfitId, thumbnail: null, data,
          deepLink: n.type === 'NEW_FOLLOWER' || n.type === 'FOLLOW_REQUEST'
            ? `mutation://users/${n.actorId}`
            : lineageOf ? `mutation://outfits/${lineageOf}/lineage` : 'mutation://notifications',
        };
      }),
      page: { nextCursor: hasMore && last ? cursorOf(last.createdAt, last.id) : null, hasMore },
    };
  }

  async unreadCount(userId: string) {
    return { count: await this.db.notification.count({ where: { recipientId: userId, readAt: null } }) };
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
