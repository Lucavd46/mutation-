# Reprise — sprint 3 « Social & création » (état au 21/12/2026)

Branche `claude/sprint-3-social`, PR #3 (base : branche de la PR #2). Ne rien fusionner sans luca. Ne pas lancer le sprint 4. D-030 (date de naissance) intouchée.

## Fait et vérifié
- Lot 1 API + app (social, alertes, profils, confidentialité, blocage, signalement), lot 2 Fit Builder, dressing privé, B-019/020/022/026/027/028.
- `npm test` 33/33 ; `flutter test` 27/27 ; `integration_test/app_flow_test.dart` et `social_flow_test.dart` verts sur Linux (vraie API, vraie base).
- Captures : `flutter test integration_test/social_flow_test.dart -d linux --dart-define=SHOTS_DIR=/chemin`.

## Reste (ordre conseillé)
1. B-034 : rendre les tenues libres dans un cadre 9:16 dans le fil et les grilles.
2. Lot 4 : Fashion DNA (pagination de l'arbre côté app avec `cursor`, comparaison, passeport de pièce, replay SURVIVOR, poster 9:16), Daily Drop serveur (modèle `Challenge`), XP (`XpEvent` unique par action+ref), missions, badges sans doublon.
3. Catalogue vers 200 pièces (photos CC0, rembg birefnet/isnet, jamais BRIA).
4. D-033 à régulariser dans `openapi.yaml` par l'Architecte.
