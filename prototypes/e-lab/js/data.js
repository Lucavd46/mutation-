/* ==========================================================================
   MUTATION — AFTERHOURS LAB · js/data.js  (propriété : FRONT-CORE)
   DONNÉES DE DÉMONSTRATION — toutes fictives, marquées demo:true.
   Aucune marque réelle (D-005) : les pièces sont décrites, jamais nommées par une marque.
   Règle de mutation (D-002 / D-021) vérifiée au chargement par M.data.validate().
   ========================================================================== */
(function () {
  'use strict';
  var M = window.M = window.M || {};
  var D = M.data = { demo: true, label: 'Données de démonstration' };

  /* ------------------------------------------------------------------ familles & catégories (18) */
  D.families = [
    { id: 'haut', label: 'Haut', main: true },
    { id: 'couche', label: 'Couche extérieure', main: true },
    { id: 'bas', label: 'Bas', main: true },
    { id: 'chaussures', label: 'Chaussures', main: true },
    { id: 'secondaire', label: 'Secondaire', main: false }
  ];
  D.categories = [
    { id: 'tshirt', label: 'T-shirts', family: 'haut' },
    { id: 'maillot', label: 'Maillots', family: 'haut' },
    { id: 'hoodie', label: 'Hoodies', family: 'haut' },
    { id: 'pull', label: 'Pulls', family: 'haut' },
    { id: 'veste', label: 'Vestes', family: 'couche' },
    { id: 'manteau', label: 'Manteaux', family: 'couche' },
    { id: 'jean', label: 'Jeans', family: 'bas' },
    { id: 'baggy', label: 'Baggys', family: 'bas' },
    { id: 'cargo', label: 'Cargos', family: 'bas' },
    { id: 'jogging', label: 'Joggings', family: 'bas' },
    { id: 'short', label: 'Shorts', family: 'bas' },
    { id: 'chaussures', label: 'Sneakers & chaussures', family: 'chaussures' },   // D-021
    { id: 'casquette', label: 'Casquettes', family: 'secondaire' },
    { id: 'bonnet', label: 'Bonnets', family: 'secondaire' },
    { id: 'lunettes', label: 'Lunettes', family: 'secondaire' },
    { id: 'sac', label: 'Sacs', family: 'secondaire' },
    { id: 'bijoux', label: 'Bijoux', family: 'secondaire' },
    { id: 'accessoire', label: 'Accessoires', family: 'secondaire' }
  ];
  /* univers (13 du brief) */
  D.universes = [
    { id: 'streetwear', label: 'Streetwear', code: 'STR' },
    { id: 'y2k', label: 'Y2K', code: 'Y2K' },
    { id: 'archive', label: 'Archive', code: 'ARC' },
    { id: 'opium', label: 'Opium', code: 'OPM' },
    { id: 'skate', label: 'Skate', code: 'SKT' },
    { id: 'workwear', label: 'Workwear', code: 'WRK' },
    { id: 'gorpcore', label: 'Gorpcore', code: 'GRP' },
    { id: 'minimal', label: 'Minimaliste', code: 'MIN' },
    { id: 'techwear', label: 'Techwear', code: 'TCH' },
    { id: 'luxe', label: 'Luxury streetwear', code: 'LUX' },
    { id: 'oldschool', label: 'Old school', code: 'OLD' },
    { id: 'football', label: 'Football culture', code: 'FTB' },
    { id: 'japan', label: 'Japanese streetwear', code: 'JPN' }
  ];

  /* ------------------------------------------------------------------ catalogue (51 pièces génériques)
     Champ `art` = brief visuel pour l'agent visuels (assets/garments/<id>.svg, 600×600, fond transparent,
     rendu « photo produit détourée » : voir les 3 SVG de référence hoodie_grey / cargo_beige / runner_silver). */
  var CAT_FAMILY = {}; D.categories.forEach(function (c) { CAT_FAMILY[c.id] = c.family; });
  function P(id, name, cat, colors, hex, univ, price, fit, season, pop, isNew, art) {
    return { id: id, name: name, cat: cat, family: CAT_FAMILY[cat], colors: colors, hex: hex, universes: univ, price: price,
      fit: fit, season: season, popularity: pop, isNew: !!isNew, img: 'assets/garments/' + id + '.svg', art: art, demo: true };
  }
  D.pieces = [
    /* — Hauts : T-shirts — */
    P('tee_white_heavy', 'T-shirt heavyweight blanc', 'tshirt', ['blanc'], '#EDEBE4', ['minimal', 'streetwear'], 35, 'boxy', 'toutes', 88, false,
      'T-shirt blanc cassé à plat, coupe boxy épaules tombantes, col côtelé épais, coton lourd mat avec plis doux au ventre, ourlets doubles piqûres visibles.'),
    P('tee_print_white', 'T-shirt imprimé graphique blanc', 'tshirt', ['blanc', 'noir'], '#F0EEE8', ['skate', 'streetwear'], 40, 'regular', 'été', 74, false,
      'T-shirt blanc à plat, grand graphisme abstrait noir craquelé sur la poitrine (formes géométriques, aucun texte ni logo), col côtelé, léger froissé.'),
    P('tee_stripe', 'T-shirt rayé marine et écru', 'tshirt', ['marine', 'écru'], '#2B3550', ['oldschool', 'minimal'], 30, 'regular', 'été', 52, false,
      'T-shirt manches courtes rayures horizontales marine/écru 1 cm, coton jersey, col rond, ourlets nets, rayures qui suivent les plis.'),
    P('tee_babytee_silver', 'Baby tee argenté', 'tshirt', ['argent'], '#C9CCD1', ['y2k'], 28, 'ajustée', 'été', 69, true,
      'Petit t-shirt court très ajusté, tissu argenté métallisé avec reflets spéculaires nets et dégradés froids, manches courtes cintrées, col rond fin.'),
    /* — Hauts : Maillots — */
    P('jersey_green_vintage', 'Maillot de foot vintage vert', 'maillot', ['vert', 'blanc'], '#1F7A45', ['football', 'archive'], 65, 'ample', 'toutes', 93, false,
      'Maillot de football rétro vert bouteille à col polo blanc, motif ton sur ton en diagonales dans la trame, manches courtes amples, numéro 10 blanc dans le dos non visible, tissu polyester brillant léger. Aucun écusson ni sponsor.'),
    P('jersey_stripe_blue', 'Maillot rayé bleu ciel et blanc', 'maillot', ['bleu ciel', 'blanc'], '#8EC3E8', ['football', 'streetwear'], 55, 'ample', 'été', 61, false,
      'Maillot de foot rayures verticales bleu ciel/blanc larges, col V à liseré bleu marine, manches courtes, maille piquée brillante. Aucun écusson ni sponsor.'),
    P('jersey_red_retro', 'Maillot rétro rouge à manches longues', 'maillot', ['rouge', 'blanc'], '#B3241E', ['football', 'oldschool'], 70, 'regular', 'automne', 57, true,
      'Maillot rétro rouge manches longues, col rond et poignets blancs côtelés, empiècements d\u2019épaules blancs fins, tissu satiné. Aucun écusson.'),
    /* — Hauts : Hoodies — */
    P('hoodie_grey', 'Hoodie heavyweight gris délavé', 'hoodie', ['gris chiné'], '#8D8E8C', ['streetwear', 'archive'], 85, 'oversize', 'automne', 96, false,
      'RÉFÉRENCE. Hoodie oversize gris chiné délavé, molleton épais, capuche doublée, poche kangourou, bord-côtes aux poignets et à la taille, cordons plats écrus.'),
    P('hoodie_black_zip', 'Hoodie zippé noir', 'hoodie', ['noir'], '#1C1C1C', ['opium', 'streetwear'], 90, 'ajustée', 'automne', 72, false,
      'Hoodie zippé noir profond, zip métal argent pleine longueur légèrement ouvert en haut, capuche, poches passepoilées, coutures ton sur ton, plis brillants subtils.'),
    /* — Hauts : Pulls — */
    P('knit_mohair_cream', 'Pull mohair écru', 'pull', ['écru'], '#E6DCC6', ['minimal', 'luxe'], 120, 'oversize', 'hiver', 58, true,
      'Pull col rond en mohair écru, texture duveteuse avec poils qui dépassent du contour (halo léger), mailles visibles, poignets côtelés larges.'),
    P('knit_jacquard_brown', 'Pull jacquard marron', 'pull', ['marron', 'écru'], '#6B4A33', ['archive', 'workwear'], 95, 'regular', 'hiver', 49, false,
      'Pull col rond marron chocolat avec bande jacquard géométrique écru/rouille sur la poitrine, mailles épaisses visibles, côtes aux poignets.'),
    /* — Couches : Vestes — */
    P('jacket_workwear_blue', 'Veste de travail bleue', 'veste', ['bleu bugatti'], '#2F55A4', ['workwear', 'archive'], 110, 'boxy', 'mi-saison', 84, false,
      'Veste de travail en toile de coton bleu vif délavé, col chemise, 5 boutons métal, 3 poches plaquées surpiquées, usure blanchie aux coutures et coudes.'),
    P('bomber_orange', 'Bombers orange', 'veste', ['orange', 'noir'], '#F26A1B', ['streetwear', 'oldschool'], 130, 'regular', 'mi-saison', 91, false,
      'Bombers nylon orange vif brillant, bord-côtes noirs au col/poignets/taille, zip central, poche à zip sur la manche gauche, gonflant matelassé léger avec reflets.'),
    P('windbreaker_black', 'Coupe-vent technique noir', 'veste', ['noir'], '#151617', ['gorpcore', 'techwear'], 140, 'regular', 'mi-saison', 77, false,
      'Coupe-vent technique noir mat, capuche intégrée, zip étanche, poches poitrine à zip, coutures thermocollées, tissu légèrement froissé aux reflets satinés.'),
    P('jacket_denim_light', 'Veste en jean délavée', 'veste', ['bleu clair'], '#8FA9C7', ['oldschool', 'skate'], 75, 'boxy', 'mi-saison', 63, false,
      'Veste en jean bleu clair très délavé, coutures orange, boutons métal, 2 poches poitrine à rabat, plis blanchis, texture sergé visible.'),
    P('jacket_varsity', 'Veste varsity noire et écru', 'veste', ['noir', 'écru'], '#202020', ['oldschool', 'streetwear'], 160, 'regular', 'automne', 70, true,
      'Veste teddy : corps en laine bouillie noire, manches en simili cuir écru, bord-côtes rayés noir/écru, boutons pression, grande lettre M en chenille sur la poitrine.'),
    /* — Couches : Manteaux — */
    P('puffer_black', 'Doudoune courte noire', 'manteau', ['noir'], '#121314', ['streetwear', 'gorpcore'], 180, 'oversize', 'hiver', 86, false,
      'Doudoune courte noire très gonflée, gros boudins horizontaux, nylon brillant avec reflets spéculaires sur chaque boudin, col montant, zip.'),
    P('coat_wool_grey', 'Manteau long en laine gris', 'manteau', ['gris anthracite'], '#4B4C4F', ['opium', 'minimal', 'luxe'], 220, 'longue', 'hiver', 54, false,
      'Manteau long droit en laine gris anthracite, revers crantés, 3 boutons, poches à rabat, drapé lourd, texture laine feutrée.'),
    P('parka_khaki', 'Parka militaire kaki', 'manteau', ['kaki'], '#5E6440', ['workwear', 'gorpcore'], 150, 'ample', 'hiver', 46, false,
      'Parka militaire kaki olive, capuche, 4 poches à soufflet, cordon de serrage à la taille, toile coton épaisse, coutures surpiquées.'),
    /* — Bas : Jeans — */
    P('jeans_lowrise_light', 'Jean taille basse délavé', 'jean', ['bleu clair'], '#9DB7D5', ['y2k'], 60, 'évasée', 'toutes', 71, false,
      'Jean taille basse bleu clair très délavé, jambe évasée, moustaches blanchies aux hanches, surpiqûres dorées, ourlets effilochés.'),
    P('jeans_baggy_raw', 'Jean baggy brut', 'jean', ['indigo brut'], '#1E2A44', ['skate', 'streetwear', 'japan'], 90, 'baggy', 'toutes', 89, false,
      'Jean baggy indigo brut très sombre, jambes larges qui cassent sur le bas, sergé visible, surpiqûres orangées, rivets cuivre, plis de taille.'),
    P('jeans_straight_black', 'Jean droit noir délavé', 'jean', ['noir délavé'], '#2E2F31', ['minimal', 'opium'], 70, 'droite', 'toutes', 62, false,
      'Jean droit noir délavé tirant sur le gris, coutures ton sur ton, légères moustaches, ourlet net.'),
    P('jeans_carpenter', 'Jean carpenter écru', 'jean', ['écru'], '#DCCFB4', ['workwear'], 85, 'ample', 'été', 55, true,
      'Jean carpenter écru, poche à outils latérale et passant marteau, double genou, coutures marron, toile épaisse.'),
    /* — Bas : Baggys — */
    P('baggy_black', 'Baggy noir', 'baggy', ['noir'], '#161616', ['streetwear', 'skate'], 70, 'baggy', 'toutes', 87, false,
      'Pantalon baggy noir en toile, jambes très larges, plis amples, poches italiennes, ceinture à passants, ourlets qui s\u2019empilent.'),
    P('baggy_cream', 'Baggy crème plissé', 'baggy', ['crème'], '#E4DCC8', ['luxe', 'minimal'], 95, 'baggy', 'été', 48, true,
      'Pantalon baggy crème à pinces, tombé fluide, pli marqué devant, toile légère, ceinture haute.'),
    /* — Bas : Cargos — */
    P('cargo_beige', 'Cargo beige', 'cargo', ['beige'], '#C2AE8B', ['workwear', 'archive', 'streetwear'], 75, 'ample', 'toutes', 94, false,
      'RÉFÉRENCE. Pantalon cargo beige sable, poches à soufflet latérales à rabat, genoux articulés, ceinture à passants, cordons de serrage aux chevilles.'),
    P('cargo_tech_grey', 'Pantalon cargo technique gris', 'cargo', ['gris'], '#5D6066', ['techwear', 'gorpcore'], 110, 'fuselée', 'mi-saison', 68, false,
      'Pantalon cargo technique gris acier, poches à zip étanches, genoux articulés, chevilles à boucles, tissu nylon ripstop mat.'),
    P('cargo_olive', 'Cargo olive', 'cargo', ['olive'], '#5B6338', ['workwear', 'gorpcore'], 70, 'ample', 'toutes', 59, false,
      'Cargo kaki olive, grandes poches à soufflet, toile coton délavée, coutures contrastées, ourlets resserrés.'),
    /* — Bas : Joggings — */
    P('jogger_grey', 'Jogging molleton gris', 'jogging', ['gris chiné'], '#9A9B99', ['streetwear', 'minimal'], 55, 'regular', 'toutes', 75, false,
      'Jogging en molleton gris chiné, chevilles côtelées, cordon blanc, poches latérales, plis doux au genou.'),
    P('trackpant_black', 'Pantalon de survêtement noir à bandes', 'jogging', ['noir', 'blanc'], '#141414', ['oldschool', 'football'], 60, 'droite', 'toutes', 81, false,
      'Pantalon de survêtement en tricot polyester noir brillant, double bande blanche latérale (sans logo), zips aux chevilles.'),
    /* — Bas : Shorts — */
    P('short_mesh_black', 'Short de basket mesh noir', 'short', ['noir', 'blanc'], '#18181A', ['streetwear', 'football'], 35, 'ample', 'été', 64, false,
      'Short de basket en mesh noir perforé, liseré blanc sur les côtés, taille élastique large, tombe sous le genou.'),
    P('short_cargo_khaki', 'Short cargo kaki', 'short', ['kaki'], '#7B7553', ['gorpcore', 'workwear'], 45, 'ample', 'été', 44, false,
      'Short cargo kaki, poches à soufflet, toile ripstop, ceinture à sangle, ourlet au genou.'),
    /* — Chaussures — */
    P('runner_silver', 'Runners argent et gris', 'chaussures', ['argent', 'gris'], '#B9BDC2', ['y2k', 'gorpcore', 'streetwear'], 140, 'running', 'toutes', 95, false,
      'RÉFÉRENCE. Chaussure de running rétro vue de profil, empiècements mesh gris et overlays argent métallisé, semelle épaisse à bulles, lacets gris.'),
    P('hightop_white_grey', 'Baskets montantes blanc et gris', 'chaussures', ['blanc', 'gris'], '#E6E6E2', ['oldschool', 'streetwear'], 120, 'montante', 'toutes', 83, false,
      'Basket montante de profil, cuir blanc avec empiècements gris clair, col rembourré, lacets blancs, semelle cupsole blanche, perforations à l\u2019avant. Aucun logo.'),
    P('lowtop_white', 'Baskets basses blanches', 'chaussures', ['blanc'], '#F1F0EB', ['minimal', 'streetwear'], 100, 'basse', 'toutes', 90, false,
      'Basket basse tout cuir blanc de profil, semelle cupsole plate, lacets plats, quelques plis de marche à l\u2019avant. Aucun logo.'),
    P('derby_brown', 'Derbies en cuir marron', 'chaussures', ['marron'], '#5A3A22', ['archive', 'japan', 'workwear'], 150, 'derby', 'automne', 58, false,
      'Derby en cuir marron patiné de profil, semelle crantée épaisse, surpiqûre apparente, lacets cirés, reflets cirés sur la pointe.'),
    P('platform_white', 'Baskets plateformes blanches', 'chaussures', ['blanc'], '#F3F2EE', ['y2k'], 90, 'plateforme', 'toutes', 66, true,
      'Basket blanche à semelle plateforme très épaisse (5 cm), cuir lisse, lacets blancs, profil arrondi.'),
    P('skate_black', 'Skate shoes noires', 'chaussures', ['noir', 'blanc'], '#1A1A1A', ['skate'], 75, 'basse', 'toutes', 79, false,
      'Chaussure de skate en daim noir de profil, languette rembourrée, semelle vulcanisée blanche avec liseré noir, usure grise à l\u2019avant.'),
    P('trail_khaki', 'Trail shoes kaki', 'chaussures', ['kaki', 'noir'], '#6E6B4E', ['gorpcore', 'techwear'], 150, 'trail', 'mi-saison', 80, false,
      'Chaussure de trail kaki de profil, mesh technique, cage de laçage rapide noire, semelle crantée agressive noire, pare-pierre caoutchouc.'),
    P('chunky_grey', 'Baskets chunky grises', 'chaussures', ['gris', 'blanc'], '#A6A7A6', ['streetwear', 'luxe'], 160, 'chunky', 'toutes', 73, false,
      'Basket chunky volumineuse de profil, superpositions gris clair/gris/blanc, semelle sculptée très épaisse, lacets épais.'),
    P('boot_black', 'Boots en cuir noir', 'chaussures', ['noir'], '#111111', ['workwear', 'opium'], 170, 'boots', 'hiver', 65, false,
      'Boot en cuir noir lisse, 8 œillets, semelle crantée jaune-noir épaisse, cuir brillant avec reflets durs, lacets noirs.'),
    /* — Secondaires — */
    P('cap_5panel_black', 'Casquette 5-panel noire', 'casquette', ['noir'], '#141414', ['streetwear', 'skate'], 30, 'réglable', 'toutes', 76, false,
      'Casquette 5 panneaux noire en nylon, visière plate courte, fermeture à boucle à l\u2019arrière visible, aucun logo.'),
    P('cap_red', 'Casquette rouge délavée', 'casquette', ['rouge'], '#A8322B', ['oldschool'], 25, 'réglable', 'été', 51, false,
      'Casquette baseball rouge délavée, visière courbée, coton sergé, boutons et œillets brodés, aucun logo.'),
    P('beanie_red', 'Bonnet rouge', 'bonnet', ['rouge'], '#C42B23', ['skate', 'workwear'], 20, 'court', 'hiver', 67, false,
      'Bonnet court rouge vif en maille côtelée, revers épais, côtes bien visibles.'),
    P('beanie_navy', 'Bonnet marine', 'bonnet', ['marine'], '#1F2742', ['workwear', 'minimal'], 20, 'court', 'hiver', 45, false,
      'Bonnet marine en maille côtelée avec revers, laine mate.'),
    P('glasses_oval_tint', 'Lunettes ovales teintées', 'lunettes', ['argent', 'rose'], '#D9A9B8', ['y2k'], 25, 'petite', 'été', 60, true,
      'Petites lunettes ovales sans monture épaisse, verres teintés rose fumé translucides avec reflet, branches fines argentées.'),
    P('glasses_shield', 'Lunettes masque miroir', 'lunettes', ['noir', 'irisé'], '#2B2B30', ['gorpcore', 'y2k'], 40, 'masque', 'été', 47, false,
      'Lunettes masque enveloppantes, verre unique miroir irisé bleu-violet, monture noire fine.'),
    P('bag_crossbody', 'Sac bandoulière technique', 'sac', ['noir'], '#1B1B1D', ['gorpcore', 'techwear'], 45, 'petit', 'toutes', 70, false,
      'Petit sac bandoulière noir en nylon ripstop, sangle réglable avec boucle clip, zip, poche avant.'),
    P('backpack_black', 'Sac à dos roll-top noir', 'sac', ['noir'], '#161618', ['techwear', 'workwear'], 80, 'moyen', 'toutes', 50, false,
      'Sac à dos roll-top noir, rabat enroulé avec boucle, sangles de compression, toile enduite mate.'),
    P('chain_silver', 'Chaîne argent', 'bijoux', ['argent'], '#C8CACC', ['opium', 'streetwear'], 35, 'moyenne', 'toutes', 62, false,
      'Chaîne à mailles gourmette argent posée en boucle irrégulière, reflets métalliques durs.'),
    P('scarf_football', 'Écharpe de supporter', 'accessoire', ['vert', 'blanc'], '#1F7A45', ['football'], 18, 'longue', 'hiver', 43, false,
      'Écharpe de supporter tricotée en bandes vert/blanc, franges aux extrémités, motifs géométriques, aucun nom de club ni texte.')
  ];
  var PIECE = {}; D.pieces.forEach(function (p) { PIECE[p.id] = p; });
  D.piece = function (id) { return PIECE[id] || null; };
  D.isMain = function (id) { var p = PIECE[id]; return !!p && p.family !== 'secondaire'; };
  D.category = function (id) { return D.categories.filter(function (c) { return c.id === id; })[0] || null; };
  D.universe = function (id) { return D.universes.filter(function (u) { return u.id === id; })[0] || null; };

  /* ------------------------------------------------------------------ utilisateurs (16 fictifs + compte officiel + toi) */
  function U(handle, name, city, country, level, dna, bio, extra) {
    var u = { handle: handle, name: name, city: city, country: country, level: level, dna: dna, bio: bio,
      initials: handle.replace(/[^a-z]/gi, '').slice(0, 2).toUpperCase(), followers: 0, following: 0, demo: true };
    for (var k in extra) u[k] = extra[k];
    return u;
  }
  D.users = [
    U('nadia.wav', 'Nadia', 'Lyon', 'FR', 14, { archive: 42, workwear: 31, streetwear: 27 }, 'Friperie le samedi, flash le dimanche.', { followers: 8420, following: 312, rating: 1688 }),
    U('kofi.fit', 'Kofi', 'Bruxelles', 'BE', 19, { workwear: 55, archive: 25, oldschool: 20 }, 'Racine de MT-7K2Q. Je porte du bleu de travail depuis 2019.', { followers: 12900, following: 140, rating: 1742 }),
    U('lea.archv', 'Léa', 'Paris', 'FR', 12, { football: 48, archive: 34, minimal: 18 }, 'Maillots, archives, et rien d\u2019autre.', { followers: 5310, following: 420, rating: 1604 }),
    U('tomo.kyoto', 'Tomo', 'Kyoto', 'JP', 16, { japan: 51, archive: 29, workwear: 20 }, 'Derbies et silhouettes larges.', { followers: 9870, following: 98, rating: 1710 }),
    U('ines.k', 'Inès', 'Marseille', 'FR', 7, { y2k: 70, streetwear: 20, minimal: 10 }, 'Y2K jusqu\u2019au bout des ongles.', { followers: 2140, following: 530, rating: 1522 }),
    U('yanis.skt', 'Yanis', 'Bordeaux', 'FR', 11, { skate: 64, streetwear: 26, japan: 10 }, 'Je casse mes skate shoes en 3 semaines.', { followers: 4020, following: 260, rating: 1580 }),
    U('mika.tech', 'Mika', 'Berlin', 'DE', 13, { gorpcore: 46, techwear: 44, minimal: 10 }, 'Imperméable avant d\u2019être beau. Puis beau.', { followers: 6650, following: 180, rating: 1655 }),
    U('sam.grail', 'Sam', 'Londres', 'GB', 17, { streetwear: 40, workwear: 35, oldschool: 25 }, 'Chasse aux pièces de 1998.', { followers: 11200, following: 75, rating: 1731 }),
    U('zoe.opium', 'Zoé', 'Paris', 'FR', 15, { opium: 62, minimal: 23, luxe: 15 }, 'Noir sur noir, toujours.', { followers: 7780, following: 205, rating: 1676 }),
    U('amara.ftbl', 'Amara', 'Lisbonne', 'PT', 10, { football: 58, streetwear: 30, oldschool: 12 }, 'Les maillots se portent en semaine.', { followers: 3390, following: 340, rating: 1598 }),
    U('ravi.layers', 'Ravi', 'Montréal', 'CA', 9, { gorpcore: 50, streetwear: 30, workwear: 20 }, 'Trois couches minimum, il fait −20.', { followers: 2870, following: 410, rating: 1561 }),
    U('juno.y2k', 'Juno', 'Milan', 'IT', 8, { y2k: 55, luxe: 25, streetwear: 20 }, 'Argent, rose, plateformes.', { followers: 2490, following: 610, rating: 1540 }),
    U('theo.wrk', 'Théo', 'Nantes', 'FR', 6, { workwear: 66, minimal: 20, archive: 14 }, 'Toile, cuir, rien de superflu.', { followers: 1320, following: 150, rating: 1507 }),
    U('kenji.arc', 'Kenji', 'Tokyo', 'JP', 20, { japan: 48, archive: 32, oldschool: 20 }, 'Racine de MT-2B9F. 7 générations, toujours le même jean.', { followers: 15400, following: 60, rating: 1790 }),
    U('luz.min', 'Luz', 'Madrid', 'ES', 9, { minimal: 60, streetwear: 25, luxe: 15 }, 'Moins de pièces, plus de silhouette.', { followers: 3010, following: 220, rating: 1569 }),
    U('oscar.drp', 'Oscar', 'Genève', 'CH', 5, { streetwear: 45, oldschool: 35, football: 20 }, 'Je joue tous les Daily Drops.', { followers: 860, following: 390, rating: 1488 }),
    U('daily.drop', 'Daily Drop', 'MUTATION', '—', 0, { streetwear: 100 }, 'Compte officiel. Une pièce imposée à tous, 24 h.', { official: true, followers: 48200, following: 0 }),
    U('toi', 'Toi', '', 'FR', 1, { streetwear: 40, archive: 35, workwear: 25 }, 'Nouveau labo. Premières mutations en cours.', { me: true, followers: 0, following: 0, rating: 1500 })
  ];
  var USER = {}; D.users.forEach(function (u) { USER[u.handle] = u; });
  D.user = function (h) { return USER[String(h || '').replace(/^@/, '')] || null; };
  D.me = USER.toi;

  /* ------------------------------------------------------------------ tenues
     id, code (lignée), gen, parent, author, city/country, date (ISO), style (univers principal),
     items (ids de pièces : 3–6 principales + 0–4 secondaires), caption, likes, saves, children (total dans l'arbre complet),
     floor ('asphalt'|'concrete'), mode ('lineage'|'original'|'drop'|'battle'). inherited = calculé. */
  function O(id, code, gen, parent, author, date, style, items, caption, stats, extra) {
    var u = USER[author];
    var o = { id: id, code: code, gen: gen, parent: parent, author: author, city: u ? u.city : '', country: u ? u.country : '', date: date,
      style: style, items: items, caption: caption, likes: stats[0], saves: stats[1], children: stats[2] || 0, floor: 'asphalt', mode: 'lineage', demo: true };
    for (var k in extra) o[k] = extra[k];
    return o;
  }
  D.outfits = [
    /* ===== Lignée MT-7K2Q (DEMO_CONTENT.md) — 14 nœuds montrés sur 128 ===== */
    O('o_7k2q_g0', 'MT-7K2Q', 0, null, 'kofi.fit', '2026-09-14', 'workwear', ['jacket_workwear_blue', 'baggy_black', 'hightop_white_grey'], 'Le bleu de travail, c\u2019est un uniforme de nuit aussi.', [6100, 980, 128], { floor: 'concrete' }),
    O('o_7k2q_g1', 'MT-7K2Q', 1, 'o_7k2q_g0', 'lea.archv', '2026-09-22', 'football', ['jersey_green_vintage', 'baggy_black', 'lowtop_white'], 'J\u2019ai gardé le baggy, le reste vient du stade.', [3900, 610, 74]),
    O('o_7k2q_g1b', 'MT-7K2Q', 1, 'o_7k2q_g0', 'sam.grail', '2026-09-25', 'workwear', ['jacket_workwear_blue', 'tee_white_heavy', 'jeans_carpenter', 'boot_black'], 'Même veste, version chantier londonien.', [2700, 402, 31], { floor: 'concrete' }),
    O('o_7k2q_g2', 'MT-7K2Q', 2, 'o_7k2q_g1', 'tomo.kyoto', '2026-10-03', 'japan', ['jersey_green_vintage', 'cargo_beige', 'derby_brown'], 'Le maillot avec des derbies. Kyoto approuve.', [3100, 520, 46]),
    O('o_7k2q_g2b', 'MT-7K2Q', 2, 'o_7k2q_g1b', 'theo.wrk', '2026-10-08', 'workwear', ['knit_jacquard_brown', 'cargo_olive', 'boot_black', 'beanie_navy'], 'Les boots ont survécu. Le reste a pris l\u2019hiver.', [940, 133, 6], { floor: 'concrete' }),
    O('o_7k2q_g2c', 'MT-7K2Q', 2, 'o_7k2q_g1', 'amara.ftbl', '2026-10-05', 'football', ['jersey_green_vintage', 'short_mesh_black', 'chunky_grey', 'scarf_football'], 'Jour de match, version Lisbonne.', [2200, 290, 22]),
    O('o_7k2q_g2d', 'MT-7K2Q', 2, 'o_7k2q_g1b', 'mika.tech', '2026-10-11', 'gorpcore', ['windbreaker_black', 'jeans_carpenter', 'trail_khaki', 'bag_crossbody'], 'Le carpenter part en randonnée.', [1450, 210, 9]),
    O('o_7k2q_g3', 'MT-7K2Q', 3, 'o_7k2q_g2', 'nadia.wav', '2026-11-02', 'archive', ['hoodie_grey', 'cargo_beige', 'runner_silver', 'cap_5panel_black'], 'Archive × Workwear. Le cargo continue sa route.', [2400, 312, 17], { featured: true }),
    O('o_7k2q_g3c', 'MT-7K2Q', 3, 'o_7k2q_g2c', 'kenji.arc', '2026-10-19', 'japan', ['jersey_green_vintage', 'jacket_denim_light', 'jeans_straight_black', 'skate_black'], 'Le maillot sous le denim, comme en 1996.', [3600, 540, 15]),
    O('o_7k2q_g3d', 'MT-7K2Q', 3, 'o_7k2q_g2', 'zoe.opium', '2026-10-24', 'opium', ['coat_wool_grey', 'hoodie_black_zip', 'baggy_cream', 'derby_brown', 'chain_silver'], 'J\u2019ai volé les derbies de Tomo.', [2900, 470, 8]),
    O('o_7k2q_g4', 'MT-7K2Q', 4, 'o_7k2q_g3', 'luz.min', '2026-11-20', 'minimal', ['tee_white_heavy', 'jogger_grey', 'runner_silver', 'bag_crossbody'], 'Les runners de Nadia, et presque rien autour.', [1100, 160, 3]),
    O('o_7k2q_g4d', 'MT-7K2Q', 4, 'o_7k2q_g3', 'ines.k', '2026-11-28', 'skate', ['hoodie_grey', 'short_cargo_khaki', 'skate_black', 'beanie_red'], 'Le hoodie, mais en short. Fin novembre. Oui.', [870, 98, 1]),
    O('o_7k2q_g4c', 'MT-7K2Q', 4, 'o_7k2q_g3c', 'juno.y2k', '2026-11-06', 'y2k', ['jersey_green_vintage', 'jeans_lowrise_light', 'platform_white', 'glasses_oval_tint'], 'Le maillot passe à l\u2019an 2000.', [1980, 260, 6]),
    O('o_7k2q_g5c', 'MT-7K2Q', 5, 'o_7k2q_g4c', 'ravi.layers', '2026-12-01', 'gorpcore', ['jersey_green_vintage', 'puffer_black', 'trackpant_black', 'trail_khaki'], 'Cinquième génération pour ce maillot. Il fait −14.', [1630, 240, 2]),

    /* ===== Lignée MT-2B9F (profonde, G0→G7) — le jean baggy brut traverse 7 générations ===== */
    O('o_2b9f_g0', 'MT-2B9F', 0, null, 'kenji.arc', '2026-06-02', 'japan', ['jacket_varsity', 'jeans_baggy_raw', 'lowtop_white', 'cap_red'], 'Un jean brut. On verra jusqu\u2019où il va.', [9800, 2100, 342], { floor: 'concrete' }),
    O('o_2b9f_g1', 'MT-2B9F', 1, 'o_2b9f_g0', 'sam.grail', '2026-06-20', 'streetwear', ['hoodie_black_zip', 'jeans_baggy_raw', 'chunky_grey'], 'Londres garde le jean.', [5200, 880, 120]),
    O('o_2b9f_g2', 'MT-2B9F', 2, 'o_2b9f_g1', 'theo.wrk', '2026-07-09', 'workwear', ['knit_jacquard_brown', 'jeans_baggy_raw', 'boot_black'], 'Toujours lui. Il commence à marquer.', [2100, 330, 64], { floor: 'concrete' }),
    O('o_2b9f_g3', 'MT-2B9F', 3, 'o_2b9f_g2', 'amara.ftbl', '2026-07-30', 'football', ['jersey_stripe_blue', 'jeans_baggy_raw', 'runner_silver'], 'Le jean brut au stade.', [2600, 410, 51]),
    O('o_2b9f_g4', 'MT-2B9F', 4, 'o_2b9f_g3', 'mika.tech', '2026-08-21', 'techwear', ['windbreaker_black', 'jeans_baggy_raw', 'trail_khaki'], 'Berlin, 3 h du matin, le jean tient.', [1900, 290, 33]),
    O('o_2b9f_g4b', 'MT-2B9F', 4, 'o_2b9f_g3', 'ravi.layers', '2026-08-28', 'gorpcore', ['jersey_stripe_blue', 'cargo_tech_grey', 'chunky_grey', 'glasses_shield'], 'Branche : le maillot rayé part en montagne.', [760, 90, 4]),
    O('o_2b9f_g5', 'MT-2B9F', 5, 'o_2b9f_g4', 'yanis.skt', '2026-10-12', 'skate', ['tee_print_white', 'jeans_baggy_raw', 'skate_black', 'beanie_red'], 'Cinq générations, et il finit au skatepark.', [1700, 240, 21]),
    O('o_2b9f_g6', 'MT-2B9F', 6, 'o_2b9f_g5', 'juno.y2k', '2026-11-09', 'y2k', ['tee_stripe', 'jeans_lowrise_light', 'skate_black'], 'J\u2019ai gardé les skate shoes, pas le jean. Désolée.', [1200, 150, 7]),
    O('o_2b9f_g6b', 'MT-2B9F', 6, 'o_2b9f_g5', 'zoe.opium', '2026-11-15', 'opium', ['coat_wool_grey', 'jeans_baggy_raw', 'derby_brown', 'chain_silver'], 'Septième génération pour ce jean. Record de l\u2019arbre.', [3300, 610, 5]),
    O('o_2b9f_g7', 'MT-2B9F', 7, 'o_2b9f_g6', 'luz.min', '2026-12-10', 'minimal', ['tee_stripe', 'trackpant_black', 'platform_white'], 'G7. La marinière tient la ligne.', [640, 70, 0]),

    /* ===== Lignée MT-4TQX (gorpcore) ===== */
    O('o_4tqx_g0', 'MT-4TQX', 0, null, 'ravi.layers', '2026-11-01', 'gorpcore', ['windbreaker_black', 'short_cargo_khaki', 'hightop_white_grey', 'backpack_black'], 'Coupe-vent et short : la météo n\u2019a pas voté.', [1300, 190, 12]),
    O('o_4tqx_g1', 'MT-4TQX', 1, 'o_4tqx_g0', 'mika.tech', '2026-11-18', 'gorpcore', ['windbreaker_black', 'cargo_tech_grey', 'trail_khaki', 'bag_crossbody'], 'Gorpcore / Techwear. Le coupe-vent reste.', [1850, 330, 5]),

    /* ===== Originale G0 sans mutation ===== */
    O('o_ines_g0', 'MT-9YK2', 0, null, 'ines.k', '2026-12-17', 'y2k', ['tee_babytee_silver', 'jeans_lowrise_light', 'platform_white', 'glasses_oval_tint'], 'Création originale. Qui ose la muter ?', [420, 37, 0], { mode: 'original' }),

    /* ===== Daily Drop du jour : bombers orange imposé ===== */
    O('o_drop_1', 'DROP-1812', 0, null, 'oscar.drp', '2026-12-18', 'streetwear', ['bomber_orange', 'tee_white_heavy', 'baggy_black', 'lowtop_white'], 'Drop du jour, version basique.', [310, 22, 0], { mode: 'drop' }),
    O('o_drop_2', 'DROP-1812', 0, null, 'zoe.opium', '2026-12-18', 'opium', ['bomber_orange', 'hoodie_black_zip', 'jeans_straight_black', 'boot_black', 'chain_silver'], 'L\u2019orange dans le noir total.', [880, 95, 0], { mode: 'drop', floor: 'concrete' }),
    O('o_drop_3', 'DROP-1812', 0, null, 'juno.y2k', '2026-12-18', 'y2k', ['bomber_orange', 'tee_babytee_silver', 'jeans_lowrise_light', 'platform_white', 'glasses_shield'], 'Bombers + argent. Évidemment.', [540, 61, 0], { mode: 'drop' }),

    /* ===== Battles : même point de départ ===== */
    O('o_bt1_a', 'BT-0412', 0, null, 'amara.ftbl', '2026-12-17', 'football', ['jersey_red_retro', 'trackpant_black', 'lowtop_white', 'scarf_football'], 'Entrée A.', [0, 0, 0], { mode: 'battle' }),
    O('o_bt1_b', 'BT-0412', 0, null, 'kenji.arc', '2026-12-17', 'japan', ['jersey_red_retro', 'coat_wool_grey', 'baggy_cream', 'derby_brown'], 'Entrée B.', [0, 0, 0], { mode: 'battle', floor: 'concrete' }),
    O('o_bt2_a', 'BT-0398', 0, null, 'luz.min', '2026-12-12', 'minimal', ['puffer_black', 'knit_mohair_cream', 'baggy_cream', 'lowtop_white'], 'Entrée A.', [0, 0, 0], { mode: 'battle' }),
    O('o_bt2_b', 'BT-0398', 0, null, 'zoe.opium', '2026-12-12', 'opium', ['puffer_black', 'hoodie_black_zip', 'jeans_straight_black', 'boot_black', 'chain_silver'], 'Entrée B.', [0, 0, 0], { mode: 'battle' })
  ];

  var OUT = {};
  function indexOutfits() { OUT = {}; D.outfits.forEach(function (o) { OUT[o.id] = o; }); }
  indexOutfits();
  /** Tenue par id (y compris les tenues publiées par l'utilisateur, dans M.state.published). */
  D.outfit = function (id) {
    if (OUT[id]) return OUT[id];
    var pub = (M.state && M.state.published) || [];
    for (var i = 0; i < pub.length; i++) if (pub[i].id === id) return pub[i];
    return null;
  };
  /** Toutes les tenues : démo + publiées par l'utilisateur. */
  D.allOutfits = function () { return D.outfits.concat((M.state && M.state.published) || []); };
  /** Ids de pièces d'une tenue (items peut contenir des objets {p,…}). */
  D.ids = function (o) { return (o.items || []).map(function (it) { return typeof it === 'object' ? it.p : it; }); };

  /** Pièce héritée = la pièce principale commune avec le parent (exactement une, D-002). */
  function computeInherited(o) {
    if (!o.parent) return null;
    var par = D.outfit(o.parent); if (!par) return null;
    var pids = D.ids(par);
    var common = D.ids(o).filter(function (id) { return D.isMain(id) && pids.indexOf(id) >= 0; });
    return common[0] || null;
  }
  D.outfits.forEach(function (o) { o.inherited = computeInherited(o); });
  D.computeInherited = computeInherited;

  /**
   * Infos d'héritage : { piece, fromGen (gén. du parent), originGen (gén. où la pièce est apparue sur cette branche),
   *   survived (nb de générations successives qui la portent, y compris celle-ci) }
   */
  D.inheritance = function (o) {
    var pid = o.inherited || computeInherited(o); if (!pid) return null;
    var cur = o, origin = o.gen, n = 1;
    while (cur.parent) {
      var par = D.outfit(cur.parent);
      if (!par || D.ids(par).indexOf(pid) < 0) break;
      origin = par.gen; n++; cur = par;
    }
    var p = D.outfit(o.parent);
    return { piece: pid, fromGen: p ? p.gen : o.gen - 1, originGen: origin, survived: n };
  };
  D.ancestors = function (id) { var out = [], o = D.outfit(id); while (o && o.parent) { o = D.outfit(o.parent); if (o) out.unshift(o); } return out; };
  D.childrenOf = function (id) { return D.allOutfits().filter(function (o) { return o.parent === id; }); };
  D.root = function (id) { var a = D.ancestors(id); return a.length ? a[0] : D.outfit(id); };

  /* ------------------------------------------------------------------ lignées */
  D.lineages = {
    'MT-7K2Q': { code: 'MT-7K2Q', root: 'o_7k2q_g0', title: 'Archive × Workwear', totals: { mutations: 128, stylists: 41, countries: 9, branches: 4, maxGen: 5 },
      durable: { piece: 'jersey_green_vintage', generations: 5 }, demo: true },
    'MT-2B9F': { code: 'MT-2B9F', root: 'o_2b9f_g0', title: 'Le jean qui ne meurt pas', totals: { mutations: 342, stylists: 118, countries: 17, branches: 9, maxGen: 7 },
      durable: { piece: 'jeans_baggy_raw', generations: 7 }, demo: true },
    'MT-4TQX': { code: 'MT-4TQX', root: 'o_4tqx_g0', title: 'Coupe-vent', totals: { mutations: 12, stylists: 9, countries: 4, branches: 2, maxGen: 2 },
      durable: { piece: 'windbreaker_black', generations: 2 }, demo: true }
  };
  /** Nœuds d'une lignée (démo + publiés), triés par génération puis date. */
  D.lineageNodes = function (code) {
    return D.allOutfits().filter(function (o) { return o.code === code; })
      .sort(function (a, b) { return a.gen - b.gen || (a.date < b.date ? -1 : 1); });
  };
  /**
   * Statistiques de transmission d'une lignée : par pièce, nb de tenues qui la portent, nb de transmissions
   * (enfant qui l'a gardée), plus longue survie (générations consécutives).
   */
  D.transmissionStats = function (code) {
    var nodes = D.lineageNodes(code), stats = {};
    nodes.forEach(function (o) {
      D.ids(o).forEach(function (pid) {
        if (!D.isMain(pid)) return;
        var s = stats[pid] = stats[pid] || { piece: pid, worn: 0, transmitted: 0, longest: 0 };
        s.worn++;
      });
      if (o.inherited && stats[o.inherited]) {
        stats[o.inherited].transmitted++;
        var inf = D.inheritance(o); if (inf) stats[o.inherited].longest = Math.max(stats[o.inherited].longest, inf.survived);
      }
    });
    return Object.keys(stats).map(function (k) { return stats[k]; })
      .sort(function (a, b) { return b.transmitted - a.transmitted || b.longest - a.longest || b.worn - a.worn; });
  };

  /**
   * Passeport de pièce : toutes les tenues qui portent la pièce, avec la lignée, la génération, la ville,
   * et si elle y est héritée. → { piece, entries:[{outfit, inherited}], cities:[…], generations, lineages:[codes] }
   */
  D.passport = function (pid) {
    var entries = D.allOutfits().filter(function (o) { return D.ids(o).indexOf(pid) >= 0; })
      .sort(function (a, b) { return a.date < b.date ? -1 : 1; })
      .map(function (o) { return { outfit: o, inherited: o.inherited === pid }; });
    var cities = [], lin = [];
    entries.forEach(function (e) { if (cities.indexOf(e.outfit.city) < 0) cities.push(e.outfit.city); if (lin.indexOf(e.outfit.code) < 0) lin.push(e.outfit.code); });
    var best = 0; entries.forEach(function (e) { if (e.inherited) { var i = D.inheritance(e.outfit); if (i) best = Math.max(best, i.survived); } });
    return { piece: D.piece(pid), entries: entries, cities: cities, lineages: lin, generations: best || (entries.length ? 1 : 0), demo: true };
  };

  /* ------------------------------------------------------------------ validation D-002 / D-021 */
  /** → { ok, errors:[…] } ; vérifie 3–6 principales (≥1 haut ou couche extérieure), ≥1 bas, ≥1 chaussures, 0–4 secondaires, mutation = 1 pièce principale du parent. */
  D.validate = function (o) {
    var ids = D.ids(o), errors = [];
    var main = ids.filter(D.isMain), sec = ids.filter(function (id) { return !D.isMain(id); });
    var fam = function (f) { return main.filter(function (id) { return PIECE[id].family === f; }).length; };
    if (ids.some(function (id) { return !PIECE[id]; })) errors.push('pièce inconnue');
    if (main.length < 3 || main.length > 6) errors.push('3 à 6 pièces principales (' + main.length + ')');
    // « ≥ 1 haut » = haut du corps : Haut OU Couche extérieure (DEMO_CONTENT : G0 @kofi.fit = veste + baggy + baskets).
    if (fam('haut') + fam('couche') < 1) errors.push('au moins 1 haut (haut ou couche extérieure)');
    if (fam('bas') < 1) errors.push('au moins 1 bas');
    if (fam('chaussures') < 1) errors.push('au moins 1 paire de chaussures');
    if (sec.length > 4) errors.push('4 pièces secondaires maximum');
    if (o.parent) {
      var par = D.outfit(o.parent);
      if (!par) errors.push('parent introuvable');
      else {
        var common = main.filter(function (id) { return D.ids(par).indexOf(id) >= 0; });
        if (common.length !== 1) errors.push('une mutation garde exactement 1 pièce principale du parent (' + common.length + ')');
        if (par.gen + 1 !== o.gen) errors.push('génération incohérente');
      }
    }
    return { ok: !errors.length, errors: errors };
  };

  /* ------------------------------------------------------------------ Daily Drop */
  D.drop = { id: 'DROP-1812', date: '2026-12-18', piece: 'bomber_orange', title: 'Le bombers orange', endsInSec: 17 * 3600 + 42 * 60, participants: 1284,
    outfits: ['o_drop_1', 'o_drop_2', 'o_drop_3'], rule: 'Intègre la pièce imposée, compose le reste librement.', demo: true };

  /* ------------------------------------------------------------------ feed (ordre DEMO_CONTENT.md, puis le reste) */
  D.feed = ['o_7k2q_g3', 'o_ines_g0', 'DROP', 'o_2b9f_g5', 'o_4tqx_g1',
    'o_7k2q_g3c', 'o_2b9f_g6b', 'o_drop_2', 'o_7k2q_g2', 'o_7k2q_g4c', 'o_2b9f_g0', 'o_7k2q_g3d', 'o_7k2q_g5c', 'o_2b9f_g4', 'o_7k2q_g4'];
  /** Feed « Abonnements » : tenues des comptes suivis (ou, à défaut, sélection). */
  D.feedFollowing = function () {
    var f = (M.state && M.state.follows) || {};
    var list = D.allOutfits().filter(function (o) { return f[o.author] && o.mode !== 'battle'; });
    return list.length ? list.map(function (o) { return o.id; }) : [];
  };

  /* ------------------------------------------------------------------ Battles 1 vs 1 (même point de départ, vote anonyme) */
  D.battles = [
    { id: 'BT-0412', status: 'vote', title: 'Point de départ : maillot rétro rouge', start: 'jersey_red_retro', a: 'o_bt1_a', b: 'o_bt1_b',
      endsInSec: 2 * 3600 + 14 * 60, votes: { a: 412, b: 377 }, anonymous: true, rule: 'Même pièce de départ, 3 à 6 pièces principales, vote anonyme. Identités révélées à la fin.', demo: true },
    { id: 'BT-0398', status: 'done', title: 'Point de départ : doudoune courte noire', start: 'puffer_black', a: 'o_bt2_a', b: 'o_bt2_b',
      votes: { a: 1248, b: 765 }, winner: 'a',
      rating: { a: { before: 1541, after: 1569, rd: 62 }, b: { before: 1688, after: 1676, rd: 48 } }, // Glicko-2 (indicatif)
      upset: true, endedAt: '2026-12-13', demo: true }
  ];
  D.battle = function (id) { return D.battles.filter(function (b) { return b.id === id; })[0] || null; };

  /* ------------------------------------------------------------------ Swipe Duel : paires de tenues, % de la communauté pour A */
  D.duelPairs = [
    { a: 'o_7k2q_g3', b: 'o_7k2q_g3d', crowdA: 0.58 },
    { a: 'o_2b9f_g5', b: 'o_2b9f_g6b', crowdA: 0.41 },
    { a: 'o_drop_2', b: 'o_drop_3', crowdA: 0.63 },
    { a: 'o_7k2q_g2c', b: 'o_7k2q_g3c', crowdA: 0.37 },
    { a: 'o_ines_g0', b: 'o_7k2q_g4c', crowdA: 0.52 },
    { a: 'o_4tqx_g1', b: 'o_2b9f_g4', crowdA: 0.55 },
    { a: 'o_7k2q_g0', b: 'o_2b9f_g0', crowdA: 0.34 },
    { a: 'o_7k2q_g4', b: 'o_2b9f_g7', crowdA: 0.61 },
    { a: 'o_bt1_a', b: 'o_bt1_b', crowdA: 0.52 },
    { a: 'o_7k2q_g5c', b: 'o_7k2q_g2d', crowdA: 0.66 }
  ];

  /* ------------------------------------------------------------------ Devine l'ancêtre : quelle tenue est le parent ? */
  D.guess = [
    { child: 'o_7k2q_g3', options: ['o_7k2q_g2', 'o_7k2q_g2c', 'o_2b9f_g3'], answer: 'o_7k2q_g2', hint: 'Cherche la pièce principale commune.', explain: 'Le cargo beige vient de @tomo.kyoto (G2). C\u2019est la seule pièce gardée.' },
    { child: 'o_2b9f_g6b', options: ['o_2b9f_g4', 'o_2b9f_g5', 'o_7k2q_g3d'], answer: 'o_2b9f_g5', hint: 'Le jean brut est un indice… mais il est partout.', explain: 'Parent direct : @yanis.skt (G5). Les derbies de @zoe.opium sont nouveaux sur cette branche.' },
    { child: 'o_7k2q_g4c', options: ['o_7k2q_g3c', 'o_7k2q_g2c', 'o_ines_g0'], answer: 'o_7k2q_g3c', hint: 'Même maillot, mais une seule génération d\u2019écart.', explain: 'Le maillot vert vient de @kenji.arc (G3). Les lunettes ovales sont secondaires : elles ne comptent pas.' },
    { child: 'o_4tqx_g1', options: ['o_7k2q_g2d', 'o_4tqx_g0', 'o_2b9f_g4'], answer: 'o_4tqx_g0', hint: 'Trois tenues ont le même coupe-vent noir.', explain: 'Seule @ravi.layers (MT-4TQX G0) est sur la même lignée. Le coupe-vent est la pièce transmise.' },
    { child: 'o_7k2q_g2b', options: ['o_7k2q_g1b', 'o_2b9f_g2', 'o_7k2q_g1'], answer: 'o_7k2q_g1b', hint: 'Regarde les chaussures.', explain: 'Les boots noires de @sam.grail (G1) sont la seule pièce gardée. @theo.wrk porte aussi des boots en MT-2B9F, mais c\u2019est une autre lignée.' }
  ];

  /* ------------------------------------------------------------------ profil courant (toi) : XP et niveaux */
  D.levels = [0, 100, 250, 450, 700, 1000, 1400, 1900, 2500, 3200];
  D.levelOf = function (xp) { var l = 0; for (var i = 0; i < D.levels.length; i++) if (xp >= D.levels[i]) l = i + 1; return l; };
  D.badges = [
    { id: 'first_mutation', label: 'Première mutation', code: 'B-01' },
    { id: 'survivor', label: 'Pièce gardée 3 générations', code: 'B-07' },
    { id: 'drop_player', label: 'Daily Drop joué', code: 'B-12' },
    { id: 'duelist', label: '10 Swipe Duels', code: 'B-15' },
    { id: 'genealogist', label: 'Devine l\u2019ancêtre : 4/5', code: 'B-21' }
  ];

  /* ------------------------------------------------------------------ contrôle d'intégrité au chargement */
  D.check = function () {
    var bad = [];
    D.outfits.forEach(function (o) { var v = D.validate(o); if (!v.ok) bad.push(o.id + ' : ' + v.errors.join(', ')); });
    if (bad.length) console.warn('[M.data] tenues invalides (D-002) :\n' + bad.join('\n'));
    return bad;
  };
  D.check();
})();
