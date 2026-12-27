import { Injectable } from '@nestjs/common';
import { Prisma } from '../generated/prisma/client';
import { PrismaService } from '../prisma.service';
import { Problem } from '../common/problem';
import { UUID_RE } from '../common/validate';

export const notFoundOutfit = () => new Problem(404, 'OUTFIT_NOT_FOUND', 'Tenue introuvable');
export const notFoundUser = () => new Problem(404, 'USER_NOT_FOUND', 'Utilisateur introuvable');

export interface Viewer { id?: string; blocked: Set<string>; followees: Set<string> }

/** Règles de visibilité partagées : blocages (bilatéraux), comptes privés, tenues réservées aux abonnés. */
@Injectable()
export class Access {
  constructor(private readonly db: PrismaService) {}

  /** Utilisateurs invisibles pour `viewerId` : ceux qu'il bloque et ceux qui le bloquent. */
  async blockedIds(viewerId?: string): Promise<string[]> {
    if (!viewerId) return [];
    const rows = await this.db.block.findMany({
      // Un compte officiel bloqué avant la 0.8.0 ne doit plus masquer le Drop (B-074).
      where: { OR: [{ blockerId: viewerId }, { blockedId: viewerId }], blocked: { role: { not: 'OFFICIAL' } } },
      select: { blockerId: true, blockedId: true },
    });
    return [...new Set(rows.map((r) => (r.blockerId === viewerId ? r.blockedId : r.blockerId)))];
  }

  async isBlocked(a: string | undefined, b: string): Promise<boolean> {
    if (!a || a === b) return false;
    return (await this.db.block.count({ where: { OR: [{ blockerId: a, blockedId: b }, { blockerId: b, blockedId: a }] } })) > 0;
  }

  /** Auteurs dont `viewerId` est abonné accepté (accès aux tenues FOLLOWERS). */
  async followeeIds(viewerId?: string): Promise<string[]> {
    if (!viewerId) return [];
    const rows = await this.db.follow.findMany({ where: { followerId: viewerId, status: 'ACCEPTED' }, select: { followeeId: true } });
    return rows.map((r) => r.followeeId);
  }

  async canSeeProfileContent(viewerId: string | undefined, userId: string, isPrivate: boolean) {
    if (!isPrivate || viewerId === userId) return true;
    if (!viewerId) return false;
    return (await this.db.follow.count({ where: { followerId: viewerId, followeeId: userId, status: 'ACCEPTED' } })) > 0;
  }

  /** Ce que `viewerId` a le droit de voir, chargé une fois par requête. */
  async viewer(viewerId?: string): Promise<Viewer> {
    const [blocked, followees] = await Promise.all([this.blockedIds(viewerId), this.followeeIds(viewerId)]);
    return { id: viewerId, blocked: new Set(blocked), followees: new Set(followees) };
  }

  /** Filtre Prisma des tenues visibles : publiées, non supprimées, auteur actif et non bloqué.
   *  Même règle que `canSee` et `sqlFor` : modifier les trois ensemble. */
  whereFor(v: Viewer): Prisma.OutfitWhereInput {
    return {
      status: 'PUBLISHED', deletedAt: null, author: { status: 'ACTIVE' },
      ...(v.blocked.size ? { NOT: { authorId: { in: [...v.blocked] } } } : {}),
      OR: [
        { visibility: 'PUBLIC' },
        ...(v.id ? [{ authorId: v.id }] : []),
        ...(v.followees.size ? [{ visibility: 'FOLLOWERS' as const, authorId: { in: [...v.followees] } }] : []),
      ],
    };
  }

  /** `whereFor` appliqué à une tenue déjà chargée (nœud d'arbre, parent d'une mutation). */
  canSee(v: Viewer, o: { status: string; deletedAt: Date | null; visibility: string; authorId: string | null; author: { status: string } | null }): boolean {
    if (o.status !== 'PUBLISHED' || o.deletedAt || !o.authorId || o.author?.status !== 'ACTIVE' || v.blocked.has(o.authorId)) return false;
    return o.visibility === 'PUBLIC' || o.authorId === v.id || v.followees.has(o.authorId);
  }

  /** `whereFor` en SQL, pour une table `outfits` nommée `o`. */
  sqlFor(v: Viewer): Prisma.Sql {
    return Prisma.sql`(o.status = 'PUBLISHED' AND o.deleted_at IS NULL
      AND (o.visibility = 'PUBLIC' OR o.author_id = ANY(${[...(v.id ? [v.id] : [])]}::uuid[])
        OR (o.visibility = 'FOLLOWERS' AND o.author_id = ANY(${[...v.followees]}::uuid[])))
      AND NOT o.author_id = ANY(${[...v.blocked]}::uuid[])
      AND EXISTS (SELECT 1 FROM users u WHERE u.id = o.author_id AND u.status = 'ACTIVE'))`;
  }

  async outfitWhere(viewerId?: string): Promise<Prisma.OutfitWhereInput> {
    return this.whereFor(await this.viewer(viewerId));
  }

  /** Tenue visible par `viewerId`, sinon 404 (on ne révèle pas l'existence d'une tenue cachée). */
  async visibleOutfit(id: string, viewerId?: string) {
    if (!UUID_RE.test(id)) throw notFoundOutfit();
    const o = await this.db.outfit.findFirst({ where: { AND: [{ id }, await this.outfitWhere(viewerId)] }, select: { id: true, authorId: true, rootId: true, generation: true } });
    if (!o) throw notFoundOutfit();
    return o;
  }

  async activeUser(id: string, viewerId?: string) {
    if (!UUID_RE.test(id)) throw notFoundUser();
    const u = await this.db.user.findUnique({ where: { id }, select: { id: true, role: true, status: true, profile: true } });
    if (!u || !u.profile || u.status !== 'ACTIVE' || (await this.isBlocked(viewerId, id))) throw notFoundUser();
    return { ...u, profile: u.profile };
  }
}
