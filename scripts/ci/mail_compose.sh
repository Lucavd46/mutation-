#!/usr/bin/env bash
# Pile `docker compose` démarrée : mot de passe oublié de bout en bout, le message étant lu dans Mailpit comme le ferait une personne.
set -euo pipefail
api=http://127.0.0.1:3000/v1; box=http://127.0.0.1:8025/api/v1
id="mail$(date +%s)"; email="$id@test.invalid"
post() { curl -s -o /tmp/rep.json -w '%{http_code}' -X POST "$api$1" -H 'content-type: application/json' -d "$2"; }
attendu() { [ "$2" = "$3" ] || { echo "::error::$1 : $2 au lieu de $3"; cat /tmp/rep.json; exit 1; }; echo "✓ $1"; }
message() { # objet → identifiant du message
  for _ in $(seq 1 40); do
    m=$(curl -sfG "$box/search" --data-urlencode "query=to:$email subject:\"$1\"" | python3 -c 'import json,sys; print(next((m["ID"] for m in json.load(sys.stdin)["messages"]), ""))')
    [ -n "$m" ] && { echo "$m"; return; }; sleep 0.5
  done
  echo "::error::« $1 » absent de Mailpit" >&2; exit 1
}
for _ in $(seq 1 20); do curl -sf "$box/info" > /dev/null && break; sleep 1; done
attendu "inscription" "$(post /auth/register "{\"email\":\"$email\",\"handle\":\"$id\",\"password\":\"premier-mot-de-passe\",\"birthDate\":\"2000-01-01\",\"acceptedTermsVersion\":\"2026-12\"}")" 201
attendu "demande pour un e-mail inconnu" "$(post /auth/password/forgot '{"email":"personne@test.invalid"}')" 202
attendu "demande de code" "$(post /auth/password/forgot "{\"email\":\"$email\"}")" 202
m=$(message "Ton code MUTATION"); echo "✓ message reçu dans Mailpit"
code=$(curl -sf "$box/message/$m" | python3 -c 'import json,re,sys; print(re.search(r"^([0-9A-Z]{4}-[0-9A-Z]{4})\r?$", json.load(sys.stdin)["Text"], re.M).group(1))')
attendu "code accepté" "$(post /auth/password/reset "{\"email\":\"$email\",\"code\":\"$code\",\"newPassword\":\"second-mot-de-passe\"}")" 204
attendu "code refusé la seconde fois" "$(post /auth/password/reset "{\"email\":\"$email\",\"code\":\"$code\",\"newPassword\":\"troisieme-mot-de-passe\"}")" 422
attendu "ancien mot de passe refusé" "$(post /auth/login "{\"email\":\"$email\",\"password\":\"premier-mot-de-passe\"}")" 401
attendu "nouveau mot de passe accepté" "$(post /auth/login "{\"email\":\"$email\",\"password\":\"second-mot-de-passe\"}")" 200
message "Ton mot de passe MUTATION a changé" > /dev/null; echo "✓ message de sécurité reçu"
n=$(curl -sfG "$box/search" --data-urlencode "query=to:personne@test.invalid" | python3 -c 'import json,sys; print(json.load(sys.stdin)["messages_count"])')
attendu "rien envoyé à l'e-mail inconnu" "$n" 0
