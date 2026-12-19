/* ==========================================================================
   js/screens/piece.js — FICHE PIÈCE (#piece) · planche de labo 50/50
   Propriétaire : agent ÉCRANS (builder/explore/piece). Préfixe CSS .pp- (dans css/explore.css)
   Params : {id} (défaut 'cargo_beige').
   ========================================================================== */
(function () {
  'use strict';
  var D = M.data;
  var FAMLBL = { haut: 'Haut', couche: 'Couche extérieure', bas: 'Bas', chaussures: 'Chaussures', secondaire: 'Secondaire' };

  function stats(pid) {
    if (M.exStats) return M.exStats(pid);
    var n = 0, best = 0;
    D.allOutfits().forEach(function (o) { if (o.inherited === pid) { n++; var i = D.inheritance(o); if (i) best = Math.max(best, i.survived); } });
    return { inherited: n, longest: best };
  }
  function catLabel(id) { if (M.exCatLabel) return M.exCatLabel(id); var c = D.category(id); return c ? c.label : id; }
  /* crédit photo fourni par js/photos.js (M.photoCredit(id)) : chaîne, ou objet {author, source, license} */
  function credit(id) {
    if (typeof M.photoCredit !== 'function') return '';
    var c; try { c = M.photoCredit(id); } catch (e) { c = null; }
    if (!c) return '';
    if (typeof c === 'object') c = [c.author || c.by, c.source || c.site, c.license].filter(Boolean).join(' · ');
    return c ? '<p class="pp-credit"><span class="label">Photo</span> ' + M.h(String(c).replace(/^photo\s*:?\s*/i, '')) + '</p>' : '';
  }
  function no(p) { return 'N°' + String(D.pieces.indexOf(p) + 1).padStart(2, '0'); }
  function P(o) { return M.h(JSON.stringify(o)); }

  function render(params) {
    var p = D.piece(params && params.id) || D.piece('cargo_beige');
    var st = stats(p.id), pass = D.passport(p.id);
    var cat = { label: catLabel(p.cat) };
    var saved = M.has('savedPieces', p.id);
    var unis = p.universes.map(function (u) { return D.universe(u); }).filter(Boolean);
    var worn = pass.entries.filter(function (e) { return e.outfit.mode !== 'battle'; }).slice().reverse();
    var lins = pass.lineages.filter(function (c) { return /^MT-/.test(c); });
    var floor = (M.hash(p.id) % 2) ? 'concrete' : 'asphalt';

    var hero = '<div class="pp-hero">' +
      '<div class="fit fit--card ' + (floor === 'concrete' ? 'fit--concrete' : '') + ' pp-hero__ph">' +
        '<div class="fit__stage"><figure class="pc" style="left:14%;top:16%;width:72%;--r:' + ((M.hash(p.id) % 9) - 4) + 'deg;--z:1">' + M.pieceImg(p.id, { eager: true }) + '</figure></div>' +
        '<div class="fit__hot"></div><div class="fit__vig"></div><div class="fit__grain"></div>' + M.regs('photo') +
      '</div>' +
      M.topbar('', { clear: true, right: '<button class="ibtn pp-save" type="button" data-psave aria-pressed="' + saved + '" aria-label="' + (saved ? 'Retirer du dressing' : 'Ajouter au dressing') + '">' + M.icon('save', { fill: saved }) + '</button>' }) +
      '<p class="label pp-hero__k">Spécimen ' + no(p) + '</p>' +
      (p.isNew ? '<span class="pp-hero__new">Nouveau</span>' : '') +
      (st.inherited ? '<span class="pp-hero__inh">' + M.inhTag(1, null, false).replace('HÉRITÉE', 'HÉRITÉE ×' + st.inherited) + '</span>' : '') +
    '</div>';

    var head = '<header class="pp-head">' +
      '<p class="label label--sm">' + M.h(FAMLBL[p.family]) + ' · ' + M.h(cat ? cat.label : p.cat) + (D.isMain(p.id) ? ' · pièce principale' : ' · secondaire') + '</p>' +
      '<h1 class="pp-head__t">' + M.h(p.name) + '</h1>' +
      '<p class="pp-head__price"><span class="t-num">' + M.fmt.price(p.price) + '</span><span class="label label--sm">Prix indicatif · démo</span></p>' +
    '</header>' +
    '<div class="pp-acts">' +
      '<button class="btn btn--primary pp-acts__main" type="button" data-compose>' + M.icon('plus', { size: 18 }) + 'Composer avec</button>' +
      '<button class="btn btn--secondary pp-acts__save" type="button" data-psave aria-pressed="' + saved + '">' + M.icon('save', { size: 18, fill: saved }) + '<span>' + (saved ? 'Dans le dressing' : 'Dressing') + '</span></button>' +
    '</div>' +
    '<button class="pp-pass" type="button" data-go="passport" data-params=\'' + P({ id: p.id }) + '\'>' +
      '<span class="pp-pass__ic">' + M.icon('dna', { size: 22 }) + '</span>' +
      '<span class="pp-pass__tx"><b>Passeport de la pièce</b><span class="label label--sm">' + pass.entries.length + ' tenues · ' + pass.cities.length + ' villes · ' + lins.length + ' lignée' + (lins.length > 1 ? 's' : '') + '</span></span>' +
      M.icon('arrowR', { size: 20 }) + '</button>';

    var spec = '<section class="pp-sec">' +
      '<header class="pp-sec__h"><span class="pp-sec__no">A</span><h2 class="pp-sec__t">Étiquette technique</h2><span class="label label--sm">' + no(p) + '</span></header>' +
      '<dl class="pp-spec">' +
        row('Réf.', '<span class="t-num">' + M.h(p.id.toUpperCase().replace(/_/g, '-')) + '</span>') +
        row('Famille', M.h(FAMLBL[p.family])) +
        row('Catégorie', M.h(cat ? cat.label : p.cat)) +
        row('Univers', unis.map(function (u) { return '<button type="button" class="pp-uni" data-go="explore" data-params=\'' + P({ universe: u.id }) + '\'><b>' + M.h(u.code) + '</b>' + M.h(u.label) + '</button>'; }).join('')) +
        row('Couleur', '<span class="pp-sw" style="background:' + M.h(p.hex) + '" aria-hidden="true"></span>' + M.h(p.colors.join(' / '))) +
        row('Coupe', M.h(p.fit)) +
        row('Saison', M.h(p.season)) +
        row('Prix', '<span class="t-num">' + M.fmt.price(p.price) + '</span> <span class="pp-demo">démo</span>') +
        row('Popularité', '<span class="pp-bar" aria-hidden="true"><i style="width:' + p.popularity + '%"></i></span><span class="t-num">' + p.popularity + '/100</span>') +
      '</dl></section>';

    var trans = '<section class="pp-sec">' +
      '<header class="pp-sec__h"><span class="pp-sec__no">B</span><h2 class="pp-sec__t">Transmission</h2><span class="label label--sm">' + M.h(D.label) + '</span></header>' +
      '<div class="pp-tx">' +
        cell(st.inherited, '×', 'Héritée', st.inherited ? 'fois gardée par une mutation' : 'jamais gardée — pour l’instant', !!st.inherited) +
        cell(st.longest, 'G', 'Plus longue survie', 'générations d’affilée', st.longest >= 3) +
        cell(pass.entries.length, '', 'Portée', 'tenues du labo', false) +
        cell(pass.cities.length, '', 'Villes', pass.cities.slice(0, 3).join(' · ') + (pass.cities.length > 3 ? '…' : ''), false) +
      '</div>' +
      (lins.length ? '<div class="pp-lins"><span class="label label--sm">Lignées</span>' + lins.map(function (c) { return '<button class="pp-lin" type="button" data-go="lineage" data-params=\'' + P({ code: c }) + '\'>' + M.icon('tree', { size: 16 }) + M.h(c) + '</button>'; }).join('') + '</div>' : '') +
      '</section>';

    var outfits = '<section class="pp-sec pp-sec--wide">' +
      '<header class="pp-sec__h"><span class="pp-sec__no">C</span><h2 class="pp-sec__t">Tenues qui la portent</h2><span class="label label--sm t-num">' + worn.length + '</span></header>' +
      (worn.length ? '<div class="pp-fits">' + worn.map(function (e) {
        var o = e.outfit, info = e.inherited ? D.inheritance(o) : null;
        return '<button class="pp-fit" type="button" data-go="lineage" data-params=\'' + P({ id: o.id }) + '\' aria-label="' + M.h('Tenue ' + o.code + ' G' + o.gen + ' par @' + o.author + (e.inherited ? ', pièce héritée' : '')) + '">' +
          M.renderOutfit(o, { mode: 'card', highlightInherited: true }) +
          '<span class="pp-fit__k"><b>' + M.h(o.code) + '·G' + o.gen + '</b><span>@' + M.h(o.author) + '</span></span>' +
          '<span class="pp-fit__o' + (e.inherited ? ' is-inh' : '') + '">' + (e.inherited ? M.fmt.circled(1) + ' Héritée · survie ' + (info ? info.survived : 1) + ' G' : (o.gen === 0 ? 'Racine' : 'Nouvelle à G' + o.gen)) + '</span>' +
        '</button>';
      }).join('') + '</div>' : M.empty({ k: 'AUCUNE TENUE', t: 'Pièce vierge', p: 'Personne ne l’a encore portée. Sois le G0.', cta: '<button class="btn btn--primary btn--sm" type="button" data-compose>Composer avec</button>' })) +
      '</section>';

    var sim = D.pieces.filter(function (q) { return q.id !== p.id && q.universes.some(function (u) { return p.universes.indexOf(u) >= 0; }) && q.family !== p.family; })
      .sort(function (a, b) { return b.popularity - a.popularity; }).slice(0, 6);
    var match = '<section class="pp-sec">' +
      '<header class="pp-sec__h"><span class="pp-sec__no">D</span><h2 class="pp-sec__t">Se porte avec</h2><span class="label label--sm">' + M.h(unis[0] ? unis[0].code : '') + '</span></header>' +
      '<div class="pp-sim">' + sim.map(function (q) {
        return '<button class="pp-sim__it" type="button" data-go="piece" data-params=\'' + P({ id: q.id }) + '\' aria-label="' + M.h(q.name) + '"><span class="pp-sim__img"><span class="pc">' + M.pieceImg(q.id, { decorative: true }) + '</span></span><span class="pp-sim__nm">' + M.h(q.name) + '</span></button>';
      }).join('') + '</div></section>';

    return '<div class="pp" data-pp="' + M.h(p.id) + '">' + hero + credit(p.id) + '<div class="pp-body">' + head + spec + trans + '</div>' + outfits + '<div class="pp-body">' + match +
      '<p class="demo-mark pp-dm">' + M.h(D.label) + ' · prix indicatif non contractuel</p></div></div>';
  }
  function row(k, v) { return '<div class="pp-spec__r"><dt>' + M.h(k) + '</dt><dd>' + v + '</dd></div>'; }
  function cell(n, unit, k, sub, hot) {
    return '<div class="pp-tx__c' + (hot ? ' is-hot' : '') + '"><span class="label label--sm">' + M.h(k) + '</span><span class="pp-tx__n t-num">' + n + (unit ? '<small>' + unit + '</small>' : '') + '</span><span class="pp-tx__s">' + M.h(sub) + '</span></div>';
  }

  M.screen('piece', {
    title: 'Fiche pièce', nav: 'explore', tabbar: true, scroll: true,
    render: render,
    mount: function (el) {
      var root = el.querySelector('[data-pp]'); if (!root) return;
      var id = root.getAttribute('data-pp'), p = D.piece(id);
      root.addEventListener('click', function (e) {
        if (e.target.closest('[data-compose]')) {
          M.haptic(10);
          M.go('create', { add: id });
          return;
        }
        if (e.target.closest('[data-psave]')) {
          var on = M.toggle('savedPieces', id);
          root.querySelectorAll('[data-psave]').forEach(function (b) {
            b.setAttribute('aria-pressed', on);
            if (b.classList.contains('ibtn')) { b.innerHTML = M.icon('save', { fill: on }); b.setAttribute('aria-label', on ? 'Retirer du dressing' : 'Ajouter au dressing'); }
            else b.innerHTML = M.icon('save', { size: 18, fill: on }) + '<span>' + (on ? 'Dans le dressing' : 'Dressing') + '</span>';
          });
          M.haptic(10);
          M.toast(on ? p.name + ' · ajouté au dressing' : 'Retiré du dressing', { tone: on ? 'acc' : null, ms: 1600 });
        }
      });
    }
  });
})();
