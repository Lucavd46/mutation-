import { Body, Controller, Get, HttpCode, Injectable, Logger, Post, Query } from '@nestjs/common';
import { NotificationType, Prisma } from '../generated/prisma/client';
import { PrismaService } from '../prisma.service';
import { Present } from '../common/present';
import { badRequest } from '../common/problem';
import { TX } from '../common/retry';
import { decodeCursor, encodeCursor, queryInt, UUID_RE } from '../common/validate';
import { AuthUser, CurrentUser } from '../auth/auth.guard';
import { authorInclude, garmentInclude } from '../outfits/includes';
import { Access } from './access';

/** Personnes regroupées, gardées dans `payload` et jamais renvoyées au client. */
const MAX_GROUP_ACTORS = 500;
const actorsOf = (n: { actorId: string | null; payload: unknown }): string[] =>
  ((n.payload as { actorIds?: string[] } | null)?.actorIds) ?? (n.actorId ? [n.actorId] : []);
const HOUR = 3600_000;
const SINGLES_PER_HOUR = 3;

/** Une alerte par pièce et par personne qui l'a introduite (D-050). */
export const pieceKey = (originItemId: string) => `piece:${originItemId}`;
/** Porteurs successifs regroupés dans une alerte de pièce : gardés dans `payload`, jamais renvoyés tels quels. */
interface Step { outfitId: string; actorId: string; generation: number; record: boolean; at: string }
const MAX_STEPS = 60;
const stepsOf = (n: { payload: unknown }): Step[] => (n.payload as { steps?: Step[] } | null)?.steps ?? [];

/** Tenues déjà vues d'une alerte encore non lue : ensemble qui ne fait que grandir, donc deux appareils ne se contredisent pas (D-070). */
const seenOf = (n: { payload: unknown }): string[] => (n.payload as { seen?: string[] } | null)?.seen ?? [];
const NEWS = ['OUTFIT_MUTATED', 'PIECE_SURVIVAL'] as const;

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

  /**
   * Une pièce poursuit sa vie loin de la personne qui l'a introduite. Une seule ligne par pièce, qui suit le dernier
   * porteur tant qu'elle n'est pas lue. Rien entre comptes bloqués. `outfitId` reste nul en base : la ligne survit
   * à la suppression d'une des tenues (`retractPiece`).
   */
  async pieceCarried(p: { recipientId: string; actorId: string; originItemId: string; outfitId: string; generation: number; survival: number; at: Date }) {
    const groupKey = pieceKey(p.originItemId);
    const where = { recipientId: p.recipientId, groupKey, readAt: null };
    await this.guarded({ recipientId: p.recipientId, actorId: p.actorId, type: 'PIECE_SURVIVAL', groupKey }, async (tx) => {
      const { recipientId: r, actorId: a } = p;
      if (await tx.block.count({ where: { OR: [{ blockerId: r, blockedId: a }, { blockerId: a, blockedId: r }] } })) return;
      if (!await tx.outfit.count({ where: { id: p.outfitId, status: 'PUBLISHED' } })) return; // supprimée entre-temps
      const further = await tx.outfitItem.count({ where: { originItemId: p.originItemId, outfitId: { not: p.outfitId }, survivalGenerations: { gte: p.survival } } });
      const open = await tx.notification.findFirst({ where, orderBy: { createdAt: 'desc' } });
      const steps = [...(open ? stepsOf(open) : []), { outfitId: p.outfitId, actorId: a, generation: p.generation, record: !further, at: p.at.toISOString() }]
        .sort((x, y) => x.at.localeCompare(y.at));
      const seen = open ? seenOf(open) : [];
      // Trop d'étapes : les plus anciennes déjà vues partent d'abord, pour ne pas perdre une branche inédite.
      while (steps.length > MAX_STEPS) steps.splice(Math.max(0, steps.findIndex((s) => seen.includes(s.outfitId))), 1);
      const data = this.pieceRow(p.originItemId, steps, seen);
      if (open) await tx.notification.update({ where: { id: open.id }, data: { ...data, createdAt: new Date() } });
      else await tx.notification.create({ data: { ...data, recipientId: r, type: 'PIECE_SURVIVAL', groupKey } });
    });
  }

  private pieceRow(originItemId: string, steps: Step[], seen: string[]) {
    const actorIds = [...new Set(steps.map((s) => s.actorId))];
    return { actorId: steps[steps.length - 1].actorId, groupCount: actorIds.length, payload: { originItemId, steps, actorIds, ...(seen.length ? { seen: seen.filter((id) => steps.some((s) => s.outfitId === id)) } : {}) } as unknown as Prisma.InputJsonObject };
  }

  /** Même règle que `lockMutations`. */
  lockPiece(tx: Prisma.TransactionClient, recipientId: string, originItemId: string) {
    return this.lock(tx, recipientId, pieceKey(originItemId));
  }

  /** Tenue supprimée : elle sort des alertes de la pièce qu'elle portait. */
  async retractPiece(tx: Prisma.TransactionClient, recipientId: string, originItemId: string, outfitId: string) {
    for (const n of await tx.notification.findMany({ where: { recipientId, groupKey: pieceKey(originItemId) } })) {
      const rest = stepsOf(n).filter((s) => s.outfitId !== outfitId);
      if (!rest.length) await tx.notification.delete({ where: { id: n.id } });
      else await tx.notification.update({ where: { id: n.id }, data: this.pieceRow(originItemId, rest, seenOf(n)) });
    }
  }

  /** Alertes de pièces : dernier porteur non bloqué, nommé seulement si le lecteur peut ouvrir sa tenue. */
  private async pieceNews(userId: string, notes: { id: string; type: string; payload: unknown }[], blocked: string[]) {
    const last = new Map(notes.filter((n) => n.type === 'PIECE_SURVIVAL').flatMap((n) => {
      const step = stepsOf(n).filter((s) => !blocked.includes(s.actorId)).pop();
      return step ? [[n.id, { step, originItemId: (n.payload as { originItemId: string }).originItemId }] as const] : [];
    }));
    if (!last.size) return new Map();
    const [viewer, outfits, items] = await Promise.all([
      this.access.viewer(userId),
      this.db.outfit.findMany({ where: { id: { in: [...last.values()].map((x) => x.step.outfitId) } }, select: { id: true, status: true, visibility: true, deletedAt: true, authorId: true, author: authorInclude } }),
      this.db.outfitItem.findMany({ where: { id: { in: [...last.values()].map((x) => x.originItemId) } }, select: { id: true, garment: { include: garmentInclude } } }),
    ]);
    return new Map([...last].map(([id, { step, originItemId }]) => {
      const o = outfits.find((x) => x.id === step.outfitId);
      const item = items.find((x) => x.id === originItemId);
      const garment = item ? this.present.garment(item.garment) : null; // le destinataire l'a introduite : il la connaît
      return [id, {
        actor: o && this.access.canSee(viewer, o) ? this.present.author(o) : null, outfitId: step.outfitId, thumbnail: garment?.image ?? null,
        data: { originItemId, generation: step.generation, record: step.record, garmentName: garment?.name ?? null, lineageOutfitId: step.outfitId },
        deepLink: `mutation://pieces/${originItemId}?through=${step.outfitId}`,
      }];
    }));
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
    const payload = { ...n.data, ...(open && seenOf(open).length ? { seen: seenOf(open) } : {}), ...(n.groupKey ? { actorIds: [...actorIds, n.actorId].slice(-MAX_GROUP_ACTORS) } : {}) } as object;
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

  /** Compte effacé : il sort des alertes des autres (abonnement, j'aime, réactions groupées). */
  async forget(tx: Prisma.TransactionClient, userId: string) {
    const mine = await tx.notification.findMany({ where: { OR: [{ actorId: userId }, { payload: { path: ['actorIds'], array_contains: [userId] } }] } });
    for (const n of mine) {
      const rest = actorsOf(n).filter((a) => a !== userId);
      if (!rest.length) await tx.notification.delete({ where: { id: n.id } });
      else await tx.notification.update({ where: { id: n.id }, data: { groupCount: Math.max(1, n.groupCount - 1), actorId: rest[rest.length - 1], payload: { ...(n.payload as object), actorIds: rest } } });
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
    const news = await this.pieceNews(userId, shown.map((x) => x.n), blocked);
    return {
      data: shown.map(({ n, actorId, count }) => {
        const piece = news.get(n.id);
        if (piece) {
          const { actor, ...rest } = piece;
          return { id: n.id, type: 'piece_survival', createdAt: n.createdAt.toISOString(), read: !!n.readAt, groupCount: count, actors: actor ? [actor] : [], ...rest };
        }
        const { actorIds: _internal, seen: _seen, ...data } = (n.payload ?? {}) as Record<string, unknown>;
        const lineageOf = (data.lineageOutfitId as string | undefined) ?? n.outfitId;
        const actor = actorId ? users.get(actorId) : undefined;
        return {
          id: n.id, type: n.type.toLowerCase(), createdAt: n.createdAt.toISOString(), read: !!n.readAt, groupCount: count,
          // Réactions : l'app promet une synthèse anonyme, le nom ne sort donc jamais d'ici (D-035, B-099).
          actors: actor?.profile && n.type !== 'CRITIQUE_RECEIVED' ? [this.present.user(actor, actor.profile)] : [],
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

  async markRead(userId: string, ids?: unknown, upTo?: unknown) {
    const list = Array.isArray(ids) ? ids.filter((i): i is string => typeof i === 'string' && UUID_RE.test(i)).slice(0, 200) : undefined;
    // Une alerte complétée après `upTo` a une date plus récente : elle reste non lue.
    const until = typeof upTo === 'string' ? new Date(upTo) : undefined;
    if (upTo !== undefined && (!until || Number.isNaN(until.getTime()))) throw badRequest([{ field: 'upTo', code: 'TYPE' }]);
    await this.db.notification.updateMany({ where: { recipientId: userId, readAt: null, ...(list ? { id: { in: list } } : {}), ...(until ? { createdAt: { lte: until } } : {}) }, data: { readAt: new Date() } });
  }

  /** Tenues inédites de chaque alerte non lue de mutation ou de pièce (D-070). */
  async unseen(userId: string, db: Prisma.TransactionClient = this.db, id?: string) {
    const notes = await db.notification.findMany({
      where: { recipientId: userId, readAt: null, type: { in: [...NEWS] }, ...(id ? { id } : {}) }, orderBy: [{ createdAt: 'desc' }, { id: 'desc' }], take: 200,
      select: { id: true, type: true, outfitId: true, groupKey: true, payload: true, actorId: true },
    });
    const groups = notes.filter((n) => n.type === 'OUTFIT_MUTATED' && n.groupKey && n.outfitId);
    // Une personne ne mute une tenue qu'une fois : parent et auteur désignent la mutation.
    const kids = groups.length ? await db.outfit.findMany({ where: { OR: groups.map((g) => ({ parentId: g.outfitId, authorId: { in: actorsOf(g) } })) }, select: { id: true, parentId: true, authorId: true } }) : [];
    return notes.map((n) => {
      const all = n.type === 'PIECE_SURVIVAL' ? stepsOf(n).map((s) => s.outfitId)
        : n.groupKey ? kids.filter((k) => k.parentId === n.outfitId && actorsOf(n).includes(k.authorId!)).map((k) => k.id) : n.outfitId ? [n.outfitId] : [];
      const seen = seenOf(n);
      return { id: n.id, groupKey: n.groupKey, outfitIds: all.filter((x) => !seen.includes(x)) };
    });
  }

  /** Point de lecture par tenue vue. L'alerte devient lue quand plus rien de ce que la personne peut ouvrir ne reste à voir. */
  async markSeen(userId: string, outfitIds: string[]) {
    const v = await this.access.viewer(userId);
    for (const a of await this.unseen(userId)) {
      if (!a.outfitIds.some((id) => outfitIds.includes(id))) continue;
      await this.db.$transaction(async (tx) => {
        if (a.groupKey) await this.lock(tx, userId, a.groupKey);
        const [now] = await this.unseen(userId, tx, a.id); // relue sous le verrou : une étape a pu s'ajouter
        if (!now) return;
        const left = now.outfitIds.filter((id) => !outfitIds.includes(id));
        if (!left.length || !await tx.outfit.count({ where: { AND: [{ id: { in: left } }, this.access.whereFor(v)] } })) {
          await tx.notification.update({ where: { id: a.id }, data: { readAt: new Date() } });
          return;
        }
        const n = await tx.notification.findUniqueOrThrow({ where: { id: a.id }, select: { payload: true } });
        const seen = [...new Set([...seenOf(n), ...now.outfitIds.filter((id) => outfitIds.includes(id))])];
        await tx.notification.update({ where: { id: a.id }, data: { payload: { ...(n.payload as object), seen } } });
      }, TX);
    }
  }
}

@Controller('notifications')
export class NotificationsController {
  constructor(private readonly n: NotificationsService) {}
  @Get() list(@CurrentUser() u: AuthUser, @Query('cursor') c?: string, @Query('limit') l?: string) { return this.n.list(u.id, c, l); }
  @Get('unread-count') unread(@CurrentUser() u: AuthUser) { return this.n.unreadCount(u.id); }
  @Post('read') @HttpCode(204) read(@CurrentUser() u: AuthUser, @Body() b: any) { return this.n.markRead(u.id, b?.ids, b?.upTo); }
}
