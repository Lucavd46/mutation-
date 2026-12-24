#!/bin/sh
# Démarrage de l'image de test local : secret JWT propre à l'installation, migrations, catalogue, API.
set -e
if [ -z "$JWT_SECRET" ]; then
  f=/data/secrets/jwt
  mkdir -p /data/secrets
  [ -s "$f" ] || (umask 077; node -e "process.stdout.write(require('crypto').randomBytes(48).toString('hex'))" > "$f")
  JWT_SECRET=$(cat "$f"); export JWT_SECRET
fi
npx prisma migrate deploy
node dist/seed/seed.js
exec node dist/main.js
