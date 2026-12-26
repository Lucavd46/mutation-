# MUTATION · reprise

État au 26/12/2026, version 0.7.1. La branche `claude/project-thread-xk0v07` part de `claude/project-thread-g3auiu` (PR #7). Pile de PR ouvertes, aucune fusionnée : #2 → #3 → #4 → #5 → #6 → #7 → celle-ci. Aucune fusion ni déploiement sans l'accord de luca. **Faits : B-046 et idées 4 à 7** (D-054 à D-059). L'idée 8 et la feuille de partage ne sont pas validées. D-030 inchangée.

## En attente de luca

- Brevo (D-060) : authentifier le domaine, choisir l'adresse d'expédition, puis remplir `SMTP_URL` et `MAIL_FROM` dans `.env` à partir de `.env.example`.
- Feuille de route 0.8.0 : proposition à valider. Seule la confirmation de l'e-mail à l'inscription est déjà validée (D-061), après la mise en service de Brevo. Rien n'est développé.
- Délai de 30 jours et nœuds fantômes après suppression d'un compte (D-054), avec l'avis d'un avocat.
- Essai sur un vrai téléphone : `docs/TEST_DEUX_TELEPHONES.md` §7 à §9.

## Lire d'abord

`DECISIONS.md` (D-041 à D-060 sont récentes), `docs/AUDIT_SPRINT3.md`, `docs/SPRINT4_PROPOSITION.md`, `BUGS.md`.

## Vérifier

- `apps/api` : `npm ci`, `npx prisma generate`, `npx prisma migrate deploy`, `npm run build`, `node dist/seed/seed.js`, `npm test`, sur une base de test. Relancer le seed met à jour les pièces existantes.
- `apps/mobile` : `flutter pub get`, `flutter analyze`, `flutter test`. Si le compilateur s'arrête sans raison, supprimer `build/test_cache`.
- Catalogue : `python3 -B scripts/catalog/test_catalog.py` et `scripts/catalog/garment_boxes.py --check` (Pillow, numpy).
- Carte « Hier » du Drop sur une base neuve : `scripts/ci/drop_hier.sql`, base de test uniquement.
- Les parcours lisent les e-mails dans Mailpit, port 8025 à côté de l'API : lancer l'API avec `SMTP_URL=smtp://127.0.0.1:1025`.
- Émulateur : seulement dans la CI (`scripts/ci/android_e2e.sh`, et `duo_e2e.sh` pour deux joueurs). En local sans KVM : `xvfb-run flutter test integration_test/… -d linux`, à ne jamais présenter comme de l'Android.

## Limites

- Points ouverts : B-047, B-048, B-062, B-063, B-064, B-065.
- Limites de débit en mémoire : une seule instance d'API.
- Fluidité, clavier Samsung, TalkBack et appareil photo non vérifiés sur un vrai téléphone.
- Alertes internes seulement, photos importées sur disque local, pas de détourage. Ne pas exposer le serveur de test sur Internet.
