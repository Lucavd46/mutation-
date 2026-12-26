#!/usr/bin/env bash
# Deux joueurs, deux émulateurs, un seul serveur. Lancé depuis apps/mobile, le premier émulateur étant déjà démarré (emulator-5554).
# Joueur 1 : grand écran. Joueur 2 : écran de 720 × 1280 (360 × 640 dp). Les APK viennent de l'étape précédente ($DUO_APK).
set -euo pipefail
sdk=${ANDROID_HOME:-$ANDROID_SDK_ROOT}; mkdir -p shots
image="system-images;android-34;google_apis;x86_64"
avdmanager=$(ls "$sdk"/cmdline-tools/*/bin/avdmanager | tail -1)

echo "::group::Second émulateur"
echo no | "$avdmanager" create avd --force -n joueur2 --abi google_apis/x86_64 --package "$image" --device pixel_6
nohup "$sdk/emulator/emulator" -avd joueur2 -port 5556 -skin 720x1280 -no-snapshot -no-window -gpu swangle_indirect -noaudio -no-boot-anim -camera-back none > /tmp/emulateur2.log 2>&1 &
trap 'adb -s emulator-5556 emu kill || true' EXIT
for i in $(seq 1 120); do
  [ "$(adb -s emulator-5556 shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break
  [ "$i" = 120 ] && { echo "::error::Le second émulateur ne démarre pas"; tail -40 /tmp/emulateur2.log; exit 1; }
  sleep 3
done
adb -s emulator-5554 shell wm size reset; adb -s emulator-5554 shell wm density reset # réglages restés dans l'AVD en cache (B-067)
adb -s emulator-5556 shell wm density 320
for s in window_animation_scale transition_animation_scale animator_duration_scale; do adb -s emulator-5556 shell settings put global $s 0.0; done
adb devices; adb -s emulator-5554 shell wm size; adb -s emulator-5556 shell wm size
echo "::endgroup::"
adb -s emulator-5554 logcat -v time > /tmp/logcat.txt 2>/dev/null &
adb -s emulator-5556 logcat -v time > /tmp/logcat2.txt 2>/dev/null &

# Le pilote peut rester bloqué après un essai réussi sur l'appareil (CI du 26/12, joueur 1 : 20 minutes d'attente). Le verdict est
# celui de l'appareil : 60 s après son « All tests passed! », on arrête le pilote. Tout autre cas reste un échec.
joueur() {
  local log=/tmp/joueur$1.log fini=0
  timeout 1200 flutter drive --driver=test_driver/integration_test.dart --target=integration_test/duo_flow_test.dart --use-application-binary="$DUO_APK/joueur$1.apk" -d "$2" > "$log" 2>&1 &
  local pilote=$!
  while kill -0 $pilote 2>/dev/null; do
    if grep -qE 'I/flutter .*All tests passed!' "$log"; then fini=$((fini + 1)); fi
    if [ $fini -ge 12 ]; then echo "::warning::Joueur $1 : essai réussi sur l'appareil, pilote bloqué puis arrêté"; kill $pilote; wait $pilote || true; return 0; fi
    sleep 5
  done
  wait $pilote
}
joueur 1 emulator-5554 & un=$!
joueur 2 emulator-5556 & deux=$!
echec=0; wait $un || echec=1; wait $deux || echec=1
for n in 1 2; do echo "::group::Joueur $n"; cat "/tmp/joueur$n.log"; echo "::endgroup::"; done
for n in 1 2; do grep -q "JOUEUR $n : échange vérifié" "/tmp/joueur$n.log" || { echo "::error::Joueur $n n'est pas allé au bout"; echec=1; }; done
exit $echec
