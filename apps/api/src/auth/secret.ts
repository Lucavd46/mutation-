/** Secret de signature des jetons, aussi utilisé pour le HMAC des codes de réinitialisation. */
export function jwtSecret(): string {
  const s = process.env.JWT_SECRET;
  if (s && s.length >= 32) return s;
  // Un secret trop court était remplacé sans rien dire par celui du dépôt, qui est public (B-070).
  if (s) throw new Error('JWT_SECRET doit faire au moins 32 caractères. Laisse-le vide pour en créer un automatiquement avec Docker.');
  if (!['development', 'test', undefined].includes(process.env.NODE_ENV)) throw new Error('JWT_SECRET (≥ 32 caractères) obligatoire hors développement');
  return 'dev-only-secret-not-for-production-0000';
}
