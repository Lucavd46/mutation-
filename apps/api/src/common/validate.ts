import { badRequest, FieldError, Problem } from './problem';

/** PostgreSQL refuse le caractère NUL dans un texte : à rejeter ici, sinon erreur 500. */
const hasNul = (s: string) => s.includes('\u0000');

/** Validation minimale côté serveur (en attendant Ajv compilé depuis openapi.yaml, D-017 — voir BUGS.md). */
export class V {
  private errors: FieldError[] = [];
  constructor(private readonly body: any) {
    if (body == null || typeof body !== 'object') this.errors.push({ field: '', code: 'BODY_REQUIRED' });
  }
  str(field: string, opts: { min?: number; max?: number; pattern?: RegExp; optional?: boolean; trim?: boolean } = {}): string | undefined {
    let v = this.body?.[field];
    if (v === undefined || v === null) {
      if (!opts.optional) this.errors.push({ field, code: 'REQUIRED' });
      return undefined;
    }
    if (typeof v !== 'string') { this.errors.push({ field, code: 'TYPE' }); return undefined; }
    if (hasNul(v)) { this.errors.push({ field, code: 'INVALID_CHARACTER' }); return undefined; }
    if (opts.trim) v = v.trim();
    if (opts.min !== undefined && v.length < opts.min) this.errors.push({ field, code: 'TOO_SHORT' });
    if (opts.max !== undefined && v.length > opts.max) this.errors.push({ field, code: 'TOO_LONG' });
    if (opts.pattern && !opts.pattern.test(v)) this.errors.push({ field, code: 'PATTERN' });
    return v;
  }
  add(field: string, code: string) { this.errors.push({ field, code }); }
  done() { if (this.errors.length) throw badRequest(this.errors); }
}

export const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
/** Deux points de suite : refusés aussi par la base (profiles_handle_chk). */
export const HANDLE_RE = /^(?!.*\.\.)[a-z0-9](?:[a-z0-9._]{1,22}[a-z0-9])$/;
export const SLUG_RE = /^[a-z0-9]+(?:[-_][a-z0-9]+)*$/;

/** Paramètre d'URL texte. Un paramètre répété arrive en tableau : refusé. */
export function queryStr(field: string, raw: unknown): string | undefined {
  if (raw === undefined || raw === '') return undefined;
  if (typeof raw !== 'string') throw badRequest([{ field, code: 'TYPE' }]);
  if (hasNul(raw)) throw badRequest([{ field, code: 'INVALID_CHARACTER' }]);
  return raw;
}

/** Paramètre d'URL entier, ramené dans [min, max]. Tout ce qui n'est pas un entier est refusé. */
export function queryInt(field: string, raw: unknown, dflt: number, min: number, max: number): number {
  const s = queryStr(field, raw);
  if (s === undefined) return dflt;
  if (!/^-?\d{1,9}$/.test(s)) throw badRequest([{ field, code: 'INTEGER' }]);
  return Math.min(Math.max(Number(s), min), max);
}

export const invalidCursor = () => new Problem(400, 'CURSOR_INVALID', 'Curseur invalide');

/** Date d'un curseur, bornée à ce que PostgreSQL accepte. */
export function cursorDate(raw: string): Date {
  const d = new Date(raw);
  if (Number.isNaN(d.getTime()) || d.getUTCFullYear() < 1970 || d.getUTCFullYear() > 9999) throw invalidCursor();
  return d;
}

/** Curseur opaque (date, id), stable pour un tri décroissant. */
export const encodeCursor = (d: Date, id: string) => Buffer.from(`${d.toISOString()}|${id}`).toString('base64url');
export function decodeCursor(raw: unknown): { at: Date; id: string } | null {
  if (raw === undefined || raw === '') return null;
  if (typeof raw !== 'string') throw invalidCursor();
  const [at, id] = Buffer.from(raw, 'base64url').toString().split('|');
  if (!id || !UUID_RE.test(id)) throw invalidCursor();
  return { at: cursorDate(at), id };
}
