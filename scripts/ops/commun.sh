# Fonctions communes à sauvegarde.sh et restauration.sh. Ne se lance pas seul.
# MODE=docker (par défaut) : pile `docker compose` du dépôt, à lancer depuis la racine du dépôt.
# MODE=pg : PostgreSQL joignable directement, réglé par les variables standard PGHOST, PGPORT, PGUSER, PGPASSWORD,
#           PGDATABASE ; photos dans UPLOAD_DIR et, facultatif, secret dans SECRETS_DIR.
# Ces scripts n'effacent aucun fichier.
set -euo pipefail
umask 077                      # une sauvegarde contient des adresses e-mail et des photos
export MSYS_NO_PATHCONV=1      # Git Bash sous Windows : ne pas transformer /data en C:/…/data
export LC_ALL=C                # même ordre de tri partout
MODE=${MODE:-docker}
DC=${DC:-docker compose}       # ex. DC="docker compose -f docker-compose.yml -f docker-compose.beta.yml"

dit()    { printf '%s\n' "$*"; }
erreur() { printf 'ERREUR : %s\n' "$*" >&2; exit 1; }

case "$MODE" in
  docker)
    BASE=${BASE:-mutation}; DBUSER=${DBUSER:-mutation}
    # Socket locale du conteneur : aucun mot de passe à fournir ni à afficher.
    db()   { $DC exec -T -e PGUSER="$DBUSER" db "$@"; }
    data() { $DC run --rm -T --no-deps --entrypoint "$1" api "${@:2}"; }
    UP=/data/uploads; SEC=/data/secrets ;;
  pg)
    BASE=${BASE:-${PGDATABASE:?PGDATABASE manquant}}
    db()   { "$@"; }
    data() { "$@"; }
    UP=${UPLOAD_DIR:?UPLOAD_DIR manquant}; SEC=${SECRETS_DIR:-} ;;
  *) erreur "MODE doit valoir docker ou pg" ;;
esac
[[ $BASE =~ ^[a-z_][a-z0-9_]{0,30}$ ]] || erreur "nom de base refusé : $BASE"

sql() { db psql -X -v ON_ERROR_STOP=1 -At -d "$1" -c "$2" < /dev/null | tr -d '\r'; }   # base, requête

# Nombre exact de lignes de chaque table : « table nombre ».
compte_lignes() {
  sql "$1" "SELECT table_name || ' ' || (xpath('/row/n/text()', query_to_xml(format('SELECT count(*) AS n FROM public.%I', table_name), false, true, '')))[1]
              FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE' ORDER BY table_name COLLATE \"C\""
}
