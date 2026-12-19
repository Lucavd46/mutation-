/* ==========================================================================
   js/screens/duel.js — SWIPE DUEL · propriétaire : agent ARENA
   10 paires (M.data.duelPairs), deux tenues plein écran (haut / bas).
   Choix : swipe vers la tenue (↑ haut / ↓ bas), tap sur une moitié, boutons, flèches ↑↓ ou touches 1/2.
   Retour immédiat « toi vs la communauté » puis paire suivante. Fin : % d'accord + XP (1 XP par duel, §5.1).
   ========================================================================== */
(function () {
  'use strict';
  var AR = M.ar;
  var N = 10;
  var S = null;          // session en cours { order[], i, picks[], busy }
  var timers = [], offKey = null;

  function later(fn, ms) { timers.push(setTimeout(fn, ms)); }
  function newSession() {
    var P = M.data.duelPairs.map(function (p, k) { return { a: p.a, b: p.b, crowdA: p.crowdA, k: k }; });
    // ordre et côtés variés à chaque partie (évite d'apprendre la position)
    var salt = Date.now();
    P.sort(function (x, y) { return (M.hash(salt + ':' + x.k) % 997) - (M.hash(salt + ':' + y.k) % 997); });
    P = P.map(function (p) { return M.hash(salt + 's' + p.k) % 2 ? { a: p.b, b: p.a, crowdA: 1 - p.crowdA, k: p.k } : p; });
    return { order: P.slice(0, N), i: 0, picks: [], busy: false };
  }

  function half(side, id) {
    var o = M.data.outfit(id);
    var u = o && M.data.user(o.author);
    return '<div class="du-half du-half--' + side + '" data-side="' + side + '">' +
      '<div class="du-fit">' + (o ? M.renderOutfit(o, { mode: 'flatlay', full: true, highlightInherited: false, regs: true }) : '') + '</div>' +
      '<span class="du-l" aria-hidden="true">' + (side === 'a' ? 'A' : 'B') + '</span>' +
      '<span class="du-meta label label--sm">' + (o ? M.h(o.code) + ' · ' + M.fmt.gen(o.gen) + (u ? ' · ' + M.h(u.city) : '') : '') + '</span>' +
      '<div class="du-crowd" aria-hidden="true"><b class="du-crowd__n">0\u202F%</b><span class="label label--sm">de la communauté</span><i class="du-crowd__bar"><i></i></i></div>' +
      '<span class="du-pick">' + M.icon('check', { size: 14, stroke: 2.4 }) + 'Ton choix</span>' +
      '<button type="button" class="du-tap" data-pick="' + side + '" aria-label="Choisir la tenue ' + (side === 'a' ? 'du haut' : 'du bas') + ' (' + (o ? M.h(o.code) : '') + ')"></button>' +
      '</div>';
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
    return '<div class="du" data-state="play">' +
      '<div class="du-top"><button type="button" class="ibtn" data-back aria-label="Quitter le Swipe Duel">' + M.icon('close') + '</button>' +
      '<div class="grow"><div class="progress--seg du-prog" role="progressbar" aria-label="Progression" aria-valuemin="0" aria-valuemax="' + N + '" aria-valuenow="' + S.picks.length + '">' + progress() + '</div>' +
      '<p class="label label--sm du-top__k"><span>Swipe Duel</span><span class="t-num" data-count>' + String(S.i + 1).padStart(2, '0') + ' / ' + N + '</span></p></div></div>' +
      '<div class="du-stage" data-stage>' + half('a', p.a) + half('b', p.b) +
      '<div class="du-seam"><button type="button" class="du-btn" data-pick="a" aria-label="Choisir la tenue du haut">' + M.icon('arrowR', { size: 18 }) + '<span>Haut</span></button>' +
      '<span class="du-vs" aria-hidden="true">VS</span>' +
      '<button type="button" class="du-btn" data-pick="b" aria-label="Choisir la tenue du bas"><span>Bas</span>' + M.icon('arrowR', { size: 18 }) + '</button></div>' +
      '<p class="du-verdict" role="status" aria-live="polite"></p>' +
      (S.i === 0 && !S.picks.length ? '<p class="du-hint" aria-hidden="true"><span>Glisse vers la tenue que tu préfères</span><span class="label label--sm">↑ haut · ↓ bas · ou touche-la</span></p>' : '') +
      '</div><p class="demo-mark du-demo">' + M.h(M.data.label) + '</p></div>';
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
    var p = S.order[S.i], crowd = side === 'a' ? p.crowdA : 1 - p.crowdA, agree = crowd >= 0.5;
    S.picks.push({ a: p.a, b: p.b, crowdA: p.crowdA, side: side, agree: agree });
    M.haptic(agree ? 12 : [8, 30, 8]);
    var du = el.querySelector('.du'), stage = el.querySelector('[data-stage]');
    stage.classList.remove('is-drag'); stage.style.removeProperty('--dy');
    stage.classList.add('is-chosen', 'pick-' + side);
    ['a', 'b'].forEach(function (s) {
      var h = stage.querySelector('.du-half--' + s), v = s === 'a' ? p.crowdA : 1 - p.crowdA;
      h.querySelector('.du-crowd__n').textContent = Math.round(v * 100) + '\u202F%';
      h.querySelector('.du-crowd__bar > i').style.setProperty('--v', Math.round(v * 100) + '%');
      if (s === side) h.classList.add('is-pick'); else h.classList.add('is-other');
    });
    var vd = stage.querySelector('.du-verdict');
    vd.innerHTML = verdictText(agree, Math.round(crowd * 100));
    vd.classList.add('is-on', agree ? 'is-ag' : 'is-rare');
    var seg = M.$$('.du-prog b', du)[S.i]; if (seg) { seg.className = 'is-on' + (agree ? '' : ' is-rare'); }
    M.$$('.du-tap, .du-btn', du).forEach(function (b) { b.disabled = true; });
    var rm = M.reducedMotion();
    later(function () {
      S.i++;
      if (S.i >= N) { finish(el); return; }
      if (rm) { swap(el); return; }
      stage.classList.add('is-leave');
      later(function () { swap(el); }, 170);
    }, rm ? 900 : 780);
  }

  /* filet local : la nav masquée déborde de .phone, qui peut alors défiler (à corriger côté socle : overflow:clip) */
  function unscroll() { var ph = M.$('.phone'); if (ph && ph.scrollTop) ph.scrollTop = 0; }
  function swap(el) {
    unscroll();
    el.innerHTML = play();
    S.busy = false;
    var st = el.querySelector('[data-stage]');
    if (!M.reducedMotion()) st.classList.add('is-enter');
    bindDrag(el);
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

  /* swipe vertical (pointer events) — deltas divisés par M.scale (téléphone mis à l'échelle) */
  function bindDrag(el) {
    var st = el.querySelector('[data-stage]'); if (!st) return;
    var y0 = null, x0 = 0, dy = 0, id = null;
    st.addEventListener('pointerdown', function (e) {
      if (S.busy || e.button > 0 || e.target.closest('.du-btn')) return;
      y0 = e.clientY; x0 = e.clientX; dy = 0; id = e.pointerId; st._dragged = false;
      var hint = st.querySelector('.du-hint'); if (hint) hint.classList.add('is-gone');
    });
    st.addEventListener('pointermove', function (e) {
      if (y0 == null || e.pointerId !== id) return;
      dy = (e.clientY - y0) / (M.scale || 1);
      if (Math.abs(dy) > 8) {
        if (!st.classList.contains('is-drag')) { st.classList.add('is-drag'); try { st.setPointerCapture(id); } catch (err) { } }
        st.style.setProperty('--dy', M.clamp(dy, -160, 160).toFixed(1) + 'px');
        st.classList.toggle('lean-a', dy < -30); st.classList.toggle('lean-b', dy > 30);
      }
    });
    function up(e) {
      if (y0 == null || (e && e.pointerId !== id)) return;
      var dx = e ? (e.clientX - x0) / (M.scale || 1) : 0, was = st.classList.contains('is-drag');
      y0 = null;
      st.classList.remove('lean-a', 'lean-b');
      if (was && Math.abs(dy) > 64) { e.preventDefault(); pick(el, dy < 0 ? 'a' : 'b'); }
      else { st.classList.remove('is-drag'); st.style.removeProperty('--dy'); }
      st._dragged = was; void dx;
    }
    st.addEventListener('pointerup', up);
    st.addEventListener('pointercancel', function () { y0 = null; st.classList.remove('is-drag', 'lean-a', 'lean-b'); st.style.removeProperty('--dy'); });
  }

  M.screen('duel', {
    title: 'Swipe Duel', nav: 'arena', tabbar: false, scroll: false,
    render: function () { S = newSession(); return play(); },
    mount: function (el) {
      bindDrag(el);
      el.addEventListener('click', function (e) {
        var t = e.target.closest('[data-pick]');
        if (t) {
          var st = el.querySelector('[data-stage]');
          if (st && st._dragged) { st._dragged = false; return; }   // un swipe n'est pas un tap
          pick(el, t.getAttribute('data-pick')); return;
        }
        if (e.target.closest('[data-act="share"]') && S && S.picks.length >= N) { M.haptic(8); shareEnd(); return; }
        if (e.target.closest('[data-act="again"]')) { S = newSession(); el.innerHTML = play(); bindDrag(el); M.haptic(10); }
      });
      function onKey(e) {
        if (M.sheet.isOpen() || !S) return;
        if (S.i >= N) return;
        var k = e.key;
        if (k === 'ArrowUp' || k === 'ArrowLeft' || k === '1') { e.preventDefault(); pick(el, 'a'); }
        else if (k === 'ArrowDown' || k === 'ArrowRight' || k === '2') { e.preventDefault(); pick(el, 'b'); }
      }
      document.addEventListener('keydown', onKey);
      offKey = function () { document.removeEventListener('keydown', onKey); };
    },
    unmount: function () { timers.forEach(clearTimeout); timers = []; cancelAnimationFrame(raf); if (offKey) offKey(); offKey = null; S = null; }
  });
})();
