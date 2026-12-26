import { createHmac, randomInt, timingSafeEqual } from 'node:crypto';
import type { Rule } from '../common/rate-limit';
import { jwtSecret } from './secret';

/** Codes reçus par e-mail (D-055) : mot de passe oublié et confirmation d'inscription suivent les mêmes règles. */
const MIN = 60_000;
export const CODE_MIN = 15;
export const CODE_ATTEMPTS = 5;
/** Sans I, L, O, U : rien à confondre en recopiant le code. 32^8 = 40 bits, et 5 essais. */
const ALPHABET = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
/** Une adresse ne se fait pas inonder, et le quota quotidien du fournisseur ne s'épuise pas sur une seule (D-060). Tous messages à code confondus. */
export const CODES_PER_DAY: Rule = { name: 'mail-codes-day', max: 10, windowMs: 24 * 60 * MIN, by: 'ip' };

export const newCode = () => Array.from({ length: 8 }, () => ALPHABET[randomInt(ALPHABET.length)]).join('');
export const showCode = (code: string) => `${code.slice(0, 4)}-${code.slice(4)}`;
export const codeExpiry = () => new Date(Date.now() + CODE_MIN * MIN);
const normalize = (raw: string) => raw.toUpperCase().replace(/[^0-9A-Z]/g, '').replace(/O/g, '0').replace(/[IL]/g, '1');
/** `purpose` et `owner` font partie du calcul : un code ne sert ni ailleurs, ni pour quelqu'un d'autre. */
export const codeHash = (purpose: 'reset' | 'signup', owner: string, code: string) =>
  createHmac('sha256', jwtSecret()).update(`${purpose}:${owner}:${normalize(code)}`).digest('hex');
export const sameHash = (a: string, b: string) => timingSafeEqual(Buffer.from(a), Buffer.from(b));
