/* ==========================================================================
   js/screens/profile.js — PROFIL « magazine personnel » (agent ÉCRANS · onboarding + profil)
   Routes : #profile (toi) · #user {handle} (autre styliste, défaut nadia.wav).
   Couverture au flash, niveau Rookie→Legend + XP, abonnés, ADN en % (D-020), Influence expliquée (D-008),
   statistiques de transmission, meilleures créations, historique des mutations, badges à conditions visibles,
   dressing, collections. Suivre / ne plus suivre, signaler / bloquer, réglages (notifications, mode calme,
   réduire les animations, rejouer l'onboarding). Styles : css/profile.css (préfixe .pf-).
   Préférences propres à ce prototype rangées dans M.state.prefs (copie puis M.set) :
     prefs.me {handle,bio,city,showCity} · prefs.notif{…} · prefs.calm · prefs.reduceMotion · prefs.blocked{handle:true}
   ========================================================================== */
(function () {
  'use strict';
  var D = function () { return M.data; };

  var RANKS = [
    { n: 'Recrue', from: 1 }, { n: 'Créateur', from: 10 }, { n: 'Styliste', from: 20 },
    { n: 'Prescripteur', from: 30 }, { n: 'Icône', from: 40 }, { n: 'Légende', from: 50 }
  ];
  var TABS = [
    { id: 'lab', label: 'Planche' }, { id: 'fits', label: 'Tenues' }, { id: 'badges', label: 'Badges' }, { id: 'closet', label: 'Dressing' }
  ];
  var tabMem = { profile: 'lab', user: 'lab' };
  var lastHandle = 'nadia.wav';

  /* ------------------------------------------------------------------ préférences (dans M.state.prefs) */
  function prefs() { return M.state.prefs || {}; }
  function setPref(patch) { M.set('prefs', Object.assign({}, prefs(), patch)); }
  function notif() { return Object.assign({ mutations: false, drop: true, follows: true, battles: true, digest: false }, prefs().notif || {}); }
  function blockedMap() { return prefs().blocked || {}; }
  function applyMotionPref() { document.documentElement.classList.toggle('pf-rm', !!prefs().reduceMotion); }
  applyMotionPref();
  M.on('prefs', applyMotionPref);
  M.on('*', function (v, k) { if (k === '*') applyMotionPref(); });

  /* ------------------------------------------------------------------ données dérivées */
  /* pseudo choisi (M.me() du socle, sinon celui enregistré à l'onboarding) ; null tant qu'il n'est pas choisi */
  function myPseudo() { return M._fcMe ? M._fcMe() : ((prefs().me && prefs().me.handle) || null); }
  function initialsOf(h) { return M._fcInitials ? M._fcInitials(h) : String(h || '').slice(0, 2).toUpperCase(); }
  function isMeHandle(h) { return h === 'toi' || (!!h && h === myPseudo()); }
  function userFor(handle, me) {
    if (me) {
      var base = D().me, pm = prefs().me || {};
      var ps = myPseudo();
      var u = Object.assign({}, base, { handle: ps || '', initials: ps ? initialsOf(ps) : '', noPseudo: !ps });
      if (pm.bio != null) u.bio = pm.bio;
      if (pm.city != null) u.city = pm.city;
      u.showCity = !!pm.showCity && !prefs().minor;
      u.following = Object.keys(M.state.follows || {}).length;
      u.level = D().levelOf(M.state.xp || 0);
      u.isMe = true;
      return u;
    }
    var o = D().user(handle);
    if (!o) return null;
    var c = Object.assign({}, o);
    c.showCity = true;
    if (M.has('follows', c.handle)) c.followers = (c.followers || 0) + 1;
    return c;
  }
  function outfitsOf(u) {
    if (u.isMe) return (M.state.published || []).slice().reverse();
    return D().allOutfits().filter(function (o) { return o.author === u.handle && o.mode !== 'battle'; })
      .sort(function (a, b) { return a.date < b.date ? 1 : -1; });
  }
  function descendants(id) {
    var out = [], q = [id], seen = {};
    while (q.length) { var cur = q.shift(); D().childrenOf(cur).forEach(function (c) { if (!seen[c.id]) { seen[c.id] = 1; out.push(c); q.push(c.id); } }); }
    return out;
  }
  function rankOf(level) { var r = RANKS[0]; RANKS.forEach(function (x) { if (level >= x.from) r = x; }); return r; }
  function pad(n, k) { return String(n).padStart(k || 2, '0'); }
  function hashPct(s, lo, span) { return lo + (M.hash(s) % span) / 100; }

  /* Où mène une tenue : Battle → #battle, Drop → #feed, sinon sa lignée. */
  function target(o) {
    if (o.mode === 'battle') return { go: 'battle', params: { id: o.code } };
    if (o.mode === 'drop') return { go: 'feed', params: {} };
    return { go: 'lineage', params: { id: o.id } };
  }
  function goAttrs(t) { return 'data-go="' + t.go + '" data-params=\'' + M.h(JSON.stringify(t.params)) + '\''; }

  /* Influence (D-008, MVP : C = 0, poids redistribués au prorata) */
  var W = { I: 0.30 / 0.80, M: 0.25 / 0.80, P: 0.10 / 0.80, O: 0.15 / 0.80 };
  var REF = { I: 500, M: 2000, P: 20 };
  function N(x, ref) { return Math.min(1, Math.log(1 + x) / Math.log(1 + ref)); }
  function influence(u, outs) {
    var muts = 0, depth = 0, inspired = {}, others = 0;
    outs.forEach(function (o) {
      muts += o.children || 0;
      var desc = descendants(o.id);
      desc.forEach(function (d) { if (d.author !== u.handle && d.author !== 'toi') { inspired[d.author] = 1; others++; } });
      var L = D().lineages[o.code];
      var real = desc.reduce(function (m, d) { return Math.max(m, d.gen - o.gen); }, 0);
      depth = Math.max(depth, L && (o.children || 0) > 0 ? Math.max(real, L.totals.maxGen - o.gen) : real);
      if (o.author === 'toi') muts += desc.length;
    });
    var I = Math.max(Object.keys(inspired).length, Math.round(muts * 0.55));
    var O = outs.length ? Math.min(0.92, hashPct(u.handle + 'o', 0.38, 45)) : 0;
    var div = outs.length ? Math.min(1, hashPct(u.handle + 'd', 0.42, 45)) : 0;
    var parts = { I: N(I, REF.I), M: N(muts, REF.M), P: N(depth, REF.P), O: O };
    var sum = W.I * parts.I + W.M * parts.M + W.P * parts.P + W.O * parts.O;
    var Dv = 0.6 + 0.4 * div;
    /* pas encore muté par quelqu'un : le score n'est pas « allumé » (affiché « — »), cohérent avec la Planche */
    var lit = u.isMe ? others > 0 : (I > 0 || muts > 0);
    if (!lit) parts = { I: 0, M: 0, P: 0, O: 0 };
    return { score: lit ? Math.round(1000 * Dv * sum) : null, raw: { I: I, M: muts, P: depth, O: lit ? O : 0 }, parts: parts, div: div, Dv: Dv };
  }
  function infTxt(inf) { return inf.score == null ? '—' : String(inf.score); }

  /* Statistiques de transmission : mutations générées, pays atteints, pièce la plus transmise */
  function transmission(u, outs) {
    var gen = 0, countries = {}, piece = {}, surv = {};
    outs.forEach(function (o) {
      gen += o.children || 0;
      var mine = D().ids(o);
      descendants(o.id).forEach(function (d) {
        if (o.author === 'toi') gen++;
        if (d.country && d.country !== '—') countries[d.country] = 1;
        if (d.inherited && mine.indexOf(d.inherited) >= 0) {
          piece[d.inherited] = (piece[d.inherited] || 0) + 1;
          var inf = D().inheritance(d); if (inf) surv[d.inherited] = Math.max(surv[d.inherited] || 0, inf.survived);
        }
      });
    });
    var best = Object.keys(piece).sort(function (a, b) { return piece[b] - piece[a] || (surv[b] || 0) - (surv[a] || 0); })[0] || null;
    return { generated: gen, countries: Object.keys(countries), best: best, bestCount: best ? piece[best] : 0, bestSurv: best ? surv[best] : 0 };
  }

  /* ADN stylistique en % (D-020 : définitif à partir de 3 créations) */
  function dna(u, outs) {
    if (!u.isMe) return { list: toList(u.dna), state: 'final' };
    if (outs.length >= 3) {
      var c = {}; outs.forEach(function (o) { c[o.style] = (c[o.style] || 0) + 1; });
      var t = outs.length; Object.keys(c).forEach(function (k) { c[k] = Math.round(c[k] / t * 100); });
      return { list: toList(c), state: 'final' };
    }
    var st = M.state.styles || [];
    if (st.length) {
      var w = {}, n = st.length, base = Math.floor(100 / n), rest = 100 - base * n;
      st.forEach(function (k, i) { w[k] = base + (i < rest ? 1 : 0); });
      return { list: toList(w), state: 'draft', n: outs.length };
    }
    return { list: toList(u.dna), state: 'draft', n: outs.length };
  }
  function toList(m) { return Object.keys(m || {}).map(function (k) { return { id: k, v: m[k] }; }).sort(function (a, b) { return b.v - a.v; }); }

  /* Badges : conditions visibles, progression calculée */
  function badges(u, outs, tr) {
    var D_ = D();
    var hasMut = outs.some(function (o) { return !!o.parent; });
    var maxSurv = outs.reduce(function (m, o) { var i = o.parent ? D_.inheritance(o) : null; return Math.max(m, i ? i.survived : 0); }, 0);
    var drop = outs.some(function (o) { return o.mode === 'drop' || o.code === D_.drop.id; });
    var duel = u.isMe ? ((M.state.duel && M.state.duel.done) || 0) : (M.hash(u.handle + 'du') % 3 ? 10 : 6);
    var guess = u.isMe ? ((M.state.guess && M.state.guess.best) || 0) : (M.hash(u.handle + 'gs') % 2 ? 4 : 3);
    var g0 = outs.filter(function (o) { return o.gen === 0; }).reduce(function (m, o) { return Math.max(m, o.children || 0); }, 0);
    var lab = {}; D_.badges.forEach(function (b) { lab[b.id] = b; });
    return [
      { b: lab.first_mutation, cond: 'Publier une mutation : garder une pièce d’une tenue et changer le reste.', v: hasMut ? 1 : 0, max: 1 },
      { b: lab.drop_player, cond: 'Jouer un Daily Drop avec la pièce imposée du jour.', v: drop ? 1 : 0, max: 1 },
      { b: lab.survivor, cond: 'Porter une pièce héritée qui survit 3 générations d’affilée.', v: Math.min(3, maxSurv), max: 3 },
      { b: lab.duelist, cond: 'Trancher 10 Swipe Duels.', v: Math.min(10, duel), max: 10 },
      { b: lab.genealogist, cond: 'Faire 4/5 ou plus à « Devine l’ancêtre ».', v: Math.min(4, guess), max: 4 },
      { b: { id: 'patient_zero', label: 'Patient Zéro', code: 'B-02' }, cond: 'Une de tes G0 atteint 10 descendants.', v: Math.min(10, g0), max: 10 },
      { b: { id: 'passport', label: 'Passeport', code: 'B-05' }, cond: 'Tes tenues sont mutées dans 5 pays.', v: Math.min(5, tr.countries.length), max: 5 }
    ].filter(function (x) { return x.b; });
  }

  /* ------------------------------------------------------------------ fragments */
  function fitThumb(o, extra) {
    var t = target(o);
    return '<button class="pf-thumb' + (extra || '') + '" type="button" ' + goAttrs(t) + ' aria-label="' + M.h((o.caption || 'Tenue') + ' · ' + o.code + ' G' + o.gen + (t.go === 'lineage' ? ' — ouvrir la lignée' : t.go === 'battle' ? ' — ouvrir la Battle' : ' — voir dans le feed')) + '">' +
      M.renderOutfit(o, { mode: 'thumb' }) +
      '<span class="pf-thumb__g">G' + o.gen + '</span>' +
      (o.inherited ? '<span class="pf-thumb__inh" aria-hidden="true">1</span>' : '') +
    '</button>';
  }
  function sectionHead(k, t, right) {
    return '<div class="pf-sh"><span class="label label--sm">' + M.h(k) + '</span><h2 class="pf-sh__t">' + M.h(t) + '</h2>' + (right || '') + '</div>';
  }

  function cover(u, outs, me) {
    var feat = outs.filter(function (o) { return o.featured; })[0] || outs.slice().sort(function (a, b) { return (b.likes || 0) - (a.likes || 0); })[0];
    var top = me
      ? '<span class="grow"></span><button class="ibtn pf-cov__ib" type="button" data-pf="notifs" aria-label="Notifications">' + M.icon('bell') + '<i class="pf-dot" aria-hidden="true"></i></button>' +
        '<button class="ibtn pf-cov__ib" type="button" data-pf="settings" aria-label="Réglages">' + M.icon('settings') + '</button>'
      : '<button class="ibtn pf-cov__ib" type="button" data-back aria-label="Retour">' + M.icon('back') + '</button><span class="grow"></span>' +
        '<button class="ibtn pf-cov__ib" type="button" data-pf="share" aria-label="Partager le profil">' + M.icon('share') + '</button>' +
        '<button class="ibtn pf-cov__ib" type="button" data-pf="more" aria-label="Plus d’options : signaler, bloquer">' + M.icon('more') + '</button>';
    var r = rankOf(u.level);
    var issue = pad(M.hash(u.handle) % 90 + 10, 3);
    var photo = feat
      ? '<button class="pf-cov__photo" type="button" ' + goAttrs(target(feat)) + ' aria-label="Tenue en couverture : ' + M.h(feat.caption || '') + '">' + M.renderOutfit(feat, { mode: 'flatlay', full: true }) + '</button>'
      : '<div class="pf-cov__photo pf-cov__photo--empty">' + M.renderOutfit({ id: 'empty', items: [], floor: 'concrete' }, { mode: 'flatlay', full: true }) +
          (me ? '<div class="pf-cov__slot"><span class="pf-cov__frame" aria-hidden="true">' + M.icon('plus', { size: 28 }) + '</span>' +
            '<span class="pf-cov__wait label label--sm">Spécimen 001 · en attente<br>Ta première tenue fera la couverture</span>' +
            '<button class="btn btn--primary btn--sm" type="button" data-go="mutate" data-params=\'{"drop":true}\'>' + M.icon('bolt') + 'Jouer le Daily Drop</button></div>'
            : '<span class="pf-cov__wait label">Aucune tenue publiée</span>') + '</div>';
    return '<header class="pf-cov">' + photo +
      '<div class="pf-cov__bar">' + top + '</div>' +
      '<div class="pf-cov__mast" aria-hidden="true"><b>MUTATION</b><span class="label label--sm">Dossier styliste · N° ' + issue + ' · ' + M.h(M.fmt.date(new Date().toISOString(), 'short')) + '</span></div>' +
      (feat ? '<span class="pf-cov__side label label--sm" aria-hidden="true">SPÉCIMEN ' + M.h(feat.code) + '·G' + feat.gen + (feat.city && (u.showCity || !u.isMe) ? ' · ' + M.h(feat.city).toUpperCase() : '') + '</span>' : '') +
      '<div class="pf-cov__id">' +
        (u.noPseudo
          ? '<span class="pf-av pf-av--none" aria-hidden="true">@</span>'
          : '<span class="pf-av' + (u.official ? ' pf-av--acc' : '') + '" aria-hidden="true">' + M.h(u.initials) + '</span>') +
        '<div class="grow">' +
          '<p class="pf-rank label"><span class="pf-rank__lv t-num">NIV. ' + pad(u.level) + '</span><i></i>' + M.h(r.n) + '</p>' +
          (u.noPseudo ? '<h1 class="pf-handle pf-handle--none">Ton labo</h1>' : '<h1 class="pf-handle"><span class="pf-handle__at" aria-hidden="true">@</span>' + M.h(u.handle) + '</h1>') +
        '</div>' +
      '</div>' +
    '</header>';
  }

  function identity(u, me, inf) {
    var city = u.city && u.showCity ? '<span class="pf-city">' + M.icon('pin', { size: 14 }) + M.h(u.city) + '</span>' : '';
    var calm = !!prefs().calm;
    var followed = !me && M.has('follows', u.handle);
    var acts = me
      ? (u.noPseudo
          ? '<button class="btn btn--primary" type="button" data-pf="edit">' + M.icon('plus', { size: 18 }) + 'Choisir mon pseudo</button><button class="btn btn--secondary" type="button" data-pf="share">' + M.icon('share', { size: 18 }) + 'Partager mon profil</button>'
          : '<button class="btn btn--secondary" type="button" data-pf="share">' + M.icon('share', { size: 18 }) + 'Partager mon profil</button><button class="btn btn--secondary" type="button" data-pf="edit">Modifier</button>')
      : '<button class="btn ' + (followed ? 'btn--secondary' : 'btn--primary') + ' pf-follow" type="button" data-pf="follow" aria-pressed="' + followed + '">' + (followed ? M.icon('check') + 'Abonné' : M.icon('plus') + 'Suivre') + '</button>' +
        '<button class="btn btn--secondary" type="button" data-go="arena">Défier en Battle</button>';
    function stat(k, v, raw) { return '<div class="pf-stat"><dd class="t-num">' + v + '</dd><dt class="label label--sm">' + k + '</dt></div>'; }
    var outsN = outfitsOf(u).length;
    return '<section class="pf-idn">' +
      (u.name && !me ? '<p class="pf-name">' + M.h(u.name) + (u.official ? ' <span class="label label--solid">Officiel</span>' : '') + '</p>' : '') +
      '<p class="pf-bio t-ed">' + (u.bio ? M.h(u.bio) : '<span class="t-2">Pas encore de bio.</span>') + '</p>' + city +
      '<div class="pf-acts">' + acts + '</div>' +
      '<dl class="pf-stats">' +
        stat('Abonnés', calm ? '—' : M.fmt(u.followers || 0)) +
        stat('Abonnements', calm ? '—' : M.fmt(u.following || 0)) +
        stat('Créations', outsN) +
        stat('Influence', '<button class="pf-inf-link" type="button" data-pf="why">' + infTxt(inf) + '<span class="sr"> — comment ça marche ?</span><i aria-hidden="true">?</i></button>') +
      '</dl>' +
      (calm ? '<p class="label label--sm pf-calm">Mode calme · compteurs masqués</p>' : '') +
    '</section>';
  }

  function levelBlock(u) {
    var r = rankOf(u.level), lv = u.level, bar, k;
    var nx = RANKS.filter(function (x) { return x.from > lv; })[0];
    if (u.isMe) {
      var L = D().levels, xp = M.state.xp || 0, lo = L[lv - 1] || 0, hi = L[lv];
      bar = hi ? M.clamp((xp - lo) / (hi - lo), 0, 1) : 1;
      k = '<b class="t-num">' + M.fmt.int(xp) + ' XP</b>' + (hi ? ' · encore ' + M.fmt.int(hi - xp) + ' pour le niveau ' + pad(lv + 1) : '');
    } else {
      bar = Math.min(1, (lv - r.from + 0.5) / 10); k = 'Niveau ' + pad(lv);
    }
    var pctv = Math.round(bar * 100);
    return '<section class="pf-lvl">' +
      '<div class="pf-lvl__top"><span class="pf-lvl__n t-num">' + pad(lv) + '</span><div class="grow"><p class="pf-lvl__r">' + M.h(r.n) + '</p><p class="pf-lvl__k">' + k + '</p></div></div>' +
      '<div class="progress pf-lvl__bar' + (pctv ? '' : ' is-zero') + '" role="progressbar" aria-label="Progression vers le niveau suivant" aria-valuemin="0" aria-valuemax="100" aria-valuenow="' + pctv + '"><i style="--v:' + pctv + '%"></i></div>' +
      (nx ? '<p class="pf-lvl__next">Prochain rang : <b>' + M.h(nx.n) + '</b> au niveau ' + pad(nx.from) + '</p>' : '') +
    '</section>';
  }

  function panelLab(u, outs, inf, tr) {
    var d = dna(u, outs);
    var dnaRows = d.list.slice(0, 5).map(function (x, i) {
      var uni = D().universe(x.id) || { label: x.id, code: x.id.slice(0, 3).toUpperCase() };
      return '<li class="pf-dna__r"><span class="pf-dna__i label label--sm t-num">' + pad(i + 1) + '</span><span class="pf-dna__c label label--sm">' + M.h(uni.code) + '</span>' +
        '<span class="pf-dna__n">' + M.h(uni.label) + '</span><span class="pf-dna__v t-num">' + x.v + '<small> %</small></span>' +
        '<span class="pf-dna__bar" aria-hidden="true"><i style="width:' + x.v + '%"></i></span></li>';
    }).join('');
    var dnaHead = d.state === 'draft'
      ? '<p class="pf-note label label--sm">ADN provisoire · d’après tes échantillons · définitif à 3 créations (' + d.n + '/3)</p>'
      : '<p class="pf-note label label--sm">Calculé sur ' + (u.isMe ? outs.length : 'toutes les') + ' créations publiées</p>';

    var bp = tr.best ? D().piece(tr.best) : null;
    var trans = '<div class="pf-tr">' +
      '<div class="pf-tr__c"><dd class="t-num">' + M.fmt(tr.generated) + '</dd><dt class="label label--sm">Mutations générées</dt></div>' +
      '<div class="pf-tr__c"><dd class="t-num">' + tr.countries.length + '</dd><dt class="label label--sm">Pays atteints</dt>' + (tr.countries.length ? '<p class="pf-tr__cc label label--sm">' + tr.countries.map(M.h).join(' · ') + '</p>' : '') + '</div>' +
      '</div>' +
      (bp ? '<button class="pf-tr__best" type="button" data-go="passport" data-params=\'' + M.h(JSON.stringify({ id: bp.id })) + '\'>' +
        '<span class="piece-tile"><span class="pc">' + M.pieceImg(bp.id, { decorative: true }) + '</span></span>' +
        '<span class="grow"><span class="label label--sm">Pièce la plus transmise</span><b>' + M.h(bp.name) + '</b><span class="pf-tr__meta">' + M.inhTag(1) + '<span class="label label--sm">' + tr.bestCount + ' transmission' + (tr.bestCount > 1 ? 's' : '') + ' · survit ' + tr.bestSurv + ' gén.</span></span></span>' +
        '<span class="pf-go">Passeport ' + M.icon('arrowR', { size: 16 }) + '</span></button>'
        : '<p class="pf-empty-line">Aucune pièce transmise pour l’instant. Quand quelqu’un garde une de tes pièces, elle apparaît ici avec son passeport.</p>');

    var weakest = ['I', 'M', 'P', 'O'].sort(function (a, b) { return inf.parts[a] - inf.parts[b]; })[0];
    var WN = { I: 'Inspirés', M: 'Mutations', P: 'Profondeur', O: 'Originalité' };
    return '<div class="pf-panel" role="tabpanel" id="pf-p-lab" aria-labelledby="pf-t-lab">' +
      (u.isMe && !outs.length ? starter() : '') +
      '<section class="pf-sec">' + sectionHead('Fig. 01', 'ADN stylistique') + dnaHead + '<ol class="pf-dna">' + dnaRows + '</ol></section>' +
      '<section class="pf-sec pf-inf">' + sectionHead('Fig. 02', 'Influence') +
        '<div class="pf-inf__row"><span class="pf-inf__n t-num' + (inf.score == null ? ' is-off' : '') + '">' + infTxt(inf) + '</span><span class="pf-inf__max label">/ 1000</span>' +
        '<button class="btn btn--tertiary pf-inf__why" type="button" data-pf="why">Comment ça marche ?</button></div>' +
        '<ul class="pf-gauges">' + ['I', 'M', 'P', 'O'].map(function (k) {
          return '<li' + (k === weakest ? ' class="is-weak"' : '') + '><span class="label label--sm">' + WN[k] + '</span><span class="pf-g"><i style="width:' + Math.round(inf.parts[k] * 100) + '%"></i></span><span class="label label--sm t-num">' + Math.round(inf.parts[k] * 100) + '</span></li>';
        }).join('') + '</ul>' +
        '<p class="pf-note">' + (inf.score == null ? (u.isMe ? 'Ton Influence s’allume quand quelqu’un mute une de tes tenues. Les likes ne comptent pas.' : 'Personne n’a encore muté ses tenues.') : 'Les likes ne comptent pas. Être muté par des inconnus, si.') + '</p>' +
      '</section>' +
      '<section class="pf-sec">' + sectionHead('Fig. 03', 'Transmission') + trans + '</section>' +
    '</div>';
  }

  /* Profil « toi » vide : protocole de départ (3 étapes, état réel) pour donner envie de créer */
  function starter() {
    var steps = [
      { ok: (M.state.styles || []).length >= 3, k: 'Calibrer', t: 'Choisir 3 échantillons', s: 'Ton ADN de départ et ton feed.', cta: '<button class="pf-st__go" type="button" data-go="onboarding">' + ((M.state.styles || []).length >= 3 ? 'Refaire' : 'Choisir') + '</button>' },
      { ok: false, k: 'Create', t: 'Publier ta première tenue', s: 'Le Drop du jour impose le bombers orange : compose le reste.', cta: '<button class="pf-st__go is-acc" type="button" data-go="mutate" data-params=\'{"drop":true}\'>Jouer</button>' },
      { ok: false, k: 'Mutate', t: 'Muter une tenue du feed', s: 'Garde une pièce, change tout le reste : tu deviens la génération suivante.', cta: '<button class="pf-st__go" type="button" data-go="mutate">Muter</button>' },
      { ok: false, k: 'Influence', t: 'Être muté par un inconnu', s: 'Ton score d’Influence s’allume à la première G1 née de toi.', cta: '' }
    ];
    var done = steps.filter(function (x) { return x.ok; }).length;
    return '<section class="pf-sec pf-st">' +
      sectionHead('Protocole de départ', 'Ton labo est prêt', '<span class="label label--sm t-num"><b class="t-acc">' + done + '</b> / ' + steps.length + '</span>') +
      '<div class="progress progress--seg pf-st__seg" aria-hidden="true">' + steps.map(function (x) { return '<b' + (x.ok ? ' class="is-on"' : '') + '></b>'; }).join('') + '</div>' +
      '<ol class="pf-st__l">' + steps.map(function (x, i) {
        return '<li class="' + (x.ok ? 'is-ok' : '') + '"><span class="pf-st__n t-num" aria-hidden="true">' + (x.ok ? M.icon('check', { size: 16, stroke: 2.6 }) : pad(i + 1)) + '</span>' +
          '<span class="grow"><span class="label label--sm">' + M.h(x.k) + (x.ok ? ' · fait' : '') + '</span><b>' + M.h(x.t) + '</b><small>' + M.h(x.s) + '</small></span>' + (x.ok && i ? '' : x.cta) + '</li>';
      }).join('') + '</ol>' +
    '</section>';
  }

  function panelFits(u, outs) {
    var best = outs.filter(function (o) { return o.mode !== 'battle'; }).slice().sort(function (a, b) { return (b.likes || 0) - (a.likes || 0); }).slice(0, 3);
    var bestHtml;
    if (!best.length) {
      bestHtml = M.empty({ k: 'Planche vide', t: u.isMe ? 'Pas encore de création' : 'Aucune tenue publiée', p: u.isMe ? 'Mute une tenue du feed : garde une pièce, change le reste. Elle apparaîtra ici.' : 'Ce styliste n’a encore rien publié.',
        cta: u.isMe ? '<div class="pf-acts"><button class="btn btn--primary" type="button" data-go="mutate">' + M.icon('mutate') + 'Muter une tenue</button><button class="btn btn--secondary" type="button" data-go="create">Créer</button></div>' : '' });
    } else {
      var hidden = prefs().hideLikes && u.isMe;
      bestHtml = '<div class="pf-best">' + best.map(function (o, i) {
        var t = target(o);
        return '<button class="pf-best__i' + (i === 0 ? ' is-lead' : '') + '" type="button" ' + goAttrs(t) + '>' +
          M.renderOutfit(o, { mode: i === 0 ? 'card' : 'thumb' }) +
          '<span class="pf-best__cap"><span class="label label--sm t-num">N° ' + pad(i + 1) + ' · ' + M.h(o.code) + '·G' + o.gen + '</span>' +
          (i === 0 ? '<span class="t-ed">' + M.h(o.caption || '') + '</span>' : '') +
          '<span class="label label--sm">' + (hidden ? '' : M.fmt(o.likes || 0) + ' J’AIME · ') + M.fmt(o.children || 0) + ' MUTATIONS</span></span></button>';
      }).join('') + '</div>';
    }
    var hist = outs.map(function (o) {
      var par = o.parent ? D().outfit(o.parent) : null, inh = o.inherited ? D().piece(o.inherited) : null;
      var line = par && inh
        ? 'A gardé <b>' + M.h(inh.name.toLowerCase()) + '</b> de @' + M.h(par.author)
        : o.mode === 'drop' ? 'Daily Drop · pièce imposée : ' + M.h((D().piece(M.data.drop.piece) || {}).name || '') : 'Création originale · ancêtre de ' + M.fmt(o.children || 0) + ' tenues';
      var t = target(o);
      return '<li><button class="pf-hist__r" type="button" ' + goAttrs(t) + '>' +
        '<span class="pf-hist__th">' + M.renderOutfit(o, { mode: 'thumb' }) + '</span>' +
        '<span class="grow"><span class="pf-hist__k"><span class="pf-hist__code t-num">' + M.h(o.code) + '</span><span class="pf-hist__g' + (o.parent ? ' is-mut' : '') + '">G' + o.gen + '</span><span class="label label--sm t-num">' + M.h(M.fmt.date(o.date, 'short')) + '</span></span>' +
        '<span class="pf-hist__l">' + line + '</span></span>' +
        '<span class="pf-hist__go label label--sm">' + (t.go === 'lineage' ? 'Lignée' : t.go === 'battle' ? 'Battle' : 'Feed') + M.icon('arrowR', { size: 14 }) + '</span></button></li>';
    }).join('');
    return '<div class="pf-panel" role="tabpanel" id="pf-p-fits" aria-labelledby="pf-t-fits">' +
      '<section class="pf-sec">' + sectionHead('Sélection', 'Meilleures créations') + bestHtml + '</section>' +
      (outs.length ? '<section class="pf-sec">' + sectionHead('Registre', 'Historique des mutations', '<span class="label label--sm t-num">' + outs.length + ' entrée' + (outs.length > 1 ? 's' : '') + '</span>') + '<ol class="pf-hist">' + hist + '</ol></section>' : '') +
    '</div>';
  }

  function panelBadges(list) {
    var got = list.filter(function (x) { return x.v >= x.max; }).length;
    return '<div class="pf-panel" role="tabpanel" id="pf-p-badges" aria-labelledby="pf-t-badges">' +
      '<section class="pf-sec">' + sectionHead('Collection', 'Badges', '<span class="label label--sm t-num"><b class="t-acc">' + got + '</b> / ' + list.length + '</span>') +
      '<p class="pf-note label label--sm">Aucun badge de présence. Uniquement de la création.</p>' +
      '<ul class="pf-badges">' + list.map(function (x) {
        var ok = x.v >= x.max;
        return '<li class="pf-bd' + (ok ? ' is-on' : '') + '">' +
          '<span class="pf-bd__seal" aria-hidden="true"><span class="label label--sm">' + M.h(x.b.code) + '</span>' + (ok ? M.icon('check', { size: 22, stroke: 2.4 }) : M.icon('lock', { size: 18 })) + '</span>' +
          '<span class="grow"><b class="pf-bd__n">' + M.h(x.b.label) + '</b><span class="pf-bd__c">' + M.h(x.cond) + '</span>' +
          '<span class="pf-bd__p"><span class="progress"><i style="--v:' + Math.round(x.v / x.max * 100) + '%"></i></span><span class="label label--sm t-num">' + (ok ? 'Obtenu' : x.v + ' / ' + x.max) + '</span></span></span>' +
        '</li>';
      }).join('') + '</ul></section></div>';
  }

  function panelCloset(u, outs) {
    var ids = [];
    outs.forEach(function (o) { D().ids(o).forEach(function (id) { if (ids.indexOf(id) < 0) ids.push(id); }); });
    if (u.isMe) Object.keys(M.state.savedPieces || {}).forEach(function (id) { if (ids.indexOf(id) < 0 && D().piece(id)) ids.push(id); });
    var closet = ids.length
      ? '<ul class="pf-closet">' + ids.map(function (id, i) {
          var p = D().piece(id); if (!p) return '';
          return '<li><button class="pf-pc" type="button" data-go="piece" data-params=\'' + M.h(JSON.stringify({ id: id })) + '\' aria-label="' + M.h(p.name) + ' — fiche pièce">' +
            '<span class="piece-tile"><span class="pc">' + M.pieceImg(id, { decorative: true }) + '</span><span class="pf-pc__n label label--sm t-num">' + pad(i + 1) + '</span></span>' +
            '<span class="pf-pc__t">' + M.h(p.name) + '</span><span class="label label--sm">' + M.h((D().category(p.cat) || {}).label || p.cat) + '</span></button></li>';
        }).join('') + '</ul>'
      : M.empty({ k: 'Dressing vide', t: 'Rien encore', p: 'Les pièces de tes tenues et celles que tu enregistres dans Explore arrivent ici.', cta: '<button class="btn btn--secondary" type="button" data-go="explore">Explorer les pièces</button>' });

    var cols = [];
    if (u.isMe) {
      var saved = Object.keys(M.state.saves || {}).map(function (id) { return D().outfit(id); }).filter(Boolean);
      cols.push({ key: 'saves', title: 'Tenues enregistrées', sub: 'Privé', items: saved });
      var codes = {}; outs.forEach(function (o) { codes[o.code] = 1; });
      Object.keys(codes).forEach(function (c) { cols.push({ key: 'code:' + c, title: (D().lineages[c] ? D().lineages[c].title : c === D().drop.id ? 'Daily Drop du ' + M.fmt.date(D().drop.date) : 'Lignée ' + c), sub: c, items: D().lineageNodes(c).slice(0, 6), code: c }); });
    } else {
      var byCode = {};
      outs.forEach(function (o) { (byCode[o.code] = byCode[o.code] || []).push(o); });
      Object.keys(byCode).forEach(function (c) {
        var L = D().lineages[c];
        cols.push({ key: 'code:' + c, title: L ? L.title : (c.indexOf('DROP') === 0 ? 'Daily Drops' : 'Créations originales'), sub: c, items: D().lineageNodes(c).slice(0, 6), code: c });
      });
    }
    var colHtml = cols.length ? '<ul class="pf-cols">' + cols.map(function (c) {
      var th = c.items.slice(0, 3).map(function (o) { return '<span>' + M.renderOutfit(o, { mode: 'thumb' }) + '</span>'; }).join('') || '<span class="pf-cols__none">' + M.icon('save') + '</span>';
      return '<li><button class="pf-col" type="button" data-pf="col" data-key="' + M.h(c.key) + '"><span class="pf-col__th">' + th + '</span>' +
        '<span class="grow"><b>' + M.h(c.title) + '</b><span class="label label--sm">' + M.h(c.sub) + ' · ' + c.items.length + ' tenue' + (c.items.length > 1 ? 's' : '') + '</span></span>' + M.icon('arrowR', { size: 18 }) + '</button></li>';
    }).join('') + '</ul>' : '';
    S.cols = cols;
    return '<div class="pf-panel" role="tabpanel" id="pf-p-closet" aria-labelledby="pf-t-closet">' +
      '<section class="pf-sec">' + sectionHead('Inventaire', 'Dressing', '<span class="label label--sm t-num">' + ids.length + ' pièces</span>') + closet + '</section>' +
      (colHtml ? '<section class="pf-sec">' + sectionHead('Archives', 'Collections') + colHtml + '</section>' : '') +
    '</div>';
  }

  var S = { cols: [] };

  /* ------------------------------------------------------------------ rendu */
  function render(route, params) {
    var me = route === 'profile' || isMeHandle(params.handle || '');
    var handle = me ? 'toi' : (params.handle || lastHandle || 'nadia.wav');
    if (!me) lastHandle = handle;
    var u = userFor(handle, me);
    if (!u) return '<div class="scr-pad">' + M.topbar('Styliste') + M.empty({ k: 'Introuvable', t: '@' + handle, p: 'Ce profil n’existe pas ou a été supprimé.', cta: '<button class="btn btn--secondary" type="button" data-back>Retour</button>' }) + '</div>';
    S.u = u;
    if (!me && blockedMap()[u.handle]) {
      return '<div class="pf pf--blocked">' + M.topbar('@' + u.handle) +
        M.empty({ k: 'Compte bloqué', t: 'Tu as bloqué @' + u.handle, p: 'Vous ne voyez plus vos tenues respectives et @' + u.handle + ' ne peut plus muter les tiennes.', cta: '<button class="btn btn--secondary" type="button" data-pf="unblock">Débloquer</button>' }) +
        '<p class="demo-mark pf-demo">' + M.h(M.data.label) + '</p></div>';
    }
    var outs = outfitsOf(u);
    var inf = influence(u, outs), tr = transmission(u, outs);
    S.inf = inf;
    var tab = tabMem[route] || 'lab';
    var panels = { lab: panelLab(u, outs, inf, tr), fits: panelFits(u, outs), badges: panelBadges(badges(u, outs, tr)), closet: panelCloset(u, outs) };
    return '<div class="pf" data-route="' + route + '">' +
      cover(u, outs, me) +
      identity(u, me, inf) +
      levelBlock(u) +
      '<nav class="tabs tabs--mono pf-tabs" role="tablist" aria-label="Sections du profil">' + TABS.map(function (t) {
        return '<button class="tabs__t" type="button" role="tab" id="pf-t-' + t.id + '" aria-controls="pf-p-' + t.id + '" aria-selected="' + (t.id === tab) + '" tabindex="' + (t.id === tab ? 0 : -1) + '" data-pf-tab="' + t.id + '">' + t.label + '</button>';
      }).join('') + '</nav>' +
      '<div class="pf-panels">' + TABS.map(function (t) { return panels[t.id].replace('class="pf-panel"', 'class="pf-panel"' + (t.id === tab ? '' : ' hidden')); }).join('') + '</div>' +
      '<p class="demo-mark pf-demo">' + M.h(M.data.label) + '</p>' +
    '</div>';
  }

  /* ------------------------------------------------------------------ feuilles */
  function sheetWhy() {
    var inf = S.inf, u = S.u;
    var rows = [
      { k: 'I', n: 'Inspirés', d: 'Le nombre de stylistes différents qui ont muté une de tes tenues. C’est ce qui compte le plus.', raw: M.fmt.int(inf.raw.I) + ' styliste' + (inf.raw.I > 1 ? 's' : '') },
      { k: 'M', n: 'Mutations', d: 'Toutes les tenues nées des tiennes, même loin dans l’arbre.', raw: M.fmt.int(inf.raw.M) + ' tenue' + (inf.raw.M > 1 ? 's' : '') },
      { k: 'O', n: 'Originalité', d: 'Des associations que personne n’avait tentées, et des pièces que tu lances et que d’autres reprennent.', raw: Math.round(inf.raw.O * 100) + ' / 100' },
      { k: 'P', n: 'Profondeur', d: 'Jusqu’où va ta lignée la plus longue.', raw: inf.raw.P + ' génération' + (inf.raw.P > 1 ? 's' : '') }
    ];
    var weakest = rows.slice().sort(function (a, b) { return inf.parts[a.k] - inf.parts[b.k]; })[0];
    var off = inf.score == null;
    var body = '<div class="pf-why">' +
      '<div class="pf-why__top"><span class="pf-inf__n t-num' + (off ? ' is-off' : '') + '">' + infTxt(inf) + '</span><span class="label">' + (u.isMe ? 'Ton' : 'Son') + ' Influence / 1000</span></div>' +
      '<p class="pf-why__lead">L’Influence mesure ce que ' + (u.isMe ? 'tes tenues font' : 'ses tenues font') + ' vivre aux autres, pas ta popularité. Les likes et les abonnés ne comptent pas.</p>' +
      (off ? '<p class="pf-why__lever"><span class="label label--acc">Pour l’allumer</span> Publie une tenue avec une pièce forte et un reste simple : c’est ce qu’on a le plus envie de muter.</p>' : '') +
      '<ul class="pf-why__rows">' + rows.map(function (r) {
        return '<li><div class="pf-why__h"><b>' + r.n + '</b><span class="label t-num">' + M.h(r.raw) + '</span></div>' +
          '<p>' + r.d + '</p>' +
          '<div class="pf-why__g"><span class="pf-g"><i style="width:' + Math.round(inf.parts[r.k] * 100) + '%"></i></span><span class="label t-num">' + Math.round(inf.parts[r.k] * 100) + ' / 100</span></div></li>';
      }).join('') + '</ul>' +
      '<div class="pf-why__f"><p class="label">Comment on calcule</p>' +
        '<p class="pf-why__s">Les inspirés pèsent le plus, puis les mutations, l’originalité et la profondeur. Plus ' + (u.isMe ? 'tes' : 'ses') + ' inspirés viennent de cercles différents, plus le score monte. Tout se compte sur les 90 derniers jours, et se muter entre amis rapporte peu.</p></div>' +
      (off ? '' : '<p class="pf-why__lever"><span class="label label--acc">Ton levier</span> ' + M.h(weakest.n) + ' est ton point le plus faible. ' +
        ({ I: 'Publie des tenues faciles à reprendre : une pièce forte, le reste neutre.', M: 'Fais vivre une tenue jusqu’à G3 : chaque génération compte.', P: 'Mute les branches qui avancent déjà dans une lignée.', O: 'Ose une association que personne n’a tentée.' })[weakest.k] + '</p>') +
      '<p class="demo-mark">' + M.h(M.data.label) + '</p></div>';
    M.sheet({ title: 'Ton Influence'.replace('Ton', u.isMe ? 'Ton' : 'Son'), body: body });
  }

  function swRow(key, title, sub, on) {
    return '<button class="pf-sw" type="button" role="switch" aria-checked="' + !!on + '" data-sw="' + key + '"><span class="grow"><b>' + M.h(title) + '</b>' + (sub ? '<small>' + M.h(sub) + '</small>' : '') + '</span><i aria-hidden="true"></i></button>';
  }
  function sheetSettings() {
    var p = prefs(), n = notif(), bl = Object.keys(blockedMap());
    var body = '<div class="pf-set">' +
      '<p class="pf-set__h label label--sm">Notifications</p>' +
      swRow('notif.mutations', 'Quand on mute mes tenues', 'Le moment où ta création vit sans toi.', n.mutations) +
      swRow('notif.drop', 'Daily Drop', 'Une fois par jour, à l’ouverture du Drop.', n.drop) +
      swRow('notif.follows', 'Nouveaux abonnés', '', n.follows) +
      swRow('notif.battles', 'Battles et résultats', 'Début de vote, résultat, revanche.', n.battles) +
      swRow('notif.digest', 'Tout regrouper en un résumé du soir', 'Une seule notification à 19 h.', n.digest) +
      '<p class="pf-set__h label label--sm">Bien-être</p>' +
      swRow('calm', 'Mode calme', 'Masque les compteurs d’abonnés et de likes, regroupe les notifications.', p.calm) +
      '<p class="pf-set__h label label--sm">Accessibilité</p>' +
      swRow('reduceMotion', 'Réduire les animations', 'Transitions et animations coupées dans tout le prototype.', p.reduceMotion) +
      swRow('flash', 'Flash au changement de tenue', 'Le flash blanc du feed et des publications.', p.flash !== false) +
      swRow('haptics', 'Vibrations', '', p.haptics !== false) +
      '<p class="pf-set__h label label--sm">Compte</p>' +
      '<button class="list-btn" type="button" data-pf="edit">' + M.icon('profile') + '<span class="grow">Modifier le profil</span>' + M.icon('arrowR', { size: 16 }) + '</button>' +
      '<button class="list-btn" type="button" data-go="onboarding">' + M.icon('undo') + '<span class="grow">Rejouer l’onboarding</span>' + M.icon('arrowR', { size: 16 }) + '</button>' +
      '<button class="list-btn" type="button" data-pf="blocked">' + M.icon('lock') + '<span class="grow">Comptes bloqués</span><span class="label label--sm t-num">' + bl.length + '</span></button>' +
      '<button class="list-btn pf-danger" type="button" data-pf="reset">' + M.icon('trash') + '<span class="grow">Réinitialiser le prototype</span></button>' +
      (p.minor ? '<p class="pf-note label label--sm">Compte protégé (15–17 ans) : likes masqués, ville cachée.</p>' : '') +
      '<p class="demo-mark pf-demo">' + M.h(M.data.label) + '</p>' +
    '</div>';
    M.sheet({ title: 'Réglages', body: body, onOpen: bindSheet, onClose: function () { if (S.dirty) setTimeout(flushDirty, 340); } });
  }
  /* Re-rendu après un réglage visible (mode calme…) : attendre qu'aucune feuille ne soit ouverte (ex. Réglages → Comptes bloqués). */
  function flushDirty() {
    if (!S.dirty) return;
    var c = M.current(); if (!c || (c.name !== 'profile' && c.name !== 'user')) { S.dirty = false; return; }
    if (M.sheet.isOpen()) { setTimeout(flushDirty, 400); return; }
    S.dirty = false; M.refresh();
  }
  function bindSheet(el) {
    el.addEventListener('click', function (e) {
      var sw = e.target.closest('[data-sw]');
      if (sw) {
        var key = sw.getAttribute('data-sw'), on = sw.getAttribute('aria-checked') !== 'true';
        sw.setAttribute('aria-checked', on); M.haptic(10);
        if (key.indexOf('notif.') === 0) { var nn = notif(); nn[key.slice(6)] = on; setPref({ notif: nn }); }
        else if (key === 'flash' || key === 'haptics') { var o = {}; o[key] = on; setPref(o); }
        else { var o2 = {}; o2[key] = on; setPref(o2); }
        if (key === 'calm' || key === 'reduceMotion') S.dirty = true;
        return;
      }
      var b = e.target.closest('[data-pf]'); if (!b) return;
      handleAction(b.getAttribute('data-pf'), b);
    });
  }
  function sheetEdit() {
    var pm = prefs().me || {}, u = S.u || userFor('toi', true), minor = !!prefs().minor;
    var curPs = myPseudo() || '';
    var body = '<div class="pf-edit">' +
      '<label class="pf-fld"><span class="label">Pseudo</span><span class="pf-fld__ps"><b aria-hidden="true">@</b><input type="text" maxlength="20" autocomplete="off" spellcheck="false" autocapitalize="off" data-f="handle" value="' + M.h(curPs) + '" placeholder="ton.pseudo"></span></label>' +
      '<p class="pf-fld__err label" aria-live="polite">Lettres, chiffres, point · 3 à 20 caractères</p>' +
      '<label class="pf-fld"><span class="label">Bio · 120 caractères</span><textarea maxlength="120" rows="3" data-f="bio">' + M.h(pm.bio != null ? pm.bio : u.bio || '') + '</textarea></label>' +
      '<label class="pf-fld"><span class="label">Ville · facultative</span><input type="text" maxlength="40" data-f="city" value="' + M.h(pm.city != null ? pm.city : '') + '" placeholder="Ex. Lyon"></label>' +
      (minor ? '<p class="pf-note label label--sm">Compte protégé : ta ville n’est jamais affichée.</p>' : swRow('showCity', 'Afficher ma ville sur mon profil', 'Désactivé par défaut.', pm.showCity)) +
    '</div>';
    M.sheet({
      title: 'Modifier le profil', body: body,
      foot: '<button class="btn btn--secondary" type="button" data-sheet-close>Annuler</button><button class="btn btn--primary btn--block" type="button" data-pf-save>Enregistrer</button>',
      onOpen: function (el) {
        var showCity = !!pm.showCity;
        el.addEventListener('click', function (e) {
          var sw = e.target.closest('[data-sw]'); if (sw) { showCity = sw.getAttribute('aria-checked') !== 'true'; sw.setAttribute('aria-checked', showCity); return; }
          if (e.target.closest('[data-pf-save]')) {
            var bio = el.querySelector('[data-f="bio"]').value.trim(), city = el.querySelector('[data-f="city"]').value.trim();
            var hin = el.querySelector('[data-f="handle"]'), err = el.querySelector('.pf-fld__err');
            var hv = (hin.value || '').trim().replace(/^@/, '').toLowerCase();
            if (hv || curPs) {
              if (!/^[a-z0-9.]{3,20}$/.test(hv)) { err.textContent = 'Pseudo invalide : 3 à 20 lettres, chiffres ou points.'; err.classList.add('label--red'); hin.focus(); return; }
              if (hv !== curPs && M.data.user(hv) && hv !== 'toi') { err.textContent = '@' + hv + ' est déjà pris. Essaie une variante.'; err.classList.add('label--red'); hin.focus(); return; }
            }
            var pm2 = Object.assign({}, prefs().me || {}, { bio: bio, city: city, showCity: showCity && !!city });
            if (hv) pm2.handle = hv;
            setPref({ me: pm2 });
            M.sheet.close(); M.toast('Profil mis à jour.', { tone: 'acc' }); M.refresh();
          }
        });
      }
    });
  }
  function sheetMore() {
    var u = S.u;
    var body = '<div class="pf-more">' +
      '<button class="list-btn" type="button" data-pf="share">' + M.icon('copy') + '<span class="grow">Copier le lien du profil</span></button>' +
      '<button class="list-btn" type="button" data-pf="report">' + M.icon('flag') + '<span class="grow">Signaler @' + M.h(u.handle) + '</span></button>' +
      '<button class="list-btn pf-danger" type="button" data-pf="block">' + M.icon('lock') + '<span class="grow">Bloquer @' + M.h(u.handle) + '</span></button>' +
    '</div>';
    M.sheet({ title: '@' + u.handle, body: body, onOpen: bindSheet });
  }
  function sheetReport() {
    var u = S.u, reasons = ['Contenu inapproprié', 'Harcèlement ou moquerie', 'Usurpation d’identité', 'Spam ou faux compte', 'Contrefaçon ou vente', 'Autre chose'];
    M.sheet({
      title: 'Signaler', label: 'Signaler @' + u.handle,
      body: '<p class="pf-note label label--sm">Anonyme · @' + M.h(u.handle) + ' ne saura pas qui l’a signalé.</p>' + reasons.map(function (r) { return '<button class="list-btn" type="button" data-r="' + M.h(r) + '"><span class="grow">' + M.h(r) + '</span>' + M.icon('arrowR', { size: 16 }) + '</button>'; }).join(''),
      onOpen: function (el) {
        el.addEventListener('click', function (e) {
          var b = e.target.closest('[data-r]'); if (!b) return;
          M.sheet.close(); M.haptic(14);
          M.toast('Signalement envoyé. Merci, on regarde sous 24 h.', { action: { label: 'Bloquer aussi', run: function () { sheetBlock(); } }, ms: 4200 });
        });
      }
    });
  }
  function sheetBlock() {
    var u = S.u;
    M.sheet({
      title: 'Bloquer @' + u.handle + ' ?',
      body: '<ul class="pf-bl">' +
        '<li>Vous ne verrez plus vos tenues respectives.</li><li>@' + M.h(u.handle) + ' ne pourra plus muter tes tenues ni te défier.</li><li>Tu te désabonnes automatiquement. Personne n’est prévenu.</li></ul>',
      foot: '<button class="btn btn--secondary" type="button" data-sheet-close>Annuler</button><button class="btn btn--danger btn--block" type="button" data-pf-block>Bloquer</button>',
      onOpen: function (el) {
        el.querySelector('[data-pf-block]').addEventListener('click', function () {
          var bl = Object.assign({}, blockedMap()); bl[u.handle] = true;
          setPref({ blocked: bl });
          if (M.has('follows', u.handle)) M.toggle('follows', u.handle);
          M.sheet.close(); M.toast('@' + u.handle + ' est bloqué.', { action: { label: 'Annuler', run: function () { unblock(u.handle); } } });
          M.refresh();
        });
      }
    });
  }
  function unblock(h) { var bl = Object.assign({}, blockedMap()); delete bl[h]; setPref({ blocked: bl }); M.refresh(); }
  function sheetBlocked() {
    var bl = Object.keys(blockedMap());
    M.sheet({
      title: 'Comptes bloqués',
      body: bl.length ? bl.map(function (h) { return '<div class="pf-blr">' + M.avatar(h, 'sm') + '<span class="grow">@' + M.h(h) + '</span><button class="btn btn--secondary btn--sm" type="button" data-unb="' + M.h(h) + '">Débloquer</button></div>'; }).join('') : '<p class="pf-empty-line">Aucun compte bloqué.</p>',
      onOpen: function (el) {
        el.addEventListener('click', function (e) {
          var b = e.target.closest('[data-unb]'); if (!b) return;
          var bl2 = Object.assign({}, blockedMap()); delete bl2[b.getAttribute('data-unb')]; setPref({ blocked: bl2 });
          b.closest('.pf-blr').remove(); M.toast('Compte débloqué.');
        });
      }
    });
  }
  function sheetNotifs() {
    var pub = (M.state.published || []).slice(-1)[0];
    var items = [];
    if (pub) items.push({ k: 'Publication', t: 'Ta tenue ' + pub.code + ' · G' + pub.gen + ' est en ligne.', s: 'Si quelqu’un la mute, tu seras prévenu ici.', go: target(pub) });
    items.push({ k: 'Daily Drop', t: 'Le bombers orange est imposé aujourd’hui.', s: M.fmt.int(D().drop.participants) + ' stylistes ont joué.', go: { go: 'feed', params: {} } });
    items.push({ k: 'Lignée', t: '@luz.min a muté une tenue de @nadia.wav : les runners passent en G4.', s: 'MT-7K2Q · Madrid', go: { go: 'lineage', params: { id: 'o_7k2q_g4' } } });
    items.push({ k: 'Battle', t: 'BT-0412 : le vote se termine bientôt.', s: 'Maillot rétro rouge · vote anonyme', go: { go: 'battle', params: { id: 'BT-0412' } } });
    M.sheet({
      title: 'Notifications',
      body: '<ul class="pf-nt">' + items.map(function (n) {
        return '<li><button class="pf-nt__r" type="button" ' + goAttrs(n.go) + '><span class="label label--sm">' + M.h(n.k) + '</span><b>' + M.h(n.t) + '</b><small>' + M.h(n.s) + '</small></button></li>';
      }).join('') + '</ul><p class="demo-mark pf-demo">' + M.h(M.data.label) + '</p>',
      foot: '<button class="btn btn--secondary btn--block" type="button" data-pf="settings">' + M.icon('settings') + 'Régler les notifications</button>',
      onOpen: bindSheet
    });
  }
  function sheetCol(key) {
    var c = (S.cols || []).filter(function (x) { return x.key === key; })[0]; if (!c) return;
    var body = c.items.length
      ? '<div class="pf-colgrid">' + c.items.map(function (o) { return fitThumb(o); }).join('') + '</div>' + (c.code && D().lineages[c.code] ? '<button class="btn btn--secondary btn--block mt-4" type="button" data-go="lineage" data-params=\'' + M.h(JSON.stringify({ code: c.code })) + '\'>' + M.icon('tree') + 'Ouvrir la lignée ' + M.h(c.code) + '</button>' : '')
      : M.empty({ k: 'Vide', t: 'Rien d’enregistré', p: 'Enregistre une tenue depuis le feed : elle arrive ici, en privé.', cta: '<button class="btn btn--secondary" type="button" data-go="feed">Aller au feed</button>' });
    M.sheet({ title: c.title, body: body });
  }
  function share() {
    var u = S.u, wasOpen = M.sheet.isOpen();
    if (wasOpen) M.sheet.close();
    if (!M._fcShare) return;
    var best = outfitsOf(u).slice().sort(function (a, b) { return (b.likes || 0) - (a.likes || 0); })[0];
    var hd = u.isMe ? myPseudo() : u.handle;
    var inf = S.inf;
    setTimeout(function () {
      M._fcShare({
        title: 'Partager', label: u.isMe ? 'Partager mon profil' : 'Partager le profil de @' + u.handle,
        handle: hd, initials: u.initials,
        outfit: best || null,
        kicker: 'Niv. ' + pad(u.level) + ' · ' + rankOf(u.level).n,
        big: hd ? '@' + hd : 'Mon labo',
        sub: inf && inf.score != null ? 'Influence ' + inf.score + ' / 1000 · ' + outfitsOf(u).length + ' création' + (outfitsOf(u).length > 1 ? 's' : '') : 'Viens muter mes tenues.',
        link: 'mutation.app/@' + (hd || 'labo')
      });
    }, wasOpen ? 360 : 0);
  }

  function handleAction(a, b) {
    switch (a) {
      case 'follow': {
        var on = M.toggle('follows', S.u.handle); M.haptic(on ? 16 : 8);
        b.setAttribute('aria-pressed', on);
        b.className = 'btn ' + (on ? 'btn--secondary' : 'btn--primary') + ' pf-follow';
        b.innerHTML = on ? M.icon('check') + 'Abonné' : M.icon('plus') + 'Suivre';
        var dd = M.$('.pf-stat dd', current()); if (dd && !prefs().calm) dd.textContent = M.fmt((M.data.user(S.u.handle).followers || 0) + (on ? 1 : 0));
        M.toast(on ? 'Tu suis @' + S.u.handle + '. Ses tenues arrivent dans « Abonnements ».' : 'Tu ne suis plus @' + S.u.handle + '.', on ? { tone: 'acc' } : {});
        break;
      }
      case 'why': sheetWhy(); break;
      case 'settings': sheetSettings(); break;
      case 'notifs': sheetNotifs(); break;
      case 'edit': sheetEdit(); break;
      case 'share': share(); break;
      case 'more': sheetMore(); break;
      case 'report': sheetReport(); break;
      case 'block': sheetBlock(); break;
      case 'blocked': sheetBlocked(); break;
      case 'unblock': unblock(S.u.handle); M.toast('@' + S.u.handle + ' est débloqué.'); break;
      case 'col': sheetCol(b.getAttribute('data-key')); break;
      case 'reset':
        M.sheet({
          title: 'Réinitialiser ?', body: '<p class="pf-why__lead">Tes choix, tes tenues publiées, ton XP et tes réglages de ce prototype seront effacés. L’onboarding repartira du début.</p>',
          foot: '<button class="btn btn--secondary" type="button" data-sheet-close>Annuler</button><button class="btn btn--danger btn--block" type="button" data-pf-reset>Tout effacer</button>',
          onOpen: function (el) { el.querySelector('[data-pf-reset]').addEventListener('click', function () { M.reset(); try { sessionStorage.clear(); } catch (e) { } M.stack = []; M.go('onboarding', {}, { dir: 'tab' }); }); }
        });
        break;
    }
  }
  function current() { var c = M.current(); return c && c.el; }

  function mount(el, route) {
    S.dirty = false;
    el.addEventListener('click', function (e) {
      var t = e.target.closest('[data-pf-tab]');
      if (t) { selectTab(el, route, t.getAttribute('data-pf-tab'), true); return; }
      var b = e.target.closest('[data-pf]'); if (!b || !el.contains(b)) return;
      handleAction(b.getAttribute('data-pf'), b);
    });
    el.addEventListener('keydown', function (e) {
      var t = e.target.closest('[data-pf-tab]'); if (!t) return;
      var ids = TABS.map(function (x) { return x.id; }), i = ids.indexOf(t.getAttribute('data-pf-tab'));
      if (e.key === 'ArrowRight' || e.key === 'ArrowLeft') {
        e.preventDefault(); var n = ids[(i + (e.key === 'ArrowRight' ? 1 : ids.length - 1)) % ids.length];
        selectTab(el, route, n, true); var nb = el.querySelector('[data-pf-tab="' + n + '"]'); if (nb) nb.focus();
      }
    });
  }
  function selectTab(el, route, id, user) {
    tabMem[route] = id;
    M.$$('[data-pf-tab]', el).forEach(function (b) { var on = b.getAttribute('data-pf-tab') === id; b.setAttribute('aria-selected', on); b.tabIndex = on ? 0 : -1; });
    M.$$('.pf-panel', el).forEach(function (p) { p.hidden = p.id !== 'pf-p-' + id; });
    if (user) {
      M.haptic(6);
      var tabs = el.querySelector('.pf-tabs');
      if (tabs && el.scrollTop > tabs.offsetTop) el.scrollTo({ top: tabs.offsetTop, behavior: 'auto' });
    }
  }
  function unmount() { }

  M.screen('profile', {
    title: 'Profil', nav: 'profile', tabbar: true, scroll: true,
    render: function (p) { return render('profile', p || {}); },
    mount: function (el) { mount(el, 'profile'); },
    unmount: unmount
  });
  M.screen('user', {
    title: 'Profil styliste', nav: 'feed', tabbar: true, scroll: true,
    render: function (p) { return render('user', p || {}); },
    mount: function (el) { mount(el, 'user'); },
    unmount: unmount
  });
})();
