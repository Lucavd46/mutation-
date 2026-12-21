# MUTATION · reprise du sprint 3, lot 4

La branche `codex/sprint-3-lot-4` de la PR #4 part de `claude/sprint-3-social` (PR #3). Laisser les PR séparées jusqu’à validation de Luca. Aucune fusion, aucun déploiement, aucun sprint 4. La décision D-030 est inchangée.

## Vérification

- Dans `apps/api`, lancer `npm ci`, `npx prisma generate`, `npx prisma migrate deploy`, `npm run build`, `node dist/seed/seed.js` puis `npm test` sur une base de test dédiée. Les deux migrations ajoutent les règles du défi et les licences Commons. Le seed est nécessaire pour les 79 pièces.
- Dans `apps/mobile`, lancer `flutter pub get`, `flutter analyze` et `flutter test`. La CI lance les deux parcours d’intégration sur émulateur Android. Consulter le dernier commit de la PR pour les résultats et les artefacts privés, conservés 14 jours.
- Sur deux téléphones ARM64, utiliser l’APK de test Wi-Fi avec des données fictives selon [le guide local](docs/TEST_DEUX_TELEPHONES.md). L’APK standard refuse le HTTP. Tester manuellement la destination du PNG et l’annulation du sélecteur Android.

## Limites

- Le défi est initialisé à la demande à partir de 19 h à Paris. Le classement du fil est calculé par page. Le passeport suit les générations visibles et le replay reste dans l’application.
- Le catalogue doit encore gagner 121 pièces autorisées pour atteindre 200. Voir [le protocole CC0](docs/CATALOG.md).
- Les alertes restent internes et les photos importées sont stockées localement. Pas de messagerie, de commentaire libre ni de détourage distant. Ne pas exposer le serveur de test sur Internet.
