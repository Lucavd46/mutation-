#!/usr/bin/env bash
# Restauration d'une sauvegarde de sauvegarde.sh.
#   scripts/ops/restauration.sh SAUVEGARDE                    vérifie et décrit, ne change rien
#   scripts/ops/restauration.sh SAUVEGARDE --essai            restaure dans une base d'essai à part : contrôle mensuel
#   scripts/ops/restauration.sh SAUVEGARDE --remplacer BASE   remplace vraiment (écrire le nom de la base vaut confirmation)
# Rien n'est écrasé : la base et les photos en place sont mises de côté, et le script dit comment revenir en arrière.
# Sauvegarde chiffrée : CLE_AGE_PRIVEE=/chemin/cle.txt
. "$(dirname "$0")/commun.sh"

SRC=${1:-}; ACTION=${2:-}
[ -d "$SRC" ] || erreur "usage : restauration.sh SAUVEGARDE [--essai | --remplacer NOM_DE_LA_BASE]"
[[ $SRC != *.INCOMPLETE* ]] || erreur "cette sauvegarde a été interrompue"
case "$ACTION" in ''|--essai) ;;
  --remplacer) [ "${3:-}" = "$BASE" ] || erreur "refusé : pour confirmer, écrire exactement --remplacer $BASE" ;;
  *) erreur "option inconnue : $ACTION" ;;
esac

dit "Vérification de $SRC"
( cd "$SRC" && sha256sum --quiet -c SHA256SUMS ) || erreur "sauvegarde abîmée ou modifiée"
while IFS= read -r l; do dit "    $l"; done < "$SRC/manifeste.txt"
[ -n "$ACTION" ] || { dit "Intègre. Rien n'a été changé. Suite : --essai, ou --remplacer $BASE"; exit 0; }

a()  { [ -f "$SRC/$1" ] || [ -f "$SRC/$1.age" ]; }
lit() { # contenu en clair, en flux : aucune copie déchiffrée sur le disque
  if [ -f "$SRC/$1" ]; then cat "$SRC/$1"; else age -d -i "${CLE_AGE_PRIVEE:?sauvegarde chiffrée : CLE_AGE_PRIVEE manquante}" "$SRC/$1.age"; fi
}
connexions() { sql postgres "SELECT count(*) FROM pg_stat_activity WHERE datname = '$BASE'"; }
if [ "$ACTION" = --remplacer ] && [ "$MODE" = pg ] && [ "$(connexions)" != 0 ]; then erreur "des programmes utilisent « $BASE » : arrêter l'API d'abord. Rien n'a été changé."; fi
{ a base.dump && a uploads.tar; } || erreur "sauvegarde incomplète"
PHOTOS=$(lit uploads.tar | tar -tf -) || erreur "archive des photos illisible"

QUAND=$(date -u +%y%m%d%H%M%S); NEUVE=${BASE}_restauree_$QUAND
dit "Restauration dans une base neuve « $NEUVE »"
sql postgres "CREATE DATABASE \"$NEUVE\" TEMPLATE template0 ENCODING 'UTF8'" > /dev/null
lit base.dump | db pg_restore --no-owner --no-privileges --exit-on-error --single-transaction -d "$NEUVE" ||
  erreur "restauration impossible. « $BASE » n'a pas été touchée ; « $NEUVE » est à supprimer."
sql "$NEUVE" "ANALYZE" > /dev/null
AVANT=$(tr -d '\r' < "$SRC/lignes.txt"); APRES=$(compte_lignes "$NEUVE")
if [ "$AVANT" = "$APRES" ]; then dit "    $(wc -l <<< "$APRES") tables, mêmes nombres de lignes"
else dit "    écarts (normaux si l'API écrivait pendant la sauvegarde) :"; diff <(echo "$AVANT") <(echo "$APRES") || true; fi
ABSENTES=$(comm -23 <(sql "$NEUVE" "SELECT './' || storage_key FROM uploads WHERE status = 'READY' AND storage_key LIKE 'u/%'" | sort) <(sort <<< "$PHOTOS"))
if [ -z "$ABSENTES" ]; then dit "    toutes les photos référencées sont dans l'archive"
else dit "    PHOTOS ABSENTES de l'archive :"; dit "$ABSENTES"; fi

if [ "$ACTION" = --essai ]; then
  dit "ESSAI RÉUSSI. « $BASE » et les photos n'ont pas été touchées."
  dit "« $NEUVE » contient des données personnelles, à supprimer après contrôle : DROP DATABASE \"$NEUVE\";"
  exit 0
fi

# --- Remplacement ---------------------------------------------------------------------------------------------------
ANCIENNE=${BASE}_avant_$QUAND; ETAPE="Rien n'a été remplacé."
retour() { dit "Retour en arrière, API arrêtée : renommer « $BASE », puis « $ANCIENNE » en « $BASE », et remettre le contenu de $UP/.avant-$QUAND dans $UP."; }
arret() { # toute sortie avant la fin, quelle qu'en soit la cause
  local c=$?; [ $c = 0 ] && return
  { dit "INTERROMPU. $ETAPE"; dit "Rien n'a été effacé. La base « $NEUVE » et le dossier $UP/.neuf-$QUAND, s'ils existent encore, sont des copies de travail."
    [ "$MODE" != docker ] || dit "L'API est restée arrêtée. Si rien n'a été remplacé, la relancer : $DC start api"; } >&2
}
trap arret EXIT
if [ "$MODE" = docker ]; then dit "Arrêt de l'API"; $DC stop api; fi
N=$(connexions)
[ "$N" = 0 ] || erreur "$N connexion(s) ouvertes sur « $BASE » : arrêter l'API d'abord."

EXISTE=$(sql postgres "SELECT 1 FROM pg_database WHERE datname = '$BASE'"); REVENUS=
if [ -n "$EXISTE" ] && [ -n "$(sql "$BASE" "SELECT to_regclass('public.users')")" ]; then
  # Droit à l'effacement : un compte supprimé APRÈS la sauvegarde ne doit pas revivre en silence.
  ACTIFS="SELECT id FROM users WHERE status <> 'PENDING_DELETION' AND NOT is_demo"
  REVENUS=$(comm -13 <(sql "$BASE" "$ACTIFS" | sort) <(sql "$NEUVE" "$ACTIFS" | sort) | sed 's/^/compte /')
  # Même chose pour ce qui a été retiré depuis : tenue effacée ou masquée, photo modérée ou retirée, compte suspendu.
  VISIBLES="SELECT 'tenue ' || id FROM outfits WHERE status = 'PUBLISHED' AND deleted_at IS NULL AND NOT is_demo
            UNION ALL SELECT 'piece ' || id FROM garments WHERE status IN ('ACTIVE', 'HIDDEN') AND image_upload_id IS NOT NULL
            UNION ALL SELECT 'suspendu ' || id FROM users WHERE status <> 'SUSPENDED' AND NOT is_demo"
  REVENUS=$(printf '%s\n' "$REVENUS" "$(comm -13 <(sql "$BASE" "$VISIBLES" | sort) <(sql "$NEUVE" "$VISIBLES" | sort))" | sed '/^$/d')
fi
# Une session fermée ou un mot de passe changé depuis la sauvegarde : tout le monde se reconnecte.
sql "$NEUVE" "UPDATE sessions SET revoked_at = now() WHERE revoked_at IS NULL" > /dev/null

dit "Photos, d'abord dans un dossier à part"
lit uploads.tar | data sh -c 'set -e; mkdir -p "$1/.neuf-$2"; tar -C "$1/.neuf-$2" -xf - --no-same-owner' _ "$UP" "$QUAND"
if [ -n "$SEC" ] && a jwt; then
  # Un secret déjà en place est gardé : le changer invaliderait seulement les jetons d'accès (15 min) et les codes en cours.
  lit jwt | data sh -c 'mkdir -p "$1"; if [ -s "$1/jwt" ]; then cat > /dev/null; echo "    secret en place conservé"; else umask 077; cat > "$1/jwt"; echo "    secret restauré"; fi' _ "$SEC"
fi

dit "Échange des bases, puis des photos"
ETAPE="L'échange avait commencé. Si « $ANCIENNE » existe et que « $BASE » n'existe plus, renommer « $ANCIENNE » en « $BASE »."
[ -z "$EXISTE" ] || sql postgres "ALTER DATABASE \"$BASE\" RENAME TO \"$ANCIENNE\"" > /dev/null
sql postgres "ALTER DATABASE \"$NEUVE\" RENAME TO \"$BASE\"" > /dev/null
ETAPE="La base est remplacée, pas toutes les photos : finir de déplacer $UP/.neuf-$QUAND dans $UP, ou revenir en arrière. $(retour)"
data sh -c 'set -e; mkdir -p "$1/.avant-$2"; cd "$1"
  for f in *; do [ -e "$f" ] || continue; mv -- "$f" ".avant-$2/"; done
  for f in ".neuf-$2"/*; do [ -e "$f" ] || continue; mv -- "$f" ./; done; rmdir ".neuf-$2"' _ "$UP" "$QUAND" < /dev/null

if [ -n "$REVENUS" ]; then
  LISTE=a-retirer-de-nouveau-$QUAND.txt; echo "$REVENUS" > "$LISTE"
  dit "ATTENTION : $(wc -l < "$LISTE") élément(s) supprimés, masqués ou suspendus depuis la sauvegarde sont redevenus visibles. Liste : $LISTE"
  dit "L'API reste arrêtée. Les retirer de nouveau (docs/MODERATION.md) avant de rouvrir, puis la démarrer."
elif [ "$MODE" = docker ]; then $DC start api; fi
dit "TERMINÉ."
[ -z "$EXISTE" ] || retour
[ -z "$EXISTE" ] || dit "Quand tout est vérifié, supprimer « $ANCIENNE » et .avant-$QUAND : ils contiennent des données personnelles."
