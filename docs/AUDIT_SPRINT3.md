# Audit du sprint 3 et corrections · 24/12/2026

Version auditée : `6f5761c` (PR #5, travail de Codex). Version corrigée : 0.5.1 (PR #6).
Huit agents ont travaillé séparément, puis une relecture à froid a contrôlé le résultat. Codex n'était pas connecté : la relecture est une revue Claude indépendante, pas une revue Codex.

## 1. Notes
Sur 10, sauf la note globale. « Après » concerne uniquement ce qui a été corrigé et vérifié.

| Critère | Avant | Après | Preuves observables |
|---|---|---|---|
| Interface | 5 | 7 | Avant : 60 pièces sur 200 sous 1,5:1 de contraste avec le sol, tenue en trois morceaux, réactions débordant de 139 px. Après : contour clair, tailles réelles, fil plein écran. Reste : écrans vides très nus, studio dense |
| Expérience | 5 | 7 | Avant : légende impossible à saisir, PUBLIER hors de l'écran en 360×640, « Retour » fermait l'app. Après : corrigé et testé. Reste : pas de première mutation guidée ni d'exploration |
| Originalité | 7 | 7 | La règle « garder une seule pièce » et l'arbre sont propres au produit. La vie de la pièce reste cachée dans l'arbre : c'est l'objet du sprint 4 |
| Qualité technique | 6 | 8 | Avant : 18 mutations simultanées sur 19 en erreur 500. Après : 19 sur 19. 66 tests API et 123 tests Flutter. Reste : une seule instance d'API possible, contrat non validé automatiquement |
| Performance | 6 | 7 | Fil servi en 12 à 20 ms avec 20 487 tenues. Arbre de démonstration : 90 Mo d'images décodées avant, 9 Mo avec la réduction. Fluidité sur téléphone non mesurée |
| Potentiel communautaire | 6 | 6 | La boucle publier, muter, alerter fonctionne. L'auteur d'origine n'apprend rien après la première génération, le Drop reste plat, aucun utilisateur réel |
| **Global /100** | **58** | **70** | Moyenne des critères, arrondie |

## 2. P0 : tous corrigés
| Problème constaté | Correction | Test de régression |
|---|---|---|
| Mutations simultanées d'une même tenue : erreurs 500 | Verrous pris dans un ordre fixe | 19 mutations simultanées |
| Photo importée d'un compte privé rendue publique par la mutation d'un abonné | Transmission refusée (D-041, **à confirmer par luca**) | Média et pseudo inaccessibles à un invité |
| Alertes et tenue de l'ancien compte visibles par le suivant | Écrans recréés à chaque changement de compte | Session perdue puis autre compte |
| Invité → MUTER → inscription : tenue perdue puis refusée | Retour direct sur la tenue choisie | Parcours complet |
| Légende impossible à saisir, PUBLIER hors écran | Barre fixe hors du défilement | Clavier ouvert, deux formats |

## 3. P1
**Corrigés**
- Jeton expiré traité comme invité ; app apparemment déconnectée sans réseau ; attente de 38 s avant une erreur.
- Compte privé : arbre verrouillé pour son auteur, photos absentes pour ses abonnés. Blocage et suspension incomplets.
- Collections sans écran, blocage irréversible, réactions jamais montrées au créateur, tenue impossible à supprimer.
- Drop : toute la composition refusée au dernier geste, ou bloquée si le Drop fermait entre-temps.
- Studio : pièce tournée partant dans la mauvaise direction, brouillons perdus ou écrasés, tailles irréalistes.
- Recherche : « veste noire », « sneakers » ou « streetwear » ne rendaient rien. Filtres couleur et univers ajoutés.
- Catalogue : logos visibles, détourages abîmés, noms faux. 95 images corrigées.
- TalkBack sans action sur J'aime, Garder, ADN et alertes. Profil et accueil débordant sur petit écran.
- Limites de débit absentes, import de photos bloqué après 30 envois abandonnés.
- APK release jamais démarré en CI, signature différente à chaque version.
- Relecture finale : tenue perdue si la session expirait, publication double après une coupure, retour possible pendant la publication (B-049 à B-053).

**Ouverts**
- Suppression de compte et mot de passe oublié (B-046) : à faire avant toute bêta, lié à D-030.
- Dépôt GitHub public (B-048) : APK et captures téléchargeables par tout compte GitHub. Décision de luca.
- L'auteur d'origine n'est pas alerté au-delà de la première génération ; le code MT- d'un poster ne s'ouvre nulle part : sprint 4.

## 4. P2 ouverts
- B-057 : sur 360×640, un tiers seulement du canvas reste visible quand une pièce est sélectionnée.
- B-011 (5 pièces illustrées), B-016 (contrat non validé automatiquement), B-018, B-020 (pas de cache hors ligne), B-033 (ni push ni détourage automatique), B-047 (courses rares).
- Routes du contrat absentes : modifier une tenue, détail d'une pièce du catalogue, réglages d'alertes, Influence.
- Quelques photos restent coupées à la source. Les tenues déjà publiées gardent leur ancienne disposition.
- Les photos déjà transmises avant D-041 restent publiques : les retirer casserait des tenues existantes.

## 5. État réel des fonctionnalités
| Terminées et testées | Partielles | Absentes |
|---|---|---|
| Compte, connexion, déconnexion | Fil personnalisé : classement par page | Suppression de compte |
| Studio, recherche, 200 pièces | Drop : ni relais ni récapitulatif | Mot de passe oublié |
| Mutation, arbre, comparaison, passeport, replay, poster | Partage : enregistrement du PNG seulement | Push |
| J'aime, favoris, collections, réactions, abonnements, blocage | Profil : nom, bio et photo non modifiables | Détourage automatique |
| Alertes regroupées, dressing privé, import et recadrage | Première utilisation : pas de mutation guidée | Influence affichée |
| Daily Drop, XP, mission, trois badges | Suivi des abonnés : pas de liste à l'écran | Exploration, recherche de stylistes |

## 6. Résultats par agent
| Agent | Périmètre | Résultat principal |
|---|---|---|
| 1 Architecture | Contrat, suivi du projet | 47 appels de l'app tous présents dans l'API ; 20 routes promises absentes ; fuite entre comptes |
| 2 Direction artistique | Notes écran par écran, contrastes | Pièces noires illisibles ; contour et sol éclairé, mesurés à 3,37:1 au minimum |
| 3 Expérience mobile | 20 écrans, 2 tailles, 3 tailles de texte | Légende et PUBLIER bloqués, retour Android, TalkBack |
| 4 Studio et catalogue | 200 images, règles, recherche | Règles serveur justes ; détourages, logos et recherche à corriger |
| 5 Serveur | Concurrence, vie privée, charge | Interblocage, photo privée exposée, aucune requête en cascade |
| 6 Produit | Boucle de retour | La promesse s'arrête à une génération ; proposition du sprint 4 |
| 7 Tests | Parcours et tournée des écrans | Tournée rejouable de 87 captures, avec relevé des erreurs ; 6 défauts trouvés en fin de reprise, 3 corrigés, 1 contourné (portrait), 2 ouverts (B-057) |
| 8 Livraison | CI, signature, mémoire | APK release démarré en CI, mémoire de l'arbre divisée par 10 |
| Relecture | Diff complet | 10 remarques : 2 sur les tests, 8 défauts, toutes traitées |

## 7. Tests exécutés
- **En local** : 66 tests API sur PostgreSQL réel, 123 tests Flutter, 8 contrôles du catalogue, analyse sans remarque. Tous réussis.
- **App réelle sous Linux (pas Android)** : tournée de 87 captures au format A56, aucune erreur Flutter.
- **Émulateur Android 14, vraie API et PostgreSQL** ([exécution](https://github.com/Lucavd46/mutation-/actions/runs/51594143796), commit `896e7c7`) : tout est réussi, 190 captures.

| Test Android | Durée | Contenu |
|---|---|---|
| APK release | — | Installé, ouvert, aucun plantage |
| Parcours complet | 41 s | Compte, connexion, recherche, publication, mutation entre comptes, arbre |
| Luca, Enzo, Yuki | 54 s | Abonnement, j'aime, favoris, alertes, pièce sur trois générations, relance de l'app |
| Tous les écrans, 1080×2340 | 6 min 20 | 87 captures au format du Galaxy A56 |
| Tous les écrans, 360×640 dp | 6 min 02 | 87 captures sur petit écran |
| Robustesse | 1 min 51 | Double appui, serveur coupé, erreurs 500, changement de compte, relance hors ligne |

Sur le petit écran, l'émulateur lui-même s'est arrêté 4 fois sur 6, sans erreur de l'application. Avec une version plus ancienne de l'émulateur, la tournée a réussi 3 fois sur 3 ([exécution](https://github.com/Lucavd46/mutation-/actions/runs/51616251925)). Le défaut vient donc très probablement de l'émulateur, sans preuve définitive (B-058). Sur la capture de démarrage, « Pixel Launcher isn't responding » vient du bureau de l'émulateur, pas de MUTATION.

## 8. Non vérifié
- Aucun vrai téléphone : clavier Samsung, TalkBack réel, appareil photo, vibration, fluidité du contour et de l'ombre.
- Plusieurs serveurs en parallèle, réseau lent réel, vraie latence.
- Aucun utilisateur réel : l'envie de revenir reste une hypothèse.

## 9. Recommandations, dans l'ordre
1. Tester cette version à deux téléphones avec `docs/TEST_DEUX_TELEPHONES.md`.
2. Trancher D-041 et la visibilité du dépôt.
3. Fusionner les PR dans l'ordre 2, 3, 4, 5, 6.
4. Valider le noyau 1 à 3 du sprint 4 (`docs/SPRINT4_PROPOSITION.md`).
5. Avant une bêta : suppression de compte, mot de passe oublié, stockage des images hors du PC.
