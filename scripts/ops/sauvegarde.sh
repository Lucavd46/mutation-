#!/usr/bin/env bash
# Sauvegarde complète de MUTATION : base PostgreSQL, photos importées, secret JWT.
#   scripts/ops/sauvegarde.sh DOSSIER
# Chiffrement, obligatoire si la copie quitte la machine : CLE_AGE=age1… (clé PUBLIQUE, https://age-encryption.org).
# Les données sont alors chiffrées à la volée. La clé privée ne doit jamais se trouver sur le serveur.
# Rien n'est effacé : les sauvegardes de plus de 35 jours sont signalées, à supprimer à la main
# (docs/ARCHITECTURE.md §9.2 : au-delà, des comptes effacés y survivraient trop longtemps).
. "$(dirname "$0")/commun.sh"

DEST=${1:-}; { [ -n "$DEST" ] && [[ $DEST != -* ]]; } || erreur "usage : sauvegarde.sh DOSSIER"
EXT=; scelle() { cat; }
if [ -n "${CLE_AGE:-}" ]; then
  command -v age > /dev/null || erreur "CLE_AGE fournie mais « age » n'est pas installé"
  printf '' | age -r "$CLE_AGE" > /dev/null || erreur "CLE_AGE refusée"
  EXT=.age; scelle() { age -r "$CLE_AGE"; }
fi

mkdir -p "$DEST"
NOM=mutation-$(date -u +%Y%m%dT%H%M%SZ)
TMP="$DEST/$NOM.INCOMPLETE"     # renommée à la fin : une sauvegarde interrompue ne ressemble jamais à une vraie
mkdir "$TMP"                    # échoue si elle existe déjà
trap 'printf "ERREUR : sauvegarde interrompue. %s est inutilisable, à supprimer.\n" "$TMP" >&2' EXIT

dit "1/3 Base « $BASE »"
compte_lignes "$BASE" > "$TMP/lignes.txt"
grep -q '^users ' "$TMP/lignes.txt" || erreur "« $BASE » ne contient pas la table users"
# La base d'abord, les photos ensuite : une photo ajoutée entre les deux est en trop, jamais manquante.
db pg_dump -Fc --no-owner --no-privileges -d "$BASE" < /dev/null | scelle > "$TMP/base.dump$EXT"
if [ -z "$EXT" ]; then db pg_restore --list < "$TMP/base.dump" > /dev/null; fi

dit "2/3 Photos importées et secret"
data sh -c 'mkdir -p "$1" && tar -C "$1" --exclude="./.avant-*" --exclude="./.neuf-*" -cf - .' _ "$UP" < /dev/null | scelle > "$TMP/uploads.tar$EXT"
if [ -n "$SEC" ] && [ "$(data sh -c '[ -s "$1/jwt" ] && echo oui || echo non' _ "$SEC" < /dev/null | tr -d '\r')" = oui ]; then
  data cat "$SEC/jwt" < /dev/null | scelle > "$TMP/jwt$EXT"
else dit "    pas de fichier de secret : s'il est dans .env, le garder dans un gestionnaire de mots de passe"; fi

{ echo "date $(date -u +%Y-%m-%dT%H:%M:%SZ)"; echo "base $BASE"
  echo "migration $(sql "$BASE" "SELECT migration_name FROM _prisma_migrations WHERE finished_at IS NOT NULL ORDER BY migration_name DESC LIMIT 1")"
  echo "photos $(sql "$BASE" "SELECT count(*) FROM uploads WHERE status = 'READY' AND storage_key LIKE 'u/%'")"
} > "$TMP/manifeste.txt"
( cd "$TMP" && sha256sum -- * > SHA256SUMS )
mv -- "$TMP" "$DEST/$NOM"; trap - EXIT
dit "3/3 Terminé : $DEST/$NOM ($(du -sh "$DEST/$NOM" | cut -f1))"
[ -n "$EXT" ] || dit "ATTENTION : non chiffrée (CLE_AGE absente). Ne pas l'envoyer hors de cette machine."

VIEUX=$(find "$DEST" -mindepth 1 -maxdepth 1 -type d -name 'mutation-*Z' -mtime +34)
[ -z "$VIEUX" ] || { dit "À SUPPRIMER, plus de 35 jours :"; dit "$VIEUX"; }
