/* ==========================================================================
   js/screens/explore.js — EXPLORE / découverte des vêtements (#explore)
   Propriétaire : agent ÉCRANS (builder/explore/piece). Préfixe CSS .ex-
   Recherche (pièces, stylistes, codes de lignée : MT-7K2Q ouvre l'arbre), filtres en chips
   (catégorie, univers, couleur, prix, coupe, saison, popularité, nouveauté), Gène du jour,
   lignées les plus profondes, univers, stylistes à découvrir (quota petits comptes), grille de pièces.
   Params : {q, cat, universe}.
   ========================================================================== */
(function () {
  'use strict';
  var D = M.data;

  /* ------------------------------------------------------------------ calculs (démo) */
  function norm(s) { return String(s || '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, ''); }
  var cache = null;
  function stats() {
    if (cache && cache.n === D.allOutfits().length) return cache;
    var inh = {}, surv = {};
    D.allOutfits().forEach(function (o) {
      if (!o.inherited) return;
      inh[o.inherited] = (inh[o.inherited] || 0) + 1;
      var i = D.inheritance(o); if (i) surv[o.inherited] = Math.max(surv[o.inherited] || 0, i.survived);
    });
    cache = { n: D.allOutfits().length, inh: inh, surv: surv };
    return cache;
  }
  M.exStats = function (pid) { var s = stats(); return { inherited: s.inh[pid] || 0, longest: s.surv[pid] || 0 }; };
  function geneOfDay() {
    var s = stats(), best = null;
    D.pieces.forEach(function (p) {
      var k = (s.inh[p.id] || 0) * 10 + (s.surv[p.id] || 0);
      if (!best || k > best.k) best = { p: p, k: k };
    });
    return best.p;
  }
  function codes() { var c = []; D.allOutfits().forEach(function (o) { if (/^MT-/.test(o.code) && c.indexOf(o.code) < 0) c.push(o.code); }); return c; }
  function deepLineages() {
    return codes().map(function (code) {
      var nodes = D.lineageNodes(code);
      var maxGen = nodes.reduce(function (m, o) { return Math.max(m, o.gen); }, 0);
      var L = D.lineages[code];
      return { code: code, nodes: nodes, maxGen: Math.max(maxGen, L ? L.totals.maxGen : 0), shown: maxGen, L: L, root: nodes[0] };
    }).filter(function (x) { return x.nodes.length > 1 || x.L; })
      .sort(function (a, b) { return b.maxGen - a.maxGen || b.nodes.length - a.nodes.length; });
  }
  var PRICES = [['lt50', 'Moins de 50 €', 0, 49], ['50', '50 – 99 €', 50, 99], ['100', '100 – 149 €', 100, 149], ['150', '150 € et plus', 150, 1e9]];
  function uniq(fn) { var out = []; D.pieces.forEach(function (p) { [].concat(fn(p)).forEach(function (v) { if (out.indexOf(v) < 0) out.push(v); }); }); return out; }
  var COLORS = null;
  function colors() {
    if (COLORS) return COLORS;
    var map = {};
    D.pieces.forEach(function (p) { p.colors.forEach(function (c, i) { if (!map[c] || i === 0) map[c] = map[c] && map[c].first ? map[c] : { hex: p.hex, first: i === 0 }; }); });
    COLORS = Object.keys(map).sort().map(function (c) { return { id: c, hex: map[c].hex }; });
    return COLORS;
  }

  /* ------------------------------------------------------------------ état de l'écran */
  var EX = { q: '', cat: '', universe: '', color: '', price: '', fit: '', season: '', pop: false, isNew: false, all: false };
  function active() { return !!(EX.q || EX.cat || EX.universe || EX.color || EX.price || EX.fit || EX.season || EX.pop || EX.isNew); }
  function filtered() {
    var nq = norm(EX.q).trim();
    var pr = PRICES.filter(function (x) { return x[0] === EX.price; })[0];
    return D.pieces.filter(function (p) {
      if (EX.cat && p.cat !== EX.cat) return false;
      if (EX.universe && p.universes.indexOf(EX.universe) < 0) return false;
      if (EX.color && p.colors.indexOf(EX.color) < 0) return false;
      if (pr && (p.price < pr[2] || p.price > pr[3])) return false;
      if (EX.fit && p.fit !== EX.fit) return false;
      if (EX.season && p.season !== EX.season) return false;
      if (EX.pop && p.popularity < 75) return false;
      if (EX.isNew && !p.isNew) return false;
      if (nq) {
        var hay = norm([p.name, p.cat, D.category(p.cat).label, p.colors.join(' '), p.fit, p.season,
          p.universes.map(function (u) { var x = D.universe(u); return x ? x.label + ' ' + x.code : u; }).join(' ')].join(' '));
        return nq.split(/\s+/).every(function (w) { return hay.indexOf(w) >= 0; });
      }
      return true;
    }).sort(function (a, b) { return (EX.isNew ? (b.isNew - a.isNew) : 0) || b.popularity - a.popularity; });
  }

  /* libellé court de catégorie (« Sneakers & chaussures » → « Chaussures ») */
  function catLabel(id) { var c = D.category(id); return id === 'chaussures' ? 'Chaussures' : (c ? c.label : id); }
  M.exCatLabel = catLabel;

  /* ------------------------------------------------------------------ fragments */
  function pieceNo(p) { return 'N°' + String(D.pieces.indexOf(p) + 1).padStart(2, '0'); }
  M.exPieceNo = pieceNo;
  function tile(p) {
    var st = M.exStats(p.id), saved = M.has('savedPieces', p.id);
    return '<article class="ex-tile">' +
      '<button class="ex-tile__hit" type="button" data-go="piece" data-params=\'' + M.h(JSON.stringify({ id: p.id })) + '\' aria-label="' + M.h(p.name + ', ' + M.fmt.price(p.price) + (st.inherited ? ', héritée ' + st.inherited + ' fois' : '')) + '">' +
        '<span class="ex-tile__img"><span class="pc">' + M.pieceImg(p.id, { decorative: true }) + '</span>' +
          '<span class="ex-tile__no">' + pieceNo(p) + '</span>' +
          (p.isNew ? '<span class="ex-tile__new">NEW</span>' : '') +
          /* tampon réservé aux vrais gènes forts : ×3 et plus ; « gène dominant » à partir de ×5 */
          (st.inherited >= 5 ? '<span class="ex-tile__inh is-dom"><b>' + M.fmt.circled(1) + '</b>GÈNE DOMINANT ×' + st.inherited + '</span>'
            : st.inherited >= 3 ? '<span class="ex-tile__inh"><b>' + M.fmt.circled(1) + '</b>HÉRITÉE ×' + st.inherited + '</span>' : '') +
        '</span>' +
        '<span class="ex-tile__nm">' + M.h(p.name) + '</span>' +
        '<span class="ex-tile__meta"><span>' + M.h(catLabel(p.cat)) + '</span><span class="t-num">' + M.fmt.price(p.price) + '</span></span>' +
      '</button>' +
      '<button class="ex-tile__save" type="button" data-save="' + M.h(p.id) + '" aria-pressed="' + saved + '" aria-label="' + (saved ? 'Retirer du dressing : ' : 'Ajouter au dressing : ') + M.h(p.name) + '">' + M.icon('save', { size: 18, fill: saved }) + '</button>' +
    '</article>';
  }
  function grid(list) { return '<div class="ex-grid">' + list.map(tile).join('') + '</div>'; }
  function secHead(no, k, t, right) {
    return '<header class="ex-sec__h"><span class="ex-sec__no">' + no + '</span><div class="ex-sec__tt"><p class="label label--sm">' + M.h(k) + '</p><h2 class="ex-sec__t">' + M.h(t) + '</h2></div>' + (right || '') + '</header>';
  }

  function heroGene() {
    var p = geneOfDay(), st = M.exStats(p.id), pass = D.passport(p.id);
    var u = D.universe(p.universes[0]);
    return '<section class="ex-gene" aria-label="Gène du jour">' +
      '<div class="fit fit--concrete ex-gene__ph">' +
        '<div class="fit__stage"><figure class="pc" style="left:30%;top:4%;width:78%;--r:-7deg;--z:1">' + M.pieceImg(p.id, { eager: true }) + '</figure></div>' +
        '<div class="fit__hot"></div><div class="fit__vig"></div><div class="fit__grain"></div>' + M.regs('photo') +
      '</div>' +
      '<div class="ex-gene__tx">' +
        '<p class="label label--acc ex-gene__k"><span class="ex-gene__dot" aria-hidden="true"></span>Gène du jour · ' + M.h(M.fmt.date(D.drop.date, 'short')) + '</p>' +
        '<h2 class="ex-gene__t">' + M.h(p.name) + '</h2>' +
        '<p class="t-ed ex-gene__ed">La pièce la plus transmise du labo cette semaine.</p>' +
        '<dl class="ex-gene__dl">' +
          '<div><dt>Héritée</dt><dd>' + st.inherited + '<small>×</small></dd></div>' +
          '<div><dt>Survie</dt><dd>' + st.longest + '<small>G</small></dd></div>' +
          '<div><dt>Villes</dt><dd>' + pass.cities.length + '</dd></div>' +
        '</dl>' +
        '<div class="ex-gene__a">' +
          '<button class="btn btn--primary" type="button" data-go="piece" data-params=\'' + M.h(JSON.stringify({ id: p.id })) + '\'>Voir la pièce' + M.icon('arrowR', { size: 16 }) + '</button>' +
          '<button class="btn btn--tertiary" type="button" data-go="passport" data-params=\'' + M.h(JSON.stringify({ id: p.id })) + '\'>Passeport</button>' +
        '</div>' +
        (u ? '<span class="label label--sm ex-gene__u">' + M.h(u.code + ' · ' + u.label) + '</span>' : '') +
      '</div>' +
    '</section>';
  }

  function lineagesSec() {
    var list = deepLineages().slice(0, 3);
    return '<section class="ex-sec">' + secHead('01', 'Records · profondeur', 'Lignées les plus profondes') +
      '<ol class="ex-lin">' + list.map(function (l, i) {
        var g = []; for (var k = 0; k <= l.maxGen; k++) g.push(k);
        var dur = l.L && l.L.durable ? D.piece(l.L.durable.piece) : null;
        var tot = l.L ? l.L.totals : { mutations: l.nodes.length, countries: 1 };
        return '<li><button class="ex-lin__it" type="button" data-go="lineage" data-params=\'' + M.h(JSON.stringify({ code: l.code })) + '\' aria-label="' + M.h('Lignée ' + l.code + ', ' + l.maxGen + ' générations') + '">' +
          '<span class="ex-lin__rk">' + String(i + 1).padStart(2, '0') + '</span>' +
          '<span class="ex-lin__th">' + M.renderOutfit(l.root, { mode: 'thumb', highlightInherited: false }) + '</span>' +
          '<span class="ex-lin__tx">' +
            '<span class="ex-lin__code">' + M.h(l.code) + '</span>' +
            '<span class="ex-lin__ti">' + M.h(l.L ? l.L.title : (l.root.caption || '')) + '</span>' +
            '<span class="ex-lin__gens" aria-hidden="true">' + g.map(function (k) { return '<i class="' + (k === l.maxGen ? 'is-max' : '') + '"></i>'; }).join('') + '</span>' +
            '<span class="label label--sm">G' + l.maxGen + ' · ' + M.fmt(tot.mutations) + ' mutations · ' + tot.countries + ' pays' + (dur ? ' · ' + M.h(dur.name.toLowerCase()) + ' ×' + l.L.durable.generations : '') + '</span>' +
          '</span>' +
          '<span class="ex-lin__g">G' + l.maxGen + '</span>' +
        '</button></li>';
      }).join('') + '</ol></section>';
  }

  function universesSec() {
    var mine = M.state.styles || [];
    var list = D.universes.slice().sort(function (a, b) { return (mine.indexOf(b.id) >= 0) - (mine.indexOf(a.id) >= 0); });
    return '<section class="ex-sec">' + secHead('02', '13 univers · ' + (mine.length ? 'les tiens d’abord' : 'stylistiques'), 'Univers') +
      '<div class="ex-uni" role="list">' + list.map(function (u, i) {
        var ps = D.pieces.filter(function (p) { return p.universes.indexOf(u.id) >= 0; }).sort(function (a, b) { return (b.universes[0] === u.id) - (a.universes[0] === u.id) || b.popularity - a.popularity; });
        var a = ps[0], b = ps[1];
        return '<button class="ex-uni__it" role="listitem" type="button" data-uni="' + u.id + '" aria-label="Univers ' + M.h(u.label) + ', ' + ps.length + ' pièces">' +
          '<span class="fit ' + (i % 2 ? 'fit--concrete' : '') + ' ex-uni__ph"><span class="fit__stage">' +
            (b ? '<span class="pc" style="left:34%;top:30%;width:70%;--r:9deg;--z:1">' + M.pieceImg(b.id, { decorative: true }) + '</span>' : '') +
            (a ? '<span class="pc" style="left:-6%;top:4%;width:78%;--r:-6deg;--z:2">' + M.pieceImg(a.id, { decorative: true }) + '</span>' : '') +
          '</span><span class="fit__hot"></span><span class="fit__vig"></span><span class="fit__grain"></span></span>' +
          '<span class="ex-uni__code">' + M.h(u.code) + '</span>' +
          (mine.indexOf(u.id) >= 0 ? '<span class="ex-uni__mine">Ton ADN</span>' : '') +
          '<span class="ex-uni__lb"><b>' + M.h(u.label) + '</b><span class="label label--sm">' + ps.length + ' pièces</span></span>' +
        '</button>';
      }).join('') + '</div></section>';
  }

  function stylistsSec() {
    var list = D.users.filter(function (u) { return !u.official && !u.me && u.followers < 5000; })
      .sort(function (a, b) { return a.followers - b.followers; }).slice(0, 5);
    return '<section class="ex-sec">' + secHead('03', 'Quota découverte · comptes < 5 k', 'Stylistes à découvrir') +
      '<p class="ex-sec__p">Ici, pas de prime aux gros comptes : on met en avant ceux qui mutent bien et qu’on voit peu.</p>' +
      '<ul class="ex-sty">' + list.map(function (u) {
        var top = Object.keys(u.dna).sort(function (a, b) { return u.dna[b] - u.dna[a]; })[0];
        var uu = D.universe(top);
        var last = D.allOutfits().filter(function (o) { return o.author === u.handle && o.mode !== 'battle'; }).sort(function (a, b) { return a.date < b.date ? 1 : -1; })[0];
        var fol = M.has('follows', u.handle);
        return '<li class="ex-sty__it">' +
          '<button class="ex-sty__hit" type="button" data-go="user" data-params=\'' + M.h(JSON.stringify({ handle: u.handle })) + '\'>' +
            M.avatar(u) +
            '<span class="ex-sty__tx"><b>@' + M.h(u.handle) + '</b><span class="label label--sm">' + M.h(u.city) + ' · ' + M.h(uu ? uu.code : '') + ' ' + (u.dna[top] || 0) + ' % · ' + M.fmt(u.followers) + ' abonnés</span></span>' +
            (last ? '<span class="ex-sty__th">' + M.renderOutfit(last, { mode: 'thumb', highlightInherited: false }) + '</span>' : '') +
          '</button>' +
          '<button class="btn btn--sm ' + (fol ? 'btn--secondary' : 'ex-sty__follow') + '" type="button" data-follow="' + M.h(u.handle) + '" aria-pressed="' + fol + '">' + (fol ? 'Suivi' : 'Suivre') + '</button>' +
        '</li>';
      }).join('') + '</ul></section>';
  }

  function catalogSec() {
    var list = D.pieces.slice().sort(function (a, b) { return b.popularity - a.popularity; });
    var shown = EX.all ? list : list.slice(0, 12);
    return '<section class="ex-sec">' + secHead('04', 'Catalogue générique · ' + list.length + ' pièces', 'Toutes les pièces') +
      grid(shown) +
      (EX.all ? '' : '<button class="btn btn--secondary btn--block ex-more" type="button" data-all>Voir les ' + list.length + ' pièces</button>') + '</section>';
  }

  function searchResults() {
    var nq = norm(EX.q).trim().replace(/\s+/g, ' ');
    var html = '';
    if (nq) {
      var cq = nq.replace(/[^a-z0-9]/g, '');
      var lins = codes().filter(function (c) { var n = c.toLowerCase().replace(/[^a-z0-9]/g, ''); return n.indexOf(cq) >= 0 && cq.length >= 2; });
      var users = D.users.filter(function (u) { return !u.me && norm(u.handle + ' ' + u.name + ' ' + u.city).indexOf(nq) >= 0; }).slice(0, 4);
      if (lins.length) {
        html += '<section class="ex-res"><p class="label label--sm ex-res__k">Lignées · ' + lins.length + '</p>' + lins.map(function (c) {
          var nodes = D.lineageNodes(c), L = D.lineages[c];
          var mg = nodes.reduce(function (m, o) { return Math.max(m, o.gen); }, 0);
          return '<button class="ex-res__lin" type="button" data-go="lineage" data-params=\'' + M.h(JSON.stringify({ code: c })) + '\'>' + M.icon('tree', { size: 20 }) +
            '<span><b>' + M.h(c) + '</b><span class="label label--sm">' + M.h(L ? L.title : 'Lignée') + ' · G' + (L ? L.totals.maxGen : mg) + '</span></span>' + M.icon('arrowR', { size: 18 }) + '</button>';
        }).join('') + '</section>';
      }
      if (users.length) {
        html += '<section class="ex-res"><p class="label label--sm ex-res__k">Stylistes · ' + users.length + '</p>' + users.map(function (u) {
          return '<button class="ex-res__usr" type="button" data-go="user" data-params=\'' + M.h(JSON.stringify({ handle: u.handle })) + '\'>' + M.avatar(u, 'sm') +
            '<span><b>@' + M.h(u.handle) + '</b><span class="label label--sm">' + M.h(u.city) + ' · ' + M.fmt(u.followers) + ' abonnés</span></span>' + M.icon('arrowR', { size: 18 }) + '</button>';
        }).join('') + '</section>';
      }
    }
    var list = filtered();
    html += '<section class="ex-res ex-res--p"><div class="ex-res__bar"><p class="label label--sm">Pièces · <span class="t-num" data-count>' + list.length + '</span> résultat' + (list.length > 1 ? 's' : '') + '</p>' +
      '<button class="btn btn--tertiary ex-res__clear" type="button" data-clear>Tout effacer</button></div>' +
      (list.length ? grid(list) : M.empty({ k: 'AUCUN SPÉCIMEN', t: 'Rien ne correspond', p: 'Retire un filtre, ou tente un code de lignée comme MT-7K2Q.', cta: '<button class="btn btn--secondary btn--sm" type="button" data-clear>Effacer les filtres</button>' })) +
      '</section>';
    return html;
  }

  function facets() {
    function lab(key, base, val) { return val ? base + ' · ' + val : base; }
    var u = EX.universe && D.universe(EX.universe), pr = PRICES.filter(function (x) { return x[0] === EX.price; })[0];
    var F = [
      ['universe', lab('universe', 'Univers', u && u.label)],
      ['color', lab('color', 'Couleur', EX.color)],
      ['price', lab('price', 'Prix', pr && pr[1])],
      ['fit', lab('fit', 'Coupe', EX.fit)],
      ['season', lab('season', 'Saison', EX.season)]
    ];
    return F.map(function (f) {
      var on = !!EX[f[0]];
      return '<button class="chip ex-facet" type="button" data-facet="' + f[0] + '" aria-pressed="' + on + '" aria-haspopup="dialog">' + M.h(f[1]) + (on ? '<span class="ex-facet__x" data-unset="' + f[0] + '" aria-label="Retirer le filtre">' + M.icon('close', { size: 12, stroke: 2.4 }) + '</span>' : '<svg viewBox="0 0 10 10" width="9" height="9" aria-hidden="true"><path d="M1.5 3.5L5 7l3.5-3.5" fill="none" stroke="currentColor" stroke-width="1.5"/></svg>') + '</button>';
    }).join('') +
      '<span class="ex-chipsep" aria-hidden="true"></span>' +
      '<button class="chip chip--acc" type="button" data-tog="pop" aria-pressed="' + EX.pop + '">Populaires</button>' +
      '<button class="chip chip--acc" type="button" data-tog="isNew" aria-pressed="' + EX.isNew + '">Nouveautés</button>';
  }
  function cats() {
    return '<button class="chip" type="button" data-cat="" aria-pressed="' + !EX.cat + '">Tout</button>' + D.categories.map(function (c) {
      var n = D.pieces.filter(function (p) { return p.cat === c.id; }).length;
      return '<button class="chip" type="button" data-cat="' + c.id + '" aria-pressed="' + (EX.cat === c.id) + '">' + M.h(catLabel(c.id)) + '<span class="chip__n">' + n + '</span></button>';
    }).join('');
  }

  function bodyHTML() {
    if (active()) return searchResults();
    return heroGene() + lineagesSec() + universesSec() + stylistsSec() + catalogSec() +
      '<p class="demo-mark ex-demo">' + M.h(D.label) + ' · prix indicatifs</p>';
  }

  /* ------------------------------------------------------------------ écran */
  var root = null, codeTimer = null, qFromParams = false;
  function paintBody() {
    if (!root) return;
    root.querySelector('[data-body]').innerHTML = bodyHTML();
    root.querySelector('[data-cats]').innerHTML = cats();
    root.querySelector('[data-facets]').innerHTML = facets();
    var c = root.querySelector('[data-qclear]'); if (c) c.hidden = !EX.q;
    var fn = root.querySelector('[data-fn]');
    if (fn) { var n = ['cat', 'universe', 'color', 'price', 'fit', 'season', 'pop', 'isNew'].filter(function (k) { return !!EX[k]; }).length; fn.hidden = !n; fn.textContent = n; }
  }
  /* En défilant, l'en-tête collant se replie (recherche seule + bouton Filtres) pour laisser la place au catalogue. */
  function onScroll() {
    if (!root) return;
    var sc = root.closest('.scr'), st = root.querySelector('[data-sticky]'); if (!sc || !st) return;
    var hd = root.querySelector('.ex-head');   // (offsetTop d'un élément collant suit le défilement : on se cale sur l'en-tête)
    var compact = sc.scrollTop > (hd ? hd.offsetHeight : 120) + 40;
    if (compact !== st.classList.contains('is-compact')) {
      st.classList.toggle('is-compact', compact);
      if (!compact) { st.classList.remove('is-open'); var t = st.querySelector('[data-ftog]'); if (t) t.setAttribute('aria-expanded', 'false'); }
    }
  }
  function checkCode() {
    clearTimeout(codeTimer);
    var q = EX.q.trim().toUpperCase().replace(/\s+/g, '');
    var m = /^MT-?([A-Z0-9]{4})$/.exec(q);
    if (!m) return;
    var code = 'MT-' + m[1];
    if (codes().indexOf(code) < 0) return;
    codeTimer = setTimeout(function () {
      if (!root) return;
      M.haptic(14);
      M.toast('Lignée ' + code + ' · ouverture de l’arbre', { tone: 'acc', ms: 1600 });
      M.go('lineage', { code: code });
    }, 450);
  }
  function openFacet(key) {
    var opts, title;
    if (key === 'universe') { title = 'Univers'; opts = D.universes.map(function (u) { return [u.id, u.label, u.code]; }); }
    else if (key === 'color') { title = 'Couleur'; opts = colors().map(function (c) { return [c.id, c.id, null, c.hex]; }); }
    else if (key === 'price') { title = 'Prix indicatif'; opts = PRICES.map(function (p) { return [p[0], p[1]]; }); }
    else if (key === 'fit') { title = 'Coupe'; opts = uniq(function (p) { return p.fit; }).sort().map(function (v) { return [v, v]; }); }
    else { title = 'Saison'; opts = uniq(function (p) { return p.season; }).map(function (v) { return [v, v]; }); }
    function count(v) { var save = EX[key]; EX[key] = v; var n = filtered().length; EX[key] = save; return n; }
    var body = '<div class="ex-fs" role="listbox" aria-label="' + M.h(title) + '">' + opts.map(function (o) {
      var on = EX[key] === o[0], n = count(o[0]);
      return '<button class="ex-fs__o' + (on ? ' is-on' : '') + '" type="button" role="option" aria-selected="' + on + '" data-v="' + M.h(o[0]) + '"' + (n ? '' : ' disabled') + '>' +
        (o[3] ? '<span class="ex-fs__sw" style="background:' + M.h(o[3]) + '"></span>' : o[2] ? '<span class="ex-fs__code">' + M.h(o[2]) + '</span>' : '') +
        '<span class="ex-fs__l">' + M.h(o[1]) + '</span><span class="ex-fs__n t-num">' + n + '</span>' + (on ? M.icon('check', { size: 18 }) : '') + '</button>';
    }).join('') + '</div>';
    var foot = '<button class="btn btn--secondary" type="button" data-fs-clear style="flex:1">Effacer</button><button class="btn btn--primary" type="button" data-sheet-close style="flex:1">Voir les pièces</button>';
    M.sheet({
      title: title, body: body, foot: foot,
      onOpen: function (sh) {
        sh.addEventListener('click', function (e) {
          var o = e.target.closest('[data-v]');
          if (o && !o.disabled) { var v = o.getAttribute('data-v'); EX[key] = EX[key] === v ? '' : v; M.haptic(6); M.sheet.close(); paintBody(); scrollToRes(); return; }
          if (e.target.closest('[data-fs-clear]')) { EX[key] = ''; M.sheet.close(); paintBody(); }
        });
      }
    });
  }
  function scrollToRes() {
    var sc = root && root.closest('.scr'), f = root && root.querySelector('[data-sticky]');
    if (sc && f && sc.scrollTop < f.offsetTop) sc.scrollTo({ top: f.offsetTop, behavior: M.reducedMotion() ? 'auto' : 'smooth' });
  }

  M.screen('explore', {
    title: 'Explore', nav: 'explore', tabbar: true, scroll: true,
    render: function (params) {
      params = params || {};
      qFromParams = params.q != null;
      if (params.q != null || params.cat != null || params.universe != null) {
        EX = { q: params.q || '', cat: params.cat || '', universe: params.universe || '', color: '', price: '', fit: '', season: '', pop: false, isNew: false, all: false };
      }
      var nLin = codes().length;
      return '<div class="ex" data-ex>' +
        '<header class="ex-head">' +
          '<p class="label label--sm">Labo · ' + D.pieces.length + ' pièces · ' + D.universes.length + ' univers · ' + nLin + ' lignées</p>' +
          '<h1 class="ex-head__t">Explore</h1>' +
        '</header>' +
        '<div class="ex-sticky" data-sticky>' +
          '<label class="ex-q">' + M.icon('search', { size: 20 }) +
            '<input type="search" data-q placeholder="Pièce, styliste ou code MT-…" aria-label="Rechercher une pièce, un styliste ou un code de lignée" autocomplete="off" autocapitalize="off" spellcheck="false" value="' + M.h(EX.q) + '">' +
            '<button class="ex-q__x" type="button" data-qclear aria-label="Effacer la recherche"' + (EX.q ? '' : ' hidden') + '>' + M.icon('close', { size: 18 }) + '</button>' +
          '</label>' +
          '<button class="ex-ftog" type="button" data-ftog aria-expanded="false" aria-label="Afficher les filtres">' + M.icon('filter', { size: 20 }) + '<b class="ex-ftog__n" data-fn hidden></b></button>' +
          '<div class="chips ex-cats" data-cats role="group" aria-label="Catégories">' + cats() + '</div>' +
          '<div class="chips ex-facets" data-facets role="group" aria-label="Filtres">' + facets() + '</div>' +
        '</div>' +
        '<div class="ex-body" data-body>' + bodyHTML() + '</div>' +
      '</div>';
    },
    mount: function (el) {
      root = el.querySelector('[data-ex]');
      var q = root.querySelector('[data-q]');
      var t = null;
      q.addEventListener('input', function () {
        EX.q = q.value;
        clearTimeout(t);
        t = setTimeout(paintBody, 120);
        checkCode();
      });
      q.addEventListener('keydown', function (e) {
        if (e.key === 'Enter') { e.preventDefault(); clearTimeout(t); paintBody(); var c = root.querySelector('.ex-res__lin'); if (c && /^MT-?[A-Z0-9]{4}$/i.test(EX.q.trim())) c.click(); q.blur(); }
        if (e.key === 'Escape' && q.value) { e.preventDefault(); q.value = ''; EX.q = ''; paintBody(); }
      });
      var scr = el.closest('.scr') || el;
      scr.addEventListener('scroll', onScroll, { passive: true });
      root.addEventListener('click', function (e) {
        var b;
        if ((b = e.target.closest('[data-ftog]'))) { var stk = root.querySelector('[data-sticky]'), op = !stk.classList.contains('is-open'); stk.classList.toggle('is-open', op); b.setAttribute('aria-expanded', op); b.setAttribute('aria-label', op ? 'Masquer les filtres' : 'Afficher les filtres'); M.haptic(6); return; }
        if ((b = e.target.closest('[data-unset]'))) { e.stopPropagation(); EX[b.getAttribute('data-unset')] = ''; paintBody(); return; }
        if ((b = e.target.closest('[data-qclear]'))) { q.value = ''; EX.q = ''; paintBody(); q.focus(); return; }
        if ((b = e.target.closest('[data-cat]'))) { EX.cat = b.getAttribute('data-cat'); M.haptic(6); paintBody(); var bc = root.querySelector('[data-cat="' + EX.cat + '"]'); if (bc && bc.scrollIntoView) bc.scrollIntoView({ inline: 'nearest', block: 'nearest' }); if (EX.cat) scrollToRes(); return; }
        if ((b = e.target.closest('[data-facet]'))) { openFacet(b.getAttribute('data-facet')); return; }
        if ((b = e.target.closest('[data-tog]'))) { var k = b.getAttribute('data-tog'); EX[k] = !EX[k]; M.haptic(6); paintBody(); if (EX[k]) scrollToRes(); return; }
        if ((b = e.target.closest('[data-clear]'))) { EX = { q: '', cat: '', universe: '', color: '', price: '', fit: '', season: '', pop: false, isNew: false, all: false }; q.value = ''; paintBody(); return; }
        if ((b = e.target.closest('[data-uni]'))) { EX.universe = b.getAttribute('data-uni'); M.haptic(8); paintBody(); scrollToRes(); return; }
        if ((b = e.target.closest('[data-all]'))) { EX.all = true; paintBody(); return; }
        if ((b = e.target.closest('[data-save]'))) {
          var id = b.getAttribute('data-save'), on = M.toggle('savedPieces', id), p = D.piece(id);
          b.setAttribute('aria-pressed', on); b.innerHTML = M.icon('save', { size: 18, fill: on });
          b.setAttribute('aria-label', (on ? 'Retirer du dressing : ' : 'Ajouter au dressing : ') + p.name);
          M.haptic(10); M.toast(on ? 'Ajouté au dressing' : 'Retiré du dressing', { tone: on ? 'acc' : null, ms: 1400 });
          return;
        }
        if ((b = e.target.closest('[data-follow]'))) {
          var h = b.getAttribute('data-follow'), f = M.toggle('follows', h);
          b.setAttribute('aria-pressed', f); b.textContent = f ? 'Suivi' : 'Suivre';
          b.className = 'btn btn--sm ' + (f ? 'btn--secondary' : 'ex-sty__follow');
          M.haptic(10); if (f) M.toast('Tu suis @' + h, { ms: 1400 });
        }
      });
      /* un code MT- reçu en paramètre ouvre l'arbre ; au retour (Précédent) le champ garde le code sans relancer la navigation */
      if (qFromParams) { qFromParams = false; checkCode(); }
      if (active()) paintBody();   // compteur du bouton Filtres
    },
    unmount: function () { clearTimeout(codeTimer); root = null; }
  });
})();
