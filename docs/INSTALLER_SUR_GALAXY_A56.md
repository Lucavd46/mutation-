# Installer MUTATION sur un Galaxy A56 (PC Windows, sans rien connaître au code)

Compter environ une heure la première fois. Il faut : un PC Windows 10 ou 11, le téléphone, le même Wi-Fi pour les deux.
Les noms de menus Samsung peuvent varier un peu selon la version. Ce guide n'a pas encore été essayé sur un vrai A56.

## A. Préparer le PC (une seule fois)
1. Installer **Docker Desktop** depuis docker.com, redémarrer si demandé, l'ouvrir et attendre « Engine running » en bas à gauche.
2. Télécharger le projet : lien ZIP **fourni avec la version à tester**. Ne pas utiliser le bouton « Code » de la page d'accueil du dépôt : il donne encore une vieille version sans serveur.
3. Extraire le ZIP dans `C:\mutation`. Le fichier `docker-compose.yml` doit se trouver directement dans ce dossier. **Garder toujours ce même dossier** : un autre nom de dossier démarre avec une base vide.

## B. Démarrer le serveur (à chaque essai)
1. Ouvrir Docker Desktop. Puis menu Démarrer → taper `powershell` → Entrée.
2. Taper `cd C:\mutation`, Entrée, puis `docker compose up -d --build`, Entrée. Première fois : plusieurs minutes.
3. Dans le navigateur du PC, ouvrir `http://localhost:3000/v1/health`. On doit lire `"status":"ok"`.
4. Si Windows demande une autorisation réseau : cocher **Réseaux privés** seulement.

## C. Trouver l'adresse du PC
Dans PowerShell, taper `ipconfig`. Sous « Carte réseau sans fil Wi-Fi », noter l'**Adresse IPv4**, par exemple `192.168.1.23`. Ignorer les lignes « vEthernet » ou « WSL ».

## D. Vérifier depuis le téléphone, AVANT d'installer
Wi-Fi activé, données mobiles coupées, ouvrir dans le navigateur `http://192.168.1.23:3000/v1/health` (avec ton adresse). Si rien ne s'affiche :
- Paramètres Windows → Réseau et Internet → Wi-Fi → propriétés du réseau : choisir **Réseau privé** ;
- vérifier que le téléphone n'est pas sur un Wi-Fi « invité » et qu'aucun VPN n'est actif.

## E. Installer l'application
1. Envoyer `mutation-…-galaxy-a56-arm64.apk` sur le téléphone (câble USB ou Google Drive personnel), l'ouvrir dans **Mes fichiers**.
2. « Autoriser cette source » : l'activer pour Mes fichiers.
3. Si l'installation est bloquée : Paramètres → Sécurité et confidentialité → **Blocage automatique** (Auto Blocker) → désactiver, installer, puis **réactiver**.
4. Si Play Protect affiche un avertissement : vérifier que le fichier vient bien de luca, puis « Plus de détails » → « Installer quand même ».
5. « Application non installée » : une copie signée autrement ou plus récente est déjà là. La désinstaller puis recommencer. Les comptes sont sur le PC et ne sont pas perdus, les brouillons non envoyés le sont.

## F. Relier l'application au PC
Accueil → **SERVEUR** → `http://192.168.1.23:3000` → **TESTER ET ENREGISTRER**. On doit lire « Serveur joignable ✓ ». Si le PC change d'adresse un autre jour, refaire C et F.

## G. Mettre à jour
Remplacer les fichiers **dans le même dossier** `C:\mutation`, relancer l'étape B2, puis installer le nouvel APK par-dessus l'ancien.

## H. Arrêter
`docker compose stop`. **Ne jamais taper `docker compose down -v`** : `-v` efface tous les comptes, tenues et photos.
