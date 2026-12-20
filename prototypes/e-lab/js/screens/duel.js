/* ==========================================================================
   js/screens/duel.js — SWIPE DUEL · propriétaire : agent ARENA
   10 paires (M.data.duelPairs), même mise en scène que la Battle, en plus rapide :
   deux tenues debout côte à côte, entrée depuis les bords + éclair VS (sans compte à rebours).
   Choix : glisser la tenue vers le haut, appui long, tap, boutons « Gauche / Droite », touches ← → ou 1 / 2.
   Retour immédiat « toi vs la communauté » puis paire suivante. Fin : % d'accord + XP (1 XP par duel, §5.1).
   ========================================================================== */
(function () {
  'use strict';
  var AR = M.ar;
  var N = 10;
  var S = null;          // session en cours { order[], i, picks[], busy }
  var timers = [], offKey = null, unbind = null, stopIntro = null;

  function later(fn, ms) { timers.push(setTimeout(fn, ms)); }
  function newSession() {
    var P = M.data.duelPairs.map(function (p, k) { return { a: p.a, b: p.b, crowdA: p.crowdA, k: k }; });
    // ordre et côtés variés à chaque partie (évite d'apprendre la position)
    var salt = Date.now();
    P.sort(function (x, y) { return (M.hash(salt + ':' + x.k) % 997) - (M.hash(salt + ':' + y.k) % 997); });
    P = P.map(function (p) { return M.hash(salt + 's' + p.k) % 2 ? { a: p.b, b: p.a, crowdA: 1 - p.crowdA, k: p.k } : p; });
    return { order: P.slice(0, N), i: 0, picks: [], busy: false };
  }

  function card(side, id) {
    var o = M.data.outfit(id);
    var u = o && M.data.user(o.author);
    var where = side === 'a' ? 'de gauche' : 'de droite';
    return AR.vcard(side, o, {
      voteable: true, label: 'Choisir la tenue ' + where + (o ? ' (' + o.code + ')' : ''),
      extra: '<span class="du-crowd" aria-hidden="true"><b class="du-crowd__n">0\u202F%</b><span>de la communauté</span><i class="du-crowd__bar"><i></i></i></span>',
      id: '<p class="du-meta">' + (o ? M.h(o.code) + ' · ' + M.fmt.gen(o.gen) + (u ? ' · ' + M.h(u.city) : '') : '') + '</p>'
    });
  }

  function progress() {
    var s = '';
    for (var k = 0; k < N; k++) {
      var p = S.picks[k];
      s += '<b class="' + (k < S.picks.length ? 'is-on' + (p && !p.agree ? ' is-rare' : '') : k === S.i ? 'is-cur' : '') + '"></b>';
    }
    return s;
  }

  function play() {
    var p = S.order[S.i];
    return '<div class="du" data-state="play" data-arena>' +
      '<div class="du-top"><button type="button" class="ibtn" data-back aria-label="Quitter le Swipe Duel">' + M.icon('close') + '</button>' +
      '<div class="grow"><p class="label label--sm du-top__k"><span>Swipe Duel · laquelle tu portes ?</span><span class="t-num">' + String(S.i + 1).padStart(2, '0') + ' / ' + N + '</span></p>' +
      '<div class="progress--seg du-prog" role="progressbar" aria-label="Progression" aria-valuemin="0" aria-valuemax="' + N + '" aria-valuenow="' + S.picks.length + '">' + progress() + '</div></div></div>' +
      '<div class="bt-ring du-ring" data-ring>' + card('a', p.a) + card('b', p.b) +
      '<span class="bt-vsx" aria-hidden="true"><i></i><b>VS</b></span>' +
      '<p class="du-verdict" role="status" aria-live="polite"></p></div>' +
      '<div class="bt-dock du-dock">' +
      (S.i === 0 && !S.picks.length ? '<p class="bt-hint du-hint"><b>' + M.icon('arrowR', { size: 18 }) + 'Glisse ta préférée vers le haut</b><span>ou touche-la · pas de bonne réponse, juste ton goût</span></p>' : '') +
      '<div class="bt-pick"><button type="button" class="btn btn--secondary" data-pick="a">' + M.icon('arrowL', { size: 18 }) + 'Gauche</button><button type="button" class="btn btn--secondary" data-pick="b">Droite' + M.icon('arrowR', { size: 18 }) + '</button></div>' +
      '<p class="demo-mark bt-demo">' + M.h(M.data.label) + '</p></div></div>';
  }

  function verdictText(agree, pct) {
    return agree ? '<b>En phase</b> · ' + pct + '\u202F% pensent comme toi' : '<b>Goût rare</b> · seuls ' + pct + '\u202F% ont fait ce choix';
  }

  function end() {
    var ag = S.picks.filter(function (p) { return p.agree; }).length, pct = Math.round(ag / N * 100);
    var prof = profileOf(pct);
    var cells = S.picks.map(function (p, k) {
      var mine = p.side === 'a' ? p.crowdA : 1 - p.crowdA;
      return '<li class="' + (p.agree ? 'is-ag' : 'is-rare') + '" style="--i:' + k + '"><span class="du-cell__th">' + M.renderOutfit(M.data.outfit(p.side === 'a' ? p.a : p.b), { mode: 'thumb', highlightInherited: false }) + '</span><b class="t-num">' + Math.round(mine * 100) + '</b></li>';
    }).join('');
    return '<div class="du du--end" data-state="end"><div class="du-end">' + M.regs() +
      '<div class="du-end__top"><button type="button" class="ibtn" data-back aria-label="Retour">' + M.icon('close') + '</button><span class="label">Swipe Duel · 10 / 10</span></div>' +
      '<p class="label label--acc">Ton goût vs la communauté</p>' +
      '<p class="du-end__pct"><span data-to="' + pct + '">' + pct + '</span><small>\u202F%</small></p>' +
      '<p class="du-end__k">d\u2019accord avec la majorité</p>' +
      '<div class="du-end__prof"><span class="label label--box label--tx">Profil</span><b>' + prof[0] + '</b></div>' +
      '<p class="t-ed du-end__ed">' + prof[1] + '</p>' +
      '<ol class="du-cells" aria-label="Détail des 10 duels : pourcentage de la communauté qui a fait ton choix">' + cells + '</ol>' +
      '<p class="label du-cells__k"><span><i class="du-key du-key--ag"></i>En phase</span><span><i class="du-key du-key--rare"></i>Goût rare</span><span>% qui ont fait ton choix</span></p>' +
      '<div class="du-xp"><span class="du-xp__n">+' + N + '\u202FXP</span><span class="t-sm t-2">1 XP par duel · 60 XP max par jour</span></div>' +
      '<div class="du-end__cta"><button type="button" class="btn btn--primary btn--block btn--lg" data-act="share">' + M.icon('share') + 'Partager mon profil</button>' +
      '<div class="du-end__row"><button type="button" class="btn btn--secondary" data-act="again">' + M.icon('shuffle') + 'Rejouer</button>' +
      '<button type="button" class="btn btn--secondary" data-go="arena" data-dir="back">Arena</button></div></div>' +
      '<p class="t-sm t-2 du-end__note">Aucune bonne réponse : la majorité n\u2019a pas raison, elle est juste majoritaire. Ton accord ne change jamais le poids de tes votes.</p>' +
      '<p class="demo-mark">' + M.h(M.data.label) + '</p></div></div>';
  }

  function profileOf(pct) {
    return pct >= 70 ? ['Dans le flow', 'Tu lis la communauté comme personne. Tes choix ressemblent au feed de demain.'] :
      pct >= 40 ? ['Équilibré', 'Tu suis les classiques et tu oses quand il faut. Le profil le plus difficile à prévoir.'] :
        ['Avant-garde', 'Tu vois ce que les autres ne voient pas encore. Les lignées rares ont besoin de toi.'];
  }
  function shareEnd() {
    var ag = S.picks.filter(function (p) { return p.agree; }).length, pct = Math.round(ag / N * 100), prof = profileOf(pct);
    AR.share({
      label: 'Partager mon profil Swipe Duel', kicker: 'Swipe Duel · 10 duels',
      big: String(pct), unit: '\u202F%', title: 'd\u2019accord avec la majorité · profil ' + prof[0],
      sub: 'Et toi, tu penses comme la communauté ?',
      outfits: S.picks.map(function (p) { return M.data.outfit(p.side === 'a' ? p.a : p.b); }),
      link: 'mutation.app/duel/@' + AR.me()
    });
  }

  /* ------------------------------------------------------------------ interactions */
  function pick(el, side) {
    if (!S || S.busy || S.i >= N) return;
    S.busy = true;
    if (stopIntro) { stopIntro(); stopIntro = null; }
    var p = S.order[S.i], crowd = side === 'a' ? p.crowdA : 1 - p.crowdA, agree = crowd >= 0.5;
    S.picks.push({ a: p.a, b: p.b, crowdA: p.crowdA, side: side, agree: agree });
    M.haptic(agree ? 12 : [8, 30, 8]);
    var du = el.querySelector('.du');
    du.classList.add('is-locked', 'is-chosen', 'pick-' + side);
    ['a', 'b'].forEach(function (s) {
      var w = du.querySelector('.ar-vcw--' + s), v = s === 'a' ? p.crowdA : 1 - p.crowdA;
      w.querySelector('.du-crowd__n').textContent = Math.round(v * 100) + '\u202F%';
      w.querySelector('.du-crowd__bar > i').style.setProperty('--v', Math.round(v * 100) + '%');
      w.classList.add(s === side ? 'is-pick' : 'is-out');
      if (s === side) w.querySelector('.ar-vc__stamp').innerHTML = M.icon('check', { size: 14, stroke: 2.4 }) + 'Ton choix';
    });
    var vd = du.querySelector('.du-verdict');
    vd.innerHTML = verdictText(agree, Math.round(crowd * 100));
    vd.classList.add('is-on', agree ? 'is-ag' : 'is-rare');
    var seg = M.$$('.du-prog b', du)[S.i]; if (seg) { seg.className = 'is-on' + (agree ? '' : ' is-rare'); }
    M.$$('[data-pick]', du).forEach(function (b) { b.disabled = true; });
    var rm = M.reducedMotion();
    later(function () {
      S.i++;
      if (S.i >= N) { finish(el); return; }
      if (rm) { swap(el); return; }
      du.classList.add('is-leave');
      later(function () { swap(el); }, 200);
    }, rm ? 1000 : 900);
  }

  /* filet local : la nav masquée déborde de .phone, qui peut alors défiler (à corriger côté socle : overflow:clip) */
  function unscroll() { var ph = M.$('.phone'); if (ph && ph.scrollTop) ph.scrollTop = 0; }
  function bind(el, intro) {
    if (unbind) { unbind(); unbind = null; }
    var du = el.querySelector('.du[data-state="play"]'); if (!du) return;
    unbind = AR.bindVote(du, function (side) { pick(el, side); });
    if (intro) stopIntro = AR.intro(du, { fast: true, countdown: false });
  }
  function swap(el) {
    unscroll();
    el.innerHTML = play();
    S.busy = false;
    bind(el, true);
  }

  function finish(el) {
    var ag = S.picks.filter(function (p) { return p.agree; }).length;
    var d = M.state.duel || { done: 0, agree: 0, history: [] };
    M.set('duel', { done: (d.done || 0) + N, agree: (d.agree || 0) + ag, history: (d.history || []).concat([{ at: Date.now(), agree: ag, n: N }]).slice(-20) });
    M.addXp(N);   /* « +10 XP » est affiché sur l'écran de fin : pas de toast par-dessus les boutons */
    M.haptic([12, 50, 12, 50, 24]);
    el.innerHTML = end();
    unscroll();
    S.busy = false;
    var big = el.querySelector('[data-to]');
    if (big && !M.reducedMotion()) {
      var to = +big.getAttribute('data-to'), t0 = performance.now();
      (function step(t) { var k = M.clamp((t - t0) / 800, 0, 1); big.textContent = Math.round(to * (1 - Math.pow(1 - k, 3))); if (k < 1) raf = requestAnimationFrame(step); })(t0);
    }
    var b = el.querySelector('[data-act="share"]'); if (b) b.focus({ preventScroll: true });
  }
  var raf = 0;

  M.screen('duel', {
    title: 'Swipe Duel', nav: 'arena', tabbar: false, scroll: false,
    render: function () { S = newSession(); return play(); },
    mount: function (el) {
      bind(el, true);
      el.addEventListener('click', function (e) {
        var t = e.target.closest('[data-vote]');
        if (t) {
          var du = el.querySelector('.du');
          if (du && AR.gestured(du)) return;          // le glissé / l'appui long a déjà choisi
          pick(el, t.getAttribute('data-vote')); return;
        }
        if ((t = e.target.closest('[data-pick]'))) { pick(el, t.getAttribute('data-pick')); return; }
        if (e.target.closest('[data-act="share"]') && S && S.picks.length >= N) { M.haptic(8); shareEnd(); return; }
        if (e.target.closest('[data-act="again"]')) { S = newSession(); el.innerHTML = play(); bind(el, true); M.haptic(10); }
      });
      function onKey(e) {
        if (M.sheet.isOpen() || !S) return;
        if (S.i >= N) return;
        var k = e.key;
        if (k === 'ArrowLeft' || k === '1') { e.preventDefault(); pick(el, 'a'); }
        else if (k === 'ArrowRight' || k === '2') { e.preventDefault(); pick(el, 'b'); }
      }
      document.addEventListener('keydown', onKey);
      offKey = function () { document.removeEventListener('keydown', onKey); };
    },
    unmount: function () {
      timers.forEach(clearTimeout); timers = []; cancelAnimationFrame(raf);
      if (offKey) offKey(); offKey = null;
      if (unbind) unbind(); unbind = null;
      if (stopIntro) stopIntro(); stopIntro = null;
      S = null;
    }
  });
})();
