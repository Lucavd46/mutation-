import { Body, Controller, Delete, Get, HttpCode, Injectable, Param, Patch, Post, Put, Query } from '@nestjs/common';
import { CritiqueTag, ReportReason, ReportTargetType } from '../generated/prisma/client';
import { PrismaService } from '../prisma.service';
import { Present } from '../common/present';
import { fromDbError, Problem } from '../common/problem';
import { HANDLE_RE, UUID_RE, V } from '../common/validate';
import { AuthUser, CurrentUser, Public } from '../auth/auth.guard';
import { OutfitsService } from '../outfits/outfits.service';
import { Access, notFoundUser } from './access';
import { NotificationsService } from './notifications';

const CRITIQUE_TAGS = Object.values(CritiqueTag) as string[];
const REASONS = Object.values(ReportReason) as string[];
const TARGETS = ['outfit', 'user', 'garment', 'collection'];
const MAX_COLLECTIONS = 100;

@Injectable()
export class SocialService {
  constructor(
    private readonly db: PrismaService, private readonly present: Present, private readonly access: Access,
    private readonly notes: NotificationsService, private readonly outfits: OutfitsService,
  ) {}

  // ---------------------------------------------------------------- likes / saves
  async like(userId: string, outfitId: string, on: boolean) {
    const o = await this.access.visibleOutfit(outfitId, userId);
    if (!on) { await this.db.like.deleteMany({ where: { userId, outfitId } }); return; }
    // createMany + skipDuplicates : idempotent, aucun doublon même en double-tap concurrent.
    const r = await this.db.like.createMany({ data: [{ userId, outfitId }], skipDuplicates: true });
    if (r.count) await this.notes.notify({ recipientId: o.authorId, actorId: userId, type: 'LIKES_GROUPED', outfitId, groupKey: `likes:${outfitId}`, data: { lineageOutfitId: outfitId } });
  }

  async save(userId: string, outfitId: string, on: boolean) {
    await this.access.visibleOutfit(outfitId, userId);
    if (!on) { await this.db.save.deleteMany({ where: { userId, outfitId } }); return; }
    await this.db.save.createMany({ data: [{ userId, outfitId }], skipDuplicates: true });
  }

  async saves(userId: string, cursor?: string, limit?: string) {
    // Signets privés : seul l'utilisateur les voit ; tri par date de publication de la tenue.
    return this.outfits.pageOf({ saves: { some: { userId } } }, cursor, limit, userId);
  }

  // ---------------------------------------------------------------- critiques (réactions prédéfinies)
  async critique(userId: string, outfitId: string, body: any) {
    const o = await this.access.visibleOutfit(outfitId, userId);
    if (o.authorId === userId) throw new Problem(403, 'CRITIQUE_OWN_OUTFIT', 'Tu ne peux pas réagir à ta propre tenue');
    const tags: string[] = Array.isArray(body?.tags) ? [...new Set(body.tags.map((t: unknown) => String(t).toUpperCase().replace(/-/g, '_')))] as string[] : [];
    if (tags.length < 1 || tags.length > 3 || tags.some((t) => !CRITIQUE_TAGS.includes(t))) {
      throw new Problem(400, 'VALIDATION_FAILED', 'Requête invalide', undefined, [{ field: 'tags', code: 'CRITIQUE_TAGS_1_3' }]);
    }
    const existing = await this.db.critique.findUnique({ where: { outfitId_authorId: { outfitId, authorId: userId } } });
    await this.db.critique.upsert({
      where: { outfitId_authorId: { outfitId, authorId: userId } },
      create: { outfitId, authorId: userId, tags: tags as CritiqueTag[] },
      update: { tags: tags as CritiqueTag[] },
    });
    if (!existing) await this.notes.notify({ recipientId: o.authorId, actorId: userId, type: 'CRITIQUE_RECEIVED', outfitId, groupKey: `critiques:${outfitId}`, data: { lineageOutfitId: outfitId } });
    return this.critiqueSummary(outfitId, userId);
  }

  async critiqueSummary(outfitId: string, viewerId?: string) {
    await this.access.visibleOutfit(outfitId, viewerId);
    const rows = await this.db.critique.findMany({ where: { outfitId }, select: { tags: true, authorId: true } });
    const counts = new Map<string, number>();
    rows.forEach((r) => r.tags.forEach((t) => counts.set(t, (counts.get(t) ?? 0) + 1)));
    const slug = (t: string) => t.toLowerCase().replace(/_/g, '-');
    // Synthèse anonyme : jamais la liste des auteurs.
    return {
      total: rows.length,
      tags: [...counts.entries()].sort((a, b) => b[1] - a[1]).map(([t, count]) => ({ slug: slug(t), count })),
      mine: viewerId ? (rows.find((r) => r.authorId === viewerId)?.tags ?? []).map(slug) : [],
    };
  }

  // ---------------------------------------------------------------- follows
  async follow(userId: string, targetId: string) {
    if (targetId === userId) throw new Problem(422, 'FOLLOW_SELF', 'Tu ne peux pas t\'abonner à toi-même');
    const t = await this.access.activeUser(targetId, userId);
    const status = t.profile.isPrivate ? 'PENDING' : 'ACCEPTED';
    const r = await this.db.follow.createMany({ data: [{ followerId: userId, followeeId: targetId, status }], skipDuplicates: true });
    if (r.count) {
      await this.notes.notify({ recipientId: targetId, actorId: userId, type: status === 'PENDING' ? 'FOLLOW_REQUEST' : 'NEW_FOLLOWER' });
      return { status: status.toLowerCase() };
    }
    const f = await this.db.follow.findUnique({ where: { followerId_followeeId: { followerId: userId, followeeId: targetId } } });
    return { status: (f?.status ?? status).toLowerCase() };
  }

  async unfollow(userId: string, targetId: string) {
    if (!UUID_RE.test(targetId)) throw notFoundUser();
    await this.db.follow.deleteMany({ where: { followerId: userId, followeeId: targetId } });
  }

  async followRequests(userId: string) {
    const rows = await this.db.follow.findMany({
      where: { followeeId: userId, status: 'PENDING' }, orderBy: { createdAt: 'desc' }, take: 100,
      include: { follower: { select: { id: true, role: true, profile: true } } },
    });
    return { data: rows.filter((r) => r.follower.profile).map((r) => ({ user: this.present.user(r.follower, r.follower.profile!), createdAt: r.createdAt.toISOString() })) };
  }

  async answerRequest(userId: string, followerId: string, accept: boolean) {
    if (!UUID_RE.test(followerId)) throw notFoundUser();
    const where = { followerId_followeeId: { followerId, followeeId: userId } };
    const f = await this.db.follow.findUnique({ where });
    if (!f || f.status !== 'PENDING') throw new Problem(404, 'FOLLOW_REQUEST_NOT_FOUND', 'Demande introuvable');
    if (accept) {
      await this.db.follow.update({ where, data: { status: 'ACCEPTED' } });
      await this.notes.notify({ recipientId: followerId, actorId: userId, type: 'NEW_FOLLOWER', data: { accepted: true } });
    } else await this.db.follow.delete({ where });
  }

  async followList(viewerId: string | undefined, userId: string, dir: 'followers' | 'following', cursor?: string, limitRaw?: string) {
    const u = await this.access.activeUser(userId, viewerId);
    if (!(await this.access.canSeeProfileContent(viewerId, userId, u.profile.isPrivate))) throw new Problem(403, 'PROFILE_PRIVATE', 'Ce compte est privé');
    const limit = Math.min(Math.max(Number(limitRaw) || 30, 1), 100);
    const skip = Math.max(Number(cursor) || 0, 0);
    const blocked = await this.access.blockedIds(viewerId);
    const where = dir === 'followers'
      ? { followeeId: userId, status: 'ACCEPTED' as const, follower: { status: 'ACTIVE' as const }, ...(blocked.length ? { followerId: { notIn: blocked } } : {}) }
      : { followerId: userId, status: 'ACCEPTED' as const, followee: { status: 'ACTIVE' as const }, ...(blocked.length ? { followeeId: { notIn: blocked } } : {}) };
    const rows = await this.db.follow.findMany({
      where, orderBy: [{ createdAt: 'desc' }, { followerId: 'asc' }, { followeeId: 'asc' }], skip, take: limit + 1,
      include: { follower: { select: { id: true, role: true, profile: true } }, followee: { select: { id: true, role: true, profile: true } } },
    });
    const page = rows.slice(0, limit);
    return {
      data: page.map((r) => (dir === 'followers' ? r.follower : r.followee)).filter((x) => x.profile).map((x) => this.present.user(x, x.profile!)),
      page: { nextCursor: rows.length > limit ? String(skip + limit) : null, hasMore: rows.length > limit },
    };
  }

  // ---------------------------------------------------------------- blocks / reports
  async block(userId: string, targetId: string, on: boolean) {
    if (!UUID_RE.test(targetId)) throw notFoundUser();
    if (targetId === userId) throw new Problem(422, 'BLOCK_SELF', 'Action impossible sur ton propre compte');
    if (!on) { await this.db.block.deleteMany({ where: { blockerId: userId, blockedId: targetId } }); return; }
    if (!(await this.db.user.count({ where: { id: targetId } }))) throw notFoundUser();
    // Le trigger blocks_after_insert supprime les abonnements dans les deux sens.
    await this.db.block.createMany({ data: [{ blockerId: userId, blockedId: targetId }], skipDuplicates: true });
  }

  async blocks(userId: string) {
    const rows = await this.db.block.findMany({ where: { blockerId: userId }, include: { blocked: { select: { id: true, role: true, profile: true } } }, orderBy: { createdAt: 'desc' } });
    return { data: rows.filter((r) => r.blocked.profile).map((r) => this.present.user(r.blocked, r.blocked.profile!)) };
  }

  async report(userId: string, body: any) {
    const v = new V(body);
    const targetType = v.str('targetType', { max: 20 })?.toLowerCase();
    const targetId = v.str('targetId', { pattern: UUID_RE });
    const reason = v.str('reason', { max: 30 })?.toUpperCase().replace(/-/g, '_');
    const details = v.str('details', { optional: true, max: 500 });
    if (targetType && !TARGETS.includes(targetType)) v.add('targetType', 'ENUM');
    if (reason && !REASONS.includes(reason)) v.add('reason', 'ENUM');
    v.done();
    const type = targetType!.toUpperCase() as ReportTargetType;
    // Instantané de la cible (preuve DSA) — jamais de données privées (e-mail, naissance).
    const snapshot = type === 'OUTFIT' ? await this.db.outfit.findUnique({ where: { id: targetId }, select: { id: true, authorId: true, caption: true, status: true } })
      : type === 'USER' ? await this.db.profile.findUnique({ where: { userId: targetId }, select: { userId: true, handle: true, displayName: true, bio: true } })
      : type === 'GARMENT' ? await this.db.garment.findUnique({ where: { id: targetId }, select: { id: true, name: true, source: true, ownerId: true } })
      : await this.db.collection.findUnique({ where: { id: targetId }, select: { id: true, title: true, ownerId: true } });
    if (!snapshot) throw new Problem(404, 'REPORT_TARGET_NOT_FOUND', 'Contenu introuvable');
    // Un seul signalement ouvert par cible et par personne (pas de doublon).
    const dup = await this.db.report.findFirst({ where: { reporterId: userId, targetType: type, targetId, status: 'OPEN' }, select: { id: true } });
    if (dup) return { reportId: dup.id, duplicate: true };
    const r = await this.db.report.create({ data: { reporterId: userId, targetType: type, targetId: targetId!, reason: reason as ReportReason, details: details ?? null, snapshot: snapshot as object } });
    return { reportId: r.id, duplicate: false };
  }

  // ---------------------------------------------------------------- profiles
  private async publicProfile(viewerId: string | undefined, id: string) {
    const u = await this.access.activeUser(id, viewerId);
    const p = u.profile;
    const [rootsStarted, follow, outfits] = await Promise.all([
      this.db.outfit.count({ where: { authorId: id, parentId: null, status: 'PUBLISHED', deletedAt: null } }),
      viewerId && viewerId !== id ? this.db.follow.findUnique({ where: { followerId_followeeId: { followerId: viewerId, followeeId: id } } }) : null,
      this.db.outfit.count({ where: { authorId: id, status: 'PUBLISHED', deletedAt: null } }),
    ]);
    const canSee = await this.access.canSeeProfileContent(viewerId, id, p.isPrivate);
    return {
      user: this.present.user(u, p),
      profile: { bio: canSee ? p.bio : null, pinnedTitle: p.pinnedTitle, styleDna: canSee ? await this.styleDna(id) : [] },
      stats: { followers: p.followersCount, following: p.followingCount, outfits, rootsStarted, influence: p.influencePublic ? p.influenceScore : null },
      isPrivate: p.isPrivate,
      viewer: { isSelf: viewerId === id, follow: follow ? follow.status.toLowerCase() : 'none', canSeeContent: canSee },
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

  byId(viewerId: string | undefined, id: string) { return this.publicProfile(viewerId, id); }

  async byHandle(viewerId: string | undefined, handle: string) {
    const h = handle.toLowerCase().replace(/^@/, '');
    if (!HANDLE_RE.test(h)) throw notFoundUser();
    const p = await this.db.profile.findUnique({ where: { handle: h }, select: { userId: true } });
    if (!p) throw notFoundUser();
    return this.publicProfile(viewerId, p.userId);
  }

  async userOutfits(viewerId: string | undefined, id: string, cursor?: string, limit?: string) {
    const u = await this.access.activeUser(id, viewerId);
    if (!(await this.access.canSeeProfileContent(viewerId, id, u.profile.isPrivate))) throw new Problem(403, 'PROFILE_PRIVATE', 'Ce compte est privé');
    return this.outfits.pageOf({ authorId: id }, cursor, limit, viewerId);
  }

  async updateProfile(userId: string, body: any) {
    const v = new V(body);
    const displayName = v.str('displayName', { optional: true, min: 1, max: 40 });
    const bio = v.str('bio', { optional: true, max: 160 });
    const isPrivate = body?.isPrivate;
    if (isPrivate !== undefined && typeof isPrivate !== 'boolean') v.add('isPrivate', 'TYPE');
    v.done();
    await this.db.$transaction(async (tx) => {
      await tx.profile.update({ where: { userId }, data: { ...(displayName !== undefined ? { displayName } : {}), ...(bio !== undefined ? { bio } : {}), ...(isPrivate !== undefined ? { isPrivate } : {}) } });
      // Compte privé : tenues réservées aux abonnés acceptés (et inversement au retour en public).
      if (isPrivate !== undefined) await tx.outfit.updateMany({ where: { authorId: userId, status: 'PUBLISHED' }, data: { visibility: isPrivate ? 'FOLLOWERS' : 'PUBLIC' } });
      // Repasser en public accepte les demandes en attente.
      if (isPrivate === false) await tx.follow.updateMany({ where: { followeeId: userId, status: 'PENDING' }, data: { status: 'ACCEPTED' } });
    });
    return this.publicProfile(userId, userId);
  }

  // ---------------------------------------------------------------- collections (D-033, extension additive du contrat)
  private presentCollection(c: any) {
    return { id: c.id, title: c.title, description: c.description, visibility: c.visibility.toLowerCase(), itemsCount: c.itemsCount, updatedAt: c.updatedAt.toISOString() };
  }

  async collections(userId: string) {
    const rows = await this.db.collection.findMany({ where: { ownerId: userId }, orderBy: { updatedAt: 'desc' } });
    return { data: rows.map((c) => this.presentCollection(c)) };
  }

  private parseCollection(body: any, partial: boolean) {
    const v = new V(body);
    const title = v.str('title', { optional: partial, min: 1, max: 60 })?.trim();
    const description = v.str('description', { optional: true, max: 200 });
    const vis = body?.visibility;
    if (vis !== undefined && vis !== 'private' && vis !== 'public') v.add('visibility', 'ENUM');
    if (title !== undefined && !title) v.add('title', 'TOO_SHORT');
    v.done();
    return { title, description, visibility: vis === undefined ? undefined : (vis.toUpperCase() as 'PRIVATE' | 'PUBLIC') };
  }

  async createCollection(userId: string, body: any) {
    const c = this.parseCollection(body, false);
    if ((await this.db.collection.count({ where: { ownerId: userId } })) >= MAX_COLLECTIONS) throw new Problem(422, 'COLLECTION_LIMIT', `${MAX_COLLECTIONS} collections au maximum`);
    if (await this.db.collection.findFirst({ where: { ownerId: userId, title: { equals: c.title!, mode: 'insensitive' } } })) throw new Problem(409, 'COLLECTION_TITLE_TAKEN', 'Tu as déjà une collection avec ce nom');
    // Privée par défaut.
    return this.presentCollection(await this.db.collection.create({ data: { ownerId: userId, title: c.title!, description: c.description ?? null, visibility: c.visibility ?? 'PRIVATE' } }));
  }

  private async ownCollection(userId: string, id: string) {
    if (!UUID_RE.test(id)) throw new Problem(404, 'COLLECTION_NOT_FOUND', 'Collection introuvable');
    const c = await this.db.collection.findUnique({ where: { id } });
    if (!c || c.ownerId !== userId) throw new Problem(404, 'COLLECTION_NOT_FOUND', 'Collection introuvable');
    return c;
  }

  async updateCollection(userId: string, id: string, body: any) {
    await this.ownCollection(userId, id);
    const c = this.parseCollection(body, true);
    if (c.title && await this.db.collection.findFirst({ where: { ownerId: userId, id: { not: id }, title: { equals: c.title, mode: 'insensitive' } } })) throw new Problem(409, 'COLLECTION_TITLE_TAKEN', 'Tu as déjà une collection avec ce nom');
    return this.presentCollection(await this.db.collection.update({ where: { id }, data: { ...(c.title ? { title: c.title } : {}), ...(c.description !== undefined ? { description: c.description } : {}), ...(c.visibility ? { visibility: c.visibility } : {}) } }));
  }

  async deleteCollection(userId: string, id: string) {
    await this.ownCollection(userId, id);
    await this.db.collection.delete({ where: { id } });
  }

  async collectionItem(userId: string, id: string, outfitId: string, on: boolean) {
    await this.ownCollection(userId, id);
    if (!on) { await this.db.collectionItem.deleteMany({ where: { collectionId: id, outfitId } }); return; }
    await this.access.visibleOutfit(outfitId, userId);
    try {
      await this.db.collectionItem.createMany({ data: [{ collectionId: id, outfitId }], skipDuplicates: true });
      await this.db.collection.update({ where: { id }, data: { updatedAt: new Date() } });
    } catch (e) { throw fromDbError(e) ?? e; }
  }

  async collection(viewerId: string | undefined, id: string, cursor?: string, limit?: string) {
    if (!UUID_RE.test(id)) throw new Problem(404, 'COLLECTION_NOT_FOUND', 'Collection introuvable');
    const c = await this.db.collection.findUnique({ where: { id } });
    if (!c || (c.ownerId !== viewerId && (c.visibility !== 'PUBLIC' || (await this.access.isBlocked(viewerId, c.ownerId))))) throw new Problem(404, 'COLLECTION_NOT_FOUND', 'Collection introuvable');
    return { collection: this.presentCollection(c), outfits: await this.outfits.pageOf({ collectionItems: { some: { collectionId: id } } }, cursor, limit, viewerId) };
  }
}

@Controller()
export class SocialController {
  constructor(private readonly s: SocialService) {}

  @Put('outfits/:id/like') @HttpCode(204) like(@CurrentUser() u: AuthUser, @Param('id') id: string) { return this.s.like(u.id, id, true); }
  @Delete('outfits/:id/like') @HttpCode(204) unlike(@CurrentUser() u: AuthUser, @Param('id') id: string) { return this.s.like(u.id, id, false); }
  @Put('outfits/:id/save') @HttpCode(204) save(@CurrentUser() u: AuthUser, @Param('id') id: string) { return this.s.save(u.id, id, true); }
  @Delete('outfits/:id/save') @HttpCode(204) unsave(@CurrentUser() u: AuthUser, @Param('id') id: string) { return this.s.save(u.id, id, false); }
  @Get('me/saves') saves(@CurrentUser() u: AuthUser, @Query('cursor') c?: string, @Query('limit') l?: string) { return this.s.saves(u.id, c, l); }

  @Put('outfits/:id/critiques') critique(@CurrentUser() u: AuthUser, @Param('id') id: string, @Body() b: any) { return this.s.critique(u.id, id, b); }
  @Public() @Get('outfits/:id/critiques') critiques(@Param('id') id: string, @CurrentUser() u?: AuthUser) { return this.s.critiqueSummary(id, u?.id); }

  @Put('users/:id/follow') follow(@CurrentUser() u: AuthUser, @Param('id') id: string) { return this.s.follow(u.id, id); }
  @Delete('users/:id/follow') @HttpCode(204) unfollow(@CurrentUser() u: AuthUser, @Param('id') id: string) { return this.s.unfollow(u.id, id); }
  @Public() @Get('users/:id/followers') followers(@Param('id') id: string, @Query('cursor') c?: string, @Query('limit') l?: string, @CurrentUser() u?: AuthUser) { return this.s.followList(u?.id, id, 'followers', c, l); }
  @Public() @Get('users/:id/following') following(@Param('id') id: string, @Query('cursor') c?: string, @Query('limit') l?: string, @CurrentUser() u?: AuthUser) { return this.s.followList(u?.id, id, 'following', c, l); }
  @Get('me/follow-requests') requests(@CurrentUser() u: AuthUser) { return this.s.followRequests(u.id); }
  @Post('me/follow-requests/:id/accept') @HttpCode(204) accept(@CurrentUser() u: AuthUser, @Param('id') id: string) { return this.s.answerRequest(u.id, id, true); }
  @Post('me/follow-requests/:id/decline') @HttpCode(204) decline(@CurrentUser() u: AuthUser, @Param('id') id: string) { return this.s.answerRequest(u.id, id, false); }

  @Put('users/:id/block') @HttpCode(204) block(@CurrentUser() u: AuthUser, @Param('id') id: string) { return this.s.block(u.id, id, true); }
  @Delete('users/:id/block') @HttpCode(204) unblock(@CurrentUser() u: AuthUser, @Param('id') id: string) { return this.s.block(u.id, id, false); }
  @Get('me/blocks') blocks(@CurrentUser() u: AuthUser) { return this.s.blocks(u.id); }
  @Post('reports') @HttpCode(202) report(@CurrentUser() u: AuthUser, @Body() b: any) { return this.s.report(u.id, b); }

  @Public() @Get('users/:id') user(@Param('id') id: string, @CurrentUser() u?: AuthUser) { return this.s.byId(u?.id, id); }
  @Public() @Get('handles/:handle') handle(@Param('handle') h: string, @CurrentUser() u?: AuthUser) { return this.s.byHandle(u?.id, h); }
  @Public() @Get('users/:id/outfits') outfits(@Param('id') id: string, @Query('cursor') c?: string, @Query('limit') l?: string, @CurrentUser() u?: AuthUser) { return this.s.userOutfits(u?.id, id, c, l); }
  @Patch('me/profile') profile(@CurrentUser() u: AuthUser, @Body() b: any) { return this.s.updateProfile(u.id, b); }

  @Get('me/collections') collections(@CurrentUser() u: AuthUser) { return this.s.collections(u.id); }
  @Post('me/collections') @HttpCode(201) createCollection(@CurrentUser() u: AuthUser, @Body() b: any) { return this.s.createCollection(u.id, b); }
  @Patch('me/collections/:id') updateCollection(@CurrentUser() u: AuthUser, @Param('id') id: string, @Body() b: any) { return this.s.updateCollection(u.id, id, b); }
  @Delete('me/collections/:id') @HttpCode(204) deleteCollection(@CurrentUser() u: AuthUser, @Param('id') id: string) { return this.s.deleteCollection(u.id, id); }
  @Put('me/collections/:id/outfits/:outfitId') @HttpCode(204) addToCollection(@CurrentUser() u: AuthUser, @Param('id') id: string, @Param('outfitId') o: string) { return this.s.collectionItem(u.id, id, o, true); }
  @Delete('me/collections/:id/outfits/:outfitId') @HttpCode(204) removeFromCollection(@CurrentUser() u: AuthUser, @Param('id') id: string, @Param('outfitId') o: string) { return this.s.collectionItem(u.id, id, o, false); }
  @Public() @Get('collections/:id') collection(@Param('id') id: string, @Query('cursor') c?: string, @Query('limit') l?: string, @CurrentUser() u?: AuthUser) { return this.s.collection(u?.id, id, c, l); }
}
