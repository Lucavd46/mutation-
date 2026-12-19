/* ==========================================================================
   js/photos.js — PHOTOS RÉELLES DÉTOURÉES (propriété : agent PHOTOS)
   Chargé après core.js, data.js et assets.js. Remplace l'illustration SVG d'une
   pièce par une photo réelle détourée (WebP 800×800, fond transparent) quand une
   photo validée existe ; sinon l'illustration SVG reste affichée.
   Source unique : « Clothing dataset » (A. Grigorev et contributeurs), CC0 1.0
   (domaine public, usage commercial et modification autorisés). Aucune marque ni
   logo visible (règle D-005) : étiquettes et logos retouchés à la main.
   Crédits pièce par pièce : assets/photos/CREDITS.md.
   ========================================================================== */
(function () {
  'use strict';
  window.M = window.M || {};
  var M = window.M;

  var AUTHOR = 'Clothing dataset (A. Grigorev et contributeurs)';
  var LICENSE = 'CC0 1.0';
  var SOURCE = 'https://github.com/alexeygrigorev/clothing-dataset';
  function P(id) { return { src: 'assets/photos/' + id + '.webp', author: AUTHOR, license: LICENSE, source: SOURCE }; }
  /* Photo hors dataset (Wikimedia Commons) : auteur, licence et page source propres à la photo. */
  function C(id, author, license, source) { return { src: 'assets/photos/' + id + '.webp', author: author, license: license, source: source }; }

  /* id de pièce → photo (src relatif à index.html) + crédit. Les pièces absentes gardent leur illustration. */
  M.photos = {
    backpack_black: C('backpack_black', 'Jassebosse (Wikimedia Commons)', 'CC BY-SA 4.0', 'https://commons.wikimedia.org/wiki/File:3100122-7000-Ascender_13_black-D-00.tif'),
    baggy_black: P('baggy_black'),
    baggy_cream: P('baggy_cream'),
    beanie_navy: P('beanie_navy'),
    beanie_red: P('beanie_red'),
    bomber_orange: P('bomber_orange'),
    boot_black: P('boot_black'),
    cap_5panel_black: P('cap_5panel_black'),
    cap_red: P('cap_red'),
    cargo_beige: P('cargo_beige'),
    cargo_olive: P('cargo_olive'),
    cargo_tech_grey: P('cargo_tech_grey'),
    chunky_grey: P('chunky_grey'),
    coat_wool_grey: P('coat_wool_grey'),
    derby_brown: P('derby_brown'),
    glasses_oval_tint: C('glasses_oval_tint', 'Science Museum, London (Wellcome Collection)', 'CC BY 4.0', 'https://commons.wikimedia.org/wiki/File:Sunglasses_with_dark_blue_lenses,_England,_1860-1900_Wellcome_L0059062.jpg'),
    glasses_shield: C('glasses_shield', 'Irisfz (Wikimedia Commons)', 'Domaine public', 'https://commons.wikimedia.org/wiki/File:Anteojos_de_sol1.JPG'),
    hoodie_black_zip: P('hoodie_black_zip'),
    hoodie_grey: P('hoodie_grey'),
    jacket_denim_light: P('jacket_denim_light'),
    jacket_varsity: P('jacket_varsity'),
    jacket_workwear_blue: P('jacket_workwear_blue'),
    jeans_baggy_raw: P('jeans_baggy_raw'),
    jeans_carpenter: P('jeans_carpenter'),
    jeans_lowrise_light: P('jeans_lowrise_light'),
    jeans_straight_black: P('jeans_straight_black'),
    jersey_green_vintage: P('jersey_green_vintage'),
    jersey_red_retro: P('jersey_red_retro'),
    jersey_stripe_blue: P('jersey_stripe_blue'),
    jogger_grey: P('jogger_grey'),
    knit_jacquard_brown: P('knit_jacquard_brown'),
    knit_mohair_cream: P('knit_mohair_cream'),
    lowtop_white: P('lowtop_white'),
    parka_khaki: P('parka_khaki'),
    puffer_black: P('puffer_black'),
    runner_silver: P('runner_silver'),
    short_cargo_khaki: P('short_cargo_khaki'),
    short_mesh_black: P('short_mesh_black'),
    skate_black: P('skate_black'),
    tee_babytee_silver: P('tee_babytee_silver'),
    tee_print_white: P('tee_print_white'),
    tee_stripe: P('tee_stripe'),
    tee_white_heavy: P('tee_white_heavy'),
    trackpant_black: P('trackpant_black'),
    trail_khaki: P('trail_khaki'),
    windbreaker_black: P('windbreaker_black')
  };

  /** « Photo : auteur · licence » (ou '' si la pièce est une illustration). */
  M.photoCredit = function (id) {
    var ph = M.photos[id];
    return ph ? 'Photo : ' + ph.author + ' · ' + ph.license : '';
  };
  /** true si la pièce s'affiche en photo réelle. */
  M.hasPhoto = function (id) { return !!M.photos[id]; };

  /* Surcharge de M.pieceImg (core.js) : même signature, même balisage (<img data-piece>),
     seul le src change. M.renderOutfit et toutes les vues passent par M.pieceImg. */
  var svgPieceImg = M.pieceImg;
  M.pieceImg = function (id, o) {
    var ph = M.photos[id];
    var p = ph && M.data && M.data.piece(id);
    if (!p) return svgPieceImg(id, o);
    o = o || {};
    return '<img src="' + M.h(ph.src) + '" alt="' + (o.decorative ? '' : M.h(p.name)) + '" data-piece="' + M.h(id) + '" data-photo="1"' +
      ' width="800" height="800" draggable="false" loading="' + (o.eager ? 'eager' : 'lazy') + '" decoding="async">';
  };

  /* Intégration au sol « flash » : les photos ont leur propre éclairage, on garde l'ombre dure
     du système mais plus courte, doublée d'une ombre de contact douce, et un léger contraste. */
  var css = '.pc img[data-photo]{filter:drop-shadow(5px 8px 0 rgba(0,0,0,.38)) drop-shadow(0 14px 14px rgba(0,0,0,.30)) contrast(1.05) saturate(1.04)}' +
    '.fb-pc.is-sel img[data-photo]{filter:drop-shadow(8px 13px 0 rgba(0,0,0,.42)) drop-shadow(0 18px 18px rgba(0,0,0,.34)) contrast(1.05)}' +
    '.fb-ghost .pc img[data-photo]{filter:grayscale(1) brightness(1.6)}';
  var st = document.createElement('style'); st.id = 'm-photos'; st.textContent = css;
  (document.head || document.documentElement).appendChild(st);

  /* Filet de sécurité : si une photo manque, retour à l'illustration SVG (au lieu du placeholder
     de core.js). Écouteur sur window en capture : il passe avant celui de document. */
  window.addEventListener('error', function (e) {
    var t = e.target;
    if (!t || t.tagName !== 'IMG' || !t.getAttribute('data-photo')) return;
    e.stopPropagation();
    var id = t.getAttribute('data-piece');
    var p = M.data && M.data.piece(id);
    t.removeAttribute('data-photo');
    if (p && M.hasArt(id)) t.src = p.img; else if (t.parentNode) t.parentNode.replaceChild(M.el(M.piecePlaceholder(p)), t);
  }, true);
})();
