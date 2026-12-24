# MUTATION · reprise

État au 24/12/2026, version 0.5.1. La branche `claude/project-thread-tlq65y` part de `codex/sprint-3-catalogue-200` (PR #5). Pile de PR ouvertes, aucune fusionnée : #2 → #3 → #4 → #5 → celle-ci. Aucune fusion ni déploiement sans l'accord de luca. **Sprint 4 : idées 1 à 3 validées (D-049)**, à développer sur une branche partant de celle-ci. D-030 inchangée.

## Lire d'abord

`DECISIONS.md` (D-041 à D-049 sont récentes), `docs/AUDIT_SPRINT3.md`, `docs/SPRINT4_PROPOSITION.md`, `BUGS.md`.

## Vérifier

- `apps/api` : `npm ci`, `npx prisma generate`, `npx prisma migrate deploy`, `npm run build`, `node dist/seed/seed.js`, `npm test`, sur une base de test. Relancer le seed met à jour les pièces existantes.
- `apps/mobile` : `flutter pub get`, `flutter analyze`, `flutter test`. Si le compilateur s'arrête sans raison, supprimer `build/test_cache`.
- Catalogue : `python3 -B scripts/catalog/test_catalog.py` et `scripts/catalog/garment_boxes.py --check` (Pillow, numpy).
- Émulateur : seulement dans la CI (`scripts/ci/android_e2e.sh`). En local sans KVM : `xvfb-run flutter test integration_test/… -d linux`, à ne jamais présenter comme de l'Android.

## Limites

- Suppression de compte et mot de passe oublié à faire avant la bêta (B-046). Autres points ouverts : B-047, B-048.
- Limites de débit en mémoire : une seule instance d'API.
- Fluidité, clavier Samsung, TalkBack et appareil photo non vérifiés sur un vrai téléphone.
- Alertes internes seulement, photos importées sur disque local, pas de détourage. Ne pas exposer le serveur de test sur Internet.
