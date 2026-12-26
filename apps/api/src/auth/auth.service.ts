import { Injectable } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import * as argon2 from 'argon2';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { Prisma } from '../generated/prisma/client';
import { PrismaService } from '../prisma.service';
import { Problem } from '../common/problem';
import { Present } from '../common/present';
import { LOGIN_FAILURES, RateLimiter } from '../common/rate-limit';
import { Mailer } from './mailer';
import { mails } from './mails';

const ACCESS_TTL_S = 15 * 60;
const REFRESH_TTL_MS = 30 * 24 * 3600 * 1000;
const sha256 = (s: string) => createHash('sha256').update(s).digest('hex');
const DUMMY_HASH = argon2.hash('mutation-dummy-password', { type: argon2.argon2id });

export interface RegisterInput {
  email: string; password: string; handle: string; birthDate: string;
  acceptedTermsVersion: string; locale?: string; universes?: string[]; displayName?: string;
}

/** Inscription contrôlée, sans le mot de passe : ce qui sera gardé, et rien de plus. */
export interface NewAccount {
  email: string; handle: string; displayName: string | null; birthDate: Date; termsVersion: string; locale: string; universes: string[];
}

@Injectable()
export class AuthService {
  constructor(private readonly db: PrismaService, private readonly jwt: JwtService, private readonly present: Present,
    private readonly limiter: RateLimiter, private readonly mailer: Mailer) {}

  /** Âge en années révolues à la date du jour (D-006 : minimum 15 ans). */
  /** Mineur tant que le mois des 18 ans n'est pas TERMINÉ : seule l'année et le mois sont connus (D-006, D-030). */
  static isMinor(birthYm: Date, now = new Date()): boolean {
    const months = (now.getUTCFullYear() - birthYm.getUTCFullYear()) * 12 + (now.getUTCMonth() - birthYm.getUTCMonth());
    return months <= 18 * 12;
  }

  static ageOn(birth: Date, now = new Date()): number {
    let age = now.getUTCFullYear() - birth.getUTCFullYear();
    const m = now.getUTCMonth() - birth.getUTCMonth();
    if (m < 0 || (m === 0 && now.getUTCDate() < birth.getUTCDate())) age--;
    return age;
  }

  /** Tous les contrôles qui ne disent rien d'une adresse e-mail : date, âge minimum, pseudo libre (il est public). */
  async prepare(input: RegisterInput, checkEmail = true): Promise<NewAccount> {
    const birth = new Date(`${input.birthDate}T00:00:00Z`);
    // Refuse les dates impossibles (2010-02-30 deviendrait le 2 mars) et les années absurdes.
    const valid = !Number.isNaN(birth.getTime()) && birth.toISOString().slice(0, 10) === input.birthDate
      && birth.getUTCFullYear() >= 1900 && birth <= new Date();
    if (!valid) throw new Problem(400, 'VALIDATION_FAILED', 'Date de naissance invalide', undefined, [{ field: 'birthDate', code: 'FORMAT' }]);
    if (AuthService.ageOn(birth) < 15) throw new Problem(422, 'AGE_BELOW_MINIMUM', 'MUTATION est ouvert à partir de 15 ans');
    const email = input.email.trim().toLowerCase();
    const [emailTaken, handleTaken] = await Promise.all([
      checkEmail ? this.db.user.findUnique({ where: { email }, select: { id: true } }) : null,
      this.db.profile.findUnique({ where: { handle: input.handle }, select: { userId: true } }),
    ]);
    if (emailTaken) throw new Problem(409, 'EMAIL_TAKEN', 'Cet e-mail est déjà utilisé');
    if (handleTaken) throw new Problem(409, 'HANDLE_TAKEN', 'Ce pseudo est déjà pris');
    // Seuls l'année et le mois sont conservés (contrat /auth/register) : jour ramené au 1er.
    const birthDate = new Date(Date.UTC(birth.getUTCFullYear(), birth.getUTCMonth(), 1));
    return { email, handle: input.handle, displayName: input.displayName ?? null, birthDate, termsVersion: input.acceptedTermsVersion, locale: input.locale ?? 'fr', universes: input.universes ?? [] };
  }

  async register(input: RegisterInput, userAgent?: string) {
    const account = await this.prepare(input);
    const passwordHash = await argon2.hash(input.password, { type: argon2.argon2id });
    return this.openSession(await this.create(this.db, account, passwordHash, new Date()), userAgent);
  }

  /** `emailVerifiedAt` seulement si l'adresse vient d'être confirmée par un code. */
  async create(db: Prisma.TransactionClient, a: NewAccount, passwordHash: string, termsAcceptedAt: Date, emailVerifiedAt?: Date): Promise<string> {
    const { email, universes } = a;
    const tags = universes.length ? await db.styleTag.findMany({ where: { slug: { in: universes } }, select: { id: true, slug: true } }) : [];
    const user = await db.user.create({
      data: {
        email, passwordHash, birthDate: a.birthDate, termsVersion: a.termsVersion, termsAcceptedAt, emailVerifiedAt,
        identities: { create: { provider: 'EMAIL', providerUserId: email } },
        profile: {
          create: {
            handle: a.handle, displayName: a.displayName ?? a.handle, locale: a.locale,
            styleTags: { create: tags.map((t) => ({ styleTagId: t.id, rank: universes.indexOf(t.slug) })) },
          },
        },
      },
      select: { id: true },
    });
    return user.id;
  }

  async login(emailRaw: string, password: string, userAgent?: string, ip = '', restore = false) {
    const email = emailRaw.trim().toLowerCase();
    const who = `${ip}|${email}`;
    // Compté avant la vérification (des essais simultanés ne passent pas), remis à zéro en cas de succès.
    this.limiter.check(LOGIN_FAILURES, who);
    this.limiter.count(LOGIN_FAILURES, who);
    const user = await this.db.user.findUnique({ where: { email } });
    // Même coût argon2 que l'e-mail existe ou non (pas d'énumération des comptes par le temps de réponse).
    const ok = await argon2.verify(user?.passwordHash ?? (await DUMMY_HASH), password) && !!user?.passwordHash;
    if (!user || !ok) throw new Problem(401, 'INVALID_CREDENTIALS', 'E-mail ou mot de passe incorrect');
    this.limiter.reset(LOGIN_FAILURES, who);
    if (user.status === 'PENDING_DELETION') {
      const at = user.deletionScheduledFor!;
      // Délai passé : l'effacement est en cours, le compte n'existe déjà plus.
      if (at <= new Date()) throw new Problem(401, 'INVALID_CREDENTIALS', 'E-mail ou mot de passe incorrect');
      if (!restore) throw new Problem(403, 'ACCOUNT_PENDING_DELETION', 'Suppression du compte demandée', undefined, undefined, { scheduledFor: at.toISOString() });
      const { count } = await this.db.user.updateMany({ where: { id: user.id, status: 'PENDING_DELETION', deletionScheduledFor: { gt: new Date() } }, data: { status: 'ACTIVE', deletionRequestedAt: null, deletionScheduledFor: null } });
      if (count && user.email) void this.mailer.send(mails.accountRestored(user.email));
    } else if (user.status !== 'ACTIVE') throw new Problem(403, 'ACCOUNT_SUSPENDED', 'Compte indisponible');
    return this.openSession(user.id, userAgent);
  }

  /** Rotation du refresh token ; réutilisation d'un token déjà tourné ⇒ révocation de la famille. */
  async refresh(refreshToken: string, userAgent?: string) {
    const s = await this.db.session.findUnique({ where: { tokenHash: sha256(refreshToken) }, include: { user: { select: { status: true } } } });
    if (!s || s.expiresAt < new Date()) throw new Problem(401, 'TOKEN_EXPIRED', 'Session expirée');
    const revokeFamily = () => this.db.session.updateMany({ where: { familyId: s.familyId, revokedAt: null }, data: { revokedAt: new Date() } });
    if (s.user.status !== 'ACTIVE') {
      await revokeFamily();
      throw new Problem(403, 'ACCOUNT_SUSPENDED', 'Compte indisponible');
    }
    // Prise atomique du jeton : deux rafraîchissements simultanés ne peuvent pas réussir tous les deux.
    const claimed = await this.db.session.updateMany({
      where: { id: s.id, revokedAt: null, replacedById: null },
      data: { revokedAt: new Date(), lastUsedAt: new Date() },
    });
    if (claimed.count !== 1) {
      await revokeFamily();
      throw new Problem(401, 'REFRESH_TOKEN_REUSED', 'Session révoquée');
    }
    return this.openSession(s.userId, userAgent, s);
  }

  async logout(refreshToken: string) {
    await this.db.session.updateMany({ where: { tokenHash: sha256(refreshToken), revokedAt: null }, data: { revokedAt: new Date() } });
  }

  async openSession(userId: string, userAgent?: string, previous?: { id: string; familyId: string }) {
    const refreshToken = randomBytes(32).toString('base64url');
    const refreshExp = new Date(Date.now() + REFRESH_TTL_MS);
    const session = await this.db.session.create({
      data: { userId, familyId: previous?.familyId ?? randomUUID(), tokenHash: sha256(refreshToken), userAgent: userAgent?.slice(0, 200), expiresAt: refreshExp },
    });
    if (previous) {
      await this.db.session.update({ where: { id: previous.id }, data: { replacedById: session.id } });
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
    if (!u || !u.profile) throw new Problem(401, 'AUTH_REQUIRED', 'Compte introuvable');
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
      isMinor: AuthService.isMinor(u.birthDate),
      roles: [u.role.toLowerCase()],
      pendingDeletionAt: u.deletionScheduledFor?.toISOString() ?? null,
      createdAt: u.createdAt.toISOString(),
    };
  }
}
