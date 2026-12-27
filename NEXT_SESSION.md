# MUTATION · reprise

État au 27/12/2026, version 0.9.0-beta.1 avec la **refonte visuelle B + C** choisie par luca (D-072 à D-075), par-dessus la première vague jouable (lots 01 à 08 et 18). Branche **locale** `claude/project-thread-twb581`, partie de 5a3aba7, ni poussée ni fusionnée : luca a demandé zéro publication. Copie : `mutation-refonte-visuelle.bundle` dans les fichiers du projet (`mutation/reprise/`). Pile de PR ouvertes, aucune fusionnée : #2 → … → #8 → #9. Aucune fusion ni déploiement sans l'accord de luca. Jamais de « squash » sur cette pile : une seule fusion, avec un commit de fusion, base changée pour `main`. Duel des héritiers et feuille de partage non validés. **Lots 09 à 17 : ne pas commencer sans demande de luca.**

Reprendre depuis la copie : `git fetch chemin/mutation-refonte-visuelle.bundle claude/project-thread-twb581:claude/project-thread-twb581`, puis `git switch claude/project-thread-twb581`.

## En attente de luca

- Avis sur la refonte et sur le logo (D-074) : la galerie avant/après est dans `mutation/refonte-visuelle-etape-2/`.
- Brevo (D-060) : authentifier le domaine, choisir l'adresse d'expédition, puis remplir `SMTP_URL` et `MAIL_FROM` dans `.env` à partir de `.env.example`.
- Pousser la branche et ouvrir une PR au-dessus de #9 : à demander. La CI GitHub n'a jamais vu cette vague.
- Propositions P-1 et P-2 de `DECISIONS.md`.
- Avant les premiers testeurs : texte des conditions et de la confidentialité (B-079), personne chargée des signalements (B-078), fusion de la pile, dépôt privé (B-048).
- Feuille de route 0.8.0 : proposition à valider. Seule la confirmation de l'e-mail est validée et développée ; elle reste éteinte jusqu'à Brevo et l'accord de luca (D-062).
- Délai de 30 jours et nœuds fantômes après suppression d'un compte (D-054), avec l'avis d'un avocat.
- Essai sur un vrai téléphone : `docs/TEST_DEUX_TELEPHONES.md` §7 à §9.

## Lire d'abord

`DECISIONS.md` (D-064 à D-071 : première vague, D-072 à D-075 : refonte visuelle), `docs/AUDIT_SPRINT3.md`, `docs/SPRINT4_PROPOSITION.md`, `BUGS.md`.

## Vérifier

- `apps/api` : `npm ci`, `npx prisma generate`, `npx prisma migrate deploy`, `npm run build`, `node dist/seed/seed.js`, `npm test`, sur une base de test. Relancer le seed met à jour les pièces existantes.
- `apps/mobile` : `flutter pub get`, `flutter analyze`, `flutter test`. Si le compilateur s'arrête sans raison, supprimer `build/test_cache`.
- Catalogue : `python3 -B scripts/catalog/test_catalog.py` et `scripts/catalog/garment_boxes.py --check` (Pillow, numpy).
- Carte « Hier » du Drop sur une base neuve : `scripts/ci/drop_hier.sql`, base de test uniquement.
- Les parcours lisent les e-mails dans Mailpit, port 8025 à côté de l'API : lancer l'API avec `SMTP_URL=smtp://127.0.0.1:1025`.
- Récit A → B → A et observateur bloqué sur deux émulateurs : `scripts/ci/recit_local.sh`, depuis `apps/mobile`. Sans KVM, `ANDROID_I_WANT_MY_TCG=yes emulator … -accel off` marche, lentement ; pour le petit écran, prendre l'émulateur 14472402 et `-gpu swangle_indirect` (B-058). Installer des APK de **profil** : en mode debug, un émulateur sans KVM ne suit pas.
- Sous Linux : `xvfb-run flutter test integration_test/… -d linux`, à ne jamais présenter comme de l'Android.
- Sombre, 3D et durée des images : `integration_test/appearance_test.dart`, à lire en mode profil. Modèles et rendus 3D : `scripts/brand3d/` (Blender `bpy`), logo : `docs/brand/gen.py`.
- Rapport privé : `node dist/report/main.js --depuis … --au …` (`docs/MESURES.md`).

## Limites

- Points ouverts : B-048, B-057, B-062, B-063, B-065, B-078, B-079, B-082, B-095.
- Limites de débit en mémoire : une seule instance d'API.
- 3D : dessinée par le processeur, sans moteur ni dépendance. Fluidité mesurée sur émulateur sans accélération seulement.
- Fluidité, clavier Samsung, TalkBack et appareil photo non vérifiés sur un vrai téléphone.
- Alertes internes seulement, photos importées sur disque local, pas de détourage. Ne pas exposer le serveur de test sur Internet.
