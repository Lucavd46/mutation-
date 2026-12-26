import { Body, Controller, Delete, HttpCode, Injectable, Logger, OnApplicationBootstrap, OnModuleDestroy, Post, Req } from '@nestjs/common';
import type { FastifyRequest } from 'fastify';
import * as argon2 from 'argon2';
import { createHmac, randomInt, timingSafeEqual } from 'node:crypto';
import { rmSync } from 'node:fs';
import { join } from 'node:path';
import { Prisma } from '../generated/prisma/client';
import { PrismaService } from '../prisma.service';
import { Problem } from '../common/problem';
import { LOGIN_FAILURES, RateLimit, RateLimiter, Rule } from '../common/rate-limit';
import { retryOnConflict, TX } from '../common/retry';
import { V } from '../common/validate';
import { OutfitsService } from '../outfits/outfits.service';
import { eraseFiles, UPLOAD_DIR } from '../social/imported';
import { NotificationsService } from '../social/notifications';
import { AuthUser, CurrentUser, IgnoresToken, Public } from './auth.guard';
import { jwtSecret } from './secret';
import { Mailer } from './mailer';
import { mails } from './mails';

const MIN = 60_000;
const DAY = 24 * 60 * MIN;
export const DELETION_DAYS = 30;
const CODE_MIN = 15;
/** Sans I, L, O, U : rien à confondre en recopiant le code. 32^8 = 40 bits, et 5 essais. */
const ALPHABET = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
const NOBODY = '00000000-0000-0000-0000-000000000000';
const FORGOT: Rule = { name: 'password-forgot', max: 5, windowMs: 15 * MIN, by: 'ip' };
/** Une adresse ne se fait pas inonder, et le quota quotidien du fournisseur ne s'épuise pas sur un seul compte. */
const FORGOT_DAY: Rule = { name: 'password-forgot-day', max: 10, windowMs: DAY, by: 'ip' };
const RESET: Rule = { name: 'password-reset', max: 10, windowMs: 15 * MIN, by: 'ip' };

const codeHash = (userId: string, code: string) => createHmac('sha256', jwtSecret()).update(`reset:${userId}:${code}`).digest('hex');
const normalizeCode = (raw: string) => raw.toUpperCase().replace(/[^0-9A-Z]/g, '').replace(/O/g, '0').replace(/[IL]/g, '1');
const longDate = (d: Date) => new Intl.DateTimeFormat('fr-FR', { dateStyle: 'long', timeZone: 'Europe/Paris' }).format(d);
/** Une seule réponse, que l'e-mail soit inconnu ou le code faux, périmé ou épuisé. */
const badCode = () => new Problem(422, 'RESET_CODE_INVALID', 'Code incorrect ou expiré');

@Injectable()
export class AccountService {
  constructor(private readonly db: PrismaService, private readonly limiter: RateLimiter, private readonly mailer: Mailer) {}

  // ---------------------------------------------------------------- mot de passe oublié
  /** Rien n'attend la recherche du compte ni l'envoi : la réponse ne dit pas si l'e-mail est connu. */
  forgot(emailRaw: string, ip: string) {
    const email = emailRaw.trim().toLowerCase();
    this.limiter.check(FORGOT_DAY, email);
    for (const who of [`${ip}|${email}`, email]) { this.limiter.check(FORGOT, who); this.limiter.count(FORGOT, who); }
    this.limiter.count(FORGOT_DAY, email);
    void this.sendCode(email).catch((e) => new Logger('Compte').error(`Code non créé : ${(e as Error).message}`));
  }

  private async sendCode(email: string) {
    const user = await this.db.user.findUnique({ where: { email }, select: { id: true, status: true, passwordHash: true } });
    if (!user?.passwordHash || user.status === 'SUSPENDED') return;
    const code = Array.from({ length: 8 }, () => ALPHABET[randomInt(ALPHABET.length)]).join('');
    const fresh = { codeHash: codeHash(user.id, code), attempts: 5, expiresAt: new Date(Date.now() + CODE_MIN * MIN), createdAt: new Date() };
    await this.db.passwordReset.upsert({ where: { userId: user.id }, create: { userId: user.id, ...fresh }, update: fresh });
    await this.mailer.send(mails.resetCode(email, `${code.slice(0, 4)}-${code.slice(4)}`, CODE_MIN));
  }

  async reset(emailRaw: string, codeRaw: string, newPassword: string, ip: string) {
    const email = emailRaw.trim().toLowerCase();
    this.limiter.check(RESET, ip);
    this.limiter.count(RESET, ip);
    const user = await this.db.user.findUnique({ where: { email }, select: { id: true, status: true } });
    // Compte inconnu : même travail que pour un code faux, le temps de réponse ne dit rien non plus.
    const id = user && user.status !== 'SUSPENDED' ? user.id : NOBODY;
    // Essai décompté avant la comparaison : des essais simultanés ne dépassent pas la limite.
    const [row] = await this.db.$queryRaw<{ code_hash: string }[]>`
      UPDATE password_resets SET attempts = attempts - 1
       WHERE user_id = ${id}::uuid AND attempts > 0 AND expires_at > now() RETURNING code_hash`;
    const given = codeHash(id, normalizeCode(codeRaw));
    if (!row || !timingSafeEqual(Buffer.from(row.code_hash), Buffer.from(given))) throw badCode();
    const passwordHash = await argon2.hash(newPassword, { type: argon2.argon2id });
    await this.db.$transaction(async (tx) => {
      const used = await tx.passwordReset.deleteMany({ where: { userId: id, codeHash: given } });
      if (!used.count) throw badCode(); // même code envoyé deux fois en même temps
      await tx.user.update({ where: { id }, data: { passwordHash } });
      await tx.session.updateMany({ where: { userId: id, revokedAt: null }, data: { revokedAt: new Date() } });
    });
    this.limiter.reset(LOGIN_FAILURES, `${ip}|${email}`);
    void this.mailer.send(mails.passwordChanged(email));
  }

  // ---------------------------------------------------------------- suppression du compte
  /** Compte invisible et déconnecté tout de suite, effacé après 30 jours. Se reconnecter permet de le rétablir (`login`). */
  async requestDeletion(userId: string, password: string) {
    const user = await this.db.user.findUniqueOrThrow({ where: { id: userId }, select: { email: true, passwordHash: true } });
    if (!user.passwordHash || !await argon2.verify(user.passwordHash, password)) throw new Problem(403, 'PASSWORD_INCORRECT', 'Mot de passe incorrect');
    const now = new Date();
    const deletionScheduledFor = new Date(now.getTime() + DELETION_DAYS * DAY);
    const done = await this.db.$transaction(async (tx) => {
      const { count } = await tx.user.updateMany({ where: { id: userId, status: 'ACTIVE' }, data: { status: 'PENDING_DELETION', deletionRequestedAt: now, deletionScheduledFor } });
      await tx.session.updateMany({ where: { userId, revokedAt: null }, data: { revokedAt: now } });
      return count;
    });
    if (!done) throw new Problem(409, 'ACCOUNT_PENDING_DELETION', 'Suppression déjà demandée');
    if (user.email) void this.mailer.send(mails.deletionScheduled(user.email, longDate(deletionScheduledFor)));
    return { scheduledFor: deletionScheduledFor.toISOString() };
  }
}

/**
 * Effacement des comptes dont le délai est passé. Chaque étape est une transaction rejouable :
 * un arrêt en cours de route, ou deux instances en même temps, ne laissent rien d'incohérent.
 */
@Injectable()
export class AccountPurge implements OnApplicationBootstrap, OnModuleDestroy {
  private readonly log = new Logger('Purge');
  private timers: NodeJS.Timeout[] = [];
  constructor(private readonly db: PrismaService, private readonly outfits: OutfitsService, private readonly notes: NotificationsService, private readonly mailer: Mailer) {}

  onApplicationBootstrap() {
    if (process.env.NODE_ENV === 'test') return;
    const run = () => void this.run().catch((e) => this.log.error(`Purge interrompue : ${(e as Error).message}`));
    this.timers = [setTimeout(run, 10_000).unref(), setInterval(run, 60 * MIN).unref()];
  }
  onModuleDestroy() { this.timers.forEach(clearTimeout); }

  /** Renvoie le nombre de comptes effacés. */
  async run(): Promise<number> {
    await this.db.passwordReset.deleteMany({ where: { expiresAt: { lt: new Date() } } });
    const due = await this.db.user.findMany({ where: { status: 'PENDING_DELETION', deletionScheduledFor: { lte: new Date() } }, select: { id: true, email: true }, orderBy: { deletionScheduledFor: 'asc' } });
    let done = 0;
    for (const { id, email } of due) {
      try {
        if (!await this.purge(id)) continue; // une autre instance vient de le faire
        done++;
        if (email) void this.mailer.send(mails.accountErased(email));
      } catch (e) { this.log.error(`Compte ${id} non effacé, nouvel essai plus tard : ${(e as Error).message}`); }
    }
    if (done) this.log.log(`${done} compte(s) effacé(s)`);
    return done;
  }

  private async purge(userId: string): Promise<boolean> {
    // Les plus récentes d'abord : une mutation de sa propre tenue part avant elle, sans laisser de fantôme.
    const mine = await this.db.outfit.findMany({ where: { authorId: userId }, select: { id: true }, orderBy: [{ generation: 'desc' }, { publishedAt: 'desc' }] });
    for (const o of mine) await this.outfits.erase(userId, o.id, 'ACCOUNT_DELETED');
    const files = await retryOnConflict(() => this.db.$transaction(async (tx) => {
      const [still] = await tx.$queryRaw<{ id: string }[]>`SELECT id FROM users WHERE id = ${userId}::uuid FOR UPDATE`;
      if (!still) return null;
      await tx.$queryRaw`SELECT 1 AS ok FROM garments WHERE owner_id = ${userId}::uuid ORDER BY id FOR UPDATE`;
      // Photos de dressing : effacées partout. Une pièce encore portée par d'autres garde sa place, sans image ni nom.
      const worn: Prisma.GarmentWhereInput = { ownerId: userId, outfitItems: { some: {} } };
      // « a gardé ton … » : le nom choisi pour la pièce est aussi recopié dans les alertes de mutation.
      await tx.$executeRaw`
        UPDATE notifications SET payload = payload || '{"garmentName": null}'::jsonb
         WHERE payload ? 'garmentName' AND outfit_id IN (
           SELECT i.outfit_id FROM outfit_items i JOIN garments g ON g.id = i.garment_id WHERE g.owner_id = ${userId}::uuid)`;
      await tx.garment.updateMany({ where: { ...worn, status: { not: 'MODERATED' } }, data: { status: 'VISUAL_WITHDRAWN' } });
      await tx.garment.updateMany({ where: worn, data: { name: 'Pièce retirée', modelRef: null, brandId: null, colorPrimary: 'unknown', colors: [], imageUploadId: null, ownerId: null } });
      await tx.garment.deleteMany({ where: { ownerId: userId } });
      const uploads = await tx.upload.findMany({ where: { ownerId: userId }, select: { storageKey: true } });
      await tx.upload.deleteMany({ where: { ownerId: userId } });
      await this.notes.forget(tx, userId);
      // Le reste (profil, sessions, abonnements, j'aime, progression…) part en cascade.
      await tx.$queryRaw`SELECT user_purge(${userId}::uuid, true) AS key`;
      return uploads.map((u) => u.storageKey);
    }, TX));
    if (!files) return false;
    eraseFiles(files);
    rmSync(join(UPLOAD_DIR, 'u', userId), { recursive: true, force: true });
    return true;
  }
}

@Controller()
export class AccountController {
  constructor(private readonly account: AccountService) {}

  @Public() @IgnoresToken() @RateLimit('password-forgot-ip', 20, 15 * MIN, 'ip') @Post('auth/password/forgot') @HttpCode(202)
  forgot(@Body() body: any, @Req() req: FastifyRequest) {
    const v = new V(body);
    const email = v.str('email', { max: 254 })!;
    v.done();
    this.account.forgot(email, req.ip);
  }

  @Public() @IgnoresToken() @Post('auth/password/reset') @HttpCode(204)
  async reset(@Body() body: any, @Req() req: FastifyRequest) {
    const v = new V(body);
    const email = v.str('email', { max: 254 })!;
    const code = v.str('code', { min: 8, max: 20 })!;
    const newPassword = v.str('newPassword', { min: 10, max: 128 })!;
    v.done();
    await this.account.reset(email, code, newPassword, req.ip);
  }

  @RateLimit('account-delete', 5, 15 * MIN, 'user') @Delete('me') @HttpCode(202)
  remove(@CurrentUser() u: AuthUser, @Body() body: any) {
    const v = new V(body);
    const password = v.str('password', { max: 128 })!;
    v.done();
    return this.account.requestDeletion(u.id, password);
  }
}
