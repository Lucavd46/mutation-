import { randomBytes } from 'node:crypto';

/** Essais seulement : tirée au démarrage, jamais écrite nulle part. */
const testSecret = randomBytes(48).toString('hex');

/**
 * Secret de signature des jetons, aussi utilisé pour le HMAC des codes de réinitialisation.
 * Aucune valeur de secours : le dépôt est public, une clé qui y serait écrite ouvrirait tous les comptes (B-070, B-101).
 */
export function jwtSecret(): string {
  const s = process.env.JWT_SECRET;
  if (s && s.length >= 32) return s;
  if (s) throw new Error('JWT_SECRET doit faire au moins 32 caractères. Laisse-le vide pour en créer un automatiquement avec Docker.');
  if (process.env.NODE_ENV === 'test') return testSecret;
  throw new Error('JWT_SECRET manquant. Docker en crée un tout seul. Sans Docker, dans apps/api :\n'
    + '  echo "JWT_SECRET=$(node -e "console.log(require(\'crypto\').randomBytes(48).toString(\'hex\'))")" >> .env\n'
    + 'puis relance avec : node --env-file=.env dist/main.js');
}
