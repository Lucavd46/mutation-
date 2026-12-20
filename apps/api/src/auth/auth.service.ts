import { Injectable } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import * as argon2 from 'argon2';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { PrismaService } from '../prisma.service';
import { Problem } from '../common/problem';
import { Present } from '../common/present';

const ACCESS_TTL_S = 15 * 60;
const REFRESH_TTL_MS = 30 * 24 * 3600 * 1000;
const sha256 = (s: string) => createHash('sha256').update(s).digest('hex');

export interface RegisterInput {
  email: string; password: string; handle: string; birthDate: string;
  acceptedTermsVersion: string; locale?: string; universes?: string[]; displayName?: string;
}

@Injectable()
export class AuthService {
  constructor(private readonly db: PrismaService, private readonly jwt: JwtService, private readonly present: Present) {}

  /** Âge en années révolues à la date du jour (D-006 : minimum 15 ans). */
  static ageOn(birth: Date, now = new Date()): number {
    let age = now.getUTCFullYear() - birth.getUTCFullYear();
    const m = now.getUTCMonth() - birth.getUTCMonth();
    if (m < 0 || (m === 0 && now.getUTCDate() < birth.getUTCDate())) age--;
    return age;
  }

  async register(input: RegisterInput, userAgent?: string) {
    const birth = new Date(`${input.birthDate}T00:00:00Z`);
    if (Number.isNaN(birth.getTime())) throw new Problem(400, 'VALIDATION_FAILED', 'Date de naissance invalide', undefined, [{ field: 'birthDate', code: 'FORMAT' }]);
    if (AuthService.ageOn(birth) < 15) throw new Problem(422, 'AGE_BELOW_MINIMUM', 'MUTATION est ouvert à partir de 15 ans');
    const email = input.email.trim().toLowerCase();
    const [emailTaken, handleTaken] = await Promise.all([
      this.db.user.findUnique({ where: { email }, select: { id: true } }),
      this.db.profile.findUnique({ where: { handle: input.handle }, select: { userId: true } }),
    ]);
    if (emailTaken) throw new Problem(409, 'EMAIL_TAKEN', 'Cet e-mail est déjà utilisé');
    if (handleTaken) throw new Problem(409, 'HANDLE_TAKEN', 'Ce pseudo est déjà pris');
    const passwordHash = await argon2.hash(input.password, { type: argon2.argon2id });
    // Seuls l'année et le mois sont conservés (contrat /auth/register) : jour ramené au 1er.
    const birthYm = new Date(Date.UTC(birth.getUTCFullYear(), birth.getUTCMonth(), 1));
    const tags = input.universes?.length
      ? await this.db.styleTag.findMany({ where: { slug: { in: input.universes } }, select: { id: true, slug: true } })
      : [];
    const user = await this.db.user.create({
      data: {
        email, passwordHash, birthDate: birthYm, termsVersion: input.acceptedTermsVersion, termsAcceptedAt: new Date(),
        identities: { create: { provider: 'EMAIL', providerUserId: email } },
        profile: {
          create: {
            handle: input.handle, displayName: input.displayName ?? input.handle, locale: input.locale ?? 'fr',
            styleTags: { create: tags.map((t) => ({ styleTagId: t.id, rank: input.universes!.indexOf(t.slug) })) },
          },
        },
      },
    });
    return this.openSession(user.id, userAgent);
  }

  async login(emailRaw: string, password: string, userAgent?: string) {
    const email = emailRaw.trim().toLowerCase();
    const user = await this.db.user.findUnique({ where: { email } });
    const ok = !!user?.passwordHash && (await argon2.verify(user.passwordHash, password));
    if (!user || !ok) throw new Problem(401, 'INVALID_CREDENTIALS', 'E-mail ou mot de passe incorrect');
    if (user.status !== 'ACTIVE') throw new Problem(403, 'ACCOUNT_SUSPENDED', 'Compte indisponible');
    return this.openSession(user.id, userAgent);
  }

  /** Rotation du refresh token ; réutilisation d'un token déjà tourné ⇒ révocation de la famille. */
  async refresh(refreshToken: string, userAgent?: string) {
    const s = await this.db.session.findUnique({ where: { tokenHash: sha256(refreshToken) } });
    if (!s || s.expiresAt < new Date()) throw new Problem(401, 'TOKEN_EXPIRED', 'Session expirée');
    if (s.revokedAt || s.replacedById) {
      await this.db.session.updateMany({ where: { familyId: s.familyId, revokedAt: null }, data: { revokedAt: new Date() } });
      throw new Problem(401, 'TOKEN_REUSED', 'Session révoquée');
    }
    return this.openSession(s.userId, userAgent, s);
  }

  async logout(refreshToken: string) {
    await this.db.session.updateMany({ where: { tokenHash: sha256(refreshToken), revokedAt: null }, data: { revokedAt: new Date() } });
  }

  private async openSession(userId: string, userAgent?: string, previous?: { id: string; familyId: string }) {
    const refreshToken = randomBytes(32).toString('base64url');
    const refreshExp = new Date(Date.now() + REFRESH_TTL_MS);
    const session = await this.db.session.create({
      data: { userId, familyId: previous?.familyId ?? randomUUID(), tokenHash: sha256(refreshToken), userAgent: userAgent?.slice(0, 200), expiresAt: refreshExp },
    });
    if (previous) {
      await this.db.session.update({ where: { id: previous.id }, data: { replacedById: session.id, revokedAt: new Date(), lastUsedAt: new Date() } });
    }
    const accessToken = await this.jwt.signAsync({ sub: userId, typ: 'access' }, { expiresIn: ACCESS_TTL_S });
    await this.db.user.update({ where: { id: userId }, data: { lastActiveAt: new Date() } });
    return {
      tokens: {
        accessToken, accessTokenExpiresAt: new Date(Date.now() + ACCESS_TTL_S * 1000).toISOString(),
        refreshToken, refreshTokenExpiresAt: refreshExp.toISOString(),
      },
      me: await this.me(userId),
    };
  }

  async me(userId: string) {
    const u = await this.db.user.findUnique({
      where: { id: userId },
      include: { profile: { include: { styleTags: { include: { styleTag: true }, orderBy: { rank: 'asc' } } } } },
    });
    if (!u || !u.profile) throw new Problem(401, 'UNAUTHENTICATED', 'Compte introuvable');
    const p = u.profile;
    return {
      user: this.present.user(u, p),
      profile: {
        displayName: p.displayName ?? p.handle, bio: p.bio ?? '', avatar: null, banner: null, city: null,
        universes: p.styleTags.map((t) => t.styleTag.slug),
      },
      settings: { locale: p.locale },
      stats: { outfits: p.outfitsCount, mutations: p.mutationsCount, xp: p.xpTotal },
      email: u.email,
      emailVerified: !!u.emailVerifiedAt,
      isMinor: AuthService.ageOn(u.birthDate) < 18,
      roles: [u.role.toLowerCase()],
      pendingDeletionAt: u.deletionScheduledFor?.toISOString() ?? null,
      createdAt: u.createdAt.toISOString(),
    };
  }
}
