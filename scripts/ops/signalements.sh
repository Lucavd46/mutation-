#!/usr/bin/env bash
# Signalements ouverts, du plus ancien au plus récent. Lecture seule : ce script ne modifie rien.
#   scripts/ops/signalements.sh
# Agir sur un signalement : docs/MODERATION.md. Mêmes réglages que sauvegarde.sh (MODE, DC, PG*).
MODE=${MODE:-docker}
[ "$MODE" = docker ] || : "${UPLOAD_DIR:=/inutile}"   # commun.sh l'exige, ce script n'y touche pas
. "$(dirname "$0")/commun.sh"

N=$(sql "$BASE" "SELECT count(*) FROM reports WHERE status = 'OPEN'")
dit "$N signalement(s) ouvert(s)"
[ "$N" = 0 ] && exit 0
# Mineurs d'abord. to_json échappe tout caractère de contrôle : ces textes viennent d'inconnus.
sql "$BASE" "SELECT to_char(created_at AT TIME ZONE 'Europe/Paris', 'DD/MM HH24:MI') || '  ' || reason || '  ' || target_type || '  ' || target_id
                    || E'\n    signalement ' || id || COALESCE(E'\n    précisions ' || to_json(left(details, 500))::text, '')
                    || COALESCE(E'\n    copie ' || left(snapshot::text, 700), '')
               FROM reports WHERE status = 'OPEN' ORDER BY (reason = 'MINOR_SAFETY') DESC, created_at LIMIT 200"
