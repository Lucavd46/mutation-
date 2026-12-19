/* ==========================================================================
   js/screens/guess.js — DEVINE L'ANCÊTRE · propriétaire : agent FASHION DNA
   5 spécimens (M.data.guess). 20 s par question, 4 vignettes.
   Q1/Q3/Q5 : « qui est le parent direct ? » · Q2/Q4 : « quelle pièce a été transmise ? ».
   Réponse → verdict immédiat + mini-replay de la lignée (la pièce transmise passe de génération en génération).
   Fin : score, x/5, XP (M.addXp) et record (M.state.guess = {best:x/5, played, bestScore}).
   Clavier : 1–4 / A–D choisir · H indice · Entrée suivante · Échap quitter (retour).
   La partie en cours survit à un aller-retour vers #lineage (état en mémoire, chrono en pause) ; « Quitter » l'abandonne.
   ========================================================================== */
(function () {
  'use strict';
  var N = 5, T = 20000, HINT_COST = 40;
  var G = null;                 // partie en cours
  var tick = null, last = 0, offKey = null, offVis = null, root = null, timers = [];

  /* ------------------------------------------------------------------ données de partie */
  function seeded(salt, k) { return M.hash(salt + ':' + k) % 9973; }
  function shuffle(arr, salt) { return arr.map(function (v, i) { return { v: v, k: seeded(salt, i + ':' + (v.id || v)) }; }).sort(function (a, b) { return a.k - b.k; }).map(function (x) { return x.v; }); }

  function newGame() {
    var salt = String(Date.now());
    var qs = shuffle(M.data.guess.slice(), salt).slice(0, N);
    return {
      salt: salt, i: 0, phase: 'q', score: 0, saved: false, xp: 0, record: false,
      qs: qs.map(function (q, k) { return build(q, k % 2 ? 'piece' : 'parent', salt + k); }),
      ans: [], left: T, hint: false
    };
  }

  function build(q, type, salt) {
    var child = M.data.outfit(q.child);
    if (type === 'piece' && (!child || !child.inherited)) type = 'parent';
    if (type === 'parent') {
      var opts = q.options.slice();
      // 4e vignette : une tenue d'une génération voisine, d'une autre branche (jamais le vrai parent)
      // jamais deux choix du même styliste (sinon on croit à un doublon)
      var authors = opts.map(function (id) { var x = M.data.outfit(id); return x && x.author; });
      var pool = M.data.allOutfits().filter(function (o) {
        return o.demo !== false && o.id !== child.id && opts.indexOf(o.id) < 0 && authors.indexOf(o.author) < 0 && o.parent !== child.id && !/^u_/.test(o.id) && Math.abs(o.gen - (child.gen - 1)) <= 1 && o.mode !== 'drop';
      });
      if (pool.length) opts.push(pool[seeded(salt, 'x') % pool.length].id);
      return { type: 'parent', q: q, child: child, options: shuffle(opts, salt), answer: q.answer };
    }
    var ids = M.data.ids(child), inh = child.inherited;
    var others = ids.filter(function (id) { return id !== inh; });
    others = others.filter(M.data.isMain).concat(others.filter(function (id) { return !M.data.isMain(id); })).slice(0, 3);
    if (others.length < 3) {
      var extra = M.data.pieces.filter(function (p) { return ids.indexOf(p.id) < 0 && M.data.isMain(p.id); });
      while (others.length < 3 && extra.length) others.push(extra.splice(seeded(salt, others.length) % extra.length, 1)[0].id);
    }
    return { type: 'piece', q: q, child: child, options: shuffle([inh].concat(others), salt), answer: inh };
  }

  function cur() { return G && G.qs[G.i]; }
  function letter(i) { return 'ABCD'.charAt(i); }

  /* ------------------------------------------------------------------ rendu */
  function topbar(right) {
    return '<header class="gs-top"><button class="ibtn" type="button" data-gs="quit" aria-label="Quitter le jeu">' + M.icon('back') + '</button>' +
      '<div class="gs-top__t"><span class="label label--sm">Arena · mini-jeu</span><h1>Devine l\u2019ancêtre</h1></div>' + (right || '') + '</header>';
  }

  function viewIntro() {
    var g = M.state.guess || { best: 0, played: 0 };
    var q0 = M.data.guess[0], c = M.data.outfit(q0.child), p = M.data.outfit(q0.answer), gp = p && M.data.outfit(p.parent);
    var node = function (o, cls) { return o ? '<span class="gs-hero__n ' + (cls || '') + '">' + M.renderOutfit(o, { mode: 'thumb', highlightInherited: false }) + '</span>' : ''; };
    return topbar('<span class="label label--sm gs-top__r">' + (g.played ? 'Record ' + g.best + '/5' : 'Nouveau') + '</span>') +
      '<div class="gs-intro">' +
      '<div class="gs-hero" aria-hidden="true">' +
      '<div class="gs-hero__col">' + node(gp, 'is-dim') + '<i class="gs-hero__l"></i>' +
      '<span class="gs-hero__q"><b>G?</b><span class="label label--sm">parent</span></span><i class="gs-hero__l"></i>' + node(c, 'is-child') + '</div>' +
      '<div class="gs-hero__txt"><p class="label label--sm label--tx">Mini-jeu de lignée</p>' +
      '<p class="gs-hero__big">Chaque tenue<br>a un parent.</p>' +
      '<p class="t-ed gs-hero__ed">Retrouve-le avant que le chrono ne tombe.</p></div>' + M.regs() + '</div>' +
      '<table class="nomen gs-rules"><thead><tr><th>N°</th><th>Protocole</th><th>Valeur</th></tr></thead><tbody>' +
      '<tr><td>01</td><td>Spécimens à analyser</td><td class="gs-rules__v">5</td></tr>' +
      '<tr><td>02</td><td>Chrono par spécimen</td><td class="gs-rules__v gs-rules__v--red">20 s</td></tr>' +
      '<tr><td>03</td><td>Trouver le parent <span class="t-2">ou</span> la pièce transmise</td><td class="gs-rules__v">4 choix</td></tr>' +
      '<tr><td>04</td><td>Bonne réponse · bonus vitesse</td><td class="gs-rules__v">100 + 5/s</td></tr>' +
      '<tr><td>05</td><td>Indice</td><td class="gs-rules__v">−' + HINT_COST + '</td></tr>' +
      '<tr><td>06</td><td>4/5 et plus</td><td class="gs-rules__v gs-rules__v--acc">Badge</td></tr>' +
      '</tbody></table>' +
      '<div class="gs-intro__cta"><button class="btn btn--primary btn--block btn--lg" type="button" data-gs="start">Lancer l\u2019analyse ' + M.icon('arrowR', { size: 18 }) + '</button>' +
      '<p class="label label--sm gs-keys">Clavier : 1–4 choisir · H indice · Entrée suivant</p></div>' +
      (g.played ? '<p class="label label--sm gs-intro__stats">' + g.played + ' partie' + (g.played > 1 ? 's' : '') + ' · record ' + g.best + '/5' + (g.bestScore ? ' · ' + M.fmt.int(g.bestScore) + ' pts' : '') + '</p>' : '') +
      '</div>';
  }

  function segs() {
    var h = '<div class="gs-segs" role="img" aria-label="Question ' + (G.i + 1) + ' sur ' + N + '">';
    for (var k = 0; k < N; k++) {
      var a = G.ans[k];
      h += '<b class="' + (a ? (a.ok ? 'is-ok' : 'is-ko') : k === G.i ? 'is-cur' : '') + '"></b>';
    }
    return h + '</div>';
  }

  function viewQ() {
    var Q = cur(), c = Q.child, u = M.data.user(c.author), a = G.ans[G.i], done = !!a;
    var secs = Math.ceil(G.left / 1000);
    var head = topbar('<span class="gs-top__score"><span class="label label--sm">Score</span><b data-gs-score>' + M.fmt.int(G.score) + '</b></span>');
    var prompt = Q.type === 'parent'
      ? '<p class="label label--sm label--tx">Question ' + (G.i + 1) + ' · filiation</p><h2 class="gs-ask">Qui est son <em>parent direct</em> ?</h2><p class="t-sm t-2">Une seule pièce principale a été gardée d\u2019une génération à l\u2019autre.</p>'
      : '<p class="label label--sm label--tx">Question ' + (G.i + 1) + ' · transmission</p><h2 class="gs-ask">Quelle pièce a été <em>transmise</em> ?</h2><p class="t-sm t-2">Elle vient de G' + (c.gen - 1) + '. Les accessoires ne se transmettent pas.</p>';
    var hintTxt = Q.type === 'parent' ? Q.q.hint : 'Une pièce principale (haut, couche, bas ou chaussures) — jamais un accessoire.';
    var h = head +
      '<div class="gs-q">' +
      '<div class="gs-meter">' + segs() +
      '<div class="gs-clock' + (secs <= 5 && !done ? ' is-low' : '') + (done ? ' is-done' : '') + '" role="timer" aria-label="Temps restant">' +
      '<span class="gs-clock__n"><b data-gs-sec>' + String(secs).padStart(2, '0') + '</b><i>s</i></span>' +
      '<span class="gs-clock__bar"><i data-gs-bar style="transform:scaleX(' + (G.left / T).toFixed(3) + ')"></i></span>' +
      '<span class="label label--sm gs-clock__q">' + String(G.i + 1).padStart(2, '0') + '/' + String(N).padStart(2, '0') + '</span></div></div>' +
      '<div class="gs-spec">' +
      '<div class="gs-spec__fit">' + M.renderOutfit(c, { mode: 'card', highlightInherited: done }) +
      '<span class="gs-spec__tag label label--sm">Spécimen ' + M.h(c.code) + '·' + M.fmt.gen(c.gen) + '</span></div>' +
      '<div class="gs-spec__side">' +
      '<span class="gs-spec__g" aria-label="Génération ' + c.gen + '">' + M.fmt.gen(c.gen) + '</span>' +
      '<dl class="gs-spec__dl"><dt>Styliste</dt><dd>@' + M.h(c.author) + '</dd><dt>Ville</dt><dd>' + M.h(c.city || (u && u.city) || '—') + '</dd><dt>Daté</dt><dd>' + M.h(M.fmt.date(c.date, 'short')) + '</dd><dt>Parent</dt><dd class="gs-spec__unk">' + (done ? '@' + M.h(M.data.outfit(c.parent).author) : '??????') + '</dd></dl>' +
      (G.hint ? '<p class="gs-hint" role="note"><span class="label label--sm label--tx">Indice · −' + HINT_COST + '</span>' + M.h(hintTxt) + '</p>'
        : '<button class="btn btn--tertiary btn--sm gs-hint-btn" type="button" data-gs="hint"' + (done ? ' disabled' : '') + '>' + M.icon('eye', { size: 16 }) + 'Indice <span class="t-2">−' + HINT_COST + '</span></button>') +
      '</div></div>' +
      '<div class="gs-prompt">' + prompt + '</div>' +
      '<div class="gs-opts gs-opts--' + Q.type + '" role="group" aria-label="Choix">' + Q.options.map(function (id, k) { return option(Q, id, k, a); }).join('') + '</div>' +
      (done ? feedback(Q, a) : '') +
      '<p class="demo-mark">' + M.h(M.data.label) + '</p>' +
      '</div>';
    return h;
  }

  function option(Q, id, k, a) {
    var st = '';
    if (a) st = id === Q.answer ? ' is-right' : id === a.chosen ? ' is-wrong' : ' is-off';
    var mark = a && id === Q.answer ? '<span class="gs-opt__mk gs-opt__mk--ok">' + M.icon('check', { size: 16, stroke: 2.6 }) + 'Exact</span>'
      : a && id === a.chosen ? '<span class="gs-opt__mk gs-opt__mk--ko">' + M.icon('close', { size: 16, stroke: 2.6 }) + 'Ton choix</span>' : '';
    var attrs = ' type="button" data-gs="pick" data-id="' + M.h(id) + '"' + (a ? ' aria-disabled="true" tabindex="-1"' : '');
    if (Q.type === 'parent') {
      var o = M.data.outfit(id), u = o && M.data.user(o.author);
      return '<button class="gs-opt' + st + '"' + attrs + ' aria-label="Choix ' + letter(k) + ' : tenue de @' + M.h(o.author) + (u ? ', ' + M.h(u.city) : '') + '">' +
        '<span class="gs-opt__img">' + M.renderOutfit(o, { mode: 'thumb', highlightInherited: false }) + '</span>' +
        '<span class="gs-opt__cap"><b class="gs-opt__k">' + letter(k) + '</b><span class="gs-opt__who">@' + M.h(o.author) + '</span>' + (a ? '<span class="label label--sm">' + M.h(o.code) + '·' + M.fmt.gen(o.gen) + '</span>' : '') + '</span>' + mark + '</button>';
    }
    var p = M.data.piece(id), cat = M.data.category(id);
    return '<button class="gs-opt gs-opt--pc' + st + '"' + attrs + ' aria-label="Choix ' + letter(k) + ' : ' + M.h(p.name) + '">' +
      '<span class="gs-opt__img piece-tile"><figure class="pc">' + M.pieceImg(id) + '</figure></span>' +
      '<span class="gs-opt__cap"><b class="gs-opt__k">' + letter(k) + '</b><span class="gs-opt__who">' + M.h(p.name) + '</span></span>' +
      '<span class="label label--sm gs-opt__cat">' + M.h(cat ? cat.label : p.cat) + '</span>' + mark + '</button>';
  }

  function verdict(a) {
    if (a.ok) return '<span class="gs-fb__v gs-fb__v--ok">' + M.icon('check', { size: 22, stroke: 2.6 }) + 'Exact</span><span class="gs-fb__pts">+' + a.pts + '<i>pts</i></span>';
    return '<span class="gs-fb__v gs-fb__v--ko">' + M.icon(a.timeout ? 'timer' : 'close', { size: 22, stroke: 2.6 }) + (a.timeout ? 'Temps écoulé' : 'Raté') + '</span><span class="gs-fb__pts gs-fb__pts--ko">+0<i>pts</i></span>';
  }

  /** Mini-replay : la chaîne de la lignée jusqu'à l'enfant, la pièce transmise s'allume de génération en génération. */
  function replay(Q) {
    var c = Q.child, chain = M.data.ancestors(c.id).concat([c]);
    var pid = c.inherited, inf = M.data.inheritance(c);
    // on garde la fin de chaîne : depuis l'apparition de la pièce (au moins le parent), 4 nœuds max
    var startGen = inf ? inf.originGen : c.gen - 1;
    var from = Math.max(0, chain.findIndex(function (o) { return o.gen >= startGen; }) - 1);
    chain = chain.slice(Math.max(from, chain.length - 4));
    var p = M.data.piece(pid);
    var nodes = chain.map(function (o, k) {
      var has = M.data.ids(o).indexOf(pid) >= 0, isC = o.id === c.id, isP = o.id === c.parent;
      return (k ? '<i class="gs-rp__l" style="--d:' + (k * 260 - 120) + 'ms" aria-hidden="true"></i>' : '') +
        '<div class="gs-rp__n' + (isC ? ' is-child' : '') + (isP ? ' is-parent' : '') + '" style="--d:' + (k * 260) + 'ms">' +
        '<span class="gs-rp__g">' + M.fmt.gen(o.gen) + '</span>' +
        '<span class="gs-rp__fit">' + M.renderOutfit(o, { mode: 'thumb', highlightInherited: false }) + '</span>' +
        '<span class="gs-rp__pc' + (has ? ' is-on' : '') + '">' + (has ? '<figure class="pc">' + M.pieceImg(pid, { decorative: true }) + '</figure>' : '<span class="gs-rp__no" aria-hidden="true">—</span>') + '</span>' +
        '<span class="gs-rp__who">' + (isC ? 'spécimen' : '@' + M.h(o.author)) + '</span></div>';
    }).join('');
    return '<div class="gs-rp" aria-label="Trajet de la pièce dans la lignée : ' + M.h(p ? p.name : '') + ' transmis sur ' + (inf ? inf.survived : 2) + ' générations">' +
      '<div class="gs-rp__hd"><span class="label label--sm">Trajet · ' + M.h(c.code) + '</span>' + M.inhTag(1, inf ? inf.originGen : c.gen - 1) + '</div>' +
      '<div class="gs-rp__row">' + nodes + '</div>' +
      '<p class="gs-rp__cap"><b>' + M.h(p ? p.name : '') + '</b> · porté ' + (inf ? inf.survived : 2) + ' générations de suite' + (inf && inf.originGen < c.gen - 1 ? ', depuis ' + M.fmt.gen(inf.originGen) : '') + '</p></div>';
  }

  function feedback(Q, a) {
    var last = G.i === N - 1;
    var c = Q.child, par = M.data.outfit(c.parent), p = M.data.piece(c.inherited), inf = M.data.inheritance(c);
    var explain = Q.type === 'parent' ? Q.q.explain
      : 'Le ' + (p ? p.name.toLowerCase() : 'vêtement') + ' vient de @' + (par ? par.author : '?') + ' (' + M.fmt.gen(c.gen - 1) + ')' + (inf && inf.survived > 2 ? ' et circule depuis ' + M.fmt.gen(inf.originGen) : '') + '. Tout le reste est nouveau.';
    return '<div class="gs-fb' + (a.ok ? ' is-ok' : ' is-ko') + '" role="status" aria-live="polite">' +
      '<div class="gs-fb__hd">' + verdict(a) + '</div>' +
      '<p class="gs-fb__ex">' + M.h(explain) + '</p>' +
      replay(Q) +
      '<div class="gs-fb__acts">' +
      '<button class="btn btn--secondary btn--sm" type="button" data-gs="tree">' + M.icon('tree', { size: 16 }) + 'Lignée</button>' +
      '<button class="btn btn--primary grow" type="button" data-gs="next" data-autofocus>' + (last ? 'Voir le résultat' : 'Spécimen suivant') + M.icon('arrowR', { size: 18 }) + '</button>' +
      '</div></div>';
  }

  function rankOf(n) { return n >= 5 ? ['Généalogiste en chef', 'Lignée lue sans faute.'] : n >= 4 ? ['Généalogiste', 'Badge Généalogiste débloqué.'] : n >= 2 ? ['Assistant de labo', 'Encore un effort pour le badge Généalogiste.'] : ['Stagiaire', 'Les lignées se lisent par la pièce gardée.']; }

  function viewEnd() {
    var ok = G.ans.filter(function (a) { return a.ok; }).length, rk = rankOf(ok), g = M.state.guess || {};
    var rows = G.qs.map(function (Q, k) {
      var a = G.ans[k] || { ok: false, pts: 0 };
      return '<tr class="' + (a.ok ? 'is-ok' : 'is-ko') + '"><td>' + String(k + 1).padStart(2, '0') + '</td>' +
        '<td><span class="gs-end__thumb">' + M.renderOutfit(Q.child, { mode: 'thumb', highlightInherited: false }) + '</span></td>' +
        '<td><b>' + M.h(Q.child.code) + '·' + M.fmt.gen(Q.child.gen) + '</b><span class="t-2">' + (Q.type === 'parent' ? 'Parent : @' + M.h(M.data.outfit(Q.answer).author) : 'Transmis : ' + M.h(M.data.piece(Q.answer).name)) + '</span></td>' +
        '<td class="gs-end__r">' + M.icon(a.ok ? 'check' : 'close', { size: 16, stroke: 2.6 }) + '<span>' + (a.ok ? '+' + a.pts : a.timeout ? 'temps' : '0') + '</span></td></tr>';
    }).join('');
    return topbar('<span class="label label--sm gs-top__r">Rapport</span>') +
      '<div class="gs-end">' +
      '<div class="gs-end__hero">' + M.regs() +
      '<p class="label label--sm label--acc">Analyse terminée · ' + M.fmt.date(new Date().toISOString(), 'short') + '</p>' +
      '<div class="gs-end__score"><b>' + ok + '</b><span>/5</span></div>' +
      '<p class="gs-end__rk">' + M.h(rk[0]) + '</p><p class="t-ed gs-end__ed">' + M.h(rk[1]) + '</p>' +
      '<div class="gs-end__nums">' +
      '<div><b>' + M.fmt.int(G.score) + '</b><span>points</span></div>' +
      '<div class="is-acc"><b>+' + G.xp + '</b><span>XP gagnée</span></div>' +
      '<div><b>' + (g.best || ok) + '/5</b><span>' + 'record' + '</span></div></div>' +
      (G.record ? '<span class="label label--solid gs-end__rec">' + M.icon('crown', { size: 14 }) + 'Nouveau record</span>' : '') +
      '</div>' +
      '<table class="nomen gs-end__t"><thead><tr><th>N°</th><th></th><th>Spécimen</th><th>Résultat</th></tr></thead><tbody>' + rows + '</tbody></table>' +
      (ok >= 3
        ? '<div class="gs-end__acts"><button class="btn btn--primary btn--block btn--lg" type="button" data-gs="share" data-autofocus>' + M.icon('share', { size: 18 }) + 'Partager mon score</button>' +
          '<div class="gs-end__row"><button class="btn btn--secondary" type="button" data-gs="again">' + M.icon('shuffle', { size: 18 }) + 'Rejouer</button>' +
          '<button class="btn btn--secondary" type="button" data-gs="arena">Arena</button></div></div>'
        : '<div class="gs-end__acts"><button class="btn btn--primary btn--block btn--lg" type="button" data-gs="again" data-autofocus>' + M.icon('shuffle', { size: 18 }) + 'Rejouer · nouveaux choix</button>' +
          '<div class="gs-end__row"><button class="btn btn--secondary" type="button" data-gs="share">' + M.icon('share', { size: 18 }) + 'Partager</button>' +
          '<button class="btn btn--secondary" type="button" data-gs="arena">Arena</button></div></div>') +
      '<p class="demo-mark">' + M.h(M.data.label) + '</p></div>';
  }

  function shareEnd() {
    var ok = G.ans.filter(function (a) { return a.ok; }).length, rk = rankOf(ok);
    if (!M.ar || !M.ar.share) return;
    M.haptic(8);
    M.ar.share({
      label: 'Partager mon score Devine l\u2019ancêtre', kicker: 'Devine l\u2019ancêtre',
      big: ok + '/5', title: rk[0] + ' · ' + M.fmt.int(G.score) + ' points',
      sub: 'Tu reconnais le parent d\u2019une tenue ? Prouve-le.',
      outfits: G.qs.map(function (Q) { return Q.child; }).concat(G.qs.slice(0, 4).map(function (Q) { return M.data.outfit(Q.child.parent) || null; })),
      link: 'mutation.app/ancetre/@' + (M.ar.me ? M.ar.me() : 'toi')
    });
  }

  /* ------------------------------------------------------------------ cycle */
  function paint(focus) {
    if (!root) return;
    var box = root.querySelector('.gs');
    if (!box) return;
    var phase = !G ? 'intro' : G.phase;
    box.setAttribute('data-phase', phase);
    box.innerHTML = phase === 'intro' ? viewIntro() : phase === 'end' ? viewEnd() : viewQ();
    if (M.reducedMotion()) box.classList.add('is-rm');
    if (focus) {
      var f = box.querySelector(focus);
      if (f) { try { f.focus({ preventScroll: true }); } catch (e) { f.focus(); } }
    }
  }

  function stopClock() { if (tick) { clearInterval(tick); tick = null; } }
  function startClock() {
    stopClock();
    if (!G || G.phase !== 'q' || G.ans[G.i]) return;
    last = performance.now();
    tick = setInterval(function () {
      var now = performance.now(); G.left = Math.max(0, G.left - (now - last)); last = now;
      var s = Math.ceil(G.left / 1000);
      var bar = root && root.querySelector('[data-gs-bar]'), num = root && root.querySelector('[data-gs-sec]'), clk = root && root.querySelector('.gs-clock');
      if (bar) bar.style.transform = 'scaleX(' + (G.left / T).toFixed(3) + ')';
      if (num && num.textContent !== String(s).padStart(2, '0')) {
        num.textContent = String(s).padStart(2, '0');
        if (s <= 5 && clk) { clk.classList.add('is-low'); if (s > 0) M.haptic(6); }
      }
      if (G.left <= 0) answer(null);
    }, 100);
  }

  function answer(id) {
    var Q = cur(); if (!Q || G.ans[G.i]) return;
    stopClock();
    var ok = id === Q.answer, secs = Math.ceil(G.left / 1000);
    var pts = ok ? Math.max(20, 100 + secs * 5 - (G.hint ? HINT_COST : 0)) : 0;
    G.ans[G.i] = { ok: ok, chosen: id, pts: pts, timeout: id === null, hint: G.hint };
    G.score += pts;
    M.haptic(ok ? 12 : 30);
    paint();
    var fb = root.querySelector('.gs-fb');
    if (fb) later(function () { reveal(fb); }, 60);
  }

  /** Fait défiler l'écran (et lui seul : jamais scrollIntoView, qui décalerait la coquille) jusqu'au bas du verdict. */
  function reveal(fb) {
    var scr = root && root.closest('.scr'); if (!scr || !fb.isConnected) return;
    var k = M.scale || 1, r = fb.getBoundingClientRect(), sr = scr.getBoundingClientRect();
    var delta = (r.bottom - sr.bottom) / k + 12;
    if (delta > 0) { try { scr.scrollTo({ top: scr.scrollTop + delta, behavior: M.reducedMotion() ? 'auto' : 'smooth' }); } catch (e) { scr.scrollTop += delta; } }
    var nx = fb.querySelector('[data-gs="next"]'); if (nx) { try { nx.focus({ preventScroll: true }); } catch (e) { nx.focus(); } }
  }

  function next() {
    if (!G) return;
    if (G.i < N - 1) { G.i++; G.left = T; G.hint = false; G.phase = 'q'; paint(); scrollTop(); startClock(); return; }
    finish();
  }

  function finish() {
    G.phase = 'end';
    if (!G.saved) {
      G.saved = true;
      var ok = G.ans.filter(function (a) { return a.ok; }).length;
      var g = M.state.guess || { best: 0, played: 0 };
      G.record = (g.played || 0) > 0 && ok > (g.best || 0);   /* pas de « record » dès la première partie */
      G.xp = ok * 10 + (ok === N ? 20 : 0);
      M.set('guess', { best: Math.max(g.best || 0, ok), played: (g.played || 0) + 1, bestScore: Math.max(g.bestScore || 0, G.score) });
      if (G.xp) M.addXp(G.xp);   /* « +XP » est affiché dans le rapport : pas de toast sur les boutons */
    }
    paint('[data-autofocus]'); scrollTop();
  }

  function scrollTop() { var s = root && root.closest('.scr'); if (s) s.scrollTop = 0; }
  function later(fn, ms) { timers.push(setTimeout(fn, ms)); }

  function act(kind, t) {
    switch (kind) {
      case 'start': case 'again': G = newGame(); paint(); scrollTop(); startClock(); break;
      case 'pick': if (G && G.phase === 'q' && !G.ans[G.i]) answer(t.getAttribute('data-id')); break;
      case 'hint':
        if (G && !G.ans[G.i] && !G.hint) { G.hint = true; var l = G.left; paint(); G.left = l; startClock(); var h = root.querySelector('.gs-hint'); if (h) h.setAttribute('tabindex', '-1'); }
        break;
      case 'next': next(); break;
      case 'share': if (G && G.phase === 'end') shareEnd(); break;
      case 'tree': stopClock(); M.go('lineage', { id: cur().child.id }); break;
      case 'arena': G = null; M.go('arena', {}, { dir: 'back' }); break;
      case 'quit':
        // quitter = abandonner la partie (seul l'aller-retour « Lignée » la conserve, chrono en pause)
        G = null; stopClock(); M.back(); break;
    }
  }

  M.screen('guess', {
    title: 'Devine l\u2019ancêtre', nav: 'arena', tabbar: false, scroll: true,
    render: function () { return '<div class="gs" data-phase="intro"></div>'; },
    mount: function (el) {
      root = el;
      paint();
      el.addEventListener('click', function (e) {
        var t = e.target.closest('[data-gs]'); if (!t || !el.contains(t)) return;
        if (t.disabled || t.getAttribute('aria-disabled') === 'true') return;
        act(t.getAttribute('data-gs'), t);
      });
      var onKey = function (e) {
        if (M.sheet && M.sheet.isOpen && M.sheet.isOpen()) return;
        if (e.altKey || e.ctrlKey || e.metaKey) return;
        var tag = (e.target && e.target.tagName) || '';
        if (tag === 'INPUT' || tag === 'TEXTAREA') return;
        var k = e.key;
        if (!G || G.phase === 'intro') { if (k === 'Enter' && (!e.target || e.target === document.body)) { e.preventDefault(); act('start'); } return; }
        if (G.phase === 'q' && !G.ans[G.i]) {
          var idx = '1234'.indexOf(k); if (idx < 0) idx = 'abcd'.indexOf(k.toLowerCase());
          if (idx >= 0 && k.length === 1) { e.preventDefault(); var o = cur().options[idx]; if (o) answer(o); return; }
          if (k === 'h' || k === 'H') { e.preventDefault(); act('hint'); return; }
        } else if (G.phase === 'q' && k === 'Enter' && !(e.target && e.target.closest && e.target.closest('button'))) { e.preventDefault(); next(); }
        if (k === 'Escape') { e.preventDefault(); act('quit'); }
      };
      document.addEventListener('keydown', onKey);
      offKey = function () { document.removeEventListener('keydown', onKey); };
      var onVis = function () { if (document.hidden) stopClock(); else startClock(); };
      document.addEventListener('visibilitychange', onVis);
      offVis = function () { document.removeEventListener('visibilitychange', onVis); };
      if (G && G.phase === 'q') startClock();
    },
    unmount: function () {
      stopClock();
      timers.forEach(clearTimeout); timers = [];
      if (offKey) offKey(); if (offVis) offVis(); offKey = offVis = null;
      root = null;
    }
  });
})();
