import { CanActivate, ExecutionContext, Injectable, SetMetadata } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { Problem } from './problem';

export interface Rule { name: string; max: number; windowMs: number; by: 'ip' | 'user' }
const RULE = 'rateLimit';
export const RateLimit = (name: string, max: number, windowMs: number, by: Rule['by']) =>
  SetMetadata(RULE, { name, max, windowMs, by } satisfies Rule);

const MINUTE = 60_000;
/** Échecs de connexion par couple (adresse IP, e-mail). */
export const LOGIN_FAILURES: Rule = { name: 'login-failures', max: 10, windowMs: 15 * MINUTE, by: 'ip' };

/**
 * Compteurs à fenêtre fixe, en mémoire : suffisant pour UNE instance d'API. Un redémarrage les remet
 * à zéro et plusieurs instances ne les partagent pas (passer alors à Redis, ARCHITECTURE.md §6).
 * `RATE_LIMIT_FACTOR` multiplie toutes les limites ; 0 les désactive (tests, CI).
 */
@Injectable()
export class RateLimiter {
  private readonly hits = new Map<string, { count: number; resetAt: number }>();
  private readonly factor: number;
  private nextSweep = 0;

  constructor() {
    const raw = process.env.RATE_LIMIT_FACTOR;
    const f = raw === undefined || raw.trim() === '' ? 1 : Number(raw);
    if (!Number.isFinite(f) || f < 0) throw new Error('RATE_LIMIT_FACTOR doit être un nombre positif ou nul');
    this.factor = f;
  }

  private entry(key: string) {
    const now = Date.now();
    if (now >= this.nextSweep) {
      this.hits.forEach((v, k) => { if (v.resetAt <= now) this.hits.delete(k); });
      this.nextSweep = now + MINUTE;
    }
    const e = this.hits.get(key);
    return e && e.resetAt > now ? e : undefined;
  }

  /** Lève 429 si le quota est déjà épuisé, sans rien compter. */
  check(rule: Rule, who: string) {
    if (!this.factor) return;
    const e = this.entry(`${rule.name}:${who}`);
    const max = Math.max(1, Math.floor(rule.max * this.factor));
    if (e && e.count >= max) throw this.problem('RATE_LIMITED', 'Trop de demandes. Réessaie dans un moment.', e.resetAt, rule.name, max, rule.windowMs);
  }

  count(rule: Rule, who: string) {
    if (!this.factor) return;
    const key = `${rule.name}:${who}`;
    const e = this.entry(key);
    if (e) e.count++;
    else this.hits.set(key, { count: 1, resetAt: Date.now() + rule.windowMs });
  }

  reset(rule: Rule, who: string) { this.hits.delete(`${rule.name}:${who}`); }

  // ---- Délai avant de refaire une mutation supprimée (GAME_DESIGN §1.4 : 10 min)
  startCooldown(userId: string, parentId: string) {
    if (this.factor) this.hits.set(`cooldown:${userId}:${parentId}`, { count: 1, resetAt: Date.now() + 10 * MINUTE });
  }
  coolingDown(userId: string, parentId: string) { return !!this.entry(`cooldown:${userId}:${parentId}`); }
  checkCooldown(userId: string, parentId: string) {
    const e = this.entry(`cooldown:${userId}:${parentId}`);
    if (e) throw this.problem('MUTATION_COOLDOWN', 'Tu viens de supprimer ta mutation. Attends 10 minutes avant de la refaire.', e.resetAt, 'cooldown', 1, 10 * MINUTE);
  }

  private problem(code: string, title: string, resetAt: number, name: string, max: number, windowMs: number) {
    const wait = Math.max(1, Math.ceil((resetAt - Date.now()) / 1000));
    return new Problem(429, code, title, undefined, undefined, undefined, {
      'retry-after': String(wait), 'ratelimit-policy': `"${name}";q=${max};w=${windowMs / 1000}`, 'ratelimit': `"${name}";r=0;t=${wait}`,
    });
  }
}

/** Placé APRÈS AuthGuard : les règles « user » ont besoin du compte résolu. */
@Injectable()
export class RateLimitGuard implements CanActivate {
  constructor(private readonly reflector: Reflector, private readonly limiter: RateLimiter) {}
  canActivate(ctx: ExecutionContext): boolean {
    const rule = this.reflector.get<Rule | undefined>(RULE, ctx.getHandler());
    if (!rule) return true;
    const req = ctx.switchToHttp().getRequest();
    const who = rule.by === 'user' && req.user ? req.user.id : req.ip;
    this.limiter.check(rule, who);
    this.limiter.count(rule, who);
    return true;
  }
}
