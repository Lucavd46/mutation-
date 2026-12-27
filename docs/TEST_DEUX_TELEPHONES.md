# Tester MUTATION sur deux téléphones (réseau local)

But : deux personnes (ex. Luca et Enzo) utilisent l'app sur leurs téléphones Android, reliés au même Wi-Fi qu'un PC qui fait tourner l'API et la base. Rien n'est publié sur Internet.

## 1. Lancer l'API sur le PC

Option A, Docker (le plus simple) :

```bash
docker compose up --build        # à la racine du dépôt ; PostgreSQL + API sur le port 3000
```

Option B, sans Docker : PostgreSQL 16+ avec pgvector, puis dans `apps/api` :

```bash
cp .env.example .env             # DATABASE_URL
echo "JWT_SECRET=$(node -e "console.log(require('crypto').randomBytes(48).toString('hex'))")" >> .env   # une seule fois
set -a; . ./.env; set +a
npm ci && npx prisma generate && npx prisma migrate deploy
npm run build && node dist/seed/seed.js && node dist/main.js
```

Vérifier depuis le PC : `curl http://127.0.0.1:3000/v1/health` → `{"status":"ok","db":"ok"}`.

## 2. Trouver l'adresse du PC sur le Wi-Fi

- Windows : `ipconfig` → « Adresse IPv4 » (ex. `192.168.1.23`).
- macOS / Linux : `ipconfig getifaddr en0` ou `ip -4 addr`.

Autoriser le port 3000 dans le pare-feu du PC (réseau privé uniquement). Depuis le navigateur d'un téléphone, `http://192.168.1.23:3000/v1/health` doit répondre.

## 3. Installer l'APK de test

Utiliser de préférence l'APK fourni par luca ou l'agent, signé avec la clé de test stable (D-047) : il se met à jour sans désinstaller. À défaut, dans la dernière PR, ouvrir **Checks → CI → Summary** et télécharger l'artefact `mutation-lan-arm64-…` : il est signé par une clé propre à chaque exécution, il faut donc désinstaller l'ancienne version. Le dépôt étant public, tout compte GitHub peut télécharger ces artefacts (B-048). Extraire `mutation-test-lan-arm64.apk` et installer la même version sur les deux appareils Android ARM64. Utiliser uniquement des comptes fictifs sur un réseau de confiance. La version `mutation-apk-…` exige HTTPS.

Pour une compilation locale, l'APK de test réseau local autorise le HTTP en clair (B-019 : l'APK normal le refuse). Il est construit avec :

```bash
cd apps/mobile
ORG_GRADLE_PROJECT_allowCleartext=true flutter build apk --release --target-platform android-arm64
```

Copier `build/app/outputs/flutter-apk/app-release.apk` sur les deux téléphones et l'installer (autoriser « sources inconnues »). L'APK reste privé : ne pas le publier.

## 4. Régler le serveur dans l'app

Écran d'accueil → « SERVEUR » → saisir `http://192.168.1.23:3000` → enregistrer. À faire sur chaque téléphone.

## 5. Scénario conseillé (celui du test automatique `integration_test/social_flow_test.dart`)

1. Téléphone 1 : créer le compte de Luca, importer une pièce (Profil → DRESSING → IMPORTER UNE PIÈCE), publier une tenue G0 avec cette pièce et un pantalon.
2. Téléphone 2 : créer le compte d'Enzo, toucher le pseudo de Luca → SUIVRE, puis J'AIME, FAVORI, PLUS → collection, puis MUTER en gardant uniquement le pantalon → G1.
3. Téléphone 1 : onglet ALERTES (badge de non-lus) → toucher « a muté ta tenue » → l'arbre s'ouvre sur G1.
4. Vérifier que le dressing de Luca n'apparaît pas chez Enzo et que la veste importée non publiée reste invisible.
5. Fermer et rouvrir l'app : la session, les tenues, les abonnés et les notifications lues sont conservés.

## Limites connues

- Pas de notifications push : le badge se met à jour toutes les 45 s et au retour dans l'app.
- Le détourage automatique n'est pas disponible : la photo est recadrée sur le téléphone.
- Les photos importées sont stockées sur le PC (volume `uploads`), pas sur un service externe.


## 6. Vérifier le lot 4

1. Sur le premier téléphone, ouvrir l’ADN de G1. Comparer les générations et vérifier que le pantalon est le même dans le passeport et le replay. Exporter le poster du look dans Téléchargements et contrôler le PNG vertical.
2. Sur le second, ouvrir le Daily Drop dans le fil. Publier une mutation avec la pièce imposée, puis revenir au défi. Le bouton doit ouvrir la participation existante.
3. Sur le premier, consulter les participations visibles du jour. Sur le second, ouvrir **Profil → Progression** deux fois et vérifier que les XP et les badges ne sont pas crédités une seconde fois.
4. Le défi change à 19 h en heure de Paris. Après la clôture, la tenue est accessible par les archives. Une tentative de validation depuis un ancien écran doit indiquer que le défi est terminé.

## 7. Vérifier le sprint 4 (0.6.0)

Mettre à jour le serveur et les deux téléphones : la page Pièce a besoin de l'API 0.6.0.

1. Téléphone 1, compte A : publier une tenue. Téléphone 2, compte B : la muter en gardant le pantalon. A reçoit « a muté ta tenue ».
2. Sur le téléphone 2, passer sur un compte C et muter la tenue de B en gardant le même pantalon. A reçoit une seule nouvelle ligne : sa pièce est passée en G2.
3. Compte A : toucher cette alerte. La page montre les trois porteurs. **PRENDRE LE RELAIS** ouvre le studio avec le pantalon déjà gardé.
4. Dans le fil, toucher la pièce HÉRITÉE d'une tenue : sa vie s'ouvre.
5. Daily Drop : **PRENDRE LE RELAIS** n'apparaît qu'après une première participation. Le lendemain après 19 h, la carte « Hier » affiche le résultat et ta place.
6. Profil → Réglages : couper « Nouvelles de tes pièces », refaire l'étape 2 avec un autre compte et vérifier qu'aucune alerte de pièce n'arrive.

## 8. Vérifier la version 0.7.0

Mettre à jour le serveur (`docker compose up --build`, la base se met à jour seule) et les deux téléphones.

1. Fil : sur une tenue G1 ou plus, balayer vers la droite pour voir les porteurs précédents de la pièce, vers la gauche pour les suivants. Au bout de la chaîne, **RELAIS** ouvre le studio avec la pièce déjà gardée. **REVENIR** ramène à la tenue du fil.
2. Toucher la pièce HÉRITÉE, puis **AFFICHE** : l'image montre les porteurs et le code MT-. Vérifier qu'aucun pseudo n'apparaît. L'enregistrer.
3. Loupe en haut du fil : taper ce code. L'arbre s'ouvre. Un code inventé dit seulement qu'aucune lignée ne correspond.
4. **Devine l'ancêtre** : carte du fil. Jouer trois questions, toutes « Données de démonstration » pour l'instant.
5. Se déconnecter, **Mot de passe oublié ?**, saisir son e-mail. Sur le PC, ouvrir http://localhost:8025 (Mailpit) et y lire le message, puis choisir un nouveau mot de passe. L'autre téléphone, s'il a le même compte, est déconnecté.
6. Avec un compte de test : Profil → Réglages → **Supprimer mon compte**. Depuis l'autre téléphone, le profil et les tenues ont disparu. Se reconnecter propose de rétablir le compte.

## 9. Vérifier la version 0.7.1

Mettre à jour le serveur (`docker compose up --build`) et les deux téléphones. Les e-mails arrivent dans http://localhost:8025, sur le PC seulement : aucun vrai message ne part.

1. **Mot de passe oublié ?** : le code reçu marche une fois, pendant 15 minutes. Demander un second code rend le premier inutilisable.
2. Demander un code pour une adresse sans compte : même écran, et rien dans Mailpit.
3. Supprimer un compte de test, puis le rétablir : un message à chaque étape.
4. Téléphone A publie une tenue. Téléphone B la mute en gardant le bas. A ouvre l'alerte, retrouve la tenue de B dans le fil et la mute en gardant le haut de B. B reçoit l'alerte : l'arbre montre G0, G1 et G2.

### Nouveautés de la 0.8.0-beta.1

Installation pas à pas : `docs/INSTALLER_SUR_GALAXY_A56.md`. Garder le même dossier que la fois précédente, sinon la base repart vide.

1. **CRÉER** : faire glisser une chaussure lentement vers le haut. Elle suit le doigt et la page ne défile pas. Pincer avec un doigt sur la pièce et l'autre à côté.
2. Toucher le bas posé, puis un autre bas : il prend sa place. Une seule annulation remet le premier.
3. Regarder les vêtements du fil en plein écran : aucun trait fin en forme de rectangle autour d'eux.
4. Créer un compte : la date s'écrit JJ/MM/AAAA et seul le champ quitté peut devenir rouge.

## 10. Passer à Brevo, quand le domaine sera prêt

1. Dans Brevo, authentifier le domaine (enregistrements DNS) et créer une **clé SMTP** dans SMTP & API.
2. Copier `.env.example` en `.env`, remplir `SMTP_URL` et `MAIL_FROM`. Dans l'identifiant, écrire `%40` à la place de `@`.
3. `docker compose up -d`, puis `docker compose logs api` : « Envoi des e-mails prêt (smtp-relay.brevo.com:465) ». Sinon, la raison est écrite, sans la clé.
4. Demander un code pour sa propre adresse et vérifier qu'il n'arrive pas dans les indésirables. L'offre gratuite de Brevo est limitée à 300 e-mails par jour.

5. Plus tard, quand tous les téléphones ont la 0.8.0 et que luca est d'accord : `EMAIL_CONFIRMATION=on` dans `.env`, puis `docker compose up -d`. Chaque nouveau compte demande alors un code (D-062). Une ancienne version de l'application ne pourrait plus s'inscrire.

Ne jamais envoyer `.env` ni la clé dans une conversation ou sur GitHub.
