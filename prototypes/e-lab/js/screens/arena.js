/* ==========================================================================
   js/screens/arena.js — ARENA (hub des compétitions) · propriétaire : agent ARENA
   + M.ar : utilitaires partagés avec battle.js et duel.js (chargés après ce fichier).
   Équité (GAME_DESIGN §4, §10) : aucun avantage payant, percentiles et divisions,
   jamais de « dernier », mode calme qui masque les classements.
   Stockage local (hors contrat du socle, voir rapport) : M.state.arena
     { challenges[], revealed{}, myTags{}, rating{r,rd}, missionClaimed:'AAAA-MM-JJ' }
   et M.state.prefs.calm (mode calme).
   ========================================================================== */
(function () {
  'use strict';

  /* ------------------------------------------------------------------ M.ar : socle Arena partagé */
  var AR = M.ar = {};

  /** Divisions (GAME_DESIGN §4.3) sur le rating conservateur R − 2·RD. */
  AR.DIVS = [
    { id: 'graine', label: 'Graine', min: 0 },
    { id: 'bouture', label: 'Bouture', min: 1250 },
    { id: 'greffe', label: 'Greffe', min: 1400 },
    { id: 'hybride', label: 'Hybride', min: 1520 },
    { id: 'mutant', label: 'Mutant', min: 1640 },
    { id: 'apex', label: 'Apex', min: 1780 }
  ];
  AR.conservative = function (r, rd) { return Math.round(r - 2 * rd); };
  /** Division d'un rating (r, rd). → {i, div, next, toNext, cons} */
  AR.division = function (r, rd) {
    var c = AR.conservative(r, rd == null ? 60 : rd), i = 0;
    AR.DIVS.forEach(function (d, k) { if (c >= d.min) i = k; });
    var next = AR.DIVS[i + 1] || null;
    return { i: i, div: AR.DIVS[i], next: next, toNext: next ? next.min - c : 0, cons: c };
  };
  /** Percentile « top x % » (démo : loi normale centrée 1450, σ 170, sur le rating conservateur). Jamais de rang de dernier. */
  AR.topPct = function (cons) {
    var z = (cons - 1380) / 170;
    var t = 1 / (1 + 0.3275911 * Math.abs(z) / Math.SQRT2);
    var erf = 1 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * Math.exp(-z * z / 2);
    var phi = 0.5 * (1 + (z >= 0 ? erf : -erf));
    return M.clamp(Math.round((1 - phi) * 100), 1, 99);
  };

  /** Bradley-Terry à deux entrées, a priori = 2 votes nuls contre une entrée fictive (§4.2) : P(A > B). */
  AR.bt = function (wa, wb) {
    // MM itératif simplifié : s = force, on itère (converge vite à 2 entrées + entrée fictive de force 1).
    var sa = 1, sb = 1, s0 = 1;
    for (var k = 0; k < 60; k++) {
      var na = (wa + 1) / (( (wa + wb) / (sa + sb)) + (2 / (sa + s0)));
      var nb = (wb + 1) / (( (wa + wb) / (sa + sb)) + (2 / (sb + s0)));
      sa = na; sb = nb;
    }
    return sa / (sa + sb);
  };

  /** Glicko-2, une période, un adversaire (σ fixé à 0,06, indicatif) → {r, rd, d}. */
  AR.glicko = function (r, rd, ro, rdo, s) {
    var K = 173.7178, mu = (r - 1500) / K, phi = rd / K, muj = (ro - 1500) / K, phij = rdo / K, sig = 0.06;
    var g = 1 / Math.sqrt(1 + 3 * phij * phij / (Math.PI * Math.PI));
    var E = 1 / (1 + Math.exp(-g * (mu - muj)));
    var v = 1 / (g * g * E * (1 - E));
    var phiS = Math.sqrt(phi * phi + sig * sig);
    var phiN = 1 / Math.sqrt(1 / (phiS * phiS) + 1 / v);
    var muN = mu + phiN * phiN * g * (s - E);
    var nr = Math.round(K * muN + 1500);
    return { r: nr, rd: Math.round(K * phiN), d: nr - r };
  };

  /** Vocabulaire contrôlé de la critique en 3 tags (D-006, GAME_DESIGN §8 idée 5). */
  AR.TAGS = ['Silhouette', 'Palette', 'Audace', 'Cohérence', 'Proportions', 'Matières', 'Pièce de départ', 'Accessoires', 'Superposition', 'Chaussures', 'Originalité', 'Ambiance'];
  /** Tags reçus (démo déterministe) → [{t, n}] (3 tags). */
  AR.tagsFor = function (seed, total) {
    var h = M.hash(seed), out = [], used = {};
    for (var k = 0; out.length < 3 && k < 20; k++) {
      var t = AR.TAGS[(h >>> (k * 3)) % AR.TAGS.length];
      if (used[t]) { h = M.hash(seed + k); continue; }
      used[t] = 1; out.push({ t: t, n: Math.max(3, Math.round((total || 300) * (0.22 - out.length * 0.06) * (0.8 + ((h >>> k) % 40) / 100))) });
    }
    return out;
  };

  /** État Arena local (copie : ne jamais muter M.state en place). */
  AR.get = function () {
    var a = M.state.arena || {};
    return {
      challenges: (a.challenges || []).slice(),
      revealed: Object.assign({}, a.revealed || {}),
      myTags: Object.assign({}, a.myTags || {}),
      rating: Object.assign({ r: 1500, rd: 70 }, a.rating || {}),
      missionClaimed: a.missionClaimed || ''
    };
  };
  AR.save = function (patch) { M.set('arena', Object.assign(AR.get(), patch)); };
  AR.cap = function (t) { t = String(t || ''); return t.charAt(0).toUpperCase() + t.slice(1); };
  AR.calm = function () { return !!(M.state.prefs && M.state.prefs.calm); };
  AR.setCalm = function (on) { M.set('prefs', Object.assign({}, M.state.prefs || {}, { calm: !!on })); };
  AR.today = function () { var d = new Date(); return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0'); };

  /** Échéance d'une Battle de démo : fixée au premier affichage de la session (vrai compte à rebours). */
  var T0 = Date.now();
  AR.leftFrom = function (sec) { return Math.max(0, sec - Math.round((Date.now() - T0) / 1000)); };
  /** Secondes avant la fin du Daily Drop : chrono unique du socle (M.dropRemaining) s'il existe,
      sinon la même source que le feed (M.data.drop.endsInSec, compté depuis le chargement). */
  AR.dropLeft = function () {
    if (typeof M.dropRemaining === 'function') { var r = +M.dropRemaining(); if (isFinite(r)) return Math.max(0, Math.round(r)); }
    return AR.leftFrom(M.data.drop.endsInSec || 0);
  };
  /** Pseudo de l'utilisateur (M.me() du socle s'il existe). */
  AR.me = function () {
    try {
      if (typeof M.me === 'function') { var r = M.me(); if (typeof r === 'string' && r) return r.replace(/^@/, ''); if (r && r.handle) return String(r.handle).replace(/^@/, ''); }
    } catch (e) { }
    var u = M.data.user('toi'); return (u && u.handle) || 'toi';
  };

  /**
   * Feuille « Partager » d'un moment de fierté : poster 9:16 + « Copier le lien » (simulé, rien ne sort du prototype).
   * o = { kicker, big, unit, title, sub, outfit?, outfits?[], link, label }
   */
  AR.share = function (o) {
    o = o || {};
    var me = AR.me(), link = o.link || 'mutation.app/@' + me;
    var vs = o.versus;
    var art = vs ? '<div class="ar-poster__vs win-' + vs.w + '">' + ['a', 'b'].map(function (s) {
      return '<span class="ar-poster__vc' + (vs.w === s ? ' is-w' : '') + '">' + AR.tallFit(vs[s]) + '<b>' + s.toUpperCase() + ' · ' + (s === 'a' ? vs.pa : vs.pb) + '\u202F%</b>' + (vs.w === s ? '<i>' + M.icon('crown', { size: 10 }) + 'Vainqueur</i>' : '') + '</span>';
    }).join('') + '</div>'
      : o.outfit ? M.renderOutfit(o.outfit, { mode: 'flatlay', full: true, highlightInherited: false, regs: false })
      : '<div class="ar-poster__mosaic">' + (o.outfits || []).slice(0, 9).map(function (x) {
        return '<span>' + (x ? M.renderOutfit(x, { mode: 'thumb', highlightInherited: false, regs: false }) : '') + '</span>';
      }).join('') + '</div>';
    var poster = '<div class="ar-poster' + (vs ? ' ar-poster--vs' : o.outfit ? '' : ' ar-poster--mosaic') + '" role="img" aria-label="Poster 9:16 : ' + M.h(o.title || '') + '">' +
      '<div class="ar-poster__art">' + art + '</div>' +
      '<div class="ar-poster__top"><span class="ar-poster__wm">MUTATION</span><span class="ar-poster__k">' + M.h(o.kicker || '') + '</span></div>' +
      '<div class="ar-poster__bot"><b class="ar-poster__big">' + M.h(o.big || '') + (o.unit ? '<small>' + M.h(o.unit) + '</small>' : '') + '</b>' +
      '<span class="ar-poster__t">' + M.h(o.title || '') + '</span>' +
      (o.sub ? '<span class="ar-poster__s">' + M.h(o.sub) + '</span>' : '') +
      '<span class="ar-poster__me">@' + M.h(me) + ' · mutation.app</span></div></div>';
    var body = '<div class="ar-share">' + poster +
      '<div class="ar-share__side"><p class="label">Poster · format story 9:16</p>' +
      '<p class="ar-share__link" data-ar-link>' + M.h(link) + '</p>' +
      '<button class="btn btn--primary btn--block" type="button" data-ar-copy>' + M.icon('copy') + 'Copier le lien</button>' +
      '<button class="list-btn" type="button" data-ar-fake>' + M.icon('share') + 'Story</button>' +
      '<button class="list-btn" type="button" data-ar-fake>' + M.icon('arrowR') + 'Enregistrer le poster</button>' +
      '</div></div><p class="ar-share__note">Simulation : rien ne quitte ce prototype.</p>';
    return M.sheet({
      title: 'Partager', label: o.label || 'Partager le résultat', body: body,
      onOpen: function (sh) {
        sh.addEventListener('click', function (e) {
          var c = e.target.closest('[data-ar-copy]');
          if (c) {
            M.haptic(12);
            c.innerHTML = M.icon('check') + 'Lien copié';
            c.classList.add('is-ok');
            var l = sh.querySelector('[data-ar-link]'); if (l) l.classList.add('is-ok');
            return;
          }
          var f = e.target.closest('[data-ar-fake]');
          if (f && !f.querySelector('.ar-share__ok')) { M.haptic(8); f.insertAdjacentHTML('beforeend', '<span class="ar-share__ok">' + M.icon('check', { size: 16 }) + 'Simulé</span>'); }
        });
      }
    });
  };

  /** Met à jour tous les [data-cd] d'un écran : data-cd="drop" | "s:<sec>" (depuis T0) | "t:<timestamp fin>". */
  AR.tick = function (root) {
    M.$$('[data-cd]', root).forEach(function (n) {
      var k = n.getAttribute('data-cd'), s;
      if (k === 'drop') s = AR.dropLeft();
      else if (k.indexOf('s:') === 0) s = AR.leftFrom(+k.slice(2));
      else if (k.indexOf('t:') === 0) s = Math.max(0, Math.round((+k.slice(2) - Date.now()) / 1000));
      var txt = M.fmt.clock(s || 0);
      if (n.textContent !== txt) n.textContent = txt;
    });
  };

  /** Stylistes défiables (démo). */
  AR.OPPONENTS = ['yanis.skt', 'luz.min', 'amara.ftbl', 'sam.grail', 'mika.tech'];
  /** Racines proposées comme point de départ commun. */
  AR.ROOTS = ['o_7k2q_g0', 'o_2b9f_g0'];

  /** Tirage CHAOS : 3 pièces principales de familles différentes (haut|couche, bas, chaussures). Déterministe par graine. */
  AR.chaos = function (seed) {
    var P = M.data.pieces, h = M.hash(seed);
    function pick(fams, salt) { var l = P.filter(function (p) { return fams.indexOf(p.family) >= 0; }); return l[M.hash(seed + salt) % l.length].id; }
    return [pick(['haut', 'couche'], 'h' + h), pick(['bas'], 'b' + h), pick(['chaussures'], 'c' + h)];
  };

  /** Feuille « Lancer un défi » : choix du styliste + du point de départ, puis création du défi (simulé). */
  AR.challengeSheet = function (preset) {
    preset = preset || {};
    var st = { opp: preset.opp || AR.OPPONENTS[0], type: 'root', root: AR.ROOTS[0], seed: 'C' + Date.now().toString(36) };
    function seedHtml() {
      if (st.type === 'root') {
        return '<div class="ar-cs-roots">' + AR.ROOTS.map(function (id) {
          var o = M.data.outfit(id), u = M.data.user(o.author);
          return '<button type="button" class="ar-cs-root" data-root="' + M.h(id) + '" aria-pressed="' + (st.root === id) + '">' +
            M.renderOutfit(o, { mode: 'thumb' }) + '<span class="label label--sm label--tx">' + M.h(o.code) + ' · G0</span><span class="label label--sm">@' + M.h(u.handle) + '</span></button>';
        }).join('') + '</div><p class="t-sm t-2 mt-2">Vous mutez tous les deux cette tenue : une pièce gardée, le reste est à toi.</p>';
      }
      var ps = AR.chaos(st.seed);
      return '<div class="ar-cs-chaos">' + ps.map(function (id, i) {
        var p = M.data.piece(id);
        return '<figure class="ar-cs-ch"><div class="piece-tile"><figure class="pc">' + M.pieceImg(id) + '</figure></div><figcaption><span class="label label--sm">' + M.fmt.circled(i + 1) + ' ' + M.h(M.data.category(id) ? M.data.category(id).label : p.cat) + '</span><span class="t-sm">' + M.h(p.name) + '</span></figcaption></figure>';
      }).join('') + '</div><button type="button" class="btn btn--tertiary" data-cs="reroll">' + M.icon('shuffle') + 'Nouveau tirage</button>' +
        '<p class="t-sm t-2">Le même tirage pour vous deux. Les 3 pièces sont obligatoires.</p>';
    }
    function body() {
      return '<p class="label">01 · ADVERSAIRE</p><div class="ar-cs-opps" role="radiogroup" aria-label="Styliste à défier">' + AR.OPPONENTS.map(function (hd) {
        var u = M.data.user(hd), d = AR.division(u.rating, 60);
        return '<button type="button" role="radio" class="ar-cs-opp" data-opp="' + M.h(hd) + '" aria-checked="' + (st.opp === hd) + '">' + M.avatar(u, 'sm') +
          '<span class="grow"><b>@' + M.h(hd) + '</b><span class="label label--sm">' + M.h(u.city) + (AR.calm() ? '' : ' · ' + M.h(d.div.label)) + '</span></span><i class="ar-cs-dot" aria-hidden="true"></i></button>';
      }).join('') + '</div>' +
        '<p class="label mt-4">02 · POINT DE DÉPART COMMUN</p><div class="tabs tabs--mono ar-cs-tabs" role="tablist">' +
        '<button type="button" class="tabs__t" role="tab" data-type="root" aria-selected="' + (st.type === 'root') + '">Tenue racine</button>' +
        '<button type="button" class="tabs__t" role="tab" data-type="chaos" aria-selected="' + (st.type === 'chaos') + '">Chaos · 3 pièces</button></div>' +
        '<div class="ar-cs-seed">' + seedHtml() + '</div>' +
        '<p class="ar-fair mt-4">' + M.icon('lock', { size: 14 }) + '<span>24 h pour répondre. Sans réponse, le défi expire sans pénalité. Aucun avantage payant.</span></p>';
    }
    var sh = M.sheet({
      title: 'Lancer un défi', label: 'Lancer un défi 1 contre 1', body: body(),
      foot: '<button type="button" class="btn btn--primary btn--block" data-cs="send">' + M.icon('bolt') + 'Envoyer le défi</button>',
      onOpen: function (el) {
        el.classList.add('ar-cs');
        el.addEventListener('click', function (e) {
          var t;
          if ((t = e.target.closest('[data-opp]'))) { st.opp = t.getAttribute('data-opp'); redraw(); M.haptic(6); }
          else if ((t = e.target.closest('[data-type]'))) { st.type = t.getAttribute('data-type'); redraw(); M.haptic(6); }
          else if ((t = e.target.closest('[data-root]'))) { st.root = t.getAttribute('data-root'); redraw(); M.haptic(6); }
          else if (e.target.closest('[data-cs="reroll"]')) { st.seed = 'C' + Date.now().toString(36) + Math.random().toString(36).slice(2, 5); redraw(); M.haptic(12); }
          else if (e.target.closest('[data-cs="send"]')) send();
        });
        function redraw() { var b = el.querySelector('.sheet__body'), y = b.scrollTop; b.innerHTML = body(); b.scrollTop = y; }
      }
    });
    function send() {
      sh.close(true);
      AR.createChallenge(st.opp, st.type === 'root' ? { type: 'root', outfit: st.root } : { type: 'chaos', pieces: AR.chaos(st.seed) });
    }
    return sh;
  };

  /** Crée un défi local (simulé) puis ouvre son écran. Utilisé par la feuille de défi, « Revanche » et « Prochain adversaire ». */
  AR.createChallenge = function (opp, seed, o) {
    var a = AR.get();
    var n = a.challenges.length + 1;
    var ch = { id: 'CH-' + String(500 + n).padStart(4, '0'), opp: opp, created: Date.now(), status: 'creating', demo: true, seed: seed, rematch: !!(o && o.rematch) };
    a.challenges = a.challenges.concat([ch]);
    AR.save(a);
    M.haptic(18);
    M.toast((o && o.rematch ? 'Revanche lancée contre @' : 'Défi envoyé à @') + opp, { tone: 'acc' });
    M.go('battle', { id: ch.id }, o && o.replace ? { replace: true, dir: 'push' } : undefined);
    return ch;
  };

  /** Tenues d'un défi local : A = toi, B = adversaire (démo). */
  AR.challengeOutfits = function (c) {
    if (c.seed.type === 'root') {
      var mine = (M.state.published || []).filter(function (o) { return o.parent === c.seed.outfit; }).slice(-1)[0];
      var kids = M.data.childrenOf(c.seed.outfit).filter(function (o) { return o.author !== 'toi'; });
      var alt = { o_7k2q_g0: ['o_7k2q_g1', 'o_7k2q_g1b'], o_2b9f_g0: ['o_2b9f_g1', 'o_2b9f_g2'] }[c.seed.outfit] || [];
      var a = mine || M.data.outfit(alt[0]) || kids[0];
      var b = kids.filter(function (o) { return !a || o.id !== a.id; })[0] || M.data.outfit(alt[1]);
      return { a: a, b: b };
    }
    var p = c.seed.pieces;
    return {
      a: { id: c.id + '-a', items: p.concat(['cap_5panel_black', 'bag_crossbody']), floor: 'asphalt', author: 'toi' },
      b: { id: c.id + '-b', items: p.concat(['chain_silver']), floor: 'concrete', author: c.opp }
    };
  };

  /* ------------------------------------------------------------------ SCÈNE DE FACE-À-FACE (partagée Battle + Swipe Duel)
     Deux tenues debout côte à côte, en grand : la tenue est l'objet du vote, elle prend l'essentiel de l'écran.
     Vote physique : glisser la tenue vers le haut, ou appui long (verrouillage) ; tap et boutons en alternative. */

  /** Disposition « debout » d'une tenue (de la tête aux pieds), en unités de largeur de scène.
      → { items:[{p,x,y,w,r,z}], ar } (ar = largeur / hauteur de la scène, à appliquer en CSS via --ar). */
  AR.tallLayout = function (ids) {
    var P = ids.map(function (id) { return M.data.piece(id) || { id: id, family: 'secondaire', cat: 'accessoire' }; });
    var head = P.filter(function (p) { return p.family === 'secondaire' && /casquette|bonnet|lunettes/.test(p.cat); });
    var side = P.filter(function (p) { return p.family === 'secondaire' && head.indexOf(p) < 0; });
    var outer = P.filter(function (p) { return p.family === 'couche'; });
    var tops = P.filter(function (p) { return p.family === 'haut'; });
    var bas = P.filter(function (p) { return p.family === 'bas'; });
    var shoes = P.filter(function (p) { return p.family === 'chaussures'; });
    var out = [], y = 0, jit = function (id, a) { return ((M.hash(id) % (a * 2 + 1)) - a); };
    function put(p, x, yy, w, r, z) { out.push({ p: p.id, x: x, y: yy, w: w, r: r + jit(p.id, 1), z: z }); }
    if (head.length) { put(head[0], -0.02, 0, 0.42, -8, 7); if (head[1]) put(head[1], 0.6, 0.02, 0.4, 7, 7); y = 0.27; }
    var topH = 0;
    if (outer.length && tops.length) {
      put(outer[0], -0.06, y, 0.9, -3, 2); put(tops[0], 0.22, y + 0.1, 0.8, 4, 1); topH = 0.9;
      if (tops[1]) put(tops[1], 0.4, y + 0.02, 0.6, 7, 0);
    } else if (outer.length || tops.length) {
      var t = (outer[0] || tops[0]); put(t, 0, y, 1, -2, 2); topH = 1;
      if (outer[1]) put(outer[1], 0.42, y + 0.06, 0.6, 6, 1);
      if (tops[1]) put(tops[1], 0.42, y + 0.06, 0.6, 6, 1);
    }
    y += topH ? topH - 0.17 : 0;
    var basY = y;
    if (bas.length) { put(bas[0], 0, y, 1, 1, 3); if (bas[1]) put(bas[1], 0.5, y + 0.1, 0.55, -5, 2); y += 0.8; }
    var shoeY = y;
    if (shoes.length) { put(shoes[0], 0.13, y, 0.74, -4, 5); if (shoes[1]) put(shoes[1], -0.04, y + 0.06, 0.5, 8, 4); y += 0.74; }
    side.forEach(function (p, i) { put(p, i % 2 ? -0.06 : 0.62, basY + 0.12 + Math.floor(i / 2) * 0.3 + (i % 2) * 0.24, 0.42, i % 2 ? 8 : -9, 6); });
    var H = Math.max(y, shoeY + 0.1, 1.2);
    out.forEach(function (it) {
      it.x = Math.round(it.x * 1000) / 10; it.w = Math.round(it.w * 1000) / 10;
      it.y = Math.round(it.y / H * 1000) / 10;
    });
    return { items: out, ar: Math.round(1 / H * 1000) / 1000 };
  };

  /** Rendu d'une tenue debout : composition à l'échelle réelle du socle (M.placeOutfit) si présente, sinon tallLayout. */
  AR.tallFit = function (o, opts) {
    if (!o) return '';
    var R = Object.assign({ mode: 'flatlay', full: true, highlightInherited: false, regs: false, portrait: true }, opts || {});
    if (typeof M.placeOutfit === 'function') {
      /* socle : composition à l'échelle réelle qui remplit la scène, quelle que soit sa forme */
      return '<span class="ar-vc__fit ar-vc__fit--real">' + M.renderOutfit(Object.assign({}, o, { items: M.data.ids(o) }), R) + '</span>';
    }
    var L = AR.tallLayout(M.data.ids(o));
    var copy = Object.assign({}, o, { items: L.items });
    return '<span class="ar-vc__fit" style="--ar:' + L.ar + '">' + M.renderOutfit(copy, R) + '</span>';
  };

  /**
   * Carte de face-à-face. side 'a'|'b'. o = { voteable, label (aria), id (HTML sous la tenue), letter (bool, défaut true), extra (HTML dans la carte) }
   */
  AR.vcard = function (side, outfit, o) {
    o = o || {};
    var L = side.toUpperCase();
    var tag = o.voteable ? 'button type="button" data-vote="' + side + '" aria-label="' + M.h(o.label || ('Voter pour la tenue ' + L)) + '"' : 'div';
    return '<div class="ar-vcw ar-vcw--' + side + (o.wcls ? ' ' + o.wcls : '') + '" data-side="' + side + '">' +
      '<' + tag + ' class="ar-vc' + (o.voteable ? ' is-voteable' : '') + '">' +
      AR.tallFit(outfit) +
      (o.letter === false ? '' : '<span class="ar-vc__l" aria-hidden="true">' + L + '</span>') +
      '<span class="ar-vc__stamp" aria-hidden="true">' + (o.stamp || '') + '</span>' +
      (o.voteable ? '<span class="ar-vc__up" aria-hidden="true">' + M.icon('arrowR', { size: 16 }) + 'Lâche pour voter</span><span class="ar-vc__hold" aria-hidden="true"><i></i></span>' : '') +
      (o.extra || '') +
      '</' + (o.voteable ? 'button' : 'div') + '>' + (o.id || '') + '</div>';
  };

  /** Bandeau d'identité sous une carte : masqué (hachures) ou révélé (volet qui se lève à la révélation). */
  AR.ident = function (side, u, masked, note) {
    var L = side.toUpperCase();
    if (masked || !u) return '<div class="ar-id is-masked"><span class="ar-id__k">Styliste ' + L + '</span><span class="ar-id__bar" role="img" aria-label="Identité masquée jusqu\u2019à la fin du vote">' + M.icon('lock', { size: 13 }) + 'Masqué</span>' + (note ? '<span class="ar-id__note" data-note="' + side + '">' + note + '</span>' : '') + '</div>';
    var d = AR.division(u.rating || 1500, 60);
    return '<div class="ar-id"><span class="ar-id__shut" aria-hidden="true"><span>Styliste ' + L + '</span></span>' + M.avatar(u, 'sm') +
      '<span class="ar-id__who"><b>' + (u.me ? 'Toi' : '@' + M.h(u.handle)) + '</b><span>' + M.h([u.city, AR.calm() || !u.rating ? '' : d.div.label].filter(Boolean).join(' · ')) + '</span></span></div>';
  };

  /* seuil du glissé vers le haut (px « téléphone », deltas divisés par M.scale) et durée de l'appui long */
  var LIFT = 84, HOLD = 520;
  /**
   * Branche le vote physique sur root (cartes [data-vote]) : glisser vers le haut / appui long → onPick(side, how).
   * Le tap (click) reste géré par l'écran ; AR.gestured(root) dit si un clic suit un geste déjà compté (dédoublonnage).
   * → fonction de nettoyage.
   */
  AR.bindVote = function (root, onPick) {
    var g = null;
    function cardOf(t) { return t && t.closest ? t.closest('[data-vote]') : null; }
    function setLift(c, k, dy) {
      var w = c.closest('.ar-vcw');
      w.style.setProperty('--dy', dy.toFixed(1) + 'px');
      w.style.setProperty('--k', k.toFixed(3));
      root.style.setProperty('--lean', k.toFixed(3));
      root.setAttribute('data-lean', w.getAttribute('data-side'));
      w.classList.toggle('is-armed', k >= 1);
    }
    function reset(c) {
      if (!c) return;
      var w = c.closest('.ar-vcw');
      w.classList.remove('is-drag', 'is-holding', 'is-armed');
      w.style.removeProperty('--dy'); w.style.removeProperty('--k');
      root.style.removeProperty('--lean'); root.removeAttribute('data-lean');
    }
    function fire(c, how) {
      var side = c.getAttribute('data-vote');
      root._gest = Date.now();
      clearTimeout(g && g.ht);
      g = null;
      M.haptic(how === 'hold' ? [10, 40, 18] : 18);
      onPick(side, how);
    }
    function down(e) {
      var c = cardOf(e.target);
      if (!c || (e.button && e.button > 0) || root.classList.contains('is-locked')) return;
      g = { c: c, id: e.pointerId, x0: e.clientX, y0: e.clientY, drag: false };
      var w = c.closest('.ar-vcw');
      w.classList.add('is-holding');
      g.ht = setTimeout(function () { if (g && !g.drag && g.c === c) { reset(c); fire(c, 'hold'); } }, HOLD);
    }
    function move(e) {
      if (!g || e.pointerId !== g.id) return;
      var k = M.scale || 1, dx = (e.clientX - g.x0) / k, dy = (e.clientY - g.y0) / k;
      if (!g.drag && (Math.abs(dy) > 10 || Math.abs(dx) > 10)) {
        clearTimeout(g.ht); g.c.closest('.ar-vcw').classList.remove('is-holding');
        if (Math.abs(dy) > Math.abs(dx) && dy < 0) {
          g.drag = true; g.c.closest('.ar-vcw').classList.add('is-drag');
          try { g.c.setPointerCapture(g.id); } catch (err) { /* */ }
        } else { g = null; return; }
      }
      if (g.drag) {
        e.preventDefault();
        var up = Math.max(0, -dy), eased = up < LIFT ? up : LIFT + (up - LIFT) * 0.35;
        setLift(g.c, M.clamp(up / LIFT, 0, 1), -eased);
      }
    }
    function up(e) {
      if (!g || (e && e.pointerId !== g.id)) return;
      var c = g.c, wasDrag = g.drag, armed = c.closest('.ar-vcw').classList.contains('is-armed');
      clearTimeout(g.ht);
      g = null;
      if (wasDrag) { root._gest = Date.now(); }
      if (wasDrag && armed) { reset(c); fire(c, 'swipe'); }
      else reset(c);
    }
    function cancel() { if (g) { clearTimeout(g.ht); reset(g.c); g = null; } }
    root.addEventListener('pointerdown', down);
    root.addEventListener('pointermove', move);
    root.addEventListener('pointerup', up);
    root.addEventListener('pointercancel', cancel);
    function leave() { if (g && !g.drag) cancel(); }
    root.addEventListener('pointerleave', leave);
    root.addEventListener('contextmenu', function (e) { if (cardOf(e.target)) e.preventDefault(); });
    return function () {
      cancel();
      root.removeEventListener('pointerdown', down); root.removeEventListener('pointermove', move);
      root.removeEventListener('pointerup', up); root.removeEventListener('pointercancel', cancel); root.removeEventListener('pointerleave', leave);
    };
  };
  /** true si le clic qui arrive suit un glissé ou un appui long déjà traité (évite un double vote). */
  AR.gestured = function (root) { return root._gest && Date.now() - root._gest < 450; };

  /**
   * Entrée en face-à-face : les deux tenues glissent depuis les bords, éclair VS (flash), puis compte à rebours 3-2-1 sobre.
   * Purement visuel : rien n'est bloqué, voter pendant l'entrée l'interrompt. Sans animation si prefers-reduced-motion.
   * o = { countdown:bool, fast:bool, slide:bool (défaut true), go:'Vote' } → fonction d'arrêt.
   */
  AR.intro = function (root, o) {
    o = o || {};
    var ts = [];
    function at(ms, fn) { ts.push(setTimeout(fn, ms)); }
    function stop() { ts.forEach(clearTimeout); ts = []; root.classList.remove('is-intro', 'is-slide', 'is-vs', 'is-cd'); var cd = root.querySelector('[data-cd-n]'); if (cd) cd.textContent = ''; }
    if (M.reducedMotion()) return stop;
    var f = o.fast ? 0.55 : 1, cd = root.querySelector('[data-cd-n]');
    root.classList.add('is-intro');
    if (o.slide !== false) { root.classList.remove('is-slide'); void root.offsetWidth; root.classList.add('is-slide'); }
    at((o.slide === false ? 60 : 360) * f, function () { root.classList.add('is-vs'); M.flash(); M.haptic(12); });
    if (o.countdown && cd) {
      var t0 = 820, step = 520;
      ['3', '2', '1', o.go || 'Vote'].forEach(function (n, i) {
        at(t0 + i * step, function () {
          root.classList.add('is-cd');
          cd.textContent = n; cd.classList.remove('is-tick'); void cd.offsetWidth; cd.classList.add('is-tick');
          cd.classList.toggle('is-go', i === 3);
          if (i < 3) M.haptic(6);
        });
      });
      at(t0 + 4 * step + 200, stop);
    } else at(900 * f, stop);
    return stop;
  };

  /** Série de victoires sur tes défis terminés (sans pénalité : la meilleure série reste acquise). */
  AR.streak = function () {
    var done = AR.get().challenges.filter(function (c) { return c.status === 'done' && c.result; });
    var cur = 0, best = 0, run = 0, wins = 0;
    done.forEach(function (c) { if (c.result.win) { run++; wins++; best = Math.max(best, run); } else run = 0; });
    cur = run;
    return { cur: cur, best: best, wins: wins, played: done.length };
  };

  /** Prochain adversaire proposé : niveau proche du tien, différent du dernier. */
  AR.nextOpp = function (not) {
    var me = AR.get().rating.r;
    var l = AR.OPPONENTS.filter(function (h) { return h !== not; }).map(function (h) { return M.data.user(h); })
      .sort(function (a, b) { return Math.abs(a.rating - me) - Math.abs(b.rating - me); });
    return l[0];
  };

  /** Battle « en direct » simulée : deux stylistes composent devant toi, puis le vote s'ouvre. Données de démonstration. */
  AR.LIVE = {
    id: 'LV-0420', start: 'cargo_beige', title: 'Cargo beige', demo: true,
    a: { id: 'lv_0420_a', author: 'mika.tech', floor: 'asphalt', items: ['cargo_beige', 'windbreaker_black', 'tee_white_heavy', 'runner_silver', 'cap_5panel_black'], demo: true },
    b: { id: 'lv_0420_b', author: 'ines.k', floor: 'concrete', items: ['cargo_beige', 'knit_jacquard_brown', 'derby_brown', 'glasses_oval_tint', 'bag_crossbody'], demo: true },
    crowd: 0.46
  };
  /** État de la Battle en direct (mémoire de session, jamais persisté). */
  AR.live = { phase: 'compose', mine: null, votes: null, t0: 0 };
  AR.liveReset = function () { AR.live = { phase: 'compose', mine: null, votes: null, t0: 0 }; };
  AR.famLabel = function (id) {
    var p = M.data.piece(id) || {}, c = p.cat;
    if (p.family === 'bas') return 'le bas';
    if (p.family === 'chaussures') return 'les chaussures';
    if (p.family === 'couche') return 'la veste';
    if (p.family === 'haut') return 'le haut';
    return c === 'lunettes' ? 'les lunettes' : c === 'sac' ? 'le sac' : c === 'casquette' ? 'la casquette' : 'un accessoire';
  };

  /** Bandeau d'équité (une ligne). */
  AR.fair = function () {
    return '<p class="ar-fair">' + M.icon('lock', { size: 14 }) + '<span><b>Aucun avantage payant.</b> Les votes comptent selon la fiabilité du votant, jamais selon l\u2019argent.</span></p>';
  };

  /** Toutes les Battles visibles dans l'Arena, classées : {vote:[], live:[], done:[]} */
  AR.lists = function () {
    var a = AR.get(), L = { vote: [], live: [], done: [] };
    M.data.battles.forEach(function (b) {
      if (b.status === 'done' || a.revealed[b.id]) L.done.push(b.id);
      else if (M.state.votes && M.state.votes[b.id]) L.live.push(b.id);
      else L.vote.push(b.id);
    });
    a.challenges.slice().reverse().forEach(function (c) { (c.status === 'done' ? L.done : L.live).push(c.id); });
    return L;
  };

  /* ------------------------------------------------------------------ écran ARENA */
  function sec(n, title, right) {
    return '<header class="ar-sec"><span class="label">' + n + '</span><h2 class="ar-sec__t">' + title + '</h2>' + (right || '') + '</header>';
  }

  /** Une seule note de compétition : la division (et l'écart jusqu'à la suivante), expliquée en une phrase. */
  function ratingBlock() {
    var a = AR.get(), d = AR.division(a.rating.r, a.rating.rd);
    if (AR.calm()) {
      return '<div class="ar-rank ar-rank--calm boxed">' + M.icon('eye', { size: 18 }) + '<div class="grow"><p class="label label--tx">Mode calme activé</p><p class="t-sm t-2">Divisions et points de saison sont masqués. Tu joues pour le plaisir.</p></div></div>';
    }
    var cells = AR.DIVS.map(function (x, i) {
      return '<li class="' + (i === d.i ? 'is-on' : i < d.i ? 'is-past' : '') + '"><span>' + M.h(x.label) + '</span></li>';
    }).join('');
    var pct = d.next ? M.clamp(1 - d.toNext / (d.next.min - d.div.min), 0, 1) : 1;
    return '<div class="ar-rank">' + M.regs() +
      '<div class="ar-rank__top"><div><p class="label">Ta division · saison 01</p><p class="ar-rank__div">' + M.h(d.div.label) + '</p></div>' +
      (d.next ? '<div class="ar-rank__pct"><p class="label">Prochaine</p><p class="ar-rank__nx">' + M.h(d.next.label) + '</p><p class="label label--tx t-num">' + d.toNext + ' pts</p></div>' : '<div class="ar-rank__pct"><p class="label label--acc">Division maximale</p></div>') + '</div>' +
      '<ol class="ar-ladder" aria-label="Divisions : ' + M.h(d.div.label) + ', ' + (d.i + 1) + ' sur 6">' + cells + '</ol>' +
      (d.next ? '<div class="progress ar-rank__bar" role="progressbar" aria-label="Progression vers ' + M.h(d.next.label) + '" aria-valuemin="0" aria-valuemax="100" aria-valuenow="' + Math.round(pct * 100) + '"><i style="--v:' + Math.round(pct * 100) + '%"></i></div>' : '') +
      streakRow() +
      '<p class="t-sm ar-rank__why">Tu montes en gagnant des Battles, surtout contre plus fort que toi. Jouer beaucoup ne compte pas, et une pause ne te fait rien perdre.</p></div>';
  }

  /** Série de victoires (une défaite remet la série à zéro sans rien retirer : le record reste). */
  function streakRow() {
    var sk = AR.streak(), boxes = '';
    for (var i = 0; i < 5; i++) boxes += '<i class="' + (i < sk.cur ? 'is-on' : '') + '"></i>';
    var t = sk.played === 0 ? 'Lance un défi pour démarrer ta série' : sk.cur ? (sk.cur > 1 ? sk.cur + ' victoires d\u2019affilée' : '1 victoire') + (sk.best > sk.cur ? ' · record ' + sk.best : '') : 'Nouvelle série à lancer' + (sk.best ? ' · record ' + sk.best + ' acquis' : '');
    return '<div class="ar-streak"><span class="bt-streak__b" aria-hidden="true">' + boxes + '</span><span class="t-sm"><b>Série</b> · ' + M.h(t) + '</span></div>';
  }

  /** Battle en direct (simulée) : deux stylistes composent, puis le vote s'ouvre. */
  function liveCard() {
    var LV = AR.LIVE, ph = AR.live.phase;
    var k = ph === 'done' ? 'Terminée · rejouer' : ph === 'vote' || ph === 'voted' ? 'Vote ouvert' : 'En direct';
    return '<button type="button" class="ar-live" data-go="battle" data-params=\'' + M.h(JSON.stringify({ id: LV.id, fresh: true })) + '\'>' +
      '<span class="ar-live__pair" aria-hidden="true"><span class="ar-live__c">' + AR.tallFit(LV.a) + '</span><b class="ar-live__vs">VS</b><span class="ar-live__c">' + AR.tallFit(LV.b) + '</span></span>' +
      '<span class="ar-live__txt"><span class="label label--red ar-st"><i class="live-dot" aria-hidden="true"></i>' + k + '</span>' +
      '<b class="ar-live__t">Battle en direct</b>' +
      '<span class="t-sm">Regarde 2 stylistes composer autour du ' + M.h(M.data.piece(LV.start).name.toLowerCase()) + ', puis vote.</span>' +
      '<span class="ar-live__go">' + M.icon('bolt', { size: 16 }) + 'Regarder · ~15 s</span></span></button>';
  }

  function dropBlock() {
    var D = M.data.drop, p = M.data.piece(D.piece), played = M.data.allOutfits().some(function (o) { return o.author === 'toi' && M.data.ids(o).indexOf(D.piece) >= 0 && (o.code === D.id || (o.parent && (M.data.outfit(o.parent) || {}).code === D.id)); });
    var art = M.renderOutfit({ id: 'drop-hero', items: [{ p: D.piece, x: 13, y: 0, w: 74, r: -6, z: 2 }], floor: 'asphalt' }, { mode: 'flatlay', full: true, regs: true });
    var faces = D.outfits.map(function (id) { var o = M.data.outfit(id); return o ? M.avatar(o.author, 'sm') : ''; }).join('');
    return '<article class="ar-drop" aria-labelledby="ar-drop-t">' +
      '<div class="ar-drop__art">' + art + '</div>' +
      '<div class="ar-drop__top"><span class="label label--solid">Daily Drop</span><span class="label label--tx" title="' + M.fmt.date(AR.today()) + '">Aujourd\u2019hui</span>' +
      '<span class="ar-chrono" role="timer" aria-label="Temps restant pour jouer le Drop du jour"><i class="live-dot" aria-hidden="true"></i><b data-cd="drop">' + M.fmt.clock(AR.dropLeft()) + '</b></span></div>' +
      '<div class="ar-drop__body">' +
      '<p class="label label--acc">Pièce imposée · à garder</p>' +
      '<h2 class="ar-drop__t" id="ar-drop-t">' + M.h(D.title) + '</h2>' +
      '<p class="ar-drop__rule t-sm">' + M.h(D.rule) + ' Le ' + M.h(p.name.toLowerCase()) + ' est verrouillé, tu choisis le reste parmi 3 propositions par case.</p>' +
      '<div class="ar-drop__meta"><span class="ar-faces" aria-hidden="true">' + faces + '</span><span><b class="t-num">' + M.fmt.int(D.participants + (played ? 1 : 0)) + '</b> participations</span>' +
      (played ? '<span class="label label--acc">' + M.icon('check', { size: 14 }) + ' Tu joues</span>' : '') + '</div>' +
      '<div class="ar-drop__cta"><button type="button" class="btn btn--primary btn--lg grow" data-go="mutate" data-params=\'{"drop":true}\'>' + M.icon('mutate') + 'Muter le Drop</button>' +
      '<button type="button" class="ibtn ar-drop__tree" data-go="lineage" data-params=\'{"id":"o_drop_1"}\' aria-label="Voir l\u2019arbre du Drop du jour">' + M.icon('tree') + '</button></div>' +
      '<p class="label label--sm ar-drop__foot">Vote demain · les Drops passés restent jouables, hors saison</p>' +
      '</div></article>';
  }

  function battleRow(id, kind) {
    var calm = AR.calm();
    var b = M.data.battle(id);
    var A, B, title, status, meta;
    if (b) {
      A = M.data.outfit(b.a); B = M.data.outfit(b.b);
      title = AR.cap(b.title.replace('Point de départ : ', ''));
      var tot = b.votes.a + b.votes.b;
      if (kind === 'vote') { status = '<span class="label label--red ar-st"><i class="live-dot" aria-hidden="true"></i>À voter · <b data-cd="s:' + b.endsInSec + '">' + M.fmt.clock(AR.leftFrom(b.endsInSec)) + '</b></span>'; meta = calm ? 'Vote anonyme · 1 tap' : M.fmt.int(tot) + ' votes · anonyme'; }
      else if (kind === 'live') { status = '<span class="label label--tx ar-st">' + M.icon('check', { size: 13 }) + ' Vote enregistré</span>'; meta = 'Révélation à la clôture'; }
      else {
        var revealed = b.status === 'done' || AR.get().revealed[b.id];
        var w = b.winner || (b.votes.a >= b.votes.b ? 'a' : 'b');
        var wu = M.data.outfit(b[w]).author;
        status = '<span class="label ar-st">Terminée' + (b.upset && !calm ? ' · <span class="label--acc">Exploit</span>' : '') + '</span>';
        meta = revealed ? '@' + wu + ' l\u2019emporte' : '';
      }
    } else {
      var c = AR.get().challenges.filter(function (x) { return x.id === id; })[0]; if (!c) return '';
      var co = AR.challengeOutfits(c);
      A = c.status === 'done' ? co.a : c.seed.type === 'root' ? M.data.outfit(c.seed.outfit) : { id: c.id + 'a', items: c.seed.pieces, floor: 'concrete' };
      B = c.status === 'done' ? co.b : null;
      title = 'Défi vs @' + c.opp;
      if (c.status === 'done') { status = '<span class="label ar-st">Terminé</span>'; meta = c.result && c.result.win ? 'Tu l\u2019emportes' : 'Belle Battle'; }
      else { status = '<span class="label label--tx ar-st"><i class="ar-pulse" aria-hidden="true"></i>En création · <b data-cd="t:' + (c.created + 864e5) + '">' + M.fmt.clock((c.created + 864e5 - Date.now()) / 1000) + '</b></span>'; meta = c.seed.type === 'chaos' ? 'Chaos · 3 pièces imposées' : 'Racine ' + M.data.outfit(c.seed.outfit).code; }
    }
    var thA = '<span class="ar-bt__th">' + M.renderOutfit(A, { mode: 'thumb', highlightInherited: false }) + '</span>';
    var thB = B ? '<span class="ar-bt__th">' + M.renderOutfit(B, { mode: 'thumb', highlightInherited: false }) + '</span>' : '<span class="ar-bt__th ar-bt__th--q" aria-hidden="true"><b>?</b></span>';
    return '<li><button type="button" class="ar-bt" data-go="battle" data-params=\'' + M.h(JSON.stringify({ id: id })) + '\'>' +
      '<span class="ar-bt__pair">' + thA + '<span class="ar-bt__vs" aria-hidden="true">VS</span>' + thB + '</span>' +
      '<span class="ar-bt__txt"><span class="label label--sm">' + M.h(id) + '</span><span class="ar-bt__t">' + M.h(title) + '</span>' + status +
      (meta ? '<span class="t-sm t-2">' + M.h(meta) + '</span>' : '') + '</span>' +
      '<span class="ar-bt__go" aria-hidden="true">' + M.icon('arrowR', { size: 18 }) + '</span></button></li>';
  }

  var tabSel = null;
  function battlesBlock() {
    var L = AR.lists();
    var sel = tabSel || (L.vote.length ? 'vote' : L.live.length ? 'live' : 'done');
    var tabs = [['vote', 'À voter'], ['live', 'En cours'], ['done', 'Terminées']];
    var items = L[sel];
    return '<div class="ar-battles">' + liveCard() +
      '<div class="tabs tabs--mono ar-tabs" role="tablist" aria-label="Battles">' + tabs.map(function (t) {
        return '<button type="button" class="tabs__t" role="tab" data-tab="' + t[0] + '" aria-selected="' + (sel === t[0]) + '">' + t[1] + ' <span class="ar-tabs__n">' + L[t[0]].length + '</span></button>';
      }).join('') + '</div>' +
      (items.length ? '<ul class="ar-bts">' + items.map(function (id) { return battleRow(id, sel); }).join('') + '</ul>'
        : '<p class="ar-none t-sm t-2">' + (sel === 'live' ? 'Aucune Battle en cours. Défie un styliste : même point de départ, 24 h.' : sel === 'vote' ? 'Tu as voté partout. Reviens au prochain Drop.' : 'Aucune Battle terminée.') + '</p>') +
      '<button type="button" class="ar-challenge" data-act="challenge"><span class="ar-challenge__ic" aria-hidden="true">' + M.icon('plus') + '</span>' +
      '<span class="grow"><b>Défier un styliste</b><span class="t-sm t-2">Même point de départ · vote anonyme · 24 h</span></span>' + M.icon('arrowR', { size: 18 }) + '</button>' +
      '</div>';
  }

  function gamesBlock() {
    var du = M.state.duel || { done: 0, agree: 0 }, g = M.state.guess || { best: 0, played: 0 };
    var p = M.data.duelPairs[0], A = M.data.outfit(p.a), B = M.data.outfit(p.b);
    var gq = M.data.guess[0], gc = M.data.outfit(gq.child);
    var acc = du.done ? M.fmt.pct(du.agree / du.done) : '—';
    return '<div class="ar-games">' +
      '<button type="button" class="ar-game ar-game--duel" data-go="duel">' +
      '<span class="ar-game__art" aria-hidden="true"><span class="ar-game__h">' + M.renderOutfit(A, { mode: 'thumb', highlightInherited: false }) + '</span><span class="ar-game__h">' + M.renderOutfit(B, { mode: 'thumb', highlightInherited: false }) + '</span><i class="ar-game__arr">' + M.icon('swap', { size: 16 }) + '</i></span>' +
      '<span class="ar-game__txt"><span class="label label--sm">10 paires · ~40 s</span><span class="ar-game__t">Swipe Duel</span><span class="t-sm t-2">' + (du.done ? 'Accord ' + acc + ' sur ' + du.done : 'Ton goût vs la communauté') + '</span></span></button>' +
      '<button type="button" class="ar-game ar-game--guess" data-go="guess">' +
      '<span class="ar-game__art" aria-hidden="true"><span class="ar-game__one">' + M.renderOutfit(gc, { mode: 'thumb' }) + '</span><b class="ar-game__q">G?</b></span>' +
      '<span class="ar-game__txt"><span class="label label--sm">5 questions</span><span class="ar-game__t">Devine l\u2019ancêtre</span><span class="t-sm t-2">' + (g.played ? 'Record ' + g.best + '/5' : 'Retrouve le parent') + '</span></span></button>' +
      '</div>';
  }

  function missionBlock() {
    var a = AR.get(), done = !!(M.state.votes && Object.keys(M.state.votes).length), claimed = a.missionClaimed === AR.today();
    var lv = M.data.levelOf(M.state.xp || 0), L = M.data.levels, lo = L[lv - 1] || 0, hi = L[lv] || (lo + 1000);
    var pct = M.clamp(((M.state.xp || 0) - lo) / (hi - lo), 0, 1);
    return '<div class="ar-mission' + (claimed ? ' is-claimed' : done ? ' is-done' : '') + '">' +
      '<span class="ar-mission__box" aria-hidden="true">' + (done ? M.icon('check', { size: 18, stroke: 2.4 }) : '') + '</span>' +
      '<div class="grow"><p class="label label--sm">Mission du jour · en banque 3 jours</p><p class="ar-mission__t">Vote dans une Battle 1 vs 1</p>' +
      '<div class="progress ar-mission__bar" role="progressbar" aria-valuemin="0" aria-valuemax="1" aria-valuenow="' + (done ? 1 : 0) + '" aria-label="Progression de la mission"><i style="--v:' + (done ? 100 : 0) + '%"></i></div>' +
      '<p class="label label--sm mt-2">' + (done ? '1/1' : '0/1') + ' · +40 XP</p></div>' +
      (claimed ? '<span class="label label--acc">Récupérée</span>' : done ? '<button type="button" class="btn btn--primary btn--sm" data-act="claim">+40 XP</button>' : '<button type="button" class="btn btn--secondary btn--sm" data-go="battle" data-params=\'{"id":"BT-0412"}\'>Voter</button>') +
      '</div>' +
      '<div class="ar-xp"><span class="label label--tx">Niv. ' + lv + '</span><div class="progress grow" role="progressbar" aria-label="XP vers le niveau suivant" aria-valuemin="' + lo + '" aria-valuemax="' + hi + '" aria-valuenow="' + (M.state.xp || 0) + '"><i style="--v:' + Math.round(pct * 100) + '%"></i></div><span class="label t-num">' + M.fmt.int(M.state.xp || 0) + ' / ' + M.fmt.int(hi) + ' XP</span></div>';
  }

  function render() {
    var calm = AR.calm();
    return '<div class="ar">' +
      '<header class="ar-head">' +
      '<div class="grow"><p class="label ar-head__k"><i class="live-dot" aria-hidden="true"></i>Saison 01 · semaine 51</p><h1 class="ar-head__t">Arena</h1></div>' +
      '<button type="button" class="ar-calm" data-act="calm" aria-pressed="' + calm + '" aria-label="Mode calme : masquer les classements">' + M.icon('eye', { size: 18 }) + '<span>' + (calm ? 'Calme' : 'Mode calme') + '</span></button>' +
      '</header>' +
      '<section class="ar-block ar-block--drop">' + dropBlock() + '</section>' +
      '<section class="ar-block">' + sec('01', 'Ta saison') + ratingBlock() + '</section>' +
      '<section class="ar-block">' + sec('02', 'Battles 1 vs 1') + battlesBlock() + '</section>' +
      '<section class="ar-block">' + sec('03', 'Jeux rapides') + gamesBlock() + '</section>' +
      '<section class="ar-block">' + sec('04', 'Mission & XP') + missionBlock() + '</section>' +
      '<footer class="ar-foot">' + AR.fair() + '<p class="demo-mark">' + M.h(M.data.label) + '</p></footer>' +
      '</div>';
  }

  var timer = null, offs = [];
  function redraw(el) { var y = el.scrollTop; el.innerHTML = render(); el.scrollTop = y; AR.tick(el); }

  M.screen('arena', {
    title: 'Arena', nav: 'arena', tabbar: true, scroll: true,
    render: render,
    mount: function (el) {
      AR.tick(el);
      timer = setInterval(function () { AR.tick(el); }, 1000);
      el.addEventListener('click', function (e) {
        var t;
        if ((t = e.target.closest('[data-tab]'))) { tabSel = t.getAttribute('data-tab'); M.haptic(6); redraw(el); var f = el.querySelector('[data-tab="' + tabSel + '"]'); if (f) f.focus(); }
        else if (e.target.closest('[data-act="calm"]')) {
          var on = !AR.calm(); AR.setCalm(on); M.haptic(10); redraw(el);
          var b = el.querySelector('[data-act="calm"]'); if (b) b.focus();
          M.toast(on ? 'Mode calme : classements masqués' : 'Classements visibles');
        }
        else if (e.target.closest('[data-act="challenge"]')) AR.challengeSheet();
        else if (e.target.closest('[data-act="claim"]')) { AR.save({ missionClaimed: AR.today() }); M.haptic(20); M.addXp(40, 'Mission du jour'); redraw(el); }
      });
      offs.push(M.on('retap', function (r) { if (r === 'arena') { tabSel = null; } }));
    },
    unmount: function () { clearInterval(timer); timer = null; offs.forEach(function (f) { f(); }); offs = []; }
  });
})();
