# MUTATION — app Android (`apps/mobile`)

Flutter 3.50.3 / Dart 3.14, Riverpod 3, GoRouter, Dio, stockage des jetons dans le Keystore (`flutter_secure_storage`).
Direction visuelle D-072 : tout le thème est dans `lib/core/theme.dart` (clair, sombre, comme le téléphone), police Inter embarquée (licence OFL, `assets/fonts/OFL-Inter.txt`). Logo : `docs/brand/`. Modèles 3D : `scripts/brand3d/`.

Écrans : bienvenue (avec réglage de l'adresse du serveur), inscription (âge, 3 univers, CGU), connexion, fil vertical, Fit Builder (catalogue par famille, flat lay automatique, règle D-002 en direct), mutation (garder 1 pièce puis composer), Fashion DNA (arbre complet zoomable, chemin surligné, statistiques), profil.

## Lancer

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000     # émulateur Android, API sur le PC
flutter build apk --release                                       # APK (API par défaut : 10.0.2.2:3000)
```

Sur un **téléphone réel** : lancer l'API sur le PC (`apps/api`), mettre le téléphone sur le même Wi-Fi, puis dans l'app : écran d'accueil → « SERVEUR : … » → `http://<IP du PC>:3000` → « Tester et enregistrer ». Le pare-feu Windows doit autoriser le port 3000.

## Tests

```bash
flutter analyze && flutter test                                    # règle D-002 côté client, disposition de l'arbre
flutter test integration_test/app_flow_test.dart \
  --dart-define=API_BASE_URL=http://10.0.2.2:3000                  # parcours réel sur émulateur (API + base requises)
```

Le parcours de bout en bout (compte → publication → mutation de la tenue d'un autre utilisateur → arbre → profil) tourne en CI sur un émulateur Android (`.github/workflows/ci.yml`, job `android-e2e`). Il peut aussi tourner sur Linux (`-d linux`, cible de test uniquement, sous `xvfb-run`).
