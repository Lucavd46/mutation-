#!/usr/bin/env bash
# Inscription confirmée par e-mail (D-061) de bout en bout, le message étant lu dans Mailpit comme le ferait une personne.
# Avec Docker : EMAIL_CONFIRMATION=on docker compose up -d --build && scripts/ci/signup_compose.sh
# Ailleurs : API=http://127.0.0.1:3106/v1 BOITE=http://127.0.0.1:8126/api/v1 scripts/ci/signup_compose.sh
set -euo pipefail
api=${API:-http://127.0.0.1:3000/v1}; box=${BOITE:-http://127.0.0.1:8025/api/v1}
id="insc$(date +%s)"; email="$id@test.invalid"; pwd="premier-mot-de-passe"
rep=$(mktemp); trap 'rm -f "$rep"' EXIT
post() { curl -s -o "$rep" -w '%{http_code}' -X POST "$api$1" -H 'content-type: application/json' -d "$2"; }
attendu() { [ "$2" = "$3" ] || { echo "::error::$1 : $2 au lieu de $3"; cat "$rep"; exit 1; }; echo "✓ $1"; }
champ() { python3 -c 'import json,sys
d=json.load(open(sys.argv[1]))
for k in sys.argv[2].split("."): d=d[k]
print(d)' "$rep" "$1"; }
fiche() { echo "{\"email\":\"$1\",\"handle\":\"$2\",\"password\":\"$pwd\",\"birthDate\":\"2000-01-15\",\"acceptedTermsVersion\":\"2026-12\"}"; }
confirmer() { post /auth/register/confirm "{\"email\":\"$email\",\"password\":\"$pwd\",\"code\":\"$1\"}"; }
nombre() { curl -sfG "$box/search" --data-urlencode "query=to:$1" | python3 -c 'import json,sys; print(json.load(sys.stdin)["messages_count"])'; }
message() { # objet, rang attendu (1 = premier reçu) → identifiant du plus récent
  for _ in $(seq 1 40); do
    m=$(curl -sfG "$box/search" --data-urlencode "query=to:$email subject:\"$1\"" | python3 -c 'import json,sys; m=json.load(sys.stdin)["messages"]; print(m[0]["ID"] if len(m)>=int(sys.argv[1]) else "")' "$2")
    [ -n "$m" ] && { echo "$m"; return; }; sleep 0.5
  done
  echo "::error::« $1 » (n° $2) absent de Mailpit" >&2; exit 1
}
code() { curl -sf "$box/message/$1" | python3 -c 'import json,re,sys; print(re.search(r"^([0-9A-Z]{4}-[0-9A-Z]{4})\r?$", json.load(sys.stdin)["Text"], re.M).group(1))'; }
objet="Ton code d'inscription MUTATION"

for _ in $(seq 1 20); do curl -sf "$box/info" > /dev/null && break; sleep 1; done
attendu "inscription : code demandé (EMAIL_CONFIRMATION=on ?)" "$(post /auth/register "$(fiche "$email" "$id")")" 202
libre=$(cat "$rep")
m=$(message "$objet" 1); premier=$(code "$m"); echo "✓ code reçu dans Mailpit"
attendu "pas encore de compte" "$(post /auth/login "{\"email\":\"$email\",\"password\":\"$pwd\"}")" 401
attendu "code faux refusé" "$(confirmer 0000-0000)" 422
attendu "renvoi" "$(post /auth/register/resend "{\"email\":\"$email\"}")" 202
m=$(message "$objet" 2); second=$(code "$m"); echo "✓ second code reçu"
attendu "premier code remplacé" "$(confirmer "$premier")" 422
attendu "second code accepté" "$(confirmer "$second")" 201
attendu "adresse confirmée" "$(champ me.emailVerified)" True
jeton=$(champ tokens.accessToken)
attendu "session ouverte" "$(curl -s -o "$rep" -w '%{http_code}' "$api/me" -H "authorization: Bearer $jeton")" 200
attendu "code refusé la seconde fois" "$(confirmer "$second")" 422
attendu "connexion" "$(post /auth/login "{\"email\":\"$email\",\"password\":\"$pwd\"}")" 200
attendu "adresse déjà prise : même code HTTP" "$(post /auth/register "$(fiche "$email" "${id}b")")" 202
attendu "adresse déjà prise : même réponse" "$(cat "$rep")" "$libre"
m=$(message "Tu as déjà un compte MUTATION" 1); echo "✓ propriétaire prévenu"
if code "$m" 2> /dev/null; then echo "::error::ce message contient un code"; exit 1; fi; echo "✓ sans code"
attendu "aucun autre message" "$(nombre "$email")" 3
