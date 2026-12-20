/* ==========================================================================
   js/screens/lineage.js — FASHION DNA (#lineage) + PASSEPORT DE PIÈCE (#passport)
   Propriétaire : agent ÉCRANS « lignée ». Styles : css/lineage.css (section « lineage »), préfixe .ln-
   Fonction signature : arbre généalogique zoomable, focus de branche, comparaison, replay, poster SURVIVOR,
   statistiques de transmission, passeport (carte de migration maison, tampons, chronologie).
   ========================================================================== */
(function () {
  'use strict';
  var D = M.data, h = M.h;

  /* ------------------------------------------------------------------ utilitaires locaux */
  var SHORT = {
    jersey_green_vintage: 'Maillot vert', jacket_workwear_blue: 'Veste de travail', jeans_baggy_raw: 'Jean brut',
    hoodie_grey: 'Hoodie gris', runner_silver: 'Runners argent', boot_black: 'Boots noires', windbreaker_black: 'Coupe-vent',
    jeans_carpenter: 'Jean carpenter', derby_brown: 'Derbies', baggy_black: 'Baggy noir', cargo_beige: 'Cargo beige',
    skate_black: 'Skate shoes', jersey_stripe_blue: 'Maillot rayé', tee_stripe: 'Marinière', chunky_grey: 'Chunky grises',
    bomber_orange: 'Bombers orange', puffer_black: 'Doudoune noire', jersey_red_retro: 'Maillot rouge'
  };
  function shortName(pid) {
    if (SHORT[pid]) return SHORT[pid];
    var p = D.piece(pid); if (!p) return String(pid);
    return p.name.split(' ').filter(function (w) { return ['de', 'en', 'et', 'à', 'du', 'des'].indexOf(w) < 0; }).slice(0, 2).join(' ');
  }
  var FAM = { haut: 'Haut', couche: 'Couche ext.', bas: 'Bas', chaussures: 'Chaussures', secondaire: 'Secondaire' };
  // Villes de démo : [lat, lon, code IATA-like]
  var CITY = {
    'Tokyo': [35.68, 139.69, 'TYO'], 'Kyoto': [35.01, 135.77, 'KYO'], 'Londres': [51.51, -0.13, 'LON'], 'Nantes': [47.22, -1.55, 'NTE'],
    'Lisbonne': [38.72, -9.14, 'LIS'], 'Berlin': [52.52, 13.40, 'BER'], 'Bordeaux': [44.84, -0.58, 'BOD'], 'Paris': [48.86, 2.35, 'PAR'],
    'Lyon': [45.76, 4.84, 'LYS'], 'Marseille': [43.30, 5.37, 'MRS'], 'Montréal': [45.50, -73.57, 'YUL'], 'Milan': [45.46, 9.19, 'MIL'],
    'Madrid': [40.42, -3.70, 'MAD'], 'Bruxelles': [50.85, 4.35, 'BRU'], 'Genève': [46.20, 6.14, 'GVA']
  };
  function cityCode(c) { var k = CITY[c]; return k ? k[2] : String(c || '—').slice(0, 3).toUpperCase(); }
  function days(a, b) { return Math.max(0, Math.round((new Date(b) - new Date(a)) / 864e5)); }
  function uniq(a) { var o = []; a.forEach(function (x) { if (x != null && o.indexOf(x) < 0) o.push(x); }); return o; }
  function isMine(o) { return !!o && (o.author === 'toi' || String(o.id).indexOf('u_') === 0); }
  function P(o) { return h(JSON.stringify(o)); }
  function dec1(n) { return (Math.round(n * 10) / 10).toFixed(1).replace('.', ','); }
  function mainIds(o) { return D.ids(o).filter(D.isMain); }
  function path(o) { return D.ancestors(o.id).concat([o]); }
  function lineageOf(o) { return path(o); }

  /* ------------------------------------------------------------------ modèle d'une lignée */
  function model(code) {
    var nodes = D.lineageNodes(code), by = {}, kids = {}, roots = [];
    nodes.forEach(function (o) { by[o.id] = o; kids[o.id] = []; });
    nodes.forEach(function (o) { if (o.parent && by[o.parent]) kids[o.parent].push(o); else roots.push(o); });
    var memo = {};
    function shownDesc(id) { var n = 0; kids[id].forEach(function (k) { n += 1 + shownDesc(k.id); }); return n; }
    function desc(o) {
      if (memo[o.id] != null) return memo[o.id];
      var s = shownDesc(o.id);
      return (memo[o.id] = (typeof o.children === 'number' && !isMine(o)) ? Math.max(o.children, s) : s);
    }
    var minGen = nodes.reduce(function (a, o) { return Math.min(a, o.gen); }, 99);
    var maxGen = nodes.reduce(function (a, o) { return Math.max(a, o.gen); }, 0);
    return { code: code, nodes: nodes, by: by, kids: kids, roots: roots, root: roots[0], desc: desc, minGen: minGen, maxGen: maxGen,
      meta: D.lineages[code] || null, mine: nodes.filter(isMine) };
  }
  function totals(m) {
    var authors = uniq(m.nodes.map(function (o) { return o.author; }));
    var countries = uniq(m.nodes.map(function (o) { return o.country; }));
    var t;
    if (m.meta) {
      t = Object.assign({}, m.meta.totals);
      t.mutations += m.mine.length; if (m.mine.length) t.stylists += 1;
      t.maxGen = Math.max(t.maxGen, m.maxGen);
    } else t = { mutations: Math.max(0, m.nodes.length - m.roots.length), stylists: authors.length, countries: countries.length, maxGen: m.maxGen };
    t.shownGen = m.maxGen; t.shownNodes = m.nodes.length; t.shownCities = uniq(m.nodes.map(function (o) { return o.city; })).length;
    return t;
  }
  /** Plus longue chaîne consécutive qui porte la pièce pid (dans la lignée ou globalement). */
  function chainFor(list, pid) {
    var best = null, bestN = 0;
    list.forEach(function (o) {
      if (o.inherited === pid) { var inf = D.inheritance(o); if (inf && inf.survived > bestN) { bestN = inf.survived; best = o; } }
    });
    if (!best) { var w = list.filter(function (o) { return D.ids(o).indexOf(pid) >= 0; })[0]; return w ? [w] : []; }
    var out = [best], cur = best;
    while (cur.parent) { var p = D.outfit(cur.parent); if (!p || D.ids(p).indexOf(pid) < 0) break; out.unshift(p); cur = p; }
    return out;
  }
  function durable(m) {
    var ts = D.transmissionStats(m.code)[0];
    if (m.meta && (!ts || m.meta.durable.generations >= ts.longest)) return { piece: m.meta.durable.piece, gens: m.meta.durable.generations };
    return ts && ts.longest ? { piece: ts.piece, gens: ts.longest } : null;
  }
  /** Statistiques de transmission de la lignée : familles, pièces, profondeur, vitesse. */
  function transStats(m) {
    var edges = m.nodes.filter(function (o) { return o.parent && m.by[o.parent]; });
    var fam = {}, gaps = [];
    ['haut', 'couche', 'bas', 'chaussures'].forEach(function (f) { fam[f] = { f: f, kept: 0, opp: 0 }; });
    edges.forEach(function (c) {
      var par = m.by[c.parent];
      var pf = uniq(mainIds(par).map(function (id) { return D.piece(id).family; }));
      pf.forEach(function (f) { if (fam[f]) fam[f].opp++; });
      var ip = c.inherited && D.piece(c.inherited); if (ip && fam[ip.family]) fam[ip.family].kept++;
      gaps.push(days(par.date, c.date));
    });
    var pieces = D.transmissionStats(m.code).filter(function (s) { return s.transmitted > 0; }).map(function (s) {
      var opp = 0, kept = 0;
      m.nodes.forEach(function (o) {
        if (D.ids(o).indexOf(s.piece) < 0) return;
        m.kids[o.id].forEach(function (c) { opp++; if (c.inherited === s.piece) kept++; });
      });
      return { piece: s.piece, worn: s.worn, transmitted: s.transmitted, longest: s.longest, opp: opp, kept: kept, rate: opp ? kept / opp : 0 };
    });
    var avg = gaps.length ? gaps.reduce(function (a, b) { return a + b; }, 0) / gaps.length : 0;
    return { families: Object.keys(fam).map(function (k) { return fam[k]; }), pieces: pieces, edges: edges.length, speed: avg };
  }
  /** Statistiques d'une pièce sur tout le réseau (passeport). */
  function pieceStats(pid) {
    var wearers = D.allOutfits().filter(function (o) { return o.mode !== 'battle' && D.ids(o).indexOf(pid) >= 0; });
    var opp = 0, kept = 0, gaps = [];
    wearers.forEach(function (o) {
      D.childrenOf(o.id).forEach(function (c) { opp++; if (c.inherited === pid) { kept++; gaps.push(days(o.date, c.date)); } });
    });
    return { worn: wearers.length, opp: opp, kept: kept, rate: opp ? kept / opp : 0, speed: gaps.length ? gaps.reduce(function (a, b) { return a + b; }, 0) / gaps.length : 0 };
  }

  /* ------------------------------------------------------------------ disposition de l'arbre (tidy tree simplifié) */
  var COL = 96, ROW = 176, NW = 76, PAD = 64, CAP = 30;
  function layout(m, st) {
    var pos = {}, clusters = [], markers = [], edges = [], slot = 0;
    var keep = {};
    function keepUp(id) { var o = m.by[id]; while (o) { keep[o.id] = true; o = o.parent ? m.by[o.parent] : null; } }
    if (st.entry) keepUp(st.entry);
    if (st.sel && m.by[st.sel]) keepUp(st.sel);
    m.mine.forEach(function (o) { keepUp(o.id); });
    function place(o) {
      var ks = m.kids[o.id].slice().sort(function (a, b) { return m.desc(b) - m.desc(a); });
      var shown = [], grouped = [];
      ks.forEach(function (k, i) { if (i < 3 || st.expanded[o.id] || keep[k.id]) shown.push(k); else grouped.push(k); });
      if (shown.length > 3 && !st.expanded[o.id]) {   // garder au plus 3 + les branches « obligatoires »
        var forced = shown.filter(function (k) { return keep[k.id]; });
        var rest = shown.filter(function (k) { return !keep[k.id]; });
        while (forced.length + rest.length > 3 && rest.length) grouped.unshift(rest.pop());
        shown = ks.filter(function (k) { return forced.indexOf(k) >= 0 || rest.indexOf(k) >= 0; });
      }
      var xs = [];
      shown.forEach(function (k) { xs.push(place(k)); edges.push({ from: o.id, to: k.id }); });
      if (grouped.length) {
        var cx = slot++;
        clusters.push({ id: 'cl_' + o.id, parent: o.id, x: cx, g: o.gen + 1 - m.minGen, n: grouped.length,
          desc: grouped.reduce(function (a, k) { return a + 1 + m.desc(k); }, 0) });
        xs.push(cx);
      }
      var x = xs.length ? (xs[0] + xs[xs.length - 1]) / 2 : slot++;
      pos[o.id] = { x: x, g: o.gen - m.minGen };
      var hidden = m.desc(o) - m.kids[o.id].reduce(function (a, k) { return a + 1 + m.desc(k); }, 0);
      if (hidden > 0) markers.push({ id: o.id, n: hidden });
      return x;
    }
    m.roots.forEach(function (r, i) { if (i) slot += 0.4; place(r); });
    var maxG = m.maxGen - m.minGen + (clusters.some(function (c) { return c.g > m.maxGen - m.minGen; }) ? 1 : 0);
    return { pos: pos, clusters: clusters, markers: markers, edges: edges, maxG: maxG,
      W: PAD * 2 + Math.max(0, slot - 1) * COL + NW, H: PAD * 2 + maxG * ROW + NW + CAP };
  }
  function X(x) { return PAD + x * COL; }          // bord gauche du nœud
  function Y(g) { return PAD + g * ROW; }          // bord haut du nœud

  /* ------------------------------------------------------------------ fragments */
  function nodeAria(o) {
    var inf = D.inheritance(o);
    return M.fmt.gen(o.gen) + ', @' + o.author + ', ' + o.city + (inf ? ', garde ' + shortName(inf.piece) + ' de G' + inf.fromGen : ', racine') + (isMine(o) ? ', ta tenue' : '');
  }
  function edgePath(a, b) {
    var px = X(a.x) + NW / 2, py = Y(a.g) + NW + CAP, cx = X(b.x) + NW / 2, cy = Y(b.g) - 4;
    var my = Math.round(py + (cy - py) * 0.42);
    return { d: 'M' + px + ' ' + py + 'V' + my + 'H' + cx + 'V' + cy, len: Math.abs(my - py) + Math.abs(cx - px) + Math.abs(cy - my), cx: cx, cy: cy };
  }
  function pieceTile(pid, o) {
    o = o || {};
    return '<span class="ln-tile' + (o.inh ? ' is-inh' : '') + '" title="' + h(D.piece(pid) ? D.piece(pid).name : pid) + '">' +
      '<span class="ln-tile__img">' + M.pieceImg(pid, { decorative: !!o.decorative }) + '</span>' +
      (o.inh ? '<b class="ln-tile__n" aria-hidden="true">1</b>' : '') + '</span>';
  }
  function zoomIcon(kind) {
    var p = kind === 'in' ? '<path d="M12 5v14M5 12h14"/>' : kind === 'out' ? '<path d="M5 12h14"/>' :
      kind === 'map' ? '<rect x="3.5" y="3.5" width="17" height="17"/><rect x="12" y="6.5" width="5.5" height="5.5"/>' :
      '<path d="M4 9V4h5M15 4h5v5M20 15v5h-5M9 20H4v-5"/><rect x="10" y="10" width="4" height="4"/>';
    return '<svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="square" aria-hidden="true">' + p + '</svg>';
  }
  function playIcon(kind) {
    var p = kind === 'play' ? '<path d="M7 4.5v15l12-7.5z" fill="currentColor" stroke="none"/>' :
      kind === 'pause' ? '<path d="M7 5h3.5v14H7zM13.5 5H17v14h-3.5z" fill="currentColor" stroke="none"/>' :
      kind === 'prev' ? '<path d="M6 5v14M18 5L9 12l9 7z"/>' : kind === 'next' ? '<path d="M18 5v14M6 5l9 7-9 7z"/>' :
      kind === 'list' ? '<path d="M4 6h3M10 6h10M4 12h3M10 12h10M4 18h3M10 18h10"/>' :
      kind === 'replay' ? '<path d="M4 12a8 8 0 1 0 2.4-5.7M4 4v4.5h4.5"/><path d="M10 9v6l5-3z" fill="currentColor" stroke="none"/>' :
      kind === 'poster' ? '<rect x="6" y="2.5" width="12" height="19"/><path d="M9 15h6M9 18h4"/><rect x="9" y="6" width="6" height="6"/>' :
      kind === 'stats' ? '<path d="M4 20h16M7 20V10M12 20V4M17 20v-7"/>' :
      kind === 'compare' ? '<rect x="3" y="4" width="7.5" height="16"/><rect x="13.5" y="4" width="7.5" height="16"/><path d="M12 2v20" stroke-dasharray="2 2"/>' : '';
    return '<svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="square" aria-hidden="true">' + p + '</svg>';
  }
  /** Faux QR déterministe (aperçu, aucun encodage réel). */
  function fakeQR(seed) {
    var n = 21, x = M.hash(seed), cells = '';
    function finder(cx, cy) { return '<rect x="' + cx + '" y="' + cy + '" width="7" height="7" fill="none" stroke="currentColor"/><rect x="' + (cx + 2) + '" y="' + (cy + 2) + '" width="3" height="3"/>'; }
    for (var i = 0; i < n; i++) for (var j = 0; j < n; j++) {
      if ((i < 8 && j < 8) || (i < 8 && j > 12) || (i > 12 && j < 8)) continue;
      x ^= x << 13; x ^= x >>> 17; x ^= x << 5; x >>>= 0;
      if (x % 7 < 3) cells += '<rect x="' + i + '" y="' + j + '" width="1" height="1"/>';
    }
    return '<svg class="ln-qr" viewBox="-1 -1 23 23" fill="currentColor" aria-hidden="true">' + finder(0.5, 0.5) + finder(13.5, 0.5) + finder(0.5, 13.5) + cells + '</svg>';
  }

  /* ------------------------------------------------------------------ POSTER 9:16 « SURVIVOR » (feuille d'aperçu) */
  function openPoster(o) {
    var chain = o.chain || [], pid = o.piece, p = D.piece(pid);
    if (!p || !chain.length) { M.toast('Aucune pièce transmise à mettre en poster.', { tone: 'err' }); return; }
    var gens = chain.length, first = chain[0], last = chain[chain.length - 1];
    var cities = uniq(chain.map(function (c) { return c.city; }));
    var authors = uniq(chain.map(function (c) { return c.author; }));
    var link = 'mutation.app/l/' + (o.code || last.code);
    var variant = 'piece';
    function frise() {
      var list = chain.length > 8 ? chain.slice(0, 3).concat([null]).concat(chain.slice(-4)) : chain;
      return '<div class="ln-pst__frise">' + list.map(function (c) {
        if (!c) return '<span class="ln-pst__dots" aria-hidden="true">…</span>';
        return '<span class="ln-pst__fr"><span class="ln-pst__th">' + M.renderOutfit(c, { mode: 'thumb', regs: false }) + '</span><b>G' + c.gen + '</b><i>' + h(cityCode(c.city)) + '</i></span>';
      }).join('') + '</div>';
    }
    function poster() {
      var center = variant === 'piece'
        ? '<div class="ln-pst__piece"><div class="ln-pst__pimg">' + M.pieceImg(pid, { eager: true }) + '</div>' + M.inhTag(1, first.gen, true) + '</div>'
        : '<div class="ln-pst__spine">' + chain.slice(-5).map(function (c, i) {
          return '<span class="ln-pst__sp" style="--i:' + i + '"><span class="ln-pst__th">' + M.renderOutfit(c, { mode: 'thumb', regs: false }) + '</span><b>G' + c.gen + ' · @' + h(c.author) + '</b></span>';
        }).join('') + '</div>';
      return '<div class="ln-pst fit" role="img" aria-label="Poster SURVIVOR : ' + h(p.name) + ', ' + gens + ' générations, lignée ' + h(o.code || last.code) + '">' +
        '<div class="fit__hot"></div><div class="fit__vig"></div><div class="fit__grain"></div>' + M.regs('photo') +
        '<div class="ln-pst__in">' +
          '<div class="ln-pst__top"><span>MUTATION</span><span>' + h(o.code || last.code) + ' · ' + M.fmt.date(last.date, 'short') + '</span></div>' +
          '<p class="ln-pst__k">' + (variant === 'piece' ? 'CETTE PIÈCE A SURVÉCU' : 'LIGNÉE · ' + gens + ' MAILLONS') + '</p>' +
          '<h3 class="ln-pst__title">SURVIVOR</h3>' + center +
          '<div class="ln-pst__count"><b>' + gens + '</b><span>GÉNÉRATIONS<br>' + h(shortName(pid).toUpperCase()) + '</span></div>' +
          frise() +
          '<p class="ln-pst__route">' + cities.map(function (c) { return h(cityCode(c)); }).join(' <i>→</i> ') + '</p>' +
          '<div class="ln-pst__foot"><div><p>@' + h(first.author) + ' → @' + h(last.author) + '</p><p>' + authors.length + ' STYLISTES · ' + cities.length + ' VILLES</p><p class="ln-pst__link">' + h(link) + '</p></div>' + fakeQR(link) + '</div>' +
        '</div></div>';
    }
    var body = M.el('<div class="ln-pstwrap">' +
      '<div class="tabs tabs--mono ln-pst__tabs" role="tablist"><button class="tabs__t" role="tab" type="button" data-v="piece" aria-selected="true">Pièce</button><button class="tabs__t" role="tab" type="button" data-v="lineage" aria-selected="false">Lignée</button></div>' +
      '<div class="ln-pst__stage">' + poster() + '</div>' +
      '<p class="label label--sm ln-pst__note">Aperçu 9:16 · simulation, rien ne quitte ce prototype</p></div>');
    var foot = M.el('<div class="ln-pst__acts"><button class="btn btn--primary btn--block" type="button" data-act="copy">' + M.icon('copy') + 'Copier le lien</button></div>');
    M.sheet({ title: 'Poster de survie', label: 'Aperçu du poster de survie', body: body, foot: foot, onOpen: function (sh) {
      sh.classList.add('ln-sheet-poster');
      body.addEventListener('click', function (e) {
        var t = e.target.closest('[data-v]'); if (!t) return;
        variant = t.getAttribute('data-v');
        M.$$('[data-v]', body).forEach(function (b) { b.setAttribute('aria-selected', b === t ? 'true' : 'false'); });
        M.$('.ln-pst__stage', body).innerHTML = poster();
      });
      foot.querySelector('[data-act="copy"]').addEventListener('click', function (e) {
        var b = e.currentTarget; M.haptic(12);
        b.innerHTML = M.icon('check') + 'Lien copié';
        M.toast('Lien copié · simulation', { tone: 'acc' });
      });
    } });
  }

  /* ------------------------------------------------------------------ COMPARAISON de deux générations (feuille) */
  function openCompare(b0, a0) {
    var B = b0, A = a0 || (b0.parent ? D.outfit(b0.parent) : null);
    var line = path(B);
    if (!A) A = line[0];
    function card(o, common, side) {
      return '<div class="ln-cmp__col"><p class="label label--tx">' + side + ' · <b class="t-acc">G' + o.gen + '</b> · @' + h(o.author) + '</p>' +
        '<div class="ln-cmp__fit" data-side="' + side + '">' + M.renderOutfit(o, { mode: 'card', highlightInherited: false }) + '</div>' +
        '<p class="label label--sm">' + h(o.city.toUpperCase()) + ' · ' + M.fmt.date(o.date, 'short') + '</p></div>';
    }
    function render() {
      var ia = mainIds(A), ib = mainIds(B);
      var common = ia.filter(function (id) { return ib.indexOf(id) >= 0; });
      var out = ia.filter(function (id) { return common.indexOf(id) < 0; });
      var inn = ib.filter(function (id) { return common.indexOf(id) < 0; });
      var gap = Math.abs(B.gen - A.gen);
      var chips = function (which, cur) {
        return '<div class="ln-cmp__pick" role="group" aria-label="Choisir la génération ' + which + '"><span class="label">' + which + '</span>' + line.map(function (o) {
          return '<button type="button" class="ln-gchip" data-pick="' + which + '" data-id="' + h(o.id) + '" aria-pressed="' + (o.id === cur.id) + '">G' + o.gen + '</button>';
        }).join('') + '</div>';
      };
      return chips('A', A) + chips('B', B) +
        '<div class="ln-cmp__grid">' + card(A, common, 'A') + '<div class="ln-cmp__mid" aria-hidden="true"><span>' + (gap ? gap + ' GÉN.' : '=') + '</span></div>' + card(B, common, 'B') + '</div>' +
        '<div class="ln-cmp__verdict">' + (common.length
          ? '<p>' + M.inhTag(1, null, true) + ' <b>' + common.map(function (id) { return h(D.piece(id).name); }).join(', ') + '</b></p><p class="t-sm t-2">' + (common.length === 1 ? 'Pièce commune : elle relie les deux tenues sur ' + (gap || 0) + ' génération' + (gap > 1 ? 's' : '') + '.' : common.length + ' pièces communes.') + '</p>'
          : '<p class="label label--tx">AUCUNE PIÈCE COMMUNE</p><p class="t-sm t-2">Entre G' + A.gen + ' et G' + B.gen + ', tout a muté.</p>') + '</div>' +
        '<table class="nomen ln-cmp__tab"><thead><tr><th>±</th><th>Pièce</th><th>Catég.</th><th>Statut</th></tr></thead><tbody>' +
        common.map(function (id) { return '<tr class="is-inh"><td>①</td><td>' + h(D.piece(id).name) + '</td><td>' + h(FAM[D.piece(id).family]) + '</td><td>Gardée</td></tr>'; }).join('') +
        out.map(function (id) { return '<tr><td>−</td><td>' + h(D.piece(id).name) + '</td><td>' + h(FAM[D.piece(id).family]) + '</td><td>Sortie (A)</td></tr>'; }).join('') +
        inn.map(function (id) { return '<tr><td>+</td><td>' + h(D.piece(id).name) + '</td><td>' + h(FAM[D.piece(id).family]) + '</td><td>Entrée (B)</td></tr>'; }).join('') +
        '</tbody></table>';
    }
    function decorate(el) {
      var common = mainIds(A).filter(function (id) { return mainIds(B).indexOf(id) >= 0; });
      M.$$('.ln-cmp__fit .pc', el).forEach(function (f) {
        if (common.indexOf(f.getAttribute('data-piece')) >= 0) {
          f.classList.add('is-inh');
          if (!f.querySelector('.inh-tag')) f.insertAdjacentHTML('beforeend', '<span class="inh-tag"><b aria-hidden="true">1</b>COMMUNE</span>');
        } else if (common.length) f.classList.add('ln-dimpc');   // rien de commun : on ne grise pas tout
      });
    }
    var body = M.el('<div class="ln-cmp">' + render() + '</div>');
    M.sheet({ title: 'Comparer', label: 'Comparer deux générations', body: body, onOpen: function (sh) {
      sh.classList.add('ln-sheet-tall');
      decorate(body);
      body.addEventListener('click', function (e) {
        var t = e.target.closest('[data-pick]'); if (!t) return;
        var o = D.outfit(t.getAttribute('data-id'));
        if (t.getAttribute('data-pick') === 'A') A = o; else B = o;
        if (A.id === B.id) M.toast('Même génération des deux côtés.');
        body.innerHTML = render(); decorate(body); M.haptic(8);
      });
    } });
  }

  /* ------------------------------------------------------------------ STATISTIQUES DE TRANSMISSION (feuille) */
  function transHTML(m) {
    var ts = transStats(m), t = totals(m);
    var famTotal = ts.families.reduce(function (a, f) { return a + f.kept; }, 0) || 1;
    var fams = ts.families.slice().sort(function (a, b) { return b.kept - a.kept; });
    var top = fams[0] ? fams[0].f : null;
    return '<div class="ln-ts">' +
      '<div class="ln-ts__kpis">' +
        '<div><span class="label label--sm">Profondeur</span><b>G' + t.maxGen + '</b><i>' + (t.shownGen < t.maxGen ? 'G' + t.shownGen + ' chargées' : 'arbre complet') + '</i></div>' +
        '<div><span class="label label--sm">Vitesse</span><b>' + dec1(ts.speed) + '<small> j</small></b><i>par génération</i></div>' +
        '<div><span class="label label--sm">Transmissions</span><b>' + ts.edges + '</b><i>sur ' + t.shownNodes + ' nœuds</i></div>' +
      '</div>' +
      '<h3 class="ln-ts__h">Taux de transmission par famille</h3>' +
      '<p class="t-sm t-2 ln-ts__p">Quand le parent porte une pièce de la famille, combien de fois c’est elle qui passe à l’enfant.</p>' +
      fams.map(function (f) {
        var r = f.opp ? f.kept / f.opp : 0;
        return '<div class="ln-ts__bar' + (f.f === top ? ' is-top' : '') + '"><span class="ln-ts__lab">' + h(FAM[f.f]) + '</span><span class="ln-ts__track"><i style="width:' + Math.round(r * 100) + '%"></i></span><b>' + M.fmt.pct(r) + '</b><em>' + f.kept + '/' + f.opp + '</em></div>';
      }).join('') +
      '<p class="label label--sm ln-ts__share">PART DES TRANSMISSIONS · ' + fams.map(function (f) { return h(FAM[f.f].toUpperCase()) + ' ' + Math.round(f.kept / famTotal * 100) + ' %'; }).join(' · ') + '</p>' +
      '<h3 class="ln-ts__h">Pièces transmises</h3>' +
      '<ol class="ln-ts__list">' + ts.pieces.map(function (s, i) {
        var segs = ''; for (var k = 0; k < Math.max(s.longest, 1); k++) segs += '<b class="is-on"></b>';
        return '<li><button type="button" class="ln-ts__row" data-go="passport" data-params="' + P({ id: s.piece }) + '" data-sheet-close>' +
          '<span class="ln-ts__n">' + String(i + 1).padStart(2, '0') + '</span>' + pieceTile(s.piece, { inh: i === 0, decorative: true }) +
          '<span class="grow"><b>' + h(D.piece(s.piece).name) + '</b><i>Gardée ' + s.kept + ' fois sur ' + s.opp + ' · ' + M.fmt.pct(s.rate) + '</i>' +
          '<span class="progress progress--seg ln-ts__seg" aria-hidden="true">' + segs + '</span></span>' +
          '<span class="ln-ts__long"><b>' + s.longest + '</b>GÉN.</span></button></li>';
      }).join('') + '</ol>' +
      '<button type="button" class="btn btn--secondary btn--block mt-4" data-go="guess" data-sheet-close>Tester ton œil · Devine l’ancêtre</button>' +
      '</div>';
  }

  /* ================================================================== ÉCRAN #lineage */
  var S = null;   // état de l'instance montée

  function resolve(params) {
    var code = params.code, entry = null, explicit = false;
    if (params.id) { var o = D.outfit(params.id); if (o) { entry = o; code = o.code; explicit = true; } }
    if (!code || !D.lineageNodes(code).length) code = 'MT-7K2Q';
    if (!entry && !params.code && code === 'MT-7K2Q') entry = D.outfit('o_7k2q_g3');
    return { code: code, entry: entry, explicit: explicit };
  }

  M.screen('lineage', {
    title: 'Fashion DNA', nav: 'feed', tabbar: true, scroll: false,
    render: function (params) {
      var r = resolve(params || {}), m = model(r.code), t = totals(m), du = durable(m);
      var title = m.meta ? m.meta.title : (m.roots.length > 1 ? 'Arbre du jour' : 'Lignée');
      var survivor = du ? '<button type="button" class="ln-plate__surv" data-go="passport" data-params="' + P({ id: du.piece }) + '" aria-label="Pièce la plus durable : ' + h(D.piece(du.piece).name) + ', ' + du.gens + ' générations. Ouvrir son passeport">' +
        pieceTile(du.piece, { inh: true, decorative: true }) +
        '<span class="grow"><span class="label label--sm">Pièce la plus durable</span><b>' + h(D.piece(du.piece).name) + '</b></span>' +
        '<span class="ln-plate__gens"><b>' + du.gens + '</b>GÉN.</span>' + M.icon('arrowR', { size: 18 }) + '</button>' : '';
      return '<div class="ln" data-view="tree">' +
        '<header class="ln-top">' +
          '<button class="ibtn" type="button" data-back aria-label="Retour">' + M.icon('back') + '</button>' +
          '<div class="grow ln-top__t"><p class="label label--sm">' + (m.roots.length > 1 ? 'Lignée · ' + m.roots.length + ' racines' : 'Lignée') + '</p><h1>' + h(m.code) + '</h1></div>' +
          '<p class="ln-top__ed t-ed">' + h(title) + '</p>' +
          '<button class="ln-top__rp" type="button" data-act="replay" aria-label="Rejouer la lignée, génération par génération">' + playIcon('play') + '<span>Rejouer</span></button>' +
        '</header>' +
        '<section class="ln-plate" aria-label="Statistiques de la lignée">' +
          '<div class="ln-plate__nums">' +
            '<div><b>' + M.fmt.int(t.mutations) + '</b><span>Descendants</span></div>' +
            '<div><b>' + (t.maxGen + 1) + '</b><span>Générations</span></div>' +
            '<div><b>' + t.stylists + '</b><span>Stylistes</span></div>' +
            '<div><b>' + t.countries + '</b><span>Pays traversés</span></div>' +
          '</div>' + survivor +
        '</section>' +
        '<div class="ln-tools">' +
          '<div class="ln-seg" role="tablist" aria-label="Vue"><button type="button" role="tab" data-view="tree" aria-selected="true">Arbre</button><button type="button" role="tab" data-view="list" aria-selected="false">Liste</button></div>' +
          '<div class="ln-track" role="group" aria-label="Pièce suivie"><span class="label label--sm">Suivre</span><div class="ln-track__chips"></div></div>' +
        '</div>' +
        '<div class="ln-stage">' +
          '<div class="ln-vp" tabindex="0" role="application" aria-roledescription="arbre généalogique" aria-label="Arbre de la lignée ' + h(m.code) + '. Glisser pour déplacer, pincer ou molette pour zoomer, flèches et touches plus et moins au clavier.">' +
            '<div class="ln-gens" aria-hidden="true"></div>' +
            '<div class="ln-world"></div>' +
          '</div>' +
          '<div class="ln-crumb" hidden></div>' +
          '<button type="button" class="ln-mini" aria-label="Mini-carte : toucher pour y déplacer la vue" hidden></button>' +
          '<div class="ln-zoom" role="group" aria-label="Zoom">' +
            '<button type="button" data-zoom="in" aria-label="Zoomer">' + zoomIcon('in') + '</button>' +
            '<button type="button" data-zoom="out" aria-label="Dézoomer">' + zoomIcon('out') + '</button>' +
            '<button type="button" data-zoom="fit" aria-label="Voir tout l’arbre">' + zoomIcon('fit') + '</button>' +
            '<button type="button" data-zoom="map" aria-label="Afficher la mini-carte" aria-pressed="false">' + zoomIcon('map') + '</button>' +
          '</div>' +
          '<p class="ln-legend"><span><i class="ln-legend__k" aria-hidden="true"></i>Contour vert : porte la pièce suivie</span><span>Touche une tenue pour l\u2019ouvrir</span></p>' +
          '<div class="ln-list" hidden></div>' +
          '<div class="ln-panel" hidden></div>' +
        '</div>' +
        '<nav class="ln-bar" aria-label="Actions de la lignée">' +
          '<button type="button" data-act="replay">' + playIcon('replay') + '<span>Rejouer</span></button>' +
          '<button type="button" data-act="compare">' + playIcon('compare') + '<span>Comparer</span></button>' +
          '<button type="button" data-act="stats">' + playIcon('stats') + '<span>Transmission</span></button>' +
          '<button type="button" data-act="poster">' + playIcon('poster') + '<span>Poster</span></button>' +
        '</nav>' +
        '<p class="demo-mark ln-demo">' + h(D.label) + '</p>' +
        '<div class="ln-rp" hidden></div>' +
      '</div>';
    },

    mount: function (el, params) {
      var r = resolve(params || {}), m = model(r.code);
      var du = durable(m);
      var track = params && params.track && D.piece(params.track) ? params.track
        : (r.entry && r.entry.inherited) ? r.entry.inherited : (du ? du.piece : null);   /* on suit d'abord la pièce héritée de la tenue ouverte : son chemin vert est dans le cadrage de départ */
      var st = S = { el: el, m: m, s: 1, tx: 0, ty: 0, sel: null, focus: null, track: track, expanded: {}, view: 'tree',
        entry: r.entry ? r.entry.id : null, L: null, timers: [], drawn: false, offs: [] };
      var vp = M.$('.ln-vp', el), world = M.$('.ln-world', el), gens = M.$('.ln-gens', el), mini = M.$('.ln-mini', el);
      var panel = M.$('.ln-panel', el), crumb = M.$('.ln-crumb', el), list = M.$('.ln-list', el);

      /* ---------- chips « suivre une pièce » ---------- */
      function renderTrack() {
        var ts = D.transmissionStats(m.code).filter(function (s) { return s.transmitted > 0; }).slice(0, 6);
        if (track && !ts.some(function (s) { return s.piece === track; })) ts.unshift({ piece: track, longest: 1 });
        ts.sort(function (x, y) { return (y.piece === track) - (x.piece === track); });   /* la pièce suivie d'abord : visible sans défiler */
        M.$('.ln-track__chips', el).innerHTML = ts.length ? ts.map(function (s) {
          return '<button type="button" class="chip chip--acc" data-track="' + h(s.piece) + '" aria-pressed="' + (s.piece === st.track) + '">' + h(shortName(s.piece)) + '<span class="chip__n">' + (s.longest || 1) + ' G</span></button>';
        }).join('') : '<span class="label label--sm">Aucune transmission</span>';
      }

      /* ---------- rendu de l'arbre ---------- */
      function renderTree(drawMode) {
        var L = st.L = layout(m, st), html = '', svg = '', chips = '';
        var genDelay = function (g) { return (drawMode === 'all' ? 120 + g * 150 : 0) + 'ms'; };
        L.edges.forEach(function (e) {
          var a = L.pos[e.from], b = L.pos[e.to], child = m.by[e.to];
          var ep = edgePath(a, b), tr = st.track && child.inherited === st.track;
          var anim = drawMode === 'all' || (drawMode === 'track' && tr);
          svg += '<path class="ln-e' + (tr ? ' is-track' : '') + (anim ? ' is-draw' : '') + '" data-from="' + h(e.from) + '" data-to="' + h(e.to) + '" d="' + ep.d + '" style="--len:' + Math.ceil(ep.len) + ';--dl:' + genDelay(b.g) + '"/>';
          if (tr) {
            svg += '<path class="ln-e ln-e--gap" data-from="' + h(e.from) + '" data-to="' + h(e.to) + '" d="' + ep.d + '"/>';
            chips += '<span class="ln-echip" data-to="' + h(e.to) + '" style="left:' + ep.cx + 'px;top:' + (ep.cy - 22) + 'px;--dl:' + genDelay(b.g) + '"><b aria-hidden="true">1</b>HÉRITÉE</span>';
          }
        });
        L.clusters.forEach(function (c) {
          var a = L.pos[c.parent], ep = edgePath(a, { x: c.x, g: c.g });
          svg += '<path class="ln-e ln-e--cl' + (drawMode === 'all' ? ' is-draw' : '') + '" data-from="' + h(c.parent) + '" d="' + ep.d + '" style="--len:' + Math.ceil(ep.len) + ';--dl:' + genDelay(c.g) + '"/>';
          html += '<button type="button" class="ln-cl" data-cluster="' + h(c.parent) + '" style="left:' + (X(c.x) + 8) + 'px;top:' + (Y(c.g) + 8) + 'px" aria-label="' + c.n + ' branches regroupées, ' + c.desc + ' tenues. Déplier">' +
            '<b>+' + c.n + '</b><span>BRANCHES</span><i>' + c.desc + ' tenues</i></button>';
        });
        m.nodes.forEach(function (o) {
          var p = L.pos[o.id]; if (!p) return;
          var wears = st.track && D.ids(o).indexOf(st.track) >= 0;
          var cls = 'ln-node' + (wears ? ' is-track' : '') + (o.id === st.entry ? ' is-entry' : '') + (isMine(o) ? ' is-mine' : '') + (o.id === st.sel ? ' is-sel' : '');
          html += '<button type="button" class="' + cls + '" data-node="' + h(o.id) + '" style="left:' + X(p.x) + 'px;top:' + Y(p.g) + 'px;--dl:' + (drawMode === 'all' ? (60 + p.g * 150) : 0) + 'ms" aria-label="' + h(nodeAria(o)) + '">' +
            '<span class="ln-node__img">' + M.renderOutfit(o, { mode: 'thumb', regs: false, highlightInherited: false }) + '</span>' +
            '<span class="ln-node__g">G' + o.gen + '</span>' +
            (wears ? '<span class="ln-node__t" aria-hidden="true">1</span>' : '') +
            (o.id === st.entry ? '<span class="ln-node__flag">' + (isMine(o) ? 'TOI' : 'ICI') + '</span>' : (isMine(o) ? '<span class="ln-node__flag ln-node__flag--me">TOI</span>' : '')) +
            '<span class="ln-node__cap"><b>@' + h(o.author) + '</b><i>' + h(cityCode(o.city)) + ' · ' + h(o.country) + '</i></span></button>';
        });
        L.markers.forEach(function (k) {
          var p = L.pos[k.id], hasKids = L.edges.some(function (e) { return e.from === k.id; }) || L.clusters.some(function (c) { return c.parent === k.id; });
          html += '<button type="button" class="ln-mk" data-hidden="' + h(k.id) + '" data-n="' + k.n + '" style="left:' + (X(p.x) + NW / 2 + (hasKids ? 6 : -16)) + 'px;top:' + (Y(p.g) + NW + CAP + 4) + 'px" aria-label="' + k.n + ' descendants non chargés">+' + k.n + '</button>';
        });
        world.style.width = L.W + 'px'; world.style.height = L.H + 'px';
        world.innerHTML = '<svg class="ln-edges" width="' + L.W + '" height="' + L.H + '" viewBox="0 0 ' + L.W + ' ' + L.H + '" aria-hidden="true">' + svg + '</svg>' + chips + html;
        world.classList.toggle('is-drawing', drawMode === 'all');
        // rangées de générations
        var g = '';
        for (var i = 0; i <= L.maxG; i++) g += '<div class="ln-gen" data-g="' + i + '"><span>G' + (i + m.minGen) + '</span></div>';
        gens.innerHTML = g;
        // mini-carte
        var mm = '<svg viewBox="0 0 ' + L.W + ' ' + L.H + '" preserveAspectRatio="xMidYMid meet" aria-hidden="true">';
        L.edges.forEach(function (e) { var ep = edgePath(L.pos[e.from], L.pos[e.to]); mm += '<path d="' + ep.d + '" class="' + (st.track && m.by[e.to].inherited === st.track ? 'is-track' : '') + '"/>'; });
        m.nodes.forEach(function (o) { var p = L.pos[o.id]; if (p) mm += '<rect x="' + X(p.x) + '" y="' + Y(p.g) + '" width="' + NW + '" height="' + NW + '" class="' + (st.track && D.ids(o).indexOf(st.track) >= 0 ? 'is-track' : '') + '"/>'; });
        mm += '<rect class="ln-mini__vp" x="0" y="0" width="10" height="10"/></svg>';
        mini.innerHTML = mm;
        applyFocus(); apply();
      }

      /* ---------- transformations : zoom / déplacement ---------- */
      function vw() { return vp.clientWidth; }
      function vh() { return vp.clientHeight; }
      function clampT() {
        var L = st.L; if (!L) return;
        var w = L.W * st.s, hh = L.H * st.s, mx = vw() * 0.6, my = vh() * 0.6;
        st.tx = M.clamp(st.tx, Math.min(vw() - w - mx + vw() * 0.2, (vw() - w) / 2), Math.max(mx - vw() * 0.2, (vw() - w) / 2));
        st.ty = M.clamp(st.ty, Math.min(vh() - hh - my + vh() * 0.2, (vh() - hh) / 2), Math.max(my - vh() * 0.2, (vh() - hh) / 2));
      }
      function apply() {
        clampT();
        world.style.transform = 'translate(' + st.tx.toFixed(1) + 'px,' + st.ty.toFixed(1) + 'px) scale(' + st.s.toFixed(4) + ')';
        var gs = 24 * st.s;
        vp.style.backgroundSize = gs + 'px ' + gs + 'px';
        vp.style.backgroundPosition = st.tx.toFixed(1) + 'px ' + st.ty.toFixed(1) + 'px';
        var activeG = null, so = m.by[st.sel] || m.by[st.entry]; if (so) activeG = so.gen - m.minGen;
        M.$$('.ln-gen', gens).forEach(function (row) {
          var gi = +row.getAttribute('data-g');
          row.style.transform = 'translateY(' + (st.ty + (Y(gi) + NW / 2) * st.s).toFixed(1) + 'px)';
          row.classList.toggle('is-on', gi === activeG);
        });
        vp.classList.toggle('lod-1', st.s < 0.62);
        vp.classList.toggle('lod-3', st.s > 1.45);
        var r = M.$('.ln-mini__vp', mini);
        if (r) { r.setAttribute('x', (-st.tx / st.s).toFixed(0)); r.setAttribute('y', (-st.ty / st.s).toFixed(0)); r.setAttribute('width', (vw() / st.s).toFixed(0)); r.setAttribute('height', (vh() / st.s).toFixed(0)); }
      }
      function animate(fn) {
        if (M.reducedMotion()) { fn(); apply(); return; }
        el.classList.add('ln-anim'); fn(); apply();
        clearTimeout(st.animT); st.animT = setTimeout(function () { el.classList.remove('ln-anim'); }, 340);
      }
      function zoomAt(px, py, ns, anim) {
        ns = M.clamp(ns, 0.3, 2.6);
        var go = function () { st.tx = px - (px - st.tx) * (ns / st.s); st.ty = py - (py - st.ty) * (ns / st.s); st.s = ns; };
        if (anim) animate(go); else { go(); apply(); }
      }
      function fitTo(ids, anim, bottomInset) {
        var L = st.L, x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
        (ids || m.nodes.map(function (o) { return o.id; })).forEach(function (id) {
          var p = L.pos[id]; if (!p) return;
          x0 = Math.min(x0, X(p.x)); y0 = Math.min(y0, Y(p.g)); x1 = Math.max(x1, X(p.x) + NW); y1 = Math.max(y1, Y(p.g) + NW + CAP);
        });
        if (!ids) L.clusters.forEach(function (c) { x1 = Math.max(x1, X(c.x) + NW); y1 = Math.max(y1, Y(c.g) + NW); });
        if (x0 > x1) return;
        var bi = bottomInset || 0, padX = 28, padY = 36;
        var ns = M.clamp(Math.min((vw() - padX * 2) / (x1 - x0), (vh() - bi - padY * 2) / (y1 - y0), 1.25), 0.3, 2.6);
        var go = function () { st.s = ns; st.tx = (vw() - (x1 - x0) * ns) / 2 - x0 * ns; st.ty = (vh() - bi - (y1 - y0) * ns) / 2 - y0 * ns + 6; };
        if (anim) animate(go); else { go(); apply(); }
      }
      /** Cadrage de départ : la tenue ouverte (« ICI »), son parent et ses enfants, à une échelle lisible (vignettes ≈ 70 px). */
      function frameEntry(anim) {
        var L = st.L, id = (st.entry && L.pos[st.entry]) ? st.entry : (m.root && m.root.id);
        var o = m.by[id]; if (!o || !L.pos[id]) { fitTo(null, anim); return; }
        var ids = [id]; if (o.parent && L.pos[o.parent]) ids.push(o.parent);
        L.edges.forEach(function (e) { if (e.from === id) ids.push(e.to); });
        var x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
        ids.forEach(function (k) { var p = L.pos[k]; x0 = Math.min(x0, X(p.x)); y0 = Math.min(y0, Y(p.g) - 26); x1 = Math.max(x1, X(p.x) + NW); y1 = Math.max(y1, Y(p.g) + NW + CAP + 18); });
        L.clusters.forEach(function (c) { if (c.parent === id) { x1 = Math.max(x1, X(c.x) + NW); x0 = Math.min(x0, X(c.x)); } });
        var fit = Math.min((vw() - 56) / (x1 - x0), (vh() - 40) / (y1 - y0));
        var ns = M.clamp(fit, 0.92, 1.1), p0 = L.pos[id];
        var go = function () {
          st.s = ns;
          st.tx = (x1 - x0) * ns <= vw() - 40 ? (vw() - (x1 - x0) * ns) / 2 - x0 * ns : vw() / 2 - (X(p0.x) + NW / 2) * ns;
          st.ty = (y1 - y0) * ns <= vh() - 24 ? (vh() - (y1 - y0) * ns) / 2 - y0 * ns : vh() * 0.42 - (Y(p0.g) + NW / 2) * ns;
        };
        if (anim) animate(go); else { go(); apply(); }
      }
      function centerOn(id, ns, topH) {
        var p = st.L.pos[id]; if (!p) return;
        ns = ns || st.s;
        var area = topH || vh();
        animate(function () { st.s = ns; st.tx = vw() / 2 - (X(p.x) + NW / 2) * ns; st.ty = area / 2 - (Y(p.g) + NW / 2) * ns; });
      }

      /* ---------- focus de branche ---------- */
      function branchSet(id) {
        var set = {}; path(m.by[id]).forEach(function (o) { set[o.id] = true; });
        (function down(x) { m.kids[x].forEach(function (k) { set[k.id] = true; down(k.id); }); })(id);
        return set;
      }
      function applyFocus() {
        var set = st.focus ? branchSet(st.focus) : null;
        el.classList.toggle('is-focus', !!set);
        M.$$('.ln-node', world).forEach(function (n) { n.classList.toggle('is-dim', !!set && !set[n.getAttribute('data-node')]); });
        M.$$('.ln-e', world).forEach(function (p) { var t = p.getAttribute('data-to'); p.classList.toggle('is-dim', !!set && !(t && set[t] && set[p.getAttribute('data-from')])); });
        M.$$('.ln-echip', world).forEach(function (c) { c.classList.toggle('is-dim', !!set && !set[c.getAttribute('data-to')]); });
        M.$$('.ln-mk,.ln-cl', world).forEach(function (c) { var id = c.getAttribute('data-hidden') || c.getAttribute('data-cluster'); c.classList.toggle('is-dim', !!set && !set[id]); });
        if (set) {
          var line = path(m.by[st.focus]);
          crumb.hidden = false;
          crumb.innerHTML = '<span class="label label--sm label--cobalt">Focus</span><div class="ln-crumb__path">' + line.map(function (o, i) {
            return (i ? '<i aria-hidden="true">›</i>' : '') + '<button type="button" data-crumb="' + h(o.id) + '"' + (o.id === st.focus ? ' aria-current="true"' : '') + '>G' + o.gen + '</button>';
          }).join('') + '</div><button type="button" class="ln-crumb__x" data-act="unfocus" aria-label="Quitter le focus">' + M.icon('close', { size: 18 }) + '</button>';
        } else { crumb.hidden = true; crumb.innerHTML = ''; }
      }
      function setFocus(id) {
        st.focus = id; applyFocus();
        if (id) { closePanel(); fitTo(Object.keys(branchSet(id)), true); M.haptic(10); M.toast('Focus sur la branche de @' + m.by[id].author); }
        else fitTo(null, true);
      }

      /* ---------- sélection d'un nœud → panneau ---------- */
      function openPanel(id) {
        var o = m.by[id]; if (!o) return;
        st.sel = id;
        M.$$('.ln-node', world).forEach(function (n) { n.classList.toggle('is-sel', n.getAttribute('data-node') === id); });
        var inf = D.inheritance(o), kids = m.kids[id].length, desc = m.desc(o), u = D.user(o.author);
        var ids = D.ids(o);
        panel.innerHTML =
          '<div class="ln-panel__head"><span class="label label--sm label--cobalt">Spécimen ' + h(o.code) + '·G' + o.gen + (isMine(o) ? ' · TA TENUE' : '') + '</span>' +
          '<button class="ibtn" type="button" data-act="close-panel" aria-label="Fermer la fiche">' + M.icon('close', { size: 20 }) + '</button></div>' +
          '<div class="ln-panel__row">' +
            '<div class="ln-panel__img">' + M.renderOutfit(o, { mode: 'card', regs: false }) + '</div>' +
            '<div class="ln-panel__info">' +
              '<p class="ln-panel__who">' + M.avatar(u || o.author, 'sm') + '<b>@' + h(o.author) + '</b></p>' +
              '<p class="t-sm t-2">' + h(o.city) + ' · ' + h(o.country) + ' — ' + M.fmt.date(o.date) + '</p>' +
              (inf ? '<p class="ln-panel__inh">' + M.inhTag(1, inf.originGen) + '<span>' + h(shortName(inf.piece)) + ' de G' + inf.fromGen + '</span></p>' : '<p class="label label--tx ln-panel__inh">RACINE · G0 · ORIGINE DE LA LIGNÉE</p>') +
              (o.caption ? '<p class="ln-panel__cap t-ed">« ' + h(o.caption) + ' »</p>' : '') +
              '<p class="label label--sm">' + M.fmt.int(desc) + ' descendant' + (desc > 1 ? 's' : '') + ' · ' + kids + ' enfant' + (kids > 1 ? 's' : '') + ' visible' + (kids > 1 ? 's' : '') + '</p>' +
            '</div></div>' +
          '<div class="ln-panel__pcs" aria-label="Pièces de la tenue">' + ids.map(function (pid, i) {
            var isI = o.inherited === pid;
            return '<button type="button" class="ln-panel__pc' + (isI ? ' is-inh' : '') + '" data-go="passport" data-params="' + P({ id: pid }) + '" aria-label="' + h(D.piece(pid).name) + (isI ? ', pièce héritée' : '') + ' : ouvrir le passeport">' +
              pieceTile(pid, { inh: isI, decorative: true }) + '<span>' + (isI ? '① HÉRITÉE' : String(i + 1).padStart(2, '0') + ' · ' + h(shortName(pid))) + '</span></button>';
          }).join('') + '</div>' +
          '<div class="ln-panel__acts">' +
            '<button type="button" class="btn btn--primary btn--block" data-go="mutate" data-params="' + P({ id: o.id }) + '">' + M.icon('mutate') + 'Muter ce maillon · G' + (o.gen + 1) + '</button>' +
            '<div class="ln-panel__sub">' +
              '<button type="button" class="btn btn--secondary btn--sm" data-act="focus">' + M.icon('tree', { size: 16 }) + 'Focus</button>' +
              '<button type="button" class="btn btn--secondary btn--sm" data-act="compare-sel"' + (o.parent ? '' : ' disabled') + '>' + M.icon('swap', { size: 16 }) + 'Comparer</button>' +
              '<button type="button" class="btn btn--secondary btn--sm" data-go="user" data-params="' + P({ handle: o.author }) + '">' + M.icon('profile', { size: 16 }) + 'Styliste</button>' +
            '</div></div>';
        panel.hidden = false;
        requestAnimationFrame(function () { panel.classList.add('is-open'); });
        apply();
        if (st.view === 'tree') {
          var ph = panel.offsetHeight || 330;
          centerOn(id, Math.max(st.s, 0.95), vh() - ph);
        }
      }
      function closePanel() {
        if (panel.hidden) return;
        st.sel = null; panel.classList.remove('is-open');
        M.$$('.ln-node.is-sel', world).forEach(function (n) { n.classList.remove('is-sel'); });
        var t = setTimeout(function () { if (!st.sel) panel.hidden = true; }, M.reducedMotion() ? 0 : 220); st.timers.push(t);
        apply();
      }

      /* ---------- vue Liste ---------- */
      function renderList() {
        var byGen = {};
        m.nodes.forEach(function (o) { (byGen[o.gen] = byGen[o.gen] || []).push(o); });
        var html = '<div class="ln-list__in">';
        Object.keys(byGen).sort(function (a, b) { return a - b; }).forEach(function (g) {
          var arr = byGen[g].slice().sort(function (a, b) { return m.desc(b) - m.desc(a); });
          html += '<h2 class="ln-list__h"><span class="t-d3">G' + g + '</span><span class="label">Génération ' + g + ' · ' + arr.length + ' tenue' + (arr.length > 1 ? 's' : '') + '</span></h2><ul>';
          arr.forEach(function (o) {
            var inf = D.inheritance(o), wears = st.track && D.ids(o).indexOf(st.track) >= 0;
            html += '<li><button type="button" class="ln-list__row' + (wears ? ' is-track' : '') + '" data-node="' + h(o.id) + '">' +
              '<span class="ln-list__th">' + M.renderOutfit(o, { mode: 'thumb', regs: false, highlightInherited: false }) + '</span>' +
              '<span class="grow"><b>@' + h(o.author) + (isMine(o) ? ' · toi' : '') + '</b><i>' + h(o.city) + ' · ' + M.fmt.date(o.date) + '</i>' +
              (inf ? '<span class="ln-list__inh">① HÉRITÉE · ' + h(shortName(inf.piece)) + ' <em>de G' + inf.fromGen + '</em></span>' : '<span class="ln-list__inh ln-list__inh--root">RACINE</span>') + '</span>' +
              '<span class="ln-list__d"><b>' + M.fmt(m.desc(o)) + '</b>desc.</span></button></li>';
          });
          html += '</ul>';
        });
        list.innerHTML = html + '</div>';
      }
      function setView(v) {
        st.view = v; el.querySelector('.ln').setAttribute('data-view', v);
        M.$$('.ln-seg [data-view]', el).forEach(function (b) { b.setAttribute('aria-selected', b.getAttribute('data-view') === v ? 'true' : 'false'); });
        list.hidden = v !== 'list';
        if (v === 'list') renderList();
        else { apply(); }
      }

      /* ---------- REPLAY G0 → Gn ---------- */
      function replayTarget() {
        if (st.sel && m.by[st.sel]) return m.by[st.sel];
        if (st.focus && m.by[st.focus]) return m.by[st.focus];
        var ch = st.track ? chainFor(m.nodes, st.track) : [];
        if (ch.length > 1) return ch[ch.length - 1];
        return m.by[st.entry] || m.root;
      }
      function openReplay() {
        var t = replayTarget(), line = path(t);
        var surv = st.track && D.ids(t).indexOf(st.track) >= 0 ? st.track : (t.inherited || null);
        var oi = line.length - 1; if (surv) while (oi > 0 && D.ids(line[oi - 1]).indexOf(surv) >= 0) oi--;
        if (surv && D.ids(line[oi]).indexOf(surv) < 0) surv = null;
        var finalLay = M.layoutOutfit(D.ids(t)), SL = surv ? finalLay.filter(function (it) { return it.p === surv; })[0] : null;
        var ov = M.$('.ln-rp', el);
        var segs = line.map(function (o, i) { return '<b data-i="' + i + '"></b>'; }).join('');
        ov.innerHTML =
          '<div class="ln-rp__top"><button class="ibtn" type="button" data-rp="close" aria-label="Fermer le replay">' + M.icon('close') + '</button>' +
            '<p class="label label--tx grow">Rejouer · ' + h(m.code) + ' · G' + line[0].gen + ' → G' + t.gen + '</p>' +
            '<button class="ln-rp__spd" type="button" data-rp="speed" aria-label="Vitesse">×1</button></div>' +
          '<div class="progress progress--seg ln-rp__seg" aria-hidden="true">' + segs + '</div>' +
          '<div class="ln-rp__hud"><div class="ln-rp__g"><span class="ln-rp__gn">G0</span></div>' +
            '<div class="ln-rp__who"><b class="ln-rp__au">@—</b><i class="ln-rp__ci">—</i></div></div>' +
          '<div class="ln-rp__stagewrap"><div class="fit fit--card ln-rp__fit"><div class="fit__stage"></div><div class="fit__hot"></div><div class="fit__vig"></div><div class="fit__grain"></div>' + M.regs('photo') + '<div class="ln-rp__flash"></div></div></div>' +
          '<p class="ln-rp__surv" aria-live="polite"></p>' +
          '<div class="ln-rp__ctr">' +
            '<div><span class="label label--sm">Génération</span><b class="ln-rp__c1">0</b></div>' +
            '<div><span class="label label--sm">Jours</span><b class="ln-rp__c2">0</b></div>' +
            '<div><span class="label label--sm">Stylistes</span><b class="ln-rp__c3">1</b></div>' +
            '<div><span class="label label--sm">Villes</span><b class="ln-rp__c4">1</b></div></div>' +
          '<div class="ln-rp__ctl">' +
            '<button class="ibtn" type="button" data-rp="prev" aria-label="Génération précédente">' + playIcon('prev') + '</button>' +
            '<button class="ln-rp__play" type="button" data-rp="play" aria-label="Lecture">' + playIcon('play') + '</button>' +
            '<button class="ibtn" type="button" data-rp="next" aria-label="Génération suivante">' + playIcon('next') + '</button></div>' +
          '<div class="ln-rp__end" hidden></div>';
        ov.hidden = false;
        requestAnimationFrame(function () { ov.classList.add('is-open'); });
        var stage = M.$('.fit__stage', ov), k = -1, playing = !M.reducedMotion(), speed = 1, tm = null;
        function layoutFor(o, i) {
          var ids = D.ids(o), lay = (o.items[0] && typeof o.items[0] === 'object') ? o.items : M.layoutOutfit(ids);
          return lay.map(function (it) { return (SL && i >= oi && it.p === surv) ? { p: it.p, x: SL.x, y: SL.y, w: SL.w, r: SL.r, z: 9 } : it; });
        }
        function fig(it, isS, i) {
          return '<figure class="pc' + (isS ? ' is-inh ln-surv' : '') + '" data-piece="' + h(it.p) + '" style="left:' + it.x + '%;top:' + it.y + '%;width:' + it.w + '%;--r:' + (it.r || 0) + 'deg;--z:' + (it.z || 1) + '">' +
            M.pieceImg(it.p, { eager: true }) + (isS ? '<span class="inh-tag ln-surv__tag"></span>' : '') + '</figure>';
        }
        function show(i, instant) {
          i = M.clamp(i, 0, line.length - 1); k = i;
          var o = line[i], lay = layoutFor(o, i), inS = surv && i >= oi;
          var keepEl = inS ? stage.querySelector('.ln-surv') : null;
          M.$$('.pc', stage).forEach(function (f) {
            if (f === keepEl) return;
            if (instant || M.reducedMotion()) f.remove();
            else { f.classList.add('ln-out'); setTimeout(function () { f.remove(); }, 240); }
          });
          lay.forEach(function (it, j) {
            if (keepEl && it.p === surv) return;
            var f = M.el(fig(it, inS && it.p === surv, i));
            if (!instant && !M.reducedMotion()) { f.classList.add('ln-in'); f.style.animationDelay = (90 + j * 60) + 'ms'; }
            stage.appendChild(f);
          });
          var tag = stage.querySelector('.ln-surv__tag');
          if (tag) tag.innerHTML = '<b aria-hidden="true">1</b>' + (i === oi ? 'ORIGINE · G' + line[oi].gen : 'HÉRITÉE · G' + line[oi].gen);
          var gn = M.$('.ln-rp__gn', ov); gn.textContent = 'G' + o.gen; gn.classList.remove('is-tick'); void gn.offsetWidth; gn.classList.add('is-tick');
          M.$('.ln-rp__au', ov).textContent = '@' + o.author;
          M.$('.ln-rp__ci', ov).textContent = o.city + ' · ' + o.country + ' — ' + M.fmt.date(o.date);
          var upto = line.slice(0, i + 1);
          M.$('.ln-rp__c1', ov).textContent = 'G' + o.gen;
          M.$('.ln-rp__c2', ov).textContent = String(days(line[0].date, o.date));
          M.$('.ln-rp__c3', ov).textContent = String(uniq(upto.map(function (x) { return x.author; })).length);
          M.$('.ln-rp__c4', ov).textContent = String(uniq(upto.map(function (x) { return x.city; })).length);
          M.$('.ln-rp__surv', ov).innerHTML = inS
            ? '<span class="inh-tag inh-tag--solid"><b aria-hidden="true">1</b>' + (i === oi ? 'APPARITION' : 'SURVIT · ' + (i - oi + 1) + ' GÉN.') + '</span> <span>' + h(D.piece(surv).name) + ' reste en place, le reste mute.</span>'
            : '<span class="label">' + (surv ? 'La pièce survivante n’est pas encore là.' : 'Aucune pièce suivie.') + '</span>';
          M.$$('.ln-rp__seg b', ov).forEach(function (b, bi) { b.classList.toggle('is-on', bi <= i); });
          if (!instant && !M.reducedMotion()) { var fl = M.$('.ln-rp__flash', ov); fl.classList.remove('go'); void fl.offsetWidth; fl.classList.add('go'); }
          M.$('.ln-rp__end', ov).hidden = true;
        }
        function step() { return Math.max(520, Math.min(1200, 8000 / line.length)) / speed; }
        function sched() {
          clearTimeout(tm);
          if (!playing) return;
          tm = setTimeout(function () {
            if (k >= line.length - 1) { playing = false; setPlay(); showEnd(); return; }
            show(k + 1); sched();
          }, k < 0 ? 300 : step());
          st.timers.push(tm);
        }
        function setPlay() { var b = M.$('[data-rp="play"]', ov); b.innerHTML = playIcon(playing ? 'pause' : 'play'); b.setAttribute('aria-label', playing ? 'Pause' : 'Lecture'); }
        function showEnd() {
          var e = M.$('.ln-rp__end', ov);
          var gensN = surv ? line.length - oi : 0;
          e.innerHTML = '<p class="label label--acc">Fin du replay</p><p class="ln-rp__endt">' + (surv ? h(shortName(surv)) + ' · ' + gensN + ' gén.' : line.length + ' générations') + '</p>' +
            '<div class="ln-rp__endb"><button type="button" class="btn btn--primary" data-rp="poster">' + M.icon('share') + 'Partager</button><button type="button" class="btn btn--secondary" data-rp="again">Rejouer</button></div>';
          e.hidden = false;
        }
        function close() {
          clearTimeout(tm); ov.classList.remove('is-open');
          var t2 = setTimeout(function () { ov.hidden = true; ov.innerHTML = ''; }, M.reducedMotion() ? 0 : 220); st.timers.push(t2);
          st.replay = null;
          var b = M.$('[data-act="replay"]', el); if (b) b.focus();
        }
        st.replay = { close: close };
        ov.onclick = function (e) {
          var b = e.target.closest('[data-rp]'); if (!b) return;
          var a = b.getAttribute('data-rp'); M.haptic(8);
          if (a === 'close') close();
          else if (a === 'play') { if (!playing && k >= line.length - 1) { show(0, true); } playing = !playing; setPlay(); sched(); }
          else if (a === 'prev') { playing = false; setPlay(); clearTimeout(tm); show(k - 1); }
          else if (a === 'next') { playing = false; setPlay(); clearTimeout(tm); if (k >= line.length - 1) showEnd(); else show(k + 1); }
          else if (a === 'speed') { speed = speed === 1 ? 2 : 1; b.textContent = '×' + speed; sched(); }
          else if (a === 'again') { show(0, true); playing = true; setPlay(); sched(); }
          else if (a === 'poster') { openPoster({ code: m.code, piece: surv || st.track, chain: surv ? line.slice(oi) : chainFor(m.nodes, st.track) }); }
        };
        ov.onkeydown = function (e) {
          if (e.key === 'Escape') { e.preventDefault(); close(); }
          else if (e.key === 'ArrowRight') { M.$('[data-rp="next"]', ov).click(); }
          else if (e.key === 'ArrowLeft') { M.$('[data-rp="prev"]', ov).click(); }
          else if (e.key === ' ') { e.preventDefault(); M.$('[data-rp="play"]', ov).click(); }
        };
        show(0, true); setPlay();
        if (playing) sched();
        setTimeout(function () { var f = M.$('[data-rp="play"]', ov); if (f) f.focus(); }, 30);
      }

      /* ---------- événements ---------- */
      function selectedOrDefault() { return m.by[st.sel] || m.by[st.focus] || replayTarget(); }
      function onClick(e) {
        if (st.suppress) { st.suppress = false; if (e.target.closest('.ln-vp')) { e.preventDefault(); e.stopPropagation(); return; } }
        var t;
        if ((t = e.target.closest('[data-node]'))) { M.haptic(10); openPanel(t.getAttribute('data-node')); return; }
        if ((t = e.target.closest('[data-cluster]'))) { st.expanded[t.getAttribute('data-cluster')] = true; M.haptic(10); renderTree('none'); M.toast('Branches dépliées'); return; }
        if ((t = e.target.closest('[data-hidden]'))) {
          var hn = +t.getAttribute('data-n'), ho = m.by[t.getAttribute('data-hidden')];
          M.toast(hn + ' autre' + (hn > 1 ? 's' : '') + ' descendant' + (hn > 1 ? 's' : '') + ' de @' + ho.author + ' · pas affiché' + (hn > 1 ? 's' : '') + ' dans cette démo');
          return;
        }
        if ((t = e.target.closest('[data-track]'))) {
          st.track = t.getAttribute('data-track'); M.haptic(10);
          M.$$('[data-track]', el).forEach(function (b) { b.setAttribute('aria-pressed', b === t ? 'true' : 'false'); });
          renderTree('track'); if (st.view === 'list') renderList(); if (st.sel) openPanel(st.sel);
          return;
        }
        if ((t = e.target.closest('[data-crumb]'))) { setFocus(t.getAttribute('data-crumb')); return; }
        if ((t = e.target.closest('.ln-seg [data-view]'))) { setView(t.getAttribute('data-view')); return; }
        if ((t = e.target.closest('[data-zoom]'))) {
          var z = t.getAttribute('data-zoom'); M.haptic(8);
          if (z === 'map') { var on = mini.hidden; mini.hidden = !on; t.setAttribute('aria-pressed', on ? 'true' : 'false'); t.setAttribute('aria-label', on ? 'Masquer la mini-carte' : 'Afficher la mini-carte'); if (on) apply(); return; }
          if (z === 'fit') { st.focus ? fitTo(Object.keys(branchSet(st.focus)), true) : fitTo(null, true); }
          else zoomAt(vw() / 2, vh() / 2, st.s * (z === 'in' ? 1.35 : 1 / 1.35), true);
          return;
        }
        if ((t = e.target.closest('.ln-mini'))) {
          var rr = mini.getBoundingClientRect(), L = st.L;
          var sc = Math.min(rr.width / L.W, rr.height / L.H), ox = (rr.width - L.W * sc) / 2, oy = (rr.height - L.H * sc) / 2;
          var wx = (e.clientX - rr.left - ox) / sc, wy = (e.clientY - rr.top - oy) / sc;
          if (!e.clientX && !e.clientY) { fitTo(null, true); return; }
          animate(function () { st.tx = vw() / 2 - wx * st.s; st.ty = vh() / 2 - wy * st.s; });
          return;
        }
        if ((t = e.target.closest('[data-act]'))) {
          var a = t.getAttribute('data-act');
          if (a === 'close-panel') closePanel();
          else if (a === 'focus') { if (st.view === 'list') setView('tree'); setFocus(st.sel); }
          else if (a === 'unfocus') setFocus(null);
          else if (a === 'compare-sel') { var so = m.by[st.sel]; if (so && so.parent) openCompare(so); }
          else if (a === 'compare') { var c = selectedOrDefault(); if (!c.parent) { var kid = m.kids[c.id][0]; if (kid) c = kid; } if (c.parent) openCompare(c); else M.toast('Une seule génération : rien à comparer.'); }
          else if (a === 'stats') M.sheet({ title: 'Transmission', label: 'Statistiques de transmission', body: transHTML(m), onOpen: function (sh) { sh.classList.add('ln-sheet-tall'); } });
          else if (a === 'poster') { var pc = st.track || (durable(m) || {}).piece; openPoster({ code: m.code, piece: pc, chain: chainFor(m.nodes, pc) }); }
          else if (a === 'replay') openReplay();
        }
      }
      el.addEventListener('click', onClick, true);

      // déplacement / pincement (Pointer Events) — deltas divisés par M.scale (téléphone mis à l'échelle)
      var ptrs = {}, drag = null, pinch = null;
      function local(e) { var r = vp.getBoundingClientRect(); return { x: (e.clientX - r.left) / M.scale, y: (e.clientY - r.top) / M.scale }; }
      function two() { var ids = Object.keys(ptrs); return [ptrs[ids[0]], ptrs[ids[1]]]; }
      vp.addEventListener('pointerdown', function (e) {
        if (e.pointerType === 'mouse' && e.button !== 0) return;
        ptrs[e.pointerId] = local(e);
        var n = Object.keys(ptrs).length;
        if (n === 1) drag = { id: e.pointerId, p: ptrs[e.pointerId], tx: st.tx, ty: st.ty, moved: false };
        else if (n === 2) {
          var ab = two(); pinch = { d: Math.hypot(ab[0].x - ab[1].x, ab[0].y - ab[1].y) || 1, s: st.s, mx: (ab[0].x + ab[1].x) / 2, my: (ab[0].y + ab[1].y) / 2, tx: st.tx, ty: st.ty };
          if (drag) drag.moved = true;
          try { vp.setPointerCapture(e.pointerId); } catch (er) { }
        }
      });
      vp.addEventListener('pointermove', function (e) {
        if (!ptrs[e.pointerId]) return;
        ptrs[e.pointerId] = local(e);
        if (pinch && Object.keys(ptrs).length >= 2) {
          var ab = two(), d = Math.hypot(ab[0].x - ab[1].x, ab[0].y - ab[1].y) || 1;
          var ns = M.clamp(pinch.s * d / pinch.d, 0.3, 2.6), mx = (ab[0].x + ab[1].x) / 2, my = (ab[0].y + ab[1].y) / 2;
          st.s = ns; st.tx = mx - (pinch.mx - pinch.tx) / pinch.s * ns; st.ty = my - (pinch.my - pinch.ty) / pinch.s * ns;
          apply(); return;
        }
        if (drag && drag.id === e.pointerId) {
          var dx = ptrs[e.pointerId].x - drag.p.x, dy = ptrs[e.pointerId].y - drag.p.y;
          if (!drag.moved && Math.abs(dx) + Math.abs(dy) > 6) { drag.moved = true; try { vp.setPointerCapture(e.pointerId); } catch (er) { } vp.classList.add('is-drag'); }
          if (drag.moved) { st.tx = drag.tx + dx; st.ty = drag.ty + dy; apply(); }
        }
      });
      function up(e) {
        if (!ptrs[e.pointerId]) return;
        delete ptrs[e.pointerId];
        var rest = Object.keys(ptrs);
        if (rest.length < 2) pinch = null;
        if (rest.length === 1) { drag = { id: +rest[0], p: ptrs[rest[0]], tx: st.tx, ty: st.ty, moved: true }; return; }
        if (!rest.length) { if (drag && drag.moved) st.suppress = true; drag = null; vp.classList.remove('is-drag'); setTimeout(function () { st.suppress = false; }, 60); }
      }
      vp.addEventListener('pointerup', up); vp.addEventListener('pointercancel', up);
      vp.addEventListener('wheel', function (e) {
        e.preventDefault();
        var p = local(e), f = Math.exp(-(e.deltaMode === 1 ? e.deltaY * 16 : e.deltaY) * 0.0016);
        zoomAt(p.x, p.y, st.s * f, false);
      }, { passive: false });
      vp.addEventListener('dblclick', function (e) { if (e.target.closest('[data-node],[data-cluster],[data-hidden]')) return; var p = local(e); zoomAt(p.x, p.y, st.s * 2, true); });
      vp.addEventListener('keydown', function (e) {
        var k = e.key, done = true;
        if (k === 'ArrowLeft') animate(function () { st.tx += 60; });
        else if (k === 'ArrowRight') animate(function () { st.tx -= 60; });
        else if (k === 'ArrowUp') animate(function () { st.ty += 60; });
        else if (k === 'ArrowDown') animate(function () { st.ty -= 60; });
        else if (k === '+' || k === '=') zoomAt(vw() / 2, vh() / 2, st.s * 1.35, true);
        else if (k === '-' || k === '_') zoomAt(vw() / 2, vh() / 2, st.s / 1.35, true);
        else if (k === '0') fitTo(null, true);
        else done = false;
        if (done) e.preventDefault();
      });
      function onKey(e) {
        if (e.key !== 'Escape' || M.sheet.isOpen() || st.replay) return;
        if (st.sel) { closePanel(); e.preventDefault(); } else if (st.focus) { setFocus(null); e.preventDefault(); }
      }
      document.addEventListener('keydown', onKey);
      st.offs.push(function () { document.removeEventListener('keydown', onKey); });
      var onResize = function () { apply(); };
      window.addEventListener('resize', onResize);
      st.offs.push(function () { window.removeEventListener('resize', onResize); });

      /* ---------- premier rendu ---------- */
      renderTrack();
      renderTree(M.reducedMotion() ? 'none' : 'all');
      frameEntry(false);
      var t0 = setTimeout(function () { world.classList.remove('is-drawing'); }, 1800); st.timers.push(t0);
      if (params && params.view === 'list') setView('list');
      if (params && params.replay) { var tr = setTimeout(function () { if (S === st) openReplay(); }, M.reducedMotion() ? 0 : 420); st.timers.push(tr); }
      // API de test (prototype)
      el.__ln = { st: st, openPanel: openPanel, setFocus: setFocus, fitTo: fitTo, zoomAt: zoomAt, frameEntry: frameEntry };
    },

    unmount: function (el) {
      if (!S) return;
      S.timers.forEach(clearTimeout); clearTimeout(S.animT);
      if (S.replay) S.replay.close();
      S.offs.forEach(function (f) { f(); });
      S = null;
    }
  });

  /* ================================================================== ÉCRAN #passport */
  // Projection schématique : longitudes compressées (océans, Asie) pour lire l'Europe. Échelle non conforme, assumée.
  var LONX = [[-80, 0], [-60, 40], [-12, 80], [20, 330], [125, 350], [145, 400]];
  var MW = 400, MH = 230;
  function lx(lon) {
    if (lon <= LONX[0][0]) return LONX[0][1];
    for (var i = 0; i < LONX.length - 1; i++) {
      var a = LONX[i], b = LONX[i + 1];
      if (lon <= b[0]) return a[1] + (lon - a[0]) / (b[0] - a[0]) * (b[1] - a[1]);
    }
    return MW;
  }
  function ly(lat) { return (58 - lat) / 26 * MH; }
  var LBL = { LON: [-6, -7, 'end'], NTE: [-7, 3, 'end'], BOD: [-7, 4, 'end'], LIS: [7, 4, 'start'], PAR: [7, 2, 'start'], BER: [7, -4, 'start'],
    TYO: [-7, -7, 'end'], KYO: [-7, 11, 'end'], LYS: [7, 4, 'start'], MRS: [7, 8, 'start'], GVA: [7, -2, 'start'], MIL: [7, 4, 'start'],
    MAD: [-7, 4, 'end'], BRU: [7, -5, 'start'], YUL: [7, 4, 'start'] };

  function mapSVG(stops) {
    var s = '<svg class="ln-map" viewBox="0 0 ' + MW + ' ' + MH + '" role="img" aria-label="Carte de migration : ' + h(stops.map(function (x) { return x.city; }).join(' puis ')) + '">' +
      '<defs><pattern id="lnDots" width="8" height="8" patternUnits="userSpaceOnUse"><rect x="3.5" y="3.5" width="1" height="1" fill="#3A3A37"/></pattern>' +
      '<pattern id="lnHatch" width="6" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><path d="M0 0V6" stroke="#2C2C2A" stroke-width="2"/></pattern></defs>' +
      '<rect width="' + MW + '" height="' + MH + '" fill="url(#lnDots)"/>';
    [35, 40, 45, 50, 55].forEach(function (lat) {
      var y = ly(lat).toFixed(1);
      s += '<path d="M0 ' + y + 'H' + MW + '" class="ln-map__grat"/>';
    });
    [-10, 0, 10, 20, 130, 140, -70].forEach(function (lon) { var x = lx(lon).toFixed(1); s += '<path d="M' + x + ' 0V' + MH + '" class="ln-map__grat"/>'; });
    // ruptures d'échelle
    [[lx(-60), lx(-12), 'ATLANTIQUE'], [lx(20), lx(125), 'ASIE']].forEach(function (b) {
      s += '<rect x="' + b[0].toFixed(1) + '" y="0" width="' + (b[1] - b[0]).toFixed(1) + '" height="' + MH + '" fill="url(#lnHatch)" class="ln-map__brk"/>' +
        '<path d="M' + b[0].toFixed(1) + ' 0V' + MH + 'M' + b[1].toFixed(1) + ' 0V' + MH + '" class="ln-map__brkl"/>';
    });
    // villes connues (fantômes)
    Object.keys(CITY).forEach(function (c) { var k = CITY[c]; s += '<rect x="' + (lx(k[1]) - 1.5).toFixed(1) + '" y="' + (ly(k[0]) - 1.5).toFixed(1) + '" width="3" height="3" class="ln-map__ghost"/>'; });
    // trajectoires
    for (var i = 1; i < stops.length; i++) {
      var a = stops[i - 1], b = stops[i];
      var x1 = lx(CITY[a.city][1]), y1 = ly(CITY[a.city][0]), x2 = lx(CITY[b.city][1]), y2 = ly(CITY[b.city][0]);
      // courbure perpendiculaire au segment, proportionnelle à la distance : les longs vols bombent vers le nord,
      // les sauts courts alternent de côté pour ne pas s'emmêler en Europe.
      var dist = Math.hypot(x2 - x1, y2 - y1) || 1, nx = -(y2 - y1) / dist, ny = (x2 - x1) / dist;
      var bulge = dist > 160 ? dist * [0.3, 0.16, 0.42][i % 3] : Math.max(7, dist * 0.24);
      var sgn = dist > 160 ? (ny < 0 ? 1 : -1) : (i % 2 ? 1 : -1);
      var cx = (x1 + x2) / 2 + nx * bulge * sgn, cy = (y1 + y2) / 2 + ny * bulge * sgn;
      cy = Math.max(6, cy);
      var d = 'M' + x1.toFixed(1) + ' ' + y1.toFixed(1) + 'Q' + cx.toFixed(1) + ' ' + cy.toFixed(1) + ' ' + x2.toFixed(1) + ' ' + y2.toFixed(1);
      s += '<path class="ln-map__arc' + (b.inh ? ' is-inh' : '') + '" data-i="' + i + '" d="' + d + '" pathLength="100"/>';
    }
    stops.forEach(function (p, i) {
      var k = CITY[p.city], x = lx(k[1]), y = ly(k[0]), lb = LBL[k[2]] || [7, 4, 'start'];
      s += '<g class="ln-map__city' + (i === 0 ? ' is-origin' : '') + '" data-i="' + i + '" transform="translate(' + x.toFixed(1) + ' ' + y.toFixed(1) + ')">' +
        '<path d="M-6 0H-2M2 0H6M0 -6V-2M0 2V6" class="ln-map__x"/><rect x="-2.5" y="-2.5" width="5" height="5" class="ln-map__pt"/>' +
        '<text x="' + lb[0] + '" y="' + lb[1] + '" text-anchor="' + lb[2] + '" class="ln-map__lab">' + k[2] + '<tspan class="ln-map__n"> ' + String(i + 1).padStart(2, '0') + '</tspan></text></g>';
    });
    s += '<rect class="ln-map__jet" x="-3" y="-3" width="6" height="6"/></svg>';
    return s;
  }

  var PS = null;
  function resolvePiece(params) { var id = params && params.id; return D.piece(id) ? id : 'jeans_baggy_raw'; }

  M.screen('passport', {
    title: 'Passeport de pièce', nav: 'explore', tabbar: true, scroll: true,
    render: function (params) {
      var pid = resolvePiece(params), p = D.piece(pid), pass = D.passport(pid), ps = pieceStats(pid);
      var chain = chainFor(D.allOutfits(), pid), gens = Math.max(pass.generations, chain.length);
      var stops = []; pass.entries.forEach(function (e) { var c = e.outfit.city; if (!CITY[c]) return; if (!stops.length || stops[stops.length - 1].city !== c) stops.push({ city: c, inh: e.inherited, o: e.outfit }); });
      var cities = uniq(stops.map(function (x) { return x.city; })), countries = uniq(pass.entries.map(function (e) { return e.outfit.country; }));
      var authors = uniq(pass.entries.map(function (e) { return e.outfit.author; }));
      var serial = (p.cat.slice(0, 3) + '-' + (M.hash(pid) % 9000 + 1000)).toUpperCase();
      var fossil = 10, segs = ''; for (var i = 0; i < fossil; i++) segs += '<b' + (i < gens ? ' class="is-on"' : '') + '></b>';
      var stamps = pass.entries.map(function (e, i) {
        var o = e.outfit, v = M.hash(o.id) % 3, rot = (M.hash(o.id + 'r') % 13) - 6;
        return '<li class="ln-stamp ln-stamp--' + v + (e.inherited ? ' is-inh' : '') + '" style="--rot:' + rot + 'deg;--i:' + i + '">' +
          '<span class="ln-stamp__k">' + (e.inherited ? 'TRANSIT · HÉRITÉE' : (i === 0 ? 'ORIGINE' : 'ENTRÉE')) + '</span>' +
          '<b class="ln-stamp__c">' + h(o.city.toUpperCase()) + '</b>' +
          '<span class="ln-stamp__d">' + h(o.country) + ' · ' + M.fmt.date(o.date, 'short') + '</span>' +
          '<span class="ln-stamp__g">' + h(o.code) + ' · G' + o.gen + '</span></li>';
      }).join('');
      var chrono = pass.entries.map(function (e, i) {
        var o = e.outfit, prev = pass.entries[i - 1];
        return '<li class="ln-chr' + (e.inherited ? ' is-inh' : '') + '">' +
          '<span class="ln-chr__g">G' + o.gen + '</span>' +
          '<button type="button" class="ln-chr__th" data-go="lineage" data-params="' + P({ id: o.id, track: pid }) + '" aria-label="Voir la lignée de cette tenue (G' + o.gen + ', @' + h(o.author) + ')">' + M.renderOutfit(o, { mode: 'thumb', regs: false }) + '</button>' +
          '<span class="grow ln-chr__tx"><b>@' + h(o.author) + '</b><i>' + h(o.city) + ' · ' + M.fmt.date(o.date) + '</i>' +
            (e.inherited ? M.inhTag(1, (D.inheritance(o) || {}).originGen) : '<span class="label label--sm label--tx">' + (o.parent ? 'NOUVELLE SUR CETTE BRANCHE' : 'ORIGINE · ' + h(o.code)) + '</span>') + '</span>' +
          '<span class="ln-chr__dt">' + (prev ? '+' + days(prev.outfit.date, o.date) + ' j' : 'J0') + '</span></li>';
      }).join('');
      return '<div class="ln-pp">' +
        M.topbar('Passeport', { right: '<button class="ibtn" type="button" data-act="poster" aria-label="Partager le poster de survie">' + M.icon('share') + '</button>' }) +
        '<section class="ln-pp__hero">' +
          '<div class="ln-pp__id"><span class="label label--sm">Pièce N° ' + h(serial) + '</span><h1 class="ln-pp__name">' + h(p.name) + '</h1>' +
            '<p class="label">' + h((D.category(p.cat) || {}).label || p.cat) + ' · ' + h(p.universes.map(function (u) { return (D.universe(u) || {}).code; }).join(' / ')) + '</p></div>' +
          '<div class="ln-pp__visual">' + M.regs() + '<div class="ln-pp__img">' + M.pieceImg(pid, { eager: true }) + '</div>' +
            '</div>' +
          '<div class="ln-pp__count"><span class="label label--acc">Compteur de survie</span>' +
            '<p class="ln-pp__big"><b>' + gens + '</b><span>génération' + (gens > 1 ? 's' : '') + '<br>consécutive' + (gens > 1 ? 's' : '') + '</span></p>' +
            '<div class="progress progress--seg ln-pp__fossil" aria-label="' + gens + ' sur 10 générations avant le statut Fossile">' + segs + '</div>' +
            '<p class="label label--sm">' + (gens >= fossil ? 'STATUT FOSSILE ATTEINT' : 'FOSSILE À 10 GÉN. · ENCORE ' + (fossil - gens)) + '</p></div>' +
        '</section>' +
        (pass.lineages[0] && chain.length > 1 ? '<button type="button" class="ln-pp__rp" data-go="lineage" data-params="' + P({ code: pass.lineages[0], track: pid, replay: true }) + '">' +
          '<span class="ln-pp__rpic" aria-hidden="true">' + playIcon('play') + '</span>' +
          '<span class="grow"><b>Rejouer son voyage</b><i>' + chain.length + ' générations · ' + h(uniq(chain.map(function (c) { return cityCode(c.city); })).join(' → ')) + '</i></span>' +
          M.icon('arrowR', { size: 18 }) + '</button>' : '') +
        '<section class="ln-pp__sec"><div class="ln-pp__h"><h2>Carte de migration</h2><span class="label label--sm">' + cities.length + ' villes · ' + countries.length + ' pays</span></div>' +
          '<div class="ln-pp__map">' + (stops.length ? mapSVG(stops) : M.empty({ k: 'AUCUN TRAJET', t: 'Pas encore partie', p: 'Cette pièce n’a pas quitté sa ville.' })) + M.regs() + '</div>' +
          '<div class="ln-pp__mapf"><p class="label label--sm">Projection schématique · échelle non conforme</p><button type="button" class="btn btn--tertiary ln-pp__mapbtn" data-act="replay-map">' + playIcon('replay') + 'Rejouer la carte</button></div>' +
          '<p class="ln-pp__route">' + stops.map(function (x, i) { return '<span' + (x.inh ? ' class="is-inh"' : '') + '>' + h(cityCode(x.city)) + '</span>'; }).join('<i aria-hidden="true">→</i>') + '</p>' +
        '</section>' +
        '<section class="ln-pp__sec"><div class="ln-pp__h"><h2>Tampons</h2><span class="label label--sm">' + pass.entries.length + ' passages</span></div><ul class="ln-stamps">' + stamps + '</ul></section>' +
        '<section class="ln-pp__sec"><div class="ln-pp__h"><h2>Statistiques de transmission</h2></div>' +
          '<div class="ln-pp__kpis">' +
            '<div><b>' + ps.worn + '</b><span>tenues la portent</span></div>' +
            '<div><b>' + M.fmt.pct(ps.rate) + '</b><span>taux de transmission · ' + ps.kept + '/' + ps.opp + '</span></div>' +
            '<div><b>' + dec1(ps.speed) + '<small> j</small></b><span>par génération</span></div>' +
            '<div><b>' + pass.lineages.length + '</b><span>lignée' + (pass.lineages.length > 1 ? 's' : '') + ' · ' + h(pass.lineages.join(', ')) + '</span></div>' +
          '</div>' +
          '<p class="t-sm t-2 ln-pp__note">Taux = part des enfants qui ont gardé cette pièce quand leur parent la portait.</p></section>' +
        '<section class="ln-pp__sec"><div class="ln-pp__h"><h2>Chronologie de survie</h2><span class="label label--sm">G' + (pass.entries[0] ? pass.entries[0].outfit.gen : 0) + ' → G' + (pass.entries.length ? pass.entries[pass.entries.length - 1].outfit.gen : 0) + '</span></div><ol class="ln-chrono">' + chrono + '</ol></section>' +
        '<section class="ln-pp__sec"><div class="ln-pp__h"><h2>Stylistes porteurs</h2><span class="label label--sm">' + authors.length + '</span></div><div class="ln-pp__who">' +
          authors.map(function (a) { var u = D.user(a); return '<button type="button" class="ln-pp__u" data-go="user" data-params="' + P({ handle: a }) + '">' + M.avatar(u || a) + '<b>@' + h(a) + '</b><i>' + h(u ? u.city : '') + '</i></button>'; }).join('') + '</div></section>' +
        '<section class="ln-pp__acts">' +
          (pass.lineages[0] ? '<button type="button" class="btn btn--secondary btn--block" data-go="lineage" data-params="' + P({ code: pass.lineages[0], track: pid }) + '">' + M.icon('tree') + 'Voir la lignée ' + h(pass.lineages[0]) + '</button>' : '') +
          '<div class="grid2"><button type="button" class="btn btn--secondary" data-go="piece" data-params="' + P({ id: pid }) + '">Fiche pièce</button><button type="button" class="btn btn--secondary" data-act="poster">' + M.icon('share') + 'Poster</button></div>' +
        '</section>' +
        '<p class="demo-mark ln-pp__demo">' + h(D.label) + '</p></div>';
    },
    mount: function (el, params) {
      var pid = resolvePiece(params), chain = chainFor(D.allOutfits(), pid);
      var st = PS = { raf: 0, timers: [] };
      var svg = M.$('.ln-map', el);
      function play() {
        if (!svg) return;
        cancelAnimationFrame(st.raf); st.timers.forEach(clearTimeout); st.timers = [];
        var arcs = M.$$('.ln-map__arc', svg), cities = M.$$('.ln-map__city', svg), jet = M.$('.ln-map__jet', svg);
        var stamps = M.$$('.ln-stamp', el);
        if (M.reducedMotion()) { arcs.forEach(function (a) { a.style.strokeDashoffset = '0'; }); cities.concat(stamps).forEach(function (c) { c.classList.add('is-on'); }); jet.style.display = 'none'; return; }
        arcs.forEach(function (a) { a.style.transition = 'none'; a.style.strokeDashoffset = '100'; });
        cities.forEach(function (c) { c.classList.remove('is-on'); });
        cities[0] && cities[0].classList.add('is-on');
        jet.style.display = '';
        var i = 0, dur = 900;
        function hop() {
          if (i >= arcs.length) { jet.style.display = 'none'; return; }
          var a = arcs[i], L = a.getTotalLength(), t0 = performance.now();
          function frame(now) {
            var k = Math.min(1, (now - t0) / dur), e = k < .5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2;
            a.style.strokeDashoffset = String(100 - e * 100);
            var pt = a.getPointAtLength(e * L); jet.setAttribute('x', (pt.x - 3).toFixed(1)); jet.setAttribute('y', (pt.y - 3).toFixed(1));
            if (k < 1) st.raf = requestAnimationFrame(frame);
            else { var c = cities[i + 1]; if (c) c.classList.add('is-on'); i++; st.timers.push(setTimeout(hop, 120)); }
          }
          st.raf = requestAnimationFrame(frame);
        }
        st.timers.push(setTimeout(hop, 380));
      }
      play();
      // tampons : apparition au défilement
      var stampsEl = M.$$('.ln-stamp', el);
      if ('IntersectionObserver' in window && !M.reducedMotion()) {
        st.io = new IntersectionObserver(function (ents) { ents.forEach(function (en) { if (en.isIntersecting) { en.target.classList.add('is-on'); st.io.unobserve(en.target); } }); }, { root: el, threshold: 0.4 });
        stampsEl.forEach(function (s) { st.io.observe(s); });
      } else stampsEl.forEach(function (s) { s.classList.add('is-on'); });
      el.addEventListener('click', function (e) {
        var t = e.target.closest('[data-act]'); if (!t) return;
        var a = t.getAttribute('data-act');
        if (a === 'replay-map') { M.haptic(8); play(); }
        else if (a === 'poster') openPoster({ code: chain.length ? chain[chain.length - 1].code : '', piece: pid, chain: chain });
      });
    },
    unmount: function () {
      if (!PS) return;
      cancelAnimationFrame(PS.raf); PS.timers.forEach(clearTimeout); if (PS.io) PS.io.disconnect(); PS = null;
    }
  });

  // Partagé avec guess.js (même périmètre) : mini-outils de lignée.
  M.lnKit = { shortName: shortName, cityCode: cityCode, chainFor: chainFor, openPoster: openPoster };
})();
