import {
  ArgumentsHost, Catch, ExceptionFilter, HttpException, Logger,
} from '@nestjs/common';
import type { FastifyReply, FastifyRequest } from 'fastify';

export interface FieldError { field: string; code: string; message?: string }

/** Erreur RFC 9457 avec `code` stable (docs/ARCHITECTURE.md §7). */
export class Problem extends HttpException {
  constructor(
    status: number,
    readonly code: string,
    readonly title: string,
    readonly detail?: string,
    readonly errors?: FieldError[],
    readonly extra?: Record<string, unknown>,
    readonly headers?: Record<string, string>,
  ) {
    super(title, status);
  }
}

export const badRequest = (errors: FieldError[]) =>
  new Problem(400, 'VALIDATION_FAILED', 'Requête invalide', undefined, errors);

/** Traduction des SQLSTATE MU0xx du SQL de l'agent 09 (ARCHITECTURE.md §7). */
const MU_MAP: Record<string, [number, string, string]> = {
  MU001: [403, 'MUTATION_NOT_ALLOWED', 'Cette tenue ne peut pas être mutée'],
  MU002: [403, 'MUTATION_NOT_ALLOWED', 'Cette tenue ne peut pas être mutée'],
  MU003: [403, 'MUTATION_NOT_ALLOWED', 'Mutation réservée aux abonnés'],
  MU004: [422, 'MUTATION_INVALID_CHRONOLOGY', 'Chronologie invalide'],
  MU010: [422, 'OUTFIT_COMPOSITION_INVALID', 'Il faut 3 à 6 pièces principales'],
  MU011: [422, 'OUTFIT_COMPOSITION_INVALID', '4 pièces secondaires au maximum'],
  MU012: [422, 'OUTFIT_COMPOSITION_INVALID', 'Il faut au moins un haut, un bas et une paire de chaussures'],
  MU020: [422, 'MUTATION_INHERITED_MISSING', 'Une tenue racine ne peut pas hériter de pièce'],
  MU021: [422, 'MUTATION_INHERITED_MISSING', 'Une mutation garde exactement une pièce du parent'],
  MU022: [422, 'MUTATION_INHERITED_NOT_PRINCIPAL', 'La pièce gardée doit être une pièce principale du parent'],
  MU023: [500, 'INTERNAL_ERROR', 'Erreur interne'],
  MU024: [422, 'MUTATION_TOO_MANY_INHERITED', 'Une seule pièce principale du parent peut survivre'],
  MU030: [409, 'OUTFIT_IMMUTABLE', 'Une tenue publiée est immuable'],
  MU031: [409, 'OUTFIT_IMMUTABLE', 'Une tenue publiée est immuable'],
  MU040: [409, 'DAILY_DROP_CLOSED', 'Cette participation n’est plus possible'],
  MU099: [500, 'INTERNAL_ERROR', 'Erreur interne'],
};

function flatten(err: unknown): string {
  const seen = new Set<unknown>();
  const walk = (v: unknown, depth: number): string => {
    if (v == null || depth > 6 || seen.has(v)) return '';
    if (typeof v !== 'object') return String(v);
    seen.add(v);
    return Object.getOwnPropertyNames(v)
      .map((k) => `${k}=${walk((v as Record<string, unknown>)[k], depth + 1)}`)
      .join(' ');
  };
  return walk(err, 0);
}

/** Convertit une erreur base (Prisma / pg) en Problem, ou null si inconnue. */
export function fromDbError(err: unknown): Problem | null {
  if (err instanceof Problem) return err;
  const text = flatten(err);
  const mu = text.match(/\bMU0\d\d\b/);
  if (mu && MU_MAP[mu[0]]) {
    const [status, code, title] = MU_MAP[mu[0]];
    return new Problem(status, code, title, undefined, undefined, { sqlState: mu[0] });
  }
  // Inscriptions simultanées : la contrainte d'unicité tranche (P2002 / 23505).
  if (/users_email_key|\(`?email`?\)/.test(text) && /P2002|23505|Unique/i.test(text)) return new Problem(409, 'EMAIL_TAKEN', 'Cet e-mail est déjà utilisé');
  if (/profiles_handle_key|\(`?handle`?\)/.test(text) && /P2002|23505|Unique/i.test(text)) return new Problem(409, 'HANDLE_TAKEN', 'Ce pseudo est déjà pris');
  if (text.includes('challenge_entries_pkey')) {
    return new Problem(409, 'DAILY_DROP_ALREADY_ENTERED', 'Tu as déjà participé à ce Drop');
  }
  if (text.includes('outfits_one_mutation_per_parent_uq')) {
    return new Problem(409, 'MUTATION_ALREADY_EXISTS', 'Tu as déjà muté cette tenue');
  }
  return null;
}

@Catch()
export class ProblemFilter implements ExceptionFilter {
  private readonly log = new Logger('Problem');
  catch(exception: unknown, host: ArgumentsHost) {
    const ctx = host.switchToHttp();
    const reply = ctx.getResponse<FastifyReply>();
    const req = ctx.getRequest<FastifyRequest>();
    let p = fromDbError(exception);
    if (!p && exception instanceof HttpException) {
      const status = exception.getStatus();
      const code = status === 404 ? 'NOT_FOUND' : status === 401 ? 'AUTH_REQUIRED' : status === 403 ? 'FORBIDDEN' : status === 400 ? 'VALIDATION_FAILED' : 'HTTP_ERROR';
      p = new Problem(status, code, exception.message);
    }
    if (!p) {
      this.log.error(exception instanceof Error ? exception.stack : String(exception));
      p = new Problem(500, 'INTERNAL_ERROR', 'Erreur interne');
    }
    const body: Record<string, unknown> = {
      type: `/problems/${p.code.toLowerCase().replace(/_/g, '-')}`,
      title: p.title,
      status: p.getStatus(),
      code: p.code,
      instance: req.url,
    };
    if (p.detail) body.detail = p.detail;
    if (p.errors) body.errors = p.errors;
    if (p.extra) Object.assign(body, p.extra);
    if (p.headers) reply.headers(p.headers);
    reply.status(p.getStatus()).header('content-type', 'application/problem+json').send(body);
  }
}
