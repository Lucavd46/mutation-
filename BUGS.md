# BUGS

| ID | Zone | Description | Trouvé par | État |
|---|---|---|---|---|
| B-001 | prisma/integrity.sql | `lineage_new_code()` faisait échouer toute création de tenue racine | 09 (tests SQL) | corrigé |
| B-002 | prisma/integrity.sql | Parent inexistant renvoyait une erreur CHECK au lieu de la FK 23503 | 09 | corrigé |
| B-003 | prisma/schema.prisma | Index GIN sur `colors` supprimé par Prisma à chaque migration | 09 | corrigé (déclaré dans le schéma) |
| B-004 | prisma | L'index HNSW pgvector n'est pas exprimable en Prisma : `migrate diff` propose de le supprimer | 09 | ouvert, contournement documenté (DATABASE.md §12) |
| B-005 | prototypes/c-toner | Annotation « 2e vie du cargo » coupée au bord de l'écran | CTO (capture) | corrigé |
| B-006 | prototypes/b-specimen | Étiquette MUTATE en partie hors cadre sur la photo | 04-B | ouvert, mineur |
| B-007 | e-lab/core | Contenu sous la barre d'état sur les écrans qui défilent | Critique UX | corrigé |
| B-008 | e-lab/feed | Mes tenues signées « @toi » au lieu du pseudo | Critique UX | corrigé (M.me()) |
| B-009 | e-lab/explore | Retour impossible depuis un arbre ouvert par un code MT- | 04 | corrigé |
| B-010 | e-lab/topbar | Interligne d'Anton qui coupe les accents des capitales dans la barre de titre | 04 | ouvert (contourné sur Battle) |
| B-011 | e-lab/photos | Pièces sans photo fidèle : 5 restantes (hightop_white_grey, platform_white, bag_crossbody, chain_silver, scarf_football) | 04 | ouvert (16 → 5) |
| B-012 | e-lab/feed | Baskets coupées dans l'aperçu de mutation | luca | corrigé |
| B-013 | e-lab/core | `navigator.vibrate` bloqué par Chrome avant le premier geste (erreur console) | Rendu | corrigé |
| B-014 | e-lab/profile | Tenue de couverture du profil limitée par le format large (~66 % de la hauteur) | CTO | ouvert, mineur |
| B-015 | prototypes/b-specimen | 1 erreur console à l'ouverture de la page (vue par Playwright MCP le 20/12), non analysée | outillage (check-tools) | ouvert, à qualifier |
| B-016 | apps/api | Validation des requêtes manuelle (classe `V`) au lieu d'Ajv compilé depuis `openapi.yaml` (D-017) | CTO (vague 3) | ouvert ; entrées mal formées connues corrigées (400 au lieu de 500) |
| B-017 | apps/api | Pas d'`Idempotency-Key` ni de rate limiting sur publication, mutation et inscription | CTO (vague 3) | corrigé (D-043), limites en mémoire : une seule instance |
| B-018 | apps/api | Pas d'upload : `coverUploadId` facultatif, `cover: null`, avatars absents (D-032) | CTO (vague 3) | ouvert |
| B-019 | apps/mobile | HTTP en clair autorisé (`usesCleartextTraffic`) pour le serveur de dev ; à remplacer par HTTPS + network security config avant la bêta | CTO (vague 3) | corrigé en partie (D-036 : refusé par défaut en release, APK réseau local explicite) ; HTTPS avant bêta |
| B-020 | apps/mobile | Fit Builder sans déplacement libre des pièces (flat lay automatique uniquement), pas de brouillon ni de mode hors ligne (Drift) | CTO (vague 3) | corrigé (canvas libre + brouillons serveur, sprint 3) ; cache hors ligne Drift reste à faire |
| B-021 | apps/mobile | SnackBar visible pendant une transition → assertion Hero (tag = contenu) au retour arrière | test e2e | corrigé (SnackBar retirée à chaque `pop`) |
| B-022 | apps/mobile | Fil chargé avant une publication : la nouvelle tenue n'apparaît qu'après « tirer pour rafraîchir » | test e2e | corrigé (rechargement après publication, vérifié par `social_flow_test`) |
| B-023 | CI | Job `android-e2e` jamais exécuté avant la première PR ; versions Node 22 / PG 18 à aligner sur D-016 | CTO (vague 3) | E2E vert sur la PR #2 ; reste l'alignement Node 26 |
| B-024 | apps/api | Compteurs `uses_count`/`inherited_count` incrémentés deux fois (API + trigger) | revue indépendante | corrigé (test ajouté) |
| B-025 | apps/api | Rotation du refresh non atomique, statut du compte non vérifié au refresh | revue indépendante | corrigé (test de concurrence ajouté) |
| B-026 | apps/api | Arbre : ancêtres non bornés, `hasMore` sans curseur pour la descendance | revue indépendante | corrigé (racine + 20 ancêtres, `collapsedAncestors`, curseur testé) |
| B-027 | apps/api | `canvas` stocké sans validation de forme ni de taille | revue indépendante | corrigé (forme et taille validées, test 400) |
| B-028 | CI | AVD de l'émulateur non mis en cache (job long) | revue indépendante | non confirmé : le cache créé par une PR n'est pas visible des autres ; effectif après fusion dans `main` |
| B-029 | apps/mobile | Arbre mis en cache pour toute la session : une mutation publiée ensuite par un autre n'apparaissait pas | test e2e sprint 3 | corrigé (`autoDispose`) |
| B-030 | apps/mobile | Dépendance circulaire Riverpod au moment de publier (session → non-lus → session) | test e2e sprint 3 | corrigé |
| B-031 | apps/mobile | Déconnexion : l'app restait sur le fil invité sans accès direct à la connexion | test e2e sprint 3 | corrigé (retour à l'accueil) |
| B-032 | apps/mobile | Une SnackBar en bas d'écran recouvre le bouton MUTATE pendant 4 s | test e2e sprint 3 | corrigé (marge au-dessus de la barre d'action) |
| B-033 | apps/api | Pas de notifications push ni de détourage serveur ; photos importées sur disque local | sprint 3 | ouvert (D-034) |
| B-034 | apps/mobile | Fil : une tenue composée librement est rendue sur toute la hauteur de la carte (pièces grandes, chaussures parfois sous le pseudo et le rail) au lieu du cadre 9:16 du Fit Builder | captures sprint 3 | corrigé, cadre 9:16 testé sur trois tailles et rail séparé |
| B-035 | apps/api | Mutations simultanées du même parent : interblocage, erreurs 500 (18 sur 19) | audit 24/12 | corrigé (verrous ordonnés, test à 19 requêtes) |
| B-036 | apps/api | Photo importée d'un compte privé rendue publique par la mutation d'un abonné | audit 24/12 | corrigé (D-041) ; héritages antérieurs inchangés |
| B-037 | apps/mobile | Données de l'ancien compte visibles après une session expirée | audit 24/12 | corrigé |
| B-038 | apps/mobile | Invité → MUTER → inscription : la tenue choisie était perdue, puis refusée | audit 24/12 | corrigé |
| B-039 | apps/mobile | Légende impossible à saisir : le clavier se refermait à son ouverture (studio) | audit 24/12 | corrigé, à confirmer avec le clavier Samsung |
| B-040 | apps/mobile | Studio : pièce tournée qui part dans la mauvaise direction ; brouillons perdus ou écrasés | audit 24/12 | corrigé |
| B-041 | apps/mobile | Feuille RÉAGIR : bouton ENVOYER hors écran | audit 24/12 | corrigé |
| B-042 | apps/api | Compte privé : sa propre lignée verrouillée, photos absentes pour ses abonnés | audit 24/12 | corrigé |
| B-043 | catalogue | Détourages abîmés, logos visibles, noms et couleurs faux | audit 24/12 | corrigé (95 images) ; quelques photos restent coupées à la source |
| B-044 | apps/mobile | Pièces noires presque invisibles sur le sol sombre | audit 24/12 | corrigé (D-045) |
| B-045 | apps/mobile | Retour Android : quittait l'app depuis CRÉER, ALERTES et PROFIL ; TalkBack sans action sur J'aime, Garder, ADN, alertes | audit 24/12 | corrigé ; TalkBack réel non testé |
| B-046 | apps/mobile, apps/api | Suppression de compte et mot de passe oublié absents | audit 24/12 | corrigé en 0.7.0 (D-054, D-055) ; reste le choix du service d'envoi d'e-mails |
| B-047 | apps/api | Interblocage rare sur des abonnements croisés ; doublons possibles sur signalements et collections simultanés ; heure du Drop lue sur l'API et non sur PostgreSQL ; `image_upload_id` sans index | audit 24/12 | corrigé en 0.8.0-beta.1 : verrous pris dans le même ordre, compte verrouillé pendant un signalement ou une collection, heure du Drop lue sur PostgreSQL, index ajouté. Reproduit puis testé (`concurrency.e2e.spec.ts`) |
| B-048 | dépôt | Le dépôt GitHub est public : les APK et captures de la CI sont téléchargeables par tout compte GitHub | audit 24/12 | ouvert, décision de luca |
| B-049 | apps/mobile | Tenue perdue sans avertissement si la session expire ou si on quitte le studio hors ligne | revue 24/12 | corrigé : copie gardée sur le téléphone, rendue au même compte |
| B-050 | apps/mobile | Retour Android possible pendant la publication d'une mutation | revue 24/12 | corrigé |
| B-051 | apps/mobile | Coupure puis légende retouchée : la même tenue pouvait être publiée deux fois | revue 24/12 | corrigé |
| B-052 | apps/api, apps/mobile | Drop : « Participer » actif pendant les 10 minutes suivant une suppression, refus après composition | revue 24/12 | corrigé |
| B-053 | apps/api | Alerte groupée fausse si une mutation est supprimée pendant qu'une autre arrive | revue 24/12 | corrigé |
| B-054 | apps/mobile | Petit écran : formulaire envoyé vide depuis le bas, l'e-mail hors écran n'était pas signalé | tests 24/12 | corrigé (inscription et import) |
| B-055 | apps/mobile | « Tenue supprimée. » jamais affiché depuis l'arbre ; cœur du fil coupé en 360×640 | tests 24/12 | corrigé |
| B-056 | apps/mobile | Paysage : catalogue du studio hors de l'écran | tests 24/12 | contourné : application en portrait (D-048) |
| B-057 | apps/mobile | 360×640, pièce sélectionnée : un tiers du canvas visible. Message du bas pouvant couvrir IMPORTER UNE PIÈCE pendant 4 s | tests 24/12 | amélioré le 26/12 (D-066) : commandes compactes, mode agrandi. Revu sur l'émulateur Android le 27/12 : pièce sélectionnée, la tenue entière reste visible ; faire défiler le catalogue pousse encore le haut de la tenue hors de l'écran. Reste ouvert, mineur. Avant : Capture Android en vrai 360×616 le 26/12 : le canvas du studio reste très petit |
| B-059 | apps/mobile | Drop : le fil gardait le Drop en mémoire, la page s'ouvrait avec d'anciens chiffres | tests 25/12 | corrigé : relu à l'ouverture |
| B-060 | apps/api | Calcul de la chaîne du Drop à 519 ms (p95) avec 1 000 participations, mauvais plan PostgreSQL | mesure 25/12 | corrigé avant livraison : 30 ms |
| B-061 | apps/api | Le récapitulatif d'un Drop recule si l'auteur d'une participation la supprime après coup | conception 25/12 | accepté (D-053) |
| B-058 | CI | L'émulateur Android 37.3.10 se fige puis s'arrête pendant la tournée du petit écran (4 fois sur 6), jamais au format A56. Mémoire stable, aucune erreur de l'application dans le journal | CI 24/12 | corrigé en CI : version 14472402 épinglée, trois essais réussis sur trois ([exécution](https://github.com/Lucavd46/mutation-/actions/runs/51616251925)). **Revenu le 25/12** malgré cette version : 4 arrêts sur 4 avec l'ancien rendu logiciel (`swiftshader_indirect`), surtout pendant l'arbre de lignée. Aucun arrêt avec ANGLE (`swangle_indirect`) dans la même exécution, retenu pour ce format ([comparaison](https://github.com/Lucavd46/mutation-/actions/runs/51776078662)). Cause exacte dans l'émulateur non établie ; à surveiller sur un vrai téléphone |
| B-062 | apps/api | Après un changement ou une réinitialisation du mot de passe, un jeton d'accès déjà émis reste valable jusqu'à 15 min | conception 25/12 | accepté (D-055) |
| B-063 | apps/api | Limites de débit, dont celles du code de réinitialisation, en mémoire : remises à zéro au redémarrage. Les 5 essais par code sont en base | conception 25/12 | accepté tant qu'il n'y a qu'une instance |
| B-064 | apps/mobile | Émulateur Android : fins rectangles autour des vêtements et trait dans le fond. Déjà présents en 0.6.0, absents sous Linux ; rendu logiciel de l'émulateur probable, à regarder sur un vrai téléphone | captures 25/12 | corrigé : les copies teintées dessinaient le bord transparent de l'image. Vérifié sur l'émulateur Android, pas sur un vrai téléphone |
| B-065 | apps/api | L'inscription répond « e-mail déjà utilisé », donc révèle un compte. Le mot de passe oublié et la connexion ne révèlent rien (réponse et temps mesurés). À corriger en confirmant l'e-mail à l'inscription, ce qui demande de vrais e-mails | contrôle 26/12 | corrigé derrière `EMAIL_CONFIRMATION=on` (D-062), vérifié en local avec Mailpit ; reste ouvert tant que ce réglage est éteint, faute de Brevo |
| B-066 | apps/mobile | Mot de passe oublié : clavier Android ouvert, les boutons sous le bord n'étaient pas construits | CI 26/12 | corrigé, reproduit puis vérifié avec un clavier simulé sous Linux |
| B-067 | CI | La tournée « petit écran » se faisait en 540×1146 : taille d'écran d'un essai précédent restée dans l'émulateur en cache. Les captures « petit » de la 0.7.1 ne prouvent rien | audit 26/12 | corrigé : taille exacte exigée, captures contrôlées (360×616 constaté) |
| B-068 | apps/mobile | Page Pièce : pantalon affiché au-dessus du haut, chaussures au-dessus du pantalon | audit 26/12 | corrigé, testé |
| B-069 | apps/mobile | Studio : la page défilait à la place de la pièce sur la plupart des téléphones, 18 dp perdus, pincement impossible sur une petite pièce, pièce décrochée au bord, trois annulations pour un geste, pièce penchée impossible à redresser | audit 26/12 | corrigé, `builder_gesture_test.dart` ; à sentir sur un vrai téléphone |
| B-070 | apps/api | Un `JWT_SECRET` de moins de 32 caractères était remplacé sans prévenir par la clé publique du dépôt | audit 26/12 | corrigé : l'API refuse de démarrer |
| B-071 | apps/api | SVG, GIF et AVIF déguisés en WebP acceptés à l'import ; `sharp` 0.34 avec des failles connues | audit 26/12 | corrigé : trois lecteurs seulement, `sharp` 0.35.6 |
| B-072 | apps/api | Une photo retirée par la modération restait visible par son adresse directe | audit 26/12 | corrigé, testé |
| B-073 | apps/api | Signalements sans limite de débit, contrairement à D-043 | audit 26/12 | corrigé : 20 par heure et par compte |
| B-074 | apps/api | Bloquer le compte officiel faisait disparaître le Drop du jour | audit 26/12 | corrigé, testé |
| B-075 | apps/api, apps/mobile | 69 370 faux j'aime sur les données de démonstration ; alerte « @x a muté ta tenue » sans dire « et 2 autres » ; vraie tenue servie comme « Démo » dans le jeu | audit 26/12 | corrigé. Une base existante est remise à zéro au prochain seed |
| B-076 | apps/api | Restauration PostgreSQL en échec dès que la table des vecteurs contient une ligne | audit 26/12 | corrigé (migration `restore_safe_functions`), restauration essayée |
| B-077 | apps/mobile | Inscription : tout devenait rouge à la première lettre, date en AAAA-MM-JJ, case oubliée signalée ailleurs, raison du refus d'un pseudo peu claire | audit 26/12 | corrigé, testé |
| B-078 | apps/api | Personne ne reçoit les signalements ; l'app disait « transmis à la modération » | audit 26/12 | contourné : texte exact, `scripts/ops/signalements.sh` et `docs/MODERATION.md`. Outil et responsable : décision de luca |
| B-079 | apps/mobile | La case « J'accepte les conditions » n'ouvre aucun texte | audit 26/12 | ouvert, bloquant avant la bêta : texte de luca et avis juridique |
| B-080 | apps/api | Drop : un compte qui en bloque un autre voit deux nombres de participants différents, ce qui trahit une participation cachée | audit 26/12 | corrigé (D-064) : un seul total, le même pour tous ; le lien et la relecture s'arrêtent au dernier porteur que le lecteur peut ouvrir. `visibility.e2e.spec.ts` |
| B-081 | apps/api, apps/mobile | ADN de style affiché dès la première tenue (D-020 : à partir de trois) et calculé aussi sur la pièce héritée | audit 26/12 | seuil corrigé (D-064), testé à 0, 2 et 3 créations ; le fil garde son goût privé. Calcul avec ou sans la pièce héritée : proposition P-1, choix de luca |
| B-082 | apps/mobile | Déconnexion possible si la réponse du renouvellement de session se perd (déduit du code, non reproduit) ; la correction toucherait D-030 | audit 26/12 | ouvert, décision de luca |
| B-083 | CI | Essai à deux joueurs réussi sur les deux appareils, mais pilote bloqué 20 minutes puis échec | CI 26/12 | corrigé : le verdict de l'appareil suffit, avec un avertissement |
| B-084 | Tests | Essai à deux joueurs : le joueur 2 cherche une autre pièce que celle du joueur 1. Le catalogue est trié par usages et le joueur 1 avait déjà publié | CI 26/12 | corrigé : les deux appareils choisissent leurs pièces dans un ordre fixe. L'application n'était pas en cause |
| B-086 | Tests | Parcours de la bêta sur Android : geste avant la fin du chargement du fil, session gardée d'un essai à l'autre | CI 26/12 | corrigé : attente du fil, stockage vidé au début de chaque essai |
| B-085 | apps/mobile | Studio : changer d'onglet garde le défilement du précédent, la nouvelle liste s'ouvre au milieu | essai à deux joueurs 26/12 | corrigé, avec test de non-régression |
| B-087 | apps/mobile | Studio : une tenue injoignable affichait « ParallelWaitError : … ». `AsyncError` désignait celui de Riverpod, pas celui de Dart | lot 06, 26/12 | corrigé : la vraie cause s'affiche, et une tenue disparue a son écran. `relays_test.dart` |
| B-088 | apps/mobile | Première tenue du fil = racine du Drop : la pièce choisie par le débutant était remplacée en silence par la pièce imposée | essai réel du lot 02, 26/12 | corrigé (D-065), avec test |
| B-090 | apps/mobile | Petit écran : sur une tenue « En attente de relais », la légende défilante retenait le balayage et le fil restait bloqué | tournée d'écrans de la refonte, 27/12 | corrigé : la légende ne défile plus à la taille de texte normale |
| B-091 | apps/mobile | Thème clair : le voile de lecture passait devant la tenue et effaçait des baskets blanches | relecture des captures, 27/12 | corrigé : voile derrière les vêtements, plus bas |
| B-092 | apps/mobile | Studio : un message recouvrait la rangée du catalogue | tournée d'écrans de la refonte, 27/12 | corrigé : les messages flottent au-dessus du panneau |
| B-093 | apps/mobile | Studio : « Variante B prête » recouvrait « 3 looks » pendant trois secondes | parcours de la première vague, 27/12 | corrigé, avec test (`variants_test.dart`) |
| B-094 | apps/mobile | Studio : débordement d'un pixel quand le canvas est agrandi pendant un réglage | parcours de la première vague, 27/12 | corrigé, avec test (`variants_test.dart`) |
| B-095 | apps/mobile | Accueil, grand format : la carte du monogramme coupée en bas sur une capture, juste après un défilement automatique | émulateur sans accélération, 27/12 | ouvert, mineur : vu une fois sur quatre essais Android, non reproduit sur le même appareil, cause non établie. À surveiller sur un vrai téléphone |
| B-089 | apps/mobile | Après un blocage depuis un profil, l'alerte ordinaire et les tenues déjà chargées de la personne restaient affichées jusqu'au rechargement | récit à trois joueurs, 27/12 | corrigé : fil, listes et alertes l'oublient aussitôt, même hors ligne ; entrer dans ALERTES relit la liste. `changes_test.dart`, `story_flow_test.dart` |
| B-096 | apps/mobile | Créer : application fermée avant la réponse du serveur, puis tenue republiée depuis la copie ou « Brouillons » : mise en ligne deux fois. Deux variantes reprises créaient aussi un brouillon de plus à chaque lancement | audit 27/12 | corrigé (D-076) : la clé d'envoi suit la tenue et son brouillon. `studio_safety_test.dart` |
| B-097 | apps/mobile | Fermer la question « Et la variante B ? » sans choisir, ou perdre l'application à ce moment, supprimait la variante | audit 27/12 | corrigé : enregistrée avant la question, supprimée seulement sur « Supprimer ». `studio_safety_test.dart` |
| B-098 | apps/mobile | Suite de B-049 : quitter le Studio, ou voir l'application tuée, pendant un enregistrement qui échoue perdait les dernières retouches | audit 27/12 | corrigé : copie sur le téléphone avant chaque envoi. `studio_safety_test.dart` |
| B-099 | apps/api, apps/mobile | L'alerte « a réagi à ta tenue » donnait le nom de la personne, alors que l'application promet une synthèse anonyme (D-035) | audit 27/12 | corrigé des deux côtés. `account-safety.e2e.spec.ts`, `changes_test.dart` |
| B-100 | apps/api | Une session pouvait survivre à un vol de jeton détecté, à un changement de mot de passe, à une demande de suppression ou à une déconnexion arrivés au même moment | audit 27/12 | corrigé : ouverture, renouvellement et révocation passent sous le verrou du compte. `account-safety.e2e.spec.ts` |
| B-101 | apps/api | Suite de B-070 : sans Docker et sans `JWT_SECRET`, l'API utilisait une clé écrite dans le dépôt public | audit 27/12 | corrigé : l'API refuse de démarrer et dit quoi faire. Docker n'est pas concerné |
