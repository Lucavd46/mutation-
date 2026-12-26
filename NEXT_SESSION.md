# MUTATION · reprise

État au 26/12/2026, version 0.8.0-beta.1. La branche `claude/project-thread-btls8h` (PR #9) part de `claude/project-thread-xk0v07` (PR #8). Pile de PR ouvertes, aucune fusionnée : #2 → … → #8 → #9. Aucune fusion ni déploiement sans l'accord de luca. Jamais de « squash » sur cette pile (29 conflits dès la deuxième) : une seule fusion, avec un commit de fusion, base changée pour `main`. Idée 8 et feuille de partage non validées. D-030 inchangée.

## En attente de luca

- Brevo (D-060) : authentifier le domaine, choisir l'adresse d'expédition, puis remplir `SMTP_URL` et `MAIL_FROM` dans `.env` à partir de `.env.example`.
- Avant les premiers testeurs : texte des conditions et de la confidentialité (B-079), personne chargée des signalements (B-078), fusion de la pile, dépôt privé (B-048).
- Feuille de route 0.8.0 : proposition à valider. Seule la confirmation de l'e-mail est validée et développée ; elle reste éteinte jusqu'à Brevo et l'accord de luca (D-062).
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

- Points ouverts : B-048, B-057, B-062, B-063, B-065, B-078 à B-082.
- Limites de débit en mémoire : une seule instance d'API.
- Fluidité, clavier Samsung, TalkBack et appareil photo non vérifiés sur un vrai téléphone.
- Alertes internes seulement, photos importées sur disque local, pas de détourage. Ne pas exposer le serveur de test sur Internet.
