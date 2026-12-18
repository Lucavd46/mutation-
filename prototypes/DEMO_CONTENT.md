# Contenu de démonstration commun aux 3 prototypes d'accueil

But : luca compare UNIQUEMENT la direction artistique. Les 3 prototypes affichent exactement ces données (fictives, à marquer « Données de démonstration » une fois, discrètement).
Aucun logo ni visuel de marque réelle : les pièces sont des illustrations SVG génériques maison. Les noms de marques n'apparaissent pas (D-005) ; on décrit la pièce.

## Posts du feed (dans cet ordre)

1. **Post vedette** — lignée `MT-7K2Q`, **G3**, créateur `@nadia.wav` (Lyon), style « Archive × Workwear ».
   Pièces : hoodie gris délavé oversize · **cargo beige (HÉRITÉ de G2)** · runners argent/gris · casquette 5-panel noire (secondaire).
   Arbre : 128 mutations, 41 stylistes, 9 pays, 4 branches. 2,4 k likes, 312 enregistrements.
   Ascendance :
   - G0 `@kofi.fit` : veste workwear bleue · baggy noir · baskets montantes blanc/gris
   - G1 `@lea.archv` : maillot de foot vintage vert · **baggy noir (hérité de G0)** · baskets basses blanches
   - G2 `@tomo.kyoto` : maillot de foot vintage vert (hérité de G1) · cargo beige · sabots/derbies marron  → pièce gardée = maillot
   - G3 `@nadia.wav` : hoodie gris · **cargo beige (hérité de G2)** · runners argent
   (Le cargo est donc hérité depuis G2 : « survit depuis 2 générations ». La pièce la plus durable de l'arbre complet = le maillot vert, 5 générations sur une autre branche.)
2. `@ines.k` — G0 (création originale), « Y2K », 0 mutation encore → CTA « Sois le premier à muter ». Pièces : baby tee argenté, jean taille basse délavé bleu clair, baskets plateformes blanches, lunettes ovales teintées.
3. `@daily.drop` (compte officiel badgé) — **DAILY DROP du jour** : pièce imposée = bombers orange. Compteur « 17 h 42 restantes », 1 284 participations.
4. `@yanis.skt` — G5, « Skate », lignée `MT-2B9F`, pièce héritée = jean baggy brut. Pièces : t-shirt imprimé blanc, jean brut, skate shoes noires, bonnet rouge.
5. `@mika.tech` — G1, « Gorpcore / Techwear », pièce héritée = coupe-vent noir technique. Pièces : coupe-vent noir, pantalon cargo gris technique, trail shoes kaki, sac bandoulière.

## Interactions obligatoires (aucun bouton sans action)
- Scroll vertical avec snap (molette, swipe tactile, flèches ↑/↓).
- Like (toggle + compteur), Enregistrer (toggle), Partager (feuille in-page avec « Copier le lien » simulé), Suivre (toggle).
- **MUTATE** : ouvre un mini-flux : (1) choisir LA pièce principale à garder parmi celles de la tenue, (2) les autres pièces se vident et 3 propositions de remplacement par slot s'affichent, (3) « Publier G4 » → animation de naissance de la nouvelle génération. Tout simulé localement.
- **DNA / Lignée** : ouvre une vue de l'arbre (G0 → G3 avec 1-2 branches latérales), pièce héritée surlignée, stats (mutations, stylistes, pays, pièce la plus durable).
- Navigation basse FEED · EXPLORE · CREATE · ARENA · PROFILE : chaque onglet affiche un écran court dans la même direction (pas de bouton mort). CREATE ouvre une ébauche du Fit Builder (canvas flat lay avec 3-4 pièces déplaçables).
- Haptique : navigator.vibrate(10) quand disponible (try/catch). prefers-reduced-motion respecté.
