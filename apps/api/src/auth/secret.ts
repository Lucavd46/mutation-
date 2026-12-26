/** Secret de signature des jetons, aussi utilisé pour le HMAC des codes de réinitialisation. */
export function jwtSecret(): string {
  const s = process.env.JWT_SECRET;
  if (s && s.length >= 32) return s;
  if (!['development', 'test', undefined].includes(process.env.NODE_ENV)) throw new Error('JWT_SECRET (≥ 32 caractères) obligatoire hors développement');
  return 'dev-only-secret-not-for-production-0000';
}
