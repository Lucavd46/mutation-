#!/usr/bin/env bash
# Récit A → B → A avec un troisième compte bloqué, sur deux émulateurs déjà démarrés et une seule API (port 3000). Lancé depuis apps/mobile.
# emulator-5554 : joueur A, grand écran. emulator-5556 : joueur B, puis joueur C, écran de 720 × 1280 en densité 320 (360 × 640 dp).
# Sans KVM (ordinateur sans virtualisation) : ANDROID_I_WANT_MY_TCG=yes emulator … -accel off, lent mais complet.
# Les captures passent par scripts/collect_shots.py, à lancer avant depuis la racine.
set -euo pipefail
apk=${1:-/tmp/mutation-recit}; duo=$(date +%s | tail -c 7); mkdir -p "$apk"
for j in 1 2 3; do
  flutter build apk --profile --target-platform android-x64 --target integration_test/story_flow_test.dart \
    --dart-define=API_BASE_URL=http://10.0.2.2:3000 --dart-define=SHOTS_ON_RUNNER=true --dart-define=SHOTS_PLEIN=true \
    --dart-define=JOUEUR=$j --dart-define=DUO="$duo"
  cp build/app/outputs/flutter-apk/app-profile.apk "$apk/recit$j.apk"
done
joueur() { # le verdict est celui de l'appareil : le pilote peut rester bloqué après un essai réussi (B-083)
  local log="$apk/recit$1.log" fini=0
  timeout 2400 flutter drive --profile --driver=test_driver/integration_test.dart --target=integration_test/story_flow_test.dart \
    --use-application-binary="$apk/recit$1.apk" -d "$2" --no-dds > "$log" 2>&1 & local p=$!
  while kill -0 $p 2>/dev/null; do
    grep -qE 'All tests passed!|Some tests failed' "$log" && fini=$((fini + 1))
    [ $fini -ge 12 ] && { kill $p; break; }
    sleep 5
  done
  wait $p 2>/dev/null || true
  grep -q "RÉCIT $1 : vérifié" "$log" && grep -q 'All tests passed!' "$log" && echo "Joueur $1 : réussi" || { echo "Joueur $1 : échec, voir $log"; return 1; }
}
joueur 1 emulator-5554 & a=$!
echec=0; joueur 2 emulator-5556 || echec=1; joueur 3 emulator-5556 || echec=1; wait $a || echec=1
exit $echec
