/* ==========================================================================
   js/screens/onboarding.js — ONBOARDING (agent ÉCRANS · onboarding + profil)
   Route #onboarding (nav null, sans tabbar). Lancé au premier démarrage tant que M.state.onboarded est faux,
   rejouable depuis le profil. Étapes internes (pas de routes) :
     splash → promise (carrousel CREATE / MUTATE / INFLUENCE, auto, sautable) → styles (échantillons, min 3)
     → age (refus doux < 15) → tuto (première tenue guidée du Daily Drop, inscription différée) → done (partage) → #feed
   4 écrans avant le tuto.
   Retour / Passer disponibles à chaque étape. Styles : css/onboarding.css (préfixe .ob-).
   ========================================================================== */
(function () {
  'use strict';

  var ORDER = ['splash', 'promise', 'styles', 'age', 'tuto', 'done'];
  var PROG = ['promise', 'styles', 'age', 'tuto'];   // étapes comptées dans la barre
  var SLIDES = ['create', 'mutate', 'influence'];    // promesses fusionnées en un carrousel
  var SLIDE_MS = { create: 3400, mutate: 5400, influence: 3800 };
  var SS_BLOCK = 'mutation.elab.ageblock';

  /* pièce « échantillon » par univers (de préférence avec visuel) */
  var SAMPLE = {
    streetwear: 'hoodie_grey', y2k: 'platform_white', archive: 'cargo_beige', opium: 'coat_wool_grey', skate: 'skate_black',
    workwear: 'jacket_workwear_blue', gorpcore: 'parka_khaki', minimal: 'tee_white_heavy', techwear: 'cargo_tech_grey',
    luxe: 'knit_mohair_cream', oldschool: 'jacket_varsity', football: 'jersey_green_vintage', japan: 'jeans_baggy_raw'
  };
  /* démonstration MUTATE : le cargo ne bouge pas, tout le reste change (G0 → G3) */
  var LOOP = [
    { top: 'jacket_workwear_blue', shoe: 'boot_black', who: 'kofi.fit', city: 'Bruxelles' },
    { top: 'jersey_green_vintage', shoe: 'derby_brown', who: 'tomo.kyoto', city: 'Kyoto' },
    { top: 'hoodie_grey', shoe: 'runner_silver', who: 'nadia.wav', city: 'Lyon' },
    { top: 'bomber_orange', shoe: 'lowtop_white', who: 'luz.min', city: 'Madrid' }
  ];
  /* tutoriel : cases à remplir autour de la pièce imposée du Drop */
  var SLOTS = [
    { id: 'bas', label: 'Bas', req: true, pos: { x: 20, y: 36, w: 52, r: 2, z: 3 }, opts: ['baggy_black', 'cargo_beige', 'jeans_baggy_raw', 'trackpant_black'] },
    { id: 'chaussures', label: 'Chaussures', req: true, pos: { x: 48, y: 68, w: 44, r: -8, z: 5 }, opts: ['lowtop_white', 'runner_silver', 'chunky_grey', 'boot_black'] },
    { id: 'haut', label: 'Haut', req: false, pos: { x: 46, y: 4, w: 48, r: 5, z: 2 }, opts: ['tee_white_heavy', 'hoodie_grey', 'jersey_stripe_blue', 'tee_babytee_silver'] }
  ];
  var DROP_POS = { x: 2, y: 0, w: 58, r: -4, z: 1 };
  var MOIS = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];

  var S = null;           // état local de la session d'onboarding
  var timers = [];
  var root = null;

  function later(fn, ms) { var t = setTimeout(fn, ms); timers.push(t); return t; }
  function every(fn, ms) { var t = setInterval(fn, ms); timers.push(t); return t; }
  function clearTimers() { timers.forEach(function (t) { clearTimeout(t); clearInterval(t); }); timers = []; }
  function blocked() { try { return sessionStorage.getItem(SS_BLOCK) === '1'; } catch (e) { return !!(S && S.blockedMem); } }
  function rm() { return M.reducedMotion() || (M.state.prefs && M.state.prefs.reduceMotion); }

  /* ------------------------------------------------------------------ utilitaires partagés par mes écrans (onboarding, profil, Fit Builder)
     M._fcMe() → pseudo choisi (M.me() du socle s'il existe, sinon prefs.me.handle), ou null s'il n'a pas encore été choisi.
     M._fcInitials(h) → initiales du pseudo (lucas.test → LT).
     M._fcShare(o) → feuille « Partager » avec poster 9:16 (styles .pf-shr dans css/profile.css). Simulation : rien n'est publié. */
  M._fcMe = function () {
    var h = null;
    try {
      var m = typeof M.me === 'function' ? M.me() : M.me;
      h = typeof m === 'string' ? m : (m && m.handle);
    } catch (e) { h = null; }
    if (!h || h === 'toi') h = M.state.prefs && M.state.prefs.me && M.state.prefs.me.handle;
    return h && h !== 'toi' ? String(h).replace(/^@/, '') : null;
  };
  M._fcInitials = function (h) {
    if (!h) return '';
    var seg = String(h).split(/[^a-zA-Z]+/).filter(Boolean);
    var s = seg.length > 1 ? seg[0][0] + seg[1][0] : (seg[0] || String(h)).slice(0, 2);
    return s.toUpperCase();
  };
  M._fcShare = function (o) {
    var hd = o.handle !== undefined ? o.handle : M._fcMe();
    var visual = o.outfit
      ? '<div class="pf-shr__fit">' + M.renderOutfit(o.outfit, { mode: 'card', regs: false }) + '</div>'
      : '<div class="pf-shr__av"><span>' + M.h(o.initials || M._fcInitials(hd) || 'M') + '</span></div>';
    var body = '<div class="pf-shr">' +
      '<div class="pf-shr__poster" role="img" aria-label="' + M.h('Aperçu du poster : ' + (o.big || '') + ' ' + (o.sub || '')) + '">' +
        '<p class="pf-shr__top"><b>MUTATION</b><span>' + M.h(o.kicker || '') + '</span></p>' + visual +
        '<p class="pf-shr__big' + (String(o.big || '').length > 6 ? ' is-long' : '') + '">' + M.h(o.big || '') + '</p>' +
        '<p class="pf-shr__sub">' + M.h(o.sub || '') + '</p>' +
        '<p class="pf-shr__h">' + (hd ? '@' + M.h(hd) : 'MUTATION') + '</p>' +
      '</div>' +
      '<div class="pf-shr__side">' +
        '<p class="label">Poster · format story</p>' +
        '<p class="pf-shr__link">' + M.h(o.link || 'mutation.app') + '</p>' +
        '<button class="btn btn--primary btn--block" type="button" data-shr-copy>' + M.icon('copy', { size: 18 }) + 'Copier le lien</button>' +
        '<button class="list-btn" type="button" data-shr-fake="Story">' + M.icon('share') + 'Story</button>' +
        '<button class="list-btn" type="button" data-shr-fake="Poster exporté">' + M.icon('arrowR') + 'Exporter le poster</button>' +
        '<button class="list-btn" type="button" data-shr-fake="Autres apps">' + M.icon('more') + 'Plus</button>' +
      '</div></div>' +
      '<p class="label pf-shr__note">Simulation : rien ne quitte ce prototype.</p>';
    return M.sheet({
      title: o.title || 'Partager', label: o.label || 'Partager', body: body,
      onOpen: function (sh) {
        sh.addEventListener('click', function (e) {
          var c = e.target.closest('[data-shr-copy]');
          if (c) {
            try { if (navigator.clipboard && window.isSecureContext) navigator.clipboard.writeText('https://' + (o.link || 'mutation.app')).catch(function () { }); } catch (er) { }
            M.haptic(12); c.innerHTML = M.icon('check', { size: 18 }) + 'Lien copié'; c.classList.add('is-ok');
            M.toast('Lien copié · simulation', { tone: 'acc' });
            return;
          }
          var f = e.target.closest('[data-shr-fake]');
          if (f) { M.haptic(8); M.toast(f.getAttribute('data-shr-fake') + ' · simulation, rien n’est publié'); }
        });
      }
    });
  };
  function shareG0() {
    var o = S.pub || (M.state.published || []).filter(function (x) { return x.code === M.data.drop.id; }).slice(-1)[0];
    if (!o) return;
    M._fcShare({ title: 'Partager', label: 'Partager ma première tenue', outfit: o, kicker: 'Génération 0 · ' + o.code, big: 'G0', sub: 'Ma première tenue. Garde une pièce, change le reste.', link: 'mutation.app/t/' + o.code.toLowerCase() + '-' + String(o.id).slice(-4) });
  }

  function freshState() {
    return {
      step: blocked() ? 'refuse' : 'splash',
      styles: (M.state.styles || []).slice(),
      birth: { d: '', m: '', y: '' },
      fill: { bas: null, chaussures: null, haut: null },
      slot: 'bas', coach: 1, pub: null, loop: 0, pi: 0
    };
  }

  /* ------------------------------------------------------------------ coquille de l'écran */
  function shell() {
    return '<div class="ob" data-step="splash">' +
      '<header class="ob-head">' +
        '<button class="ibtn" type="button" data-ob="prev" aria-label="Étape précédente">' + M.icon('back') + '</button>' +
        '<div class="ob-prog" aria-hidden="true">' + PROG.map(function () { return '<b></b>'; }).join('') + '</div>' +
        '<span class="ob-count label label--sm t-num" aria-live="polite"></span>' +
        '<button class="ob-skip" type="button" data-ob="skip">Passer</button>' +
      '</header>' +
      '<div class="ob-body"></div>' +
    '</div>';
  }

  function go(step, opts) {
    clearTimers();
    S.step = step;
    var ob = root.querySelector('.ob');
    ob.setAttribute('data-step', step);
    var i = PROG.indexOf(step);
    M.$$('.ob-prog b', ob).forEach(function (b, k) { b.classList.toggle('is-on', i >= 0 && k <= i); });
    ob.querySelector('.ob-count').textContent = i >= 0 ? String(i + 1).padStart(2, '0') + ' / ' + String(PROG.length).padStart(2, '0') : '';
    var skip = ob.querySelector('.ob-skip');
    skip.textContent = step === 'tuto' ? 'Passer le tuto' : step === 'done' ? 'Terminer' : 'Passer';
    var body = ob.querySelector('.ob-body');
    body.innerHTML = VIEWS[step]();
    body.scrollTop = 0;
    if (!(opts && opts.still) && !rm()) { body.classList.remove('ob-in', 'ob-in-back'); void body.offsetWidth; body.classList.add(opts && opts.back ? 'ob-in-back' : 'ob-in'); }
    if (AFTER[step]) AFTER[step](body);
    var h = body.querySelector('h1,h2'); if (h && step !== 'splash' && !(opts && opts.auto)) { h.setAttribute('tabindex', '-1'); try { h.focus({ preventScroll: true }); } catch (e) { } }
  }
  function next() {
    if (S.step === 'promise' && S.pi < SLIDES.length - 1) { S.pi++; go('promise'); return; }
    var i = ORDER.indexOf(S.step); if (i >= 0 && i < ORDER.length - 1) go(ORDER[i + 1]);
  }
  function prev() {
    if (S.step === 'refuse') return;
    if (S.step === 'promise' && S.pi > 0) { S.pi--; go('promise', { back: true }); return; }
    if (S.step === 'styles') { S.pi = SLIDES.length - 1; }
    var i = ORDER.indexOf(S.step);
    if (i <= 0) { M.back(); return; }
    go(ORDER[i - 1], { back: true });
  }
  function skip() {
    switch (S.step) {
      case 'splash': case 'promise': go('styles'); break;
      case 'styles': saveStyles(); go('age'); break;
      case 'age': go('tuto'); M.toast('Ton âge te sera demandé au moment de publier.'); break;
      default: finish();
    }
  }
  function saveStyles() { M.set('styles', S.styles.slice()); }
  function finish(dest) {
    clearTimers();
    if (S.styles.length) saveStyles();
    M.set('onboarded', true);
    M.stack = [];
    M.go(dest || 'feed', {}, { dir: 'tab' });
  }

  /* ------------------------------------------------------------------ glyphe M à jambe transmise */
  function glyph(cls) {
    var full = 'M8 104V8h24l24 50 24-50h24v96H84V48L64 90H48L28 48v56z';
    return '<svg class="ob-glyph ' + (cls || '') + '" viewBox="0 0 184 112" aria-hidden="true">' +
      '<path class="ob-glyph__ghost" d="' + full + '" transform="translate(72 0)" fill="none" stroke="#5C5C57" stroke-width="1.2" stroke-dasharray="4 3"/>' +
      '<path class="ob-glyph__m" fill="#F5F5F0" d="M8 104V8h24l24 50 24-50h4v40L64 90H48L28 48v56z"/>' +
      '<rect class="ob-glyph__leg" fill="#C3FF00" x="84" y="8" width="20" height="96"/>' +
    '</svg>';
  }

  /* ------------------------------------------------------------------ vues */
  function stageFig(id, pos, extra) {
    return '<figure class="pc ' + (extra || '') + '" data-piece="' + M.h(id) + '" style="left:' + pos.x + '%;top:' + pos.y + '%;width:' + pos.w + '%;--r:' + pos.r + 'deg;--z:' + (pos.z || 1) + '">' + M.pieceImg(id, { eager: true }) + '</figure>';
  }

  var VIEWS = {
    promise: function () { return VIEWS[SLIDES[S.pi]](); },
    splash: function () {
      return '<button class="ob-splash" type="button" data-ob="next" aria-label="MUTATION — toucher pour continuer">' +
        '<span class="ob-splash__k label label--sm">LABO · NUIT DU ' + M.h(M.fmt.date(new Date().toISOString(), 'short')) + '</span>' +
        glyph('is-play') +
        '<span class="ob-splash__word">MUTATION</span>' +
        '<span class="ob-splash__tag label">Create<i>.</i> Mutate<i>.</i> Influence<i>.</i></span>' +
        '<span class="ob-splash__hint label label--sm">Toucher pour entrer</span>' +
      '</button>';
    },

    create: function () {
      var o = M.data.outfit('o_7k2q_g3');
      return promise(1, 'Create',
        '<div class="ob-photo">' + M.renderOutfit(o, { mode: 'flatlay', full: true, highlightInherited: false }) +
          '<span class="ob-photo__tl label label--sm">SPÉCIMEN G0 · TA CRÉATION</span>' +
          '<span class="ob-photo__br label label--sm">4 PIÈCES</span></div>',
        'Compose ta tenue pièce par pièce.', '3 à 6 pièces principales. Ton œil, ta règle.');
    },

    mutate: function () {
      var cargo = { x: 22, y: 34, w: 52, r: 2, z: 3 }, top = { x: 14, y: 0, w: 62, r: -3, z: 2 }, shoe = { x: 46, y: 66, w: 46, r: -8, z: 5 };
      var frames = LOOP.map(function (f, i) {
        return '<div class="ob-frame' + (i === 0 ? ' is-on' : '') + '" data-f="' + i + '">' + stageFig(f.top, top) + stageFig(f.shoe, shoe) + '</div>';
      }).join('');
      return promise(2, 'Mutate',
        '<div class="ob-photo"><div class="fit fit--flatlay fit--full ob-loop">' +
          '<div class="fit__stage">' + frames +
            '<figure class="pc is-inh ob-keep" data-piece="cargo_beige" style="left:' + cargo.x + '%;top:' + cargo.y + '%;width:' + cargo.w + '%;--r:' + cargo.r + 'deg;--z:4">' + M.pieceImg('cargo_beige', { eager: true }) + M.inhTag(1, 0) + '</figure>' +
          '</div><div class="fit__hot"></div><div class="fit__vig"></div><div class="fit__grain"></div>' + M.regs('photo') + '</div>' +
          '<div class="ob-gen" aria-hidden="true"><span class="ob-gen__n">G0</span><span class="ob-gen__who label label--sm">@kofi.fit · Bruxelles</span></div>' +
          '<ol class="ob-gens label label--sm" aria-hidden="true">' + LOOP.map(function (f, i) { return '<li' + (i === 0 ? ' class="is-on"' : '') + '>G' + i + '</li>'; }).join('') + '</ol>' +
        '</div>',
        'Garde une pièce. Change tout le reste.', 'Ta version devient la génération suivante. La pièce gardée porte le pointillé vert.');
    },

    influence: function () {
      var L = M.data.lineages['MT-7K2Q'].totals;
      var nodes = [
        { id: 'o_7k2q_g0', x: 50, y: 12, c: 'Bruxelles' },
        { id: 'o_7k2q_g1', x: 24, y: 38, c: 'Paris' }, { id: 'o_7k2q_g1b', x: 76, y: 38, c: 'Londres' },
        { id: 'o_7k2q_g2', x: 12, y: 66, c: 'Kyoto' }, { id: 'o_7k2q_g2c', x: 38, y: 66, c: 'Lisbonne' }, { id: 'o_7k2q_g2d', x: 76, y: 66, c: 'Berlin' },
        { id: 'o_7k2q_g3', x: 12, y: 92, c: 'Lyon' }, { id: 'o_7k2q_g3c', x: 38, y: 92, c: 'Tokyo' }, { id: 'o_7k2q_g4c', x: 62, y: 92, c: 'Milan' }, { id: 'o_7k2q_g5c', x: 88, y: 92, c: 'Montréal' }
      ];
      var edges = [[0, 1], [0, 2], [1, 3], [1, 4], [2, 5], [3, 6], [4, 7], [7, 8], [8, 9]];
      var svg = '<svg class="ob-tree__lines" viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true">' + edges.map(function (e, i) {
        var a = nodes[e[0]], b = nodes[e[1]], my = (a.y + b.y) / 2;
        return '<path class="draw" style="--len:80;animation-delay:' + (i * 90) + 'ms" d="M' + a.x + ' ' + a.y + 'V' + my + 'H' + b.x + 'V' + b.y + '" vector-effect="non-scaling-stroke"/>';
      }).join('') + '</svg>';
      var thumbs = nodes.map(function (n, i) {
        return '<span class="ob-node" style="left:' + n.x + '%;top:' + n.y + '%;animation-delay:' + (120 + i * 70) + 'ms">' + M.renderOutfit(M.data.outfit(n.id), { mode: 'thumb', regs: false }) + '<i class="label label--sm">' + M.h(n.c) + '</i></span>';
      }).join('');
      return promise(3, 'Influence',
        '<div class="ob-photo ob-tree"><span class="ob-photo__tl label label--sm">LIGNÉE MT-7K2Q · 14 / ' + L.mutations + ' NŒUDS</span>' +
          '<div class="ob-tree__in">' + svg + thumbs + '</div>' +
          '<dl class="ob-tree__stats">' +
            '<div><dt class="label label--sm">Mutations</dt><dd class="t-num" data-count="' + L.mutations + '">' + L.mutations + '</dd></div>' +
            '<div><dt class="label label--sm">Pays</dt><dd class="t-num" data-count="' + L.countries + '">' + L.countries + '</dd></div>' +
            '<div><dt class="label label--sm">Profondeur</dt><dd class="t-num">G' + L.maxGen + '</dd></div>' +
          '</dl></div>',
        'Ta tenue voyage sans toi.', 'Bruxelles, Kyoto, Montréal… Chaque mutation de ta tenue fait monter ton Influence.');
    },

    styles: function () {
      var tiles = M.data.universes.map(function (u, i) {
        var on = S.styles.indexOf(u.id) >= 0;
        return '<button class="ob-smp' + (i === 12 ? ' ob-smp--wide' : '') + '" type="button" data-ob="style" data-id="' + M.h(u.id) + '" aria-pressed="' + on + '">' +
          '<span class="ob-smp__img fit">' + '<span class="pc">' + M.pieceImg(SAMPLE[u.id], { decorative: true }) + '</span><span class="fit__hot"></span><span class="fit__vig"></span>' + M.regs('photo') + '</span>' +
          '<span class="ob-smp__top label label--sm"><span>ÉCH. ' + String(i + 1).padStart(2, '0') + '</span><span>' + M.h(u.code) + '</span></span>' +
          '<span class="ob-smp__name">' + M.h(u.label) + '</span>' +
          '<span class="ob-smp__ck" aria-hidden="true">' + M.icon('check', { size: 16, stroke: 2.6 }) + '</span>' +
        '</button>';
      }).join('');
      return '<div class="ob-pad">' +
        '<p class="label label--acc">Calibrage · 13 univers</p>' +
        '<h1 class="ob-h">Tes échantillons</h1>' +
        '<p class="ob-p">Choisis au moins 3 univers. On calibre ton feed et ton ADN de départ.</p>' +
        '<div class="ob-smps" role="group" aria-label="Univers stylistiques">' + tiles + '</div>' +
        '<p class="demo-mark ob-demo">' + M.h(M.data.label) + '</p>' +
      '</div>' +
      '<div class="ob-foot">' +
        '<p class="ob-foot__k label t-num"><b class="ob-n">' + S.styles.length + '</b> / 13 · MIN. 3</p>' +
        '<button class="btn btn--primary" type="button" data-ob="styles-ok"' + (S.styles.length < 3 ? ' disabled' : '') + '>Continuer ' + M.icon('arrowR') + '</button>' +
      '</div>';
    },

    age: function () {
      var y0 = new Date().getFullYear();
      function sel(k, label, opts) {
        return '<label class="ob-sel"><span class="label label--sm">' + label + '</span><select data-ob-birth="' + k + '" aria-label="' + label + '"><option value="">—</option>' + opts + '</select></label>';
      }
      var d = '', m = '', y = '';
      for (var i = 1; i <= 31; i++) d += '<option value="' + i + '"' + (String(S.birth.d) === String(i) ? ' selected' : '') + '>' + String(i).padStart(2, '0') + '</option>';
      MOIS.forEach(function (mm, k) { m += '<option value="' + (k + 1) + '"' + (String(S.birth.m) === String(k + 1) ? ' selected' : '') + '>' + mm + '</option>'; });
      for (var j = y0; j >= y0 - 90; j--) y += '<option value="' + j + '"' + (String(S.birth.y) === String(j) ? ' selected' : '') + '>' + j + '</option>';
      return '<div class="ob-pad ob-age">' +
        '<p class="label label--acc">Protocole · Accès</p>' +
        '<h1 class="ob-h">Ta date de naissance</h1>' +
        '<p class="ob-p">On demande ton âge pour protéger les plus jeunes. Il n’est jamais affiché sur ton profil.</p>' +
        '<div class="ob-sels">' + sel('d', 'Jour', d) + sel('m', 'Mois', m) + sel('y', 'Année', y) + '</div>' +
        '<p class="ob-age__msg label" aria-live="polite"></p>' +
        '<ul class="ob-age__rules">' +
          '<li><span class="label label--sm">15 ANS MIN.</span>Ouvert à partir de 15 ans.</li>' +
          '<li><span class="label label--sm">15–17 ANS</span>Compte protégé : likes masqués, ville cachée.</li>' +
          '<li><span class="label label--sm">AUCUN MOT DE PASSE</span>Ton compte n’est créé qu’au moment de publier.</li>' +
        '</ul>' +
        '<p class="ob-age__big" aria-hidden="true">15+</p>' +
        '<p class="demo-mark ob-demo">' + M.h(M.data.label) + '</p>' +
      '</div>' +
      '<div class="ob-foot"><span class="ob-foot__k label">Jamais affiché</span><button class="btn btn--primary" type="button" data-ob="age-ok" disabled>Valider ' + M.icon('arrowR') + '</button></div>';
    },

    refuse: function () {
      return '<div class="ob-pad ob-refuse">' +
        '<p class="label">Accès · 15 ans minimum</p>' +
        '<h1 class="ob-h ob-h--xl">Pas encore.</h1>' +
        '<p class="t-ed ob-refuse__ed">MUTATION est ouvert à partir de 15 ans. On garde ta place au labo — reviens-nous à ce moment-là.</p>' +
        '<div class="ob-refuse__glyph">' + glyph('is-still') + '</div>' +
        '<p class="ob-p">Aucune donnée n’a été enregistrée.</p>' +
        '<div class="ob-refuse__proto"><p class="label label--sm">Prototype uniquement</p>' +
          '<button class="btn btn--tertiary" type="button" data-ob="unblock">Recommencer le test</button></div>' +
        '<p class="demo-mark ob-demo">' + M.h(M.data.label) + '</p>' +
      '</div>';
    },

    tuto: function () {
      var d = M.data.drop;
      return '<div class="ob-tuto">' +
        '<div class="ob-tuto__bar">' +
          '<span class="label label--solid">DAILY DROP</span>' +
          '<span class="label label--sm t-num">' + M.h(d.id) + ' · ' + M.fmt.int(d.participants) + ' STYLISTES</span>' +
          '<span class="ob-tuto__clock label label--sm t-num" data-clock-drop>' + M.fmt.clock(d.endsInSec) + '</span>' +
        '</div>' +
        '<h1 class="ob-tuto__h">Ta première tenue</h1>' +
        '<div class="ob-tuto__wrap"><div class="ob-tuto__stage"></div></div>' +
        '<div class="ob-coach" role="status"></div>' +
        '<div class="ob-tuto__slots" role="tablist" aria-label="Cases à remplir"></div>' +
        '<div class="ob-tuto__tray" role="group" aria-label="Suggestions"></div>' +
      '</div>' +
      '<div class="ob-foot"><p class="ob-foot__k label t-num ob-tuto__state"></p><button class="btn btn--primary" type="button" data-ob="publish" disabled>' + M.icon('bolt') + 'Publier</button></div>';
    },

    done: function () {
      var o = S.pub || (M.state.published || []).filter(function (x) { return x.code === M.data.drop.id; }).slice(-1)[0];
      var notif = !!(M.state.prefs && M.state.prefs.notif && M.state.prefs.notif.mutations);
      var hd = M._fcMe();
      return '<div class="ob-pad ob-done">' +
        '<p class="label label--acc">Génération zéro · ' + M.h(o ? o.code : M.data.drop.id) + '</p>' +
        '<h1 class="ob-h ob-h--xl"><span class="t-acc">G<span class="ob-zero">0</span></span> publiée.</h1>' +
        (o ? '<div class="ob-done__card">' + M.renderOutfit(o, { mode: 'card' }) + '<span class="ob-done__stamp label label--sm">' + (hd ? '@' + M.h(hd) + ' · ' : '') + M.h(M.fmt.date(o.date, 'short')) + '</span></div>' : '') +
        '<p class="ob-done__xp"><span class="label label--solid t-num">+50 XP</span><span class="label">Badge « Daily Drop joué » débloqué</span></p>' +
        '<p class="t-ed ob-done__ed">Si quelqu’un garde une de tes pièces, ta tenue devient l’ancêtre d’une G1.</p>' +
        '<button class="ob-toggle" type="button" role="switch" data-ob="notif" aria-checked="' + notif + '"><span><b>Préviens-moi quand on mute ma tenue</b><small>Une notification par mutation, jamais la nuit.</small></span><i aria-hidden="true"></i></button>' +
        '<button class="btn btn--tertiary ob-done__prof" type="button" data-ob="to-profile">Voir mon profil</button>' +
        '<p class="demo-mark ob-demo">' + M.h(M.data.label) + '</p>' +
      '</div>' +
      '<div class="ob-foot ob-foot--2"><button class="btn btn--secondary" type="button" data-ob="share">' + M.icon('share', { size: 18 }) + 'Partager</button><button class="btn btn--primary" type="button" data-ob="finish">Voir le feed ' + M.icon('arrowR', { size: 18 }) + '</button></div>';
    }
  };

  function promise(n, word, visual, line, sub) {
    return '<div class="ob-promise" data-n="' + n + '">' + visual +
      '<div class="ob-promise__txt">' +
        '<p class="label label--sm t-num"><span class="t-acc">0' + n + '</span> / 03 · PROTOCOLE</p>' +
        '<h1 class="ob-word">' + M.h(word) + '<i>.</i></h1>' +
        '<p class="ob-line">' + M.h(line) + '</p>' +
        '<p class="ob-p">' + M.h(sub) + '</p>' +
        '<div class="ob-dots" role="group" aria-label="Promesses">' + [1, 2, 3].map(function (k) {
          return '<button type="button" data-ob="dot" data-k="' + (k - 1) + '" aria-label="Promesse ' + k + ' sur 3"' + (k === n ? ' aria-current="step" class="is-on"' : '') + '><b' + (k === n && !rm() ? ' style="animation-duration:' + SLIDE_MS[SLIDES[k - 1]] + 'ms"' : '') + '></b></button>';
        }).join('') + '</div>' +
      '</div>' +
      '<div class="ob-foot ob-foot--clear">' +
        (n === 1 ? '<button class="btn btn--tertiary" type="button" data-ob="have-account">J’ai déjà un compte</button>' : '<span class="demo-mark">' + M.h(M.data.label) + '</span>') +
        '<button class="btn btn--primary" type="button" data-ob="next">' + (n === 3 ? 'Commencer' : 'Suivant') + ' ' + M.icon('arrowR') + '</button>' +
      '</div>' +
    '</div>';
  }

  /* ------------------------------------------------------------------ comportements par étape */
  var AFTER = {
    promise: function (body) {
      var k = SLIDES[S.pi];
      if (AFTER[k]) AFTER[k](body);
      if (!rm() && S.pi < SLIDES.length - 1) later(function () { S.pi++; go('promise', { auto: true }); }, SLIDE_MS[k]);
    },
    splash: function () { later(function () { M.flash(); }, rm() ? 0 : 640); later(next, rm() ? 1100 : 2100); },
    mutate: function (body) {
      if (rm()) return;
      var gn = body.querySelector('.ob-gen__n'), who = body.querySelector('.ob-gen__who');
      every(function () {
        S.loop = (S.loop + 1) % LOOP.length;
        M.$$('.ob-frame', body).forEach(function (f, i) { f.classList.toggle('is-on', i === S.loop); });
        M.$$('.ob-gens li', body).forEach(function (f, i) { f.classList.toggle('is-on', i === S.loop); });
        gn.textContent = 'G' + S.loop; gn.classList.remove('is-tick'); void gn.offsetWidth; gn.classList.add('is-tick');
        var f = LOOP[S.loop]; who.textContent = '@' + f.who + ' · ' + f.city;
      }, 1300);
    },
    influence: function (body) {
      if (rm()) return;
      M.$$('[data-count]', body).forEach(function (dd) {
        var to = +dd.getAttribute('data-count'), t0 = performance.now();
        (function tick(t) { var k = Math.min(1, (t - t0) / 900); dd.textContent = Math.round(to * (1 - Math.pow(1 - k, 3))); if (k < 1 && document.contains(dd)) requestAnimationFrame(tick); })(t0);
      });
    },
    age: function (body) { checkAge(body, true); },
    tuto: function (body) {
      drawTuto(body);
      var clk = body.querySelector('[data-clock-drop]'), left = M.data.drop.endsInSec;
      every(function () { left = Math.max(0, left - 1); clk.textContent = M.fmt.clock(left); }, 1000);
    }
  };

  function ageOf(b) {
    var d = new Date(+b.y, +b.m - 1, +b.d);
    if (d.getMonth() !== +b.m - 1) return null;       // 31 février…
    var now = new Date(), a = now.getFullYear() - d.getFullYear();
    if (now.getMonth() < d.getMonth() || (now.getMonth() === d.getMonth() && now.getDate() < d.getDate())) a--;
    return a;
  }
  function checkAge(body, silent) {
    var btn = body.querySelector('[data-ob="age-ok"]'), msg = body.querySelector('.ob-age__msg');
    var full = S.birth.d && S.birth.m && S.birth.y;
    var a = full ? ageOf(S.birth) : null;
    btn.disabled = !(full && a != null && a >= 0);
    msg.className = 'ob-age__msg label';
    if (full && a == null) { msg.textContent = 'Cette date n’existe pas. Vérifie le jour.'; msg.classList.add('label--red'); btn.disabled = true; }
    else if (full && a >= 15 && a < 18) { msg.textContent = a + ' ans · compte protégé'; msg.classList.add('label--tx'); }
    else if (full && a >= 18) { msg.textContent = a + ' ans · accès complet'; msg.classList.add('label--acc'); }
    else msg.textContent = silent ? '' : '';
  }
  function validateAge() {
    var a = ageOf(S.birth);
    if (a == null) return;
    if (a < 15) {
      try { sessionStorage.setItem(SS_BLOCK, '1'); } catch (e) { S.blockedMem = true; }
      go('refuse'); return;
    }
    var p = Object.assign({}, M.state.prefs, { birthYear: +S.birth.y, minor: a < 18 });
    if (a < 18) p.hideLikes = true;
    M.set('prefs', p);
    if (S.returnToPublish) { S.returnToPublish = false; go('tuto'); later(function () { openSignup(); }, 360); return; }
    go('tuto');
  }

  /* --- tutoriel : première tenue guidée du Daily Drop --- */
  function tutoItems() {
    var items = [{ p: M.data.drop.piece, x: DROP_POS.x, y: DROP_POS.y, w: DROP_POS.w, r: DROP_POS.r, z: DROP_POS.z }];
    SLOTS.forEach(function (s) { if (S.fill[s.id]) items.push({ p: S.fill[s.id], x: s.pos.x, y: s.pos.y, w: s.pos.w, r: s.pos.r, z: s.pos.z }); });
    return items;
  }
  function ready() { return !!(S.fill.bas && S.fill.chaussures); }
  var COACH = {
    1: { n: 1, t: 'La pièce du Drop est déjà verrouillée.', s: 'Tout le monde part du bombers orange aujourd’hui.' },
    2: { n: 2, t: 'Touche une suggestion pour remplir la case.', s: 'Un bas et une paire de chaussures, au minimum.' },
    3: { n: 3, t: 'C’est prêt : publie.', s: 'Tu peux encore changer une pièce avant.' }
  };
  function drawTuto(body) {
    var stage = body.querySelector('.ob-tuto__stage');
    var html = M.renderOutfit({ id: 'ob-draft', items: tutoItems(), floor: 'concrete' }, { mode: 'card', highlightInherited: false });
    stage.innerHTML = html;
    var fig = stage.querySelector('.pc[data-piece="' + M.data.drop.piece + '"]');
    if (fig) { fig.classList.add('is-inh'); fig.insertAdjacentHTML('beforeend', '<span class="inh-tag inh-tag--solid"><b aria-hidden="true">1</b>' + M.icon('lock', { size: 10, stroke: 2.4 }) + 'IMPOSÉE · DROP</span>'); }
    var fitStage = stage.querySelector('.fit__stage');
    SLOTS.forEach(function (s) {
      if (S.fill[s.id]) return;
      fitStage.insertAdjacentHTML('beforeend', '<button class="ob-ghost' + (S.slot === s.id ? ' is-active' : '') + '" type="button" data-ob="slot" data-id="' + s.id + '" style="left:' + (s.pos.x + 6) + '%;top:' + (s.pos.y + 6) + '%;width:' + (s.pos.w - 12) + '%;--r:' + s.pos.r + 'deg">' +
        M.icon('plus', { size: 22 }) + '<span class="label label--sm">' + M.h(s.label) + (s.req ? '' : ' · option') + '</span></button>');
    });
    // onglets de cases
    body.querySelector('.ob-tuto__slots').innerHTML = SLOTS.map(function (s) {
      var f = S.fill[s.id], p = f && M.data.piece(f);
      return '<button class="ob-slot" type="button" role="tab" data-ob="slot" data-id="' + s.id + '" aria-selected="' + (S.slot === s.id) + '">' +
        '<span class="label label--sm">' + M.h(s.label) + (s.req ? ' *' : '') + '</span>' +
        '<span class="ob-slot__v">' + (p ? M.h(p.name) : (s.req ? 'À remplir' : 'Facultatif')) + '</span>' +
        (f ? '<i aria-hidden="true">' + M.icon('check', { size: 14, stroke: 2.6 }) + '</i>' : '') + '</button>';
    }).join('');
    var cur = SLOTS.filter(function (s) { return s.id === S.slot; })[0];
    body.querySelector('.ob-tuto__tray').innerHTML = cur.opts.map(function (id) {
      var p = M.data.piece(id), on = S.fill[cur.id] === id;
      return '<button class="ob-opt" type="button" data-ob="opt" data-id="' + M.h(id) + '" aria-pressed="' + on + '" aria-label="' + M.h(p.name) + '">' +
        '<span class="piece-tile"><span class="pc">' + M.pieceImg(id, { decorative: true }) + '</span></span>' +
        '<span class="ob-opt__n">' + M.h(p.name) + '</span></button>';
    }).join('') + (cur.req ? '' : '<button class="ob-opt ob-opt--none" type="button" data-ob="opt" data-id="" aria-pressed="' + !S.fill.haut + '"><span class="piece-tile"><span>' + M.icon('close', { size: 22 }) + '</span></span><span class="ob-opt__n">Sans haut</span></button>');
    // état et bulle
    var n = SLOTS.filter(function (s) { return S.fill[s.id]; }).length + 1;
    body.querySelector('.ob-tuto__state').innerHTML = '<b>' + n + '</b> / 3 MIN. · ' + (ready() ? '<span class="t-acc">PUBLIABLE</span>' : 'INCOMPLÈTE');
    body.parentNode.querySelector('[data-ob="publish"]').disabled = !ready();
    var c = COACH[S.coach], coach = body.querySelector('.ob-coach');
    if (c) {
      coach.hidden = false;
      coach.setAttribute('data-n', c.n);
      coach.innerHTML = '<span class="ob-coach__n" aria-hidden="true">' + c.n + '</span><span class="ob-coach__t"><b>' + M.h(c.t) + '</b><small>' + M.h(c.s) + '</small></span>' +
        '<button class="ob-coach__ok" type="button" data-ob="coach-ok">' + (c.n === 1 ? 'Compris' : 'OK') + '</button>' +
        '<button class="ob-coach__x" type="button" data-ob="coach-off" aria-label="Masquer l’aide">' + M.icon('close', { size: 18 }) + '</button>';
    } else coach.hidden = true;
  }
  function openSignup() {
    if (!(M.state.prefs && M.state.prefs.birthYear)) {
      S.returnToPublish = true;
      M.toast('Avant de publier : ta date de naissance.');
      go('age'); return;
    }
    var me = (M.state.prefs && M.state.prefs.me) || {};
    var sh = M.sheet({
      title: 'Garde ta création',
      label: 'Créer ton compte pour publier',
      body: '<div class="ob-sign">' +
        '<p class="ob-p">Ton compte n’est créé que maintenant, pour signer ta tenue. Pas de mot de passe dans ce prototype.</p>' +
        '<label class="ob-field"><span class="label label--sm">Pseudo</span><span class="ob-field__in"><b>@</b><input type="text" maxlength="20" autocomplete="off" spellcheck="false" value="' + M.h(me.handle || '') + '" placeholder="ton.pseudo" data-ob-handle></span></label>' +
        '<p class="ob-sign__err label label--sm" aria-live="polite"></p>' +
        '<p class="label label--sm">Lettres, chiffres, point · 3 à 20 caractères</p>' +
      '</div>',
      foot: '<button class="btn btn--secondary" type="button" data-sheet-close>Plus tard</button><button class="btn btn--primary btn--block" type="button" data-ob-sign>Publier ma tenue</button>',
      onClose: unpin,
      onOpen: function (el) {
        pinPhone();
        var inp = el.querySelector('[data-ob-handle]'), err = el.querySelector('.ob-sign__err');
        function submit() {
          var v = (inp.value || '').trim().replace(/^@/, '').toLowerCase();
          if (!/^[a-z0-9.]{3,20}$/.test(v)) { err.textContent = 'Pseudo invalide : 3 à 20 lettres, chiffres ou points.'; err.classList.add('label--red'); inp.focus(); return; }
          if (M.data.user(v) && v !== 'toi') { err.textContent = '@' + v + ' est déjà pris. Essaie une variante.'; err.classList.add('label--red'); inp.focus(); return; }
          sh.close(true); unpin();
          publish(v);
        }
        el.querySelector('[data-ob-sign]').addEventListener('click', submit);
        inp.addEventListener('keydown', function (e) { if (e.key === 'Enter') { e.preventDefault(); submit(); } });
        setTimeout(function () { try { inp.focus({ preventScroll: true }); } catch (e) { } }, 60);
      }
    });
  }
  /* M.sheet focalise le 1er champ pendant que la feuille glisse : le téléphone (overflow:hidden) défile. Garde-fou local. */
  var pinned = null;
  function pinPhone() { var ph = M.$('.phone'); if (!ph || pinned) return; pinned = function () { if (ph.scrollTop) ph.scrollTop = 0; }; ph.addEventListener('scroll', pinned); pinned(); }
  function unpin() { var ph = M.$('.phone'); if (ph && pinned) { pinned(); ph.removeEventListener('scroll', pinned); } pinned = null; }
  function publish(handle) {
    var me = M.data.me;
    var o = {
      id: 'u_' + Date.now(), code: M.data.drop.id, gen: 0, parent: null, author: 'toi', city: me.city, country: me.country,
      date: new Date().toISOString().slice(0, 10), style: S.styles[0] || 'streetwear',
      items: tutoItems(), caption: 'Ma première tenue du Drop.', likes: 0, saves: 0, children: 0, floor: 'concrete', mode: 'drop', demo: true
    };
    o.inherited = M.data.computeInherited ? M.data.computeInherited(o) : null;
    var v = M.data.validate(o);
    if (!v.ok) { M.toast('Tenue incomplète : ' + v.errors.join(', '), { tone: 'err' }); return; }
    M.set('prefs', Object.assign({}, M.state.prefs, { me: Object.assign({}, (M.state.prefs && M.state.prefs.me) || {}, { handle: handle }) }));
    M.set('published', (M.state.published || []).concat([o]));
    S.pub = o;
    M.haptic(30);
    M.flash();
    go('done');
    M.addXp(50);
  }

  /* ------------------------------------------------------------------ gestes : swipe horizontal sur les promesses */
  function bindSwipe(el) {
    var x0 = null, y0 = 0, t0 = 0;
    function down(e) { if (S.step !== 'promise' || e.target.closest('button')) return; x0 = e.clientX; y0 = e.clientY; t0 = Date.now(); }
    function up(e) {
      if (x0 == null) return;
      var dx = (e.clientX - x0) / (M.scale || 1), dy = (e.clientY - y0) / (M.scale || 1); x0 = null;
      if (Math.abs(dx) > 50 && Math.abs(dx) > Math.abs(dy) * 1.4 && Date.now() - t0 < 800) { if (dx < 0) next(); else prev(); }
    }
    el.addEventListener('pointerdown', down);
    el.addEventListener('pointerup', up);
    el.addEventListener('pointercancel', function () { x0 = null; });
  }

  /* ------------------------------------------------------------------ écran */
  M.screen('onboarding', {
    title: 'Bienvenue', nav: null, tabbar: false, scroll: false,
    render: function () { S = freshState(); return shell(); },
    mount: function (el) {
      root = el;
      go(S.step, { still: true });
      bindSwipe(el);
      el.addEventListener('click', function (e) {
        var b = e.target.closest('[data-ob]'); if (!b || !el.contains(b)) return;
        var a = b.getAttribute('data-ob');
        switch (a) {
          case 'next': M.haptic(8); next(); break;
          case 'prev': M.haptic(8); prev(); break;
          case 'skip': skip(); break;
          case 'dot': { var k = +b.getAttribute('data-k'); if (k !== S.pi) { var bk = k < S.pi; S.pi = k; go('promise', { back: bk }); } break; }
          case 'share': shareG0(); break;
          case 'have-account':
            M.sheet({ title: 'Déjà un compte', body: '<p class="ob-p">La connexion arrive avec la bêta privée. Dans ce prototype, tout est local : tes choix restent sur cet appareil.</p>',
              foot: '<button class="btn btn--primary btn--block" type="button" data-sheet-close>Continuer la découverte</button>' });
            break;
          case 'style': {
            var id = b.getAttribute('data-id'), i = S.styles.indexOf(id);
            if (i >= 0) S.styles.splice(i, 1); else S.styles.push(id);
            b.setAttribute('aria-pressed', i < 0); M.haptic(i < 0 ? 12 : 6);
            var n = S.styles.length;
            el.querySelector('.ob-n').textContent = n;
            el.querySelector('.ob-foot__k').classList.toggle('is-ok', n >= 3);
            el.querySelector('[data-ob="styles-ok"]').disabled = n < 3;
            break;
          }
          case 'styles-ok': saveStyles(); next(); break;
          case 'age-ok': validateAge(); break;
          case 'unblock': try { sessionStorage.removeItem(SS_BLOCK); } catch (err) { } S = freshState(); go('splash'); break;
          case 'slot': S.slot = b.getAttribute('data-id'); if (S.coach === 1) S.coach = 2; drawTuto(el.querySelector('.ob-body')); break;
          case 'opt': {
            var cur = S.slot, pid = b.getAttribute('data-id') || null;
            S.fill[cur] = pid; M.haptic(12);
            if (S.coach && S.coach < 3 && ready()) S.coach = 3;
            else if (S.coach === 1) S.coach = 2;
            // passe automatiquement à la case suivante à remplir
            var nx = SLOTS.filter(function (s) { return s.req && !S.fill[s.id]; })[0];
            if (pid && nx) S.slot = nx.id;
            drawTuto(el.querySelector('.ob-body'));
            break;
          }
          case 'coach-ok': S.coach = S.coach >= 3 ? 0 : S.coach + 1; if (S.coach === 3 && !ready()) S.coach = 0; drawTuto(el.querySelector('.ob-body')); break;
          case 'coach-off': S.coach = 0; drawTuto(el.querySelector('.ob-body')); break;
          case 'publish': openSignup(); break;
          case 'notif': {
            var on = b.getAttribute('aria-checked') !== 'true';
            b.setAttribute('aria-checked', on);
            var p = Object.assign({}, M.state.prefs); p.notif = Object.assign({ mutations: false, drop: true, follows: true, battles: true }, p.notif || {}, { mutations: on });
            M.set('prefs', p); M.haptic(10);
            M.toast(on ? 'On te prévient quand ta tenue est mutée.' : 'Notifications de mutation coupées.');
            break;
          }
          case 'to-profile': finish('profile'); break;
          case 'finish': finish(); break;
        }
      });
      el.addEventListener('change', function (e) {
        var s = e.target.closest('[data-ob-birth]'); if (!s) return;
        S.birth[s.getAttribute('data-ob-birth')] = s.value;
        checkAge(el.querySelector('.ob-body'));
      });
      el.addEventListener('keydown', function (e) {
        if (M.sheet.isOpen() || /SELECT|INPUT/.test(e.target.tagName)) return;
        if (['promise', 'splash'].indexOf(S.step) < 0) return;
        if (e.key === 'ArrowRight') { e.preventDefault(); next(); } else if (e.key === 'ArrowLeft') { e.preventDefault(); prev(); }
      });
    },
    unmount: function () { clearTimers(); root = null; }
  });
})();
