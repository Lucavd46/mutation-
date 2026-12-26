import { Body, Controller, HttpCode, Injectable, Logger, Post, Req } from '@nestjs/common';
import type { FastifyRequest } from 'fastify';
import * as argon2 from 'argon2';
import { PrismaService } from '../prisma.service';
import { fromDbError, Problem } from '../common/problem';
import { RateLimit, RateLimiter, Rule } from '../common/rate-limit';
import { HANDLE_RE, V } from '../common/validate';
import { IgnoresToken, Public } from './auth.guard';
import { AuthService, NewAccount } from './auth.service';
import { CODE_ATTEMPTS, CODE_MIN, codeExpiry, codeHash, CODES_PER_DAY, newCode, sameHash, showCode } from './code';
import { checkMailConfig, isDev, Mailer } from './mailer';
import { mails } from './mails';

const MIN = 60_000;
/** Temps laissé pour confirmer (avec des codes renvoyés). Ensuite tout est effacé. */
const SIGNUP_MS = 24 * 60 * MIN;
const SENDS: Rule = { name: 'signup-code', max: 5, windowMs: 15 * MIN, by: 'ip' };
/** Par adresse IP et e-mail : un groupe sur le même Wi-Fi s'inscrit sans se gêner. Au-delà, un plafond par IP. */
const CONFIRMS: Rule = { name: 'signup-confirm', max: 10, windowMs: 15 * MIN, by: 'ip' };
const CONFIRMS_IP: Rule = { name: 'signup-confirm-ip', max: 100, windowMs: 15 * MIN, by: 'ip' };
/** Durée minimale d'un refus : une adresse sans inscription en attente ne répond pas plus vite que les autres. */
const REFUSAL_MS = 150;

/** Une seule réponse, que rien n'attende cette adresse ou que le code soit faux, périmé ou épuisé. */
const badCode = () => new Problem(422, 'SIGNUP_CODE_INVALID', 'Code incorrect ou expiré');
export const CONFIRMATION_REQUIRED = { confirmationRequired: true } as const;

/** `EMAIL_CONFIRMATION=on` (D-061). Mal réglé, l'API ne démarre pas : plus personne ne pourrait s'inscrire. */
export function emailConfirmation(): boolean {
  const raw = process.env.EMAIL_CONFIRMATION?.trim() || 'off';
  if (raw !== 'on' && raw !== 'off') throw new Error('EMAIL_CONFIRMATION doit valoir on ou off');
  if (raw === 'off') return false;
  if (process.env.SMTP_URL) checkMailConfig();
  else if (!isDev()) throw new Error('EMAIL_CONFIRMATION=on demande SMTP_URL : sans envoi d\'e-mails, personne ne pourrait s\'inscrire');
  return true;
}

@Injectable()
export class SignupService {
  readonly enabled = emailConfirmation();
  private readonly log = new Logger('Inscription');
  constructor(private readonly db: PrismaService, private readonly auth: AuthService, private readonly limiter: RateLimiter, private readonly mailer: Mailer) {}

  private limit(email: string) {
    for (const rule of [CODES_PER_DAY, SENDS]) this.limiter.check(rule, email);
    for (const rule of [CODES_PER_DAY, SENDS]) this.limiter.count(rule, email);
  }
  /** Rien n'attend la recherche du compte ni l'envoi : la réponse ne dit pas si l'adresse est connue. */
  private later(work: Promise<void>) { void work.catch((e) => this.log.error(`Code non créé : ${(e as Error).message}`)); }

  /** `account` vient de `AuthService.prepare` : âge, date et pseudo déjà contrôlés. */
  async request(account: NewAccount, password: string) {
    this.limit(account.email);
    // Avant la réponse et dans tous les cas : c'est l'essentiel du temps de réponse.
    const passwordHash = await argon2.hash(password, { type: argon2.argon2id });
    this.later(this.save(account, passwordHash));
  }

  private async save(account: NewAccount, passwordHash: string) {
    const { email } = account;
    if (await this.knownAccount(email)) return;
    const code = newCode(); const now = new Date();
    const row = { ...account, passwordHash, ...this.fresh(email, code), createdAt: now, expiresAt: new Date(now.getTime() + SIGNUP_MS) };
    await this.db.pendingSignup.upsert({ where: { email }, create: row, update: row });
    await this.mailer.send(mails.signupCode(email, showCode(code), CODE_MIN));
  }

  resend(emailRaw: string) {
    const email = emailRaw.trim().toLowerCase();
    this.limit(email);
    this.later((async () => {
      if (await this.knownAccount(email)) return;
      const code = newCode();
      const { count } = await this.db.pendingSignup.updateMany({ where: { email, expiresAt: { gt: new Date() } }, data: this.fresh(email, code) });
      if (count) await this.mailer.send(mails.signupCode(email, showCode(code), CODE_MIN));
    })());
  }

  private fresh = (email: string, code: string) => ({ codeHash: codeHash('signup', email, code), attempts: CODE_ATTEMPTS, codeExpiresAt: codeExpiry() });

  /** Adresse déjà prise : son propriétaire est prévenu, et lui seul. */
  private async knownAccount(email: string) {
    const user = await this.db.user.findUnique({ where: { email }, select: { id: true } });
    if (user) await this.mailer.send(mails.alreadyRegistered(email));
    return !!user;
  }

  /**
   * Le mot de passe est redemandé (l'app l'a encore) : sans lui, quelqu'un qui s'inscrirait avec l'adresse d'un autre au même
   * moment ferait confirmer par celui-ci un compte dont il garderait le mot de passe.
   */
  async confirm(emailRaw: string, code: string, password: string, handle: string | undefined, ip: string, userAgent?: string) {
    const email = emailRaw.trim().toLowerCase();
    for (const [rule, who] of [[CONFIRMS, `${ip} ${email}`], [CONFIRMS_IP, ip]] as const) { this.limiter.check(rule, who); this.limiter.count(rule, who); }
    const floor = new Promise((r) => setTimeout(r, REFUSAL_MS));
    const now = new Date(); const given = codeHash('signup', email, code);
    // Essai décompté avant la comparaison : des essais simultanés ne dépassent pas la limite.
    const [row] = await this.db.pendingSignup.updateManyAndReturn({
      where: { email, attempts: { gt: 0 }, codeExpiresAt: { gt: now }, expiresAt: { gt: now } }, data: { attempts: { decrement: 1 } },
    });
    if (!row || !sameHash(row.codeHash, given)) { await floor; throw badCode(); }
    const mine = { email, codeHash: given };
    // À partir d'ici, la personne a prouvé que l'adresse est à elle : les réponses peuvent être précises.
    const giveBack = () => this.db.pendingSignup.updateMany({ where: mine, data: { attempts: { increment: 1 } } });
    if (!await argon2.verify(row.passwordHash, password)) {
      await giveBack();
      throw new Problem(409, 'SIGNUP_REPLACED', 'Une autre inscription a été faite avec cette adresse. Recommence la tienne.');
    }
    let userId: string;
    try {
      userId = await this.db.$transaction(async (tx) => {
        const used = await tx.pendingSignup.deleteMany({ where: mine });
        if (!used.count) throw badCode(); // même code envoyé deux fois en même temps
        return this.auth.create(tx, { ...row, handle: handle ?? row.handle }, row.passwordHash, row.createdAt, now);
      });
    } catch (e) {
      const known = fromDbError(e);
      if (known?.code === 'HANDLE_TAKEN') await giveBack(); // le même code resservira avec un autre pseudo
      if (known?.code === 'EMAIL_TAKEN') await this.db.pendingSignup.deleteMany({ where: mine });
      throw known ?? e;
    }
    return this.auth.openSession(userId, userAgent);
  }
}

@Controller()
export class SignupController {
  constructor(private readonly signup: SignupService) {}

  private open() { if (!this.signup.enabled) throw new Problem(404, 'NOT_FOUND', 'La confirmation par e-mail n\'est pas active'); }

  @Public() @IgnoresToken() @RateLimit('signup-resend-ip', 20, 15 * MIN, 'ip') @Post('auth/register/resend') @HttpCode(202)
  resend(@Body() body: any) {
    this.open();
    const v = new V(body);
    const email = v.str('email', { max: 254 })!;
    v.done();
    this.signup.resend(email);
    return CONFIRMATION_REQUIRED;
  }

  @Public() @IgnoresToken() @Post('auth/register/confirm') @HttpCode(201)
  confirm(@Body() body: any, @Req() req: FastifyRequest) {
    this.open();
    const v = new V(body);
    const email = v.str('email', { max: 254 })!;
    const code = v.str('code', { min: 8, max: 20 })!;
    const password = v.str('password', { max: 128 })!;
    const handle = v.str('handle', { optional: true, min: 3, max: 24, pattern: HANDLE_RE });
    v.done();
    return this.signup.confirm(email, code, password, handle, req.ip, req.headers['user-agent']);
  }
}
