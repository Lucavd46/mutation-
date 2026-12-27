#!/usr/bin/env bash
# Tests sur l'émulateur Android de la CI, avec la vraie API et PostgreSQL. Lancé depuis apps/mobile.
# Les captures arrivent dans apps/mobile/shots via scripts/collect_shots.py (boucle locale du runner).
# Usage : android_e2e.sh parcours | petit. « petit » attend un émulateur dont l'écran fait réellement 720 × 1280 :
# réduit avec `wm size`, l'émulateur s'arrêtait en pleine tournée (B-058).
set -euo pipefail
partie=${1:?parcours ou petit}
api=http://10.0.2.2:3000
e2e() { flutter test "$1" --dart-define=API_BASE_URL=$api --dart-define=SHOTS_ON_RUNNER=true --reporter expanded "${@:2}"; pkill -f GradleDaemon || true; } # Gradle peut garder 8 Go, à côté de l'émulateur
ecran() { adb shell wm size "$1"; adb shell wm density "$2"; sleep 2; adb shell wm size; adb shell wm density; }
capture() { adb exec-out screencap -p > "shots/$1.png"; }
mkdir -p shots
adb logcat -v time > /tmp/logcat.txt 2>/dev/null & # joint en cas d'échec : l'émulateur s'arrête parfois sans rien dire (B-058)

if [ "$partie" = parcours ]; then
# 1. Application telle qu'elle est distribuée : compilation release, installée puis ouverte.
echo "::group::APK release : installation et démarrage"
ORG_GRADLE_PROJECT_allowCleartext=true flutter build apk --release --target-platform android-x64 --dart-define=API_BASE_URL=$api
ecran 1080x2340 420
adb install -r build/app/outputs/flutter-apk/app-release.apk
paquet=$(adb shell pm list packages | tr -d '\r' | sed -n 's/^package://p' | grep -i mutation | head -1)
adb logcat -c
adb shell monkey -p "$paquet" -c android.intent.category.LAUNCHER 1
sleep 15
capture 00-release-demarrage
adb shell pidof "$paquet" || { echo "::error::L'APK release ne reste pas ouvert"; adb logcat -d | tail -80; exit 1; }
if adb logcat -d | grep -E "FATAL EXCEPTION|E flutter "; then echo "::error::Erreur au démarrage de l'APK release"; exit 1; fi
adb shell dumpsys gfxinfo "$paquet" | sed -n '1,40p' || true
adb uninstall "$paquet"
echo "::endgroup::"

# 2. Parcours complets : compte, tenue, mutation entre comptes, trois générations, arbre, notifications, puis fil, affiche, code, jeu et suppression du compte.
e2e integration_test/app_flow_test.dart
e2e integration_test/social_flow_test.dart
e2e integration_test/discovery_flow_test.dart

# 3. Tous les écrans, au format du Galaxy A56 (1080 × 2340) puis sur un petit écran (360 × 640 dp).
e2e integration_test/screens_tour_test.dart --dart-define=SCREEN_FORMAT=appareil --dart-define=SHOTS_PREFIX=a56-

# 4. Robustesse : double appui, coupures réseau, erreurs 500, changement de compte, relance hors ligne.
e2e integration_test/resilience_test.dart

# 4 bis. Première vague (0.9.0) : premier essai guidé d'un invité, trois looks, deux variantes, réponse réseau perdue.
e2e integration_test/first_wave_test.dart

# 5. Ce que feront les premiers testeurs : catalogue, dressing, publication, Drop et son relais, jeu, réglages.
#    Au format d'origine de l'émulateur (1080 × 2400), qu'aucun autre essai ne couvre.
adb shell wm size reset; adb shell wm density reset; sleep 2; adb shell wm size
e2e integration_test/beta_flow_test.dart
exit 0
fi

# Une taille imposée par un essai précédent peut rester dans l'AVD en cache : la tournée se faisait alors en 1080 × 2340 (B-067).
adb shell wm size reset; adb shell wm density 320; sleep 2
taille=$(adb shell wm size | tr -d '\r'); echo "$taille"; adb shell wm density
[ "$taille" = 'Physical size: 720x1280' ] || { echo "::error::L'écran de l'émulateur ne fait pas 720x1280"; exit 1; }
e2e integration_test/screens_tour_test.dart --dart-define=SCREEN_FORMAT=appareil --dart-define=SHOTS_PREFIX=petit-
