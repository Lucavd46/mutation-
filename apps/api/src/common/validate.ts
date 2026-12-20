import { badRequest, FieldError } from './problem';

/** Validation minimale côté serveur (en attendant Ajv compilé depuis openapi.yaml, D-017 — voir BUGS.md). */
export class V {
  private errors: FieldError[] = [];
  constructor(private readonly body: any) {
    if (body == null || typeof body !== 'object') this.errors.push({ field: '', code: 'BODY_REQUIRED' });
  }
  str(field: string, opts: { min?: number; max?: number; pattern?: RegExp; optional?: boolean } = {}): string | undefined {
    const v = this.body?.[field];
    if (v === undefined || v === null) {
      if (!opts.optional) this.errors.push({ field, code: 'REQUIRED' });
      return undefined;
    }
    if (typeof v !== 'string') { this.errors.push({ field, code: 'TYPE' }); return undefined; }
    if (opts.min !== undefined && v.length < opts.min) this.errors.push({ field, code: 'TOO_SHORT' });
    if (opts.max !== undefined && v.length > opts.max) this.errors.push({ field, code: 'TOO_LONG' });
    if (opts.pattern && !opts.pattern.test(v)) this.errors.push({ field, code: 'PATTERN' });
    return v;
  }
  add(field: string, code: string) { this.errors.push({ field, code }); }
  done() { if (this.errors.length) throw badRequest(this.errors); }
}

export const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export const HANDLE_RE = /^[a-z0-9](?:[a-z0-9._]{1,22}[a-z0-9])$/;
