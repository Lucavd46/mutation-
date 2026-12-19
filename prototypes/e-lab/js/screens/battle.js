/* ==========================================================================
   js/screens/battle.js — BATTLE 1 vs 1 · propriétaire : agent ARENA
   Vues : défi en création (CH-xxxx, simulé) · vote anonyme (BT-0412) · vote enregistré
          · résultat + révélation animée (BT-0398, ou simulation de clôture).
   Score Bradley-Terry (M.ar.bt), rating Glicko-2 (M.ar.glicko), tags en vocabulaire contrôlé.
   ========================================================================== */
(function () {
  'use strict';
  var AR = M.ar;
  var DEF_ID = 'BT-0412';

  /* ------------------------------------------------------------------ modèle normalisé */
  function challenge(id) { return AR.get().challenges.filter(function (c) { return c.id === id; })[0] || null; }

  var challengeOutfits = AR.challengeOutfits;

  /** → { id, local, status:'vote'|'voted'|'creating'|'done', title, seed, A:{o,u}, B:{o,u}, votes, endsSec|deadline, result } */
  function model(id) {
    var b = M.data.battle(id), a = AR.get(), mine = M.state.votes && M.state.votes[id];
    if (b) {
      var A = M.data.outfit(b.a), B = M.data.outfit(b.b);
      var m = { id: b.id, local: false, title: AR.cap(b.title.replace('Point de départ : ', '')), seed: { type: 'piece', piece: b.start },
        A: { o: A, u: M.data.user(A.author) }, B: { o: B, u: M.data.user(B.author) }, mine: mine || null, rule: b.rule, endsSec: b.endsInSec };
      if (b.status === 'done') {
        m.status = 'done'; m.date = b.endedAt;
        m.result = { votes: b.votes, winner: b.winner, rating: b.rating, upset: !!b.upset };
      } else {
        var v = { a: b.votes.a + (mine === 'a' ? 1 : 0), b: b.votes.b + (mine === 'b' ? 1 : 0) };
        m.status = a.revealed[b.id] ? 'done' : mine ? 'voted' : 'vote';
        if (m.status === 'done') {
          var w = v.a >= v.b ? 'a' : 'b';
          var ra = m.A.u.rating, rb = m.B.u.rating;
          var ga = AR.glicko(ra, 70, rb, 70, w === 'a' ? 1 : 0), gb = AR.glicko(rb, 70, ra, 70, w === 'b' ? 1 : 0);
          m.date = AR.today();
          m.result = { votes: v, winner: w, rating: { a: { before: ra, after: ga.r, rd: ga.rd }, b: { before: rb, after: gb.r, rd: gb.rd } }, upset: (w === 'a' ? ra < rb : rb < ra) };
        }
      }
      return m;
    }
    var c = challenge(id); if (!c) return null;
    var oo = challengeOutfits(c);
    var me = M.data.user('toi'), opp = M.data.user(c.opp);
    return { id: c.id, local: true, c: c, title: 'Défi vs @' + c.opp, seed: c.seed, A: { o: oo.a, u: me }, B: { o: oo.b, u: opp }, mine: null,
      status: c.status, deadline: c.created + 864e5, result: c.result || null, date: c.result ? c.result.date : null,
      rule: 'Même point de départ, 3 à 6 pièces principales, vote anonyme de la communauté. Tu ne votes pas sur ta propre Battle.' };
  }

  /* ------------------------------------------------------------------ fragments */
  function seedStrip(m) {
    var s = m.seed;
    if (s.type === 'piece') {
      var p = M.data.piece(s.piece);
      return '<div class="bt-seed"><div class="piece-tile bt-seed__tile"><figure class="pc">' + M.pieceImg(s.piece) + '</figure></div>' +
        '<div class="grow"><p class="label label--sm">Point de départ · imposé aux deux</p><p class="bt-seed__n">' + M.h(p.name) + '</p></div></div>';
    }
    if (s.type === 'root') {
      var o = M.data.outfit(s.outfit);
      return '<div class="bt-seed"><div class="bt-seed__tile bt-seed__tile--fit">' + M.renderOutfit(o, { mode: 'thumb' }) + '</div>' +
        '<div class="grow"><p class="label label--sm">Tenue racine commune · ' + M.h(o.code) + ' G0</p><p class="bt-seed__n">Mutez-la tous les deux</p><p class="t-sm t-2">par @' + M.h(o.author) + '</p></div></div>';
    }
    return '<div class="bt-seed bt-seed--chaos"><p class="label label--sm">Seed CHAOS · 3 pièces imposées aux deux</p><div class="bt-chaos">' + s.pieces.map(function (id, i) {
      return '<figure><div class="piece-tile"><figure class="pc">' + M.pieceImg(id) + '</figure></div><figcaption class="label label--sm">' + M.fmt.circled(i + 1) + ' ' + M.h(M.data.piece(id).name) + '</figcaption></figure>';
    }).join('') + '</div></div>';
  }

  function ident(side, u, masked, extra) {
    if (masked) return '<div class="bt-id bt-id--mask"><span class="bt-id__k">Styliste ' + side.toUpperCase() + '</span><span class="bt-id__bar" role="img" aria-label="Identité masquée jusqu\u2019à la fin du vote"><i aria-hidden="true"></i>Masqué</span></div>';
    var d = AR.division(u.rating || 1500, 60);
    return '<div class="bt-id"><span class="bt-id__mask" aria-hidden="true"></span>' + M.avatar(u, 'sm') +
      '<span class="grow bt-id__who"><b>' + (u.me ? 'Toi' : '@' + M.h(u.handle)) + '</b><span class="label label--sm">' + M.h(u.city) + (AR.calm() ? '' : ' · ' + M.h(d.div.label)) + '</span></span>' + (extra || '') + '</div>';
  }

  function card(side, ent, o) {
    o = o || {};
    var cls = 'bt-card' + (o.pick ? ' is-pick' : '') + (o.win ? ' is-win' : '') + (o.lose ? ' is-lose' : '') + (o.voteable ? ' is-voteable' : '');
    var inner = '<span class="bt-card__fit">' + M.renderOutfit(ent.o, { mode: 'flatlay', full: true, highlightInherited: false }) + '</span>' +
      '<span class="bt-card__l" aria-hidden="true">' + side.toUpperCase() + '</span>' +
      (o.pick ? '<span class="bt-stamp bt-stamp--vote">' + M.icon('check', { size: 14, stroke: 2.4 }) + 'Ton vote</span>' : '') +
      (o.win ? '<span class="bt-stamp bt-stamp--win">' + M.icon('crown', { size: 15 }) + 'Vainqueur</span>' : '');
    var tag = o.voteable ? 'button type="button" data-vote="' + side + '" aria-label="Voter pour la tenue ' + side.toUpperCase() + '"' : 'div';
    return '<div class="bt-col bt-col--' + side + '"><' + tag + ' class="' + cls + '">' + inner + '</' + (o.voteable ? 'button' : 'div') + '>' + (o.id || '') + '</div>';
  }

  function topbar(m, label) {
    var right = '';
    if (m.status === 'vote' || m.status === 'voted') right = '<span class="bt-chrono" role="timer" aria-label="Temps de vote restant"><i class="live-dot" aria-hidden="true"></i><b data-cd="s:' + m.endsSec + '">' + M.fmt.clock(AR.leftFrom(m.endsSec)) + '</b></span>';
    else if (m.status === 'creating') right = '<span class="bt-chrono" role="timer" aria-label="Temps restant pour répondre"><i class="live-dot" aria-hidden="true"></i><b data-cd="t:' + m.deadline + '">' + M.fmt.clock((m.deadline - Date.now()) / 1000) + '</b></span>';
    return M.topbar(label, { right: right });
  }

  /* ------------------------------------------------------------------ vue : VOTE (anonyme) */
  function viewVote(m) {
    var voted = m.status === 'voted', mine = m.mine;
    var myTags = AR.get().myTags[m.id] || [];
    var h = topbar(m, 'Battle') + '<div class="bt-pad bt-pad--vote">' +
      '<div class="bt-head"><p class="label">' + M.h(m.id) + ' · Vote anonyme · 1 tap</p><h2 class="bt-head__t">' + (voted ? 'Vote enregistré' : 'Laquelle ?') + '</h2></div>' +
      seedStrip(m) +
      '<div class="bt-duel' + (voted ? ' is-voted' : '') + '" role="group" aria-label="Les deux tenues, identités masquées">' +
      card('a', m.A, { voteable: !voted, pick: mine === 'a', id: ident('a', m.A.u, true) }) +
      '<span class="bt-vs" aria-hidden="true">VS</span>' +
      card('b', m.B, { voteable: !voted, pick: mine === 'b', id: ident('b', m.B.u, true) }) +
      '</div>';
    if (!voted) {
      h += '<div class="bt-under"><p class="t-sm t-2">Touche la tenue que tu préfères. Les styles comptent, pas les noms.</p><button type="button" class="btn btn--tertiary" data-act="skip">Passer</button></div>';
    } else {
      h += '<section class="bt-crit" aria-labelledby="bt-crit-t"><header class="bt-crit__h"><h3 id="bt-crit-t" class="label label--tx">Critique en 3 tags</h3><span class="label label--sm">Facultatif · anonyme · <b data-n>' + myTags.length + '</b>/3</span></header>' +
        '<p class="t-sm t-2">Qu\u2019est-ce qui a fait la différence pour la tenue ' + mine.toUpperCase() + ' ? Le styliste reçoit une synthèse anonyme.</p>' +
        '<div class="bt-tags" role="group" aria-label="Tags de critique, 3 au maximum">' + AR.TAGS.map(function (t) {
          var on = myTags.indexOf(t) >= 0;
          return '<button type="button" class="chip chip--acc" data-tag="' + M.h(t) + '" aria-pressed="' + on + '"' + (!on && myTags.length >= 3 ? ' aria-disabled="true"' : '') + '>' + M.h(t) + '</button>';
        }).join('') + '</div></section>' +
        '<section class="bt-wait"><div class="row"><span class="label">Révélation à la clôture</span><span class="grow"></span><b class="bt-wait__cd t-num" data-cd="s:' + m.endsSec + '">' + M.fmt.clock(AR.leftFrom(m.endsSec)) + '</b></div>' +
        '<p class="t-sm t-2">Identités et résultat 1 h après la clôture, le temps du contrôle anti-fraude.</p>' +
        '<button type="button" class="btn btn--primary btn--block" data-act="simreveal">' + M.icon('eye') + 'Voir la révélation · simulation</button></section>';
    }
    h += '<div class="bt-foot">' + AR.fair() + '<p class="demo-mark">' + M.h(M.data.label) + '</p></div></div>';
    return h;
  }

  /* ------------------------------------------------------------------ vue : DÉFI EN CRÉATION */
  function viewCreating(m) {
    var me = m.A.u, opp = m.B.u, c = m.c;
    var builderParams = c.seed.type === 'root' ? JSON.stringify({ parent: c.seed.outfit }) : '{}';
    return topbar(m, 'Défi') + '<div class="bt-pad">' +
      '<div class="bt-head"><p class="label">' + M.h(m.id) + ' · Battle 1 vs 1 · simulée</p><h2 class="bt-head__t">Défi lancé</h2></div>' +
      '<div class="bt-face">' + M.regs() +
      '<div class="bt-face__p">' + M.avatar(me, 'lg') + '<b>Toi</b><span class="bt-state"><i class="bt-scan" aria-hidden="true"></i>En création</span><span class="label label--sm">Tenue à composer</span></div>' +
      '<span class="bt-face__vs" aria-hidden="true">VS</span>' +
      '<div class="bt-face__p">' + M.avatar(opp, 'lg') + '<b>@' + M.h(opp.handle) + '</b><span class="bt-state"><i class="bt-scan" aria-hidden="true"></i>En création</span><span class="label label--sm" data-oppstep>Choisit ses pièces…</span></div>' +
      '</div>' +
      seedStrip(m) +
      '<ol class="bt-rules">' +
      '<li><span class="label">01</span>Même point de départ pour vous deux.</li>' +
      '<li><span class="label">02</span>3 à 6 pièces principales, ≤ 4 secondaires.</li>' +
      '<li><span class="label">03</span>Vote anonyme en paires par la communauté. Tu ne votes pas sur ta propre Battle.</li>' +
      '<li><span class="label">04</span>Identités et résultat révélés à la fin. Sans réponse en 24 h, le défi expire sans pénalité.</li></ol>' +
      '<div class="bt-actions"><button type="button" class="btn btn--secondary btn--block" data-go="create" data-params=\'' + M.h(builderParams) + '\'>' + M.icon('create') + 'Composer ma tenue</button>' +
      '<button type="button" class="btn btn--primary btn--block" data-act="simend">' + M.icon('bolt') + 'Simuler la fin du défi</button>' +
      '<button type="button" class="btn btn--tertiary" data-act="cancel">Annuler le défi</button></div>' +
      '<div class="bt-foot">' + AR.fair() + '<p class="demo-mark">' + M.h(M.data.label) + '</p></div></div>';
  }

  /* ------------------------------------------------------------------ vue : RÉSULTAT (+ révélation) */
  function viewResult(m) {
    var r = m.result, calm = AR.calm();
    var tot = r.votes.a + r.votes.b, pa = AR.bt(r.votes.a, r.votes.b), pb = 1 - pa;
    var w = r.winner, W = w === 'a' ? m.A : m.B;
    function delta(side) {
      var x = r.rating[side], d = x.after - x.before;
      return '<span class="bt-dl ' + (d >= 0 ? 'is-up' : 'is-down') + '" data-count="' + d + '" data-sign="1">' + (d >= 0 ? '+' : '\u2212') + Math.abs(d) + '</span>';
    }
    var h = topbar(m, 'Résultat') + '<div class="bt-pad bt-res">' +
      '<div class="bt-head"><p class="label">' + M.h(m.id) + ' · Terminée' + (m.date ? ' · ' + M.fmt.date(m.date, 'short') : '') + '</p>' +
      '<h2 class="bt-head__t bt-reveal-t">' + (W.u.me ? 'Tu l\u2019emportes' : '@' + M.h(W.u.handle)) + '</h2>' +
      '<p class="bt-head__s">' + (W.u.me ? 'Victoire en Battle 1 vs 1' : 'remporte la Battle') + (r.upset && !calm ? ' <span class="label label--box label--acc">Upset</span>' : '') + '</p></div>' +
      '<div class="bt-duel is-result">' +
      card('a', m.A, { win: w === 'a', pick: m.mine === 'a', id: ident('a', m.A.u, false) }) +
      '<span class="bt-vs" aria-hidden="true">VS</span>' +
      card('b', m.B, { win: w === 'b', pick: m.mine === 'b', id: ident('b', m.B.u, false) }) +
      '</div>' +
      /* score Bradley-Terry */
      '<section class="bt-score" aria-label="Score Bradley-Terry">' +
      '<div class="bt-score__n"><b class="' + (w === 'a' ? 'is-w' : '') + '"><span data-count="' + Math.round(pa * 100) + '">' + Math.round(pa * 100) + '</span>\u202F%</b><span class="label">Score</span><b class="' + (w === 'b' ? 'is-w' : '') + '"><span data-count="' + Math.round(pb * 100) + '">' + Math.round(pb * 100) + '</span>\u202F%</b></div>' +
      '<div class="bt-bar" role="img" aria-label="A ' + Math.round(pa * 100) + ' %, B ' + Math.round(pb * 100) + ' %"><i class="' + (w === 'a' ? 'is-w' : '') + '" style="--v:' + (pa * 100).toFixed(1) + '%"></i><u class="' + (w === 'b' ? 'is-w' : '') + '"></u></div>' +
      '<p class="t-sm t-2">Bradley-Terry : chance qu\u2019un votant préfère la tenue, sur ' + M.fmt.int(tot) + ' votes pondérés' + (m.mine ? '. Ton vote : ' + m.mine.toUpperCase() + (m.mine === w ? ', comme la majorité.' : ', goût minoritaire assumé.') : '.') + '</p></section>';
    if (!calm) {
      h += '<section class="bt-rating" aria-label="Variation de rating Glicko-2"><header class="row"><span class="label label--tx">Rating de saison</span><span class="grow"></span><span class="label label--sm">Glicko-2 · indicatif</span></header>' +
        ['a', 'b'].map(function (s) {
          var e = s === 'a' ? m.A : m.B, x = r.rating[s], d1 = AR.division(x.before, 60), d2 = AR.division(x.after, 60);
          return '<div class="bt-rt"><span class="bt-rt__s">' + s.toUpperCase() + '</span><span class="grow"><b>' + (e.u.me ? 'Toi' : '@' + M.h(e.u.handle)) + '</b><span class="label label--sm">' + M.h(d2.div.label) + (d2.i > d1.i ? ' · promotion' : '') + '</span></span>' +
            '<span class="label t-num">' + M.fmt.int(x.before) + ' → ' + M.fmt.int(x.after) + '</span>' + delta(s) + '</div>';
        }).join('') +
        '<p class="t-sm t-2">Battre un styliste mieux classé rapporte plus ; une défaite serrée coûte peu.</p></section>';
    }
    h += '<section class="bt-recv"><header class="row"><span class="label label--tx">Tags reçus</span><span class="grow"></span><span class="label label--sm">Critique anonyme</span></header><div class="bt-recv__g">' +
      ['a', 'b'].map(function (s) {
        var e = s === 'a' ? m.A : m.B;
        return '<div><p class="label label--sm">' + s.toUpperCase() + ' · ' + (e.u.me ? 'toi' : '@' + M.h(e.u.handle)) + '</p><ul class="bt-recv__l">' + AR.tagsFor(m.id + s, r.votes[s]).map(function (t) {
          return '<li><span>' + M.h(t.t) + '</span><b class="t-num">' + t.n + '</b></li>';
        }).join('') + '</ul></div>';
      }).join('') + '</div></section>';
    var canChal = AR.OPPONENTS.indexOf(W.u.handle) >= 0 ? W.u.handle : (m.local ? m.B.u.handle : AR.OPPONENTS[0]);
    var mutParams = W.o && M.data.outfit(W.o.id) ? JSON.stringify({ id: W.o.id }) : null;
    h += '<div class="bt-actions">' +
      '<button type="button" class="btn btn--primary btn--block" data-act="rechallenge" data-opp="' + M.h(canChal) + '">' + M.icon('bolt') + (m.local ? 'Revanche contre @' + M.h(canChal) : 'Défier un styliste') + '</button>' +
      (mutParams ? '<button type="button" class="btn btn--secondary btn--block" data-go="mutate" data-params=\'' + M.h(mutParams) + '\'>' + M.icon('mutate') + 'Muter la tenue gagnante</button>' : '') +
      '<button type="button" class="btn btn--tertiary" data-act="replay">' + M.icon('undo') + 'Rejouer la révélation</button></div>' +
      '<div class="bt-foot">' + AR.fair() + '<p class="demo-mark">' + M.h(M.data.label) + '</p></div></div>';
    return h;
  }

  function procOverlay(m) {
    var tot = m.result.votes.a + m.result.votes.b;
    var lines = ['Clôture du vote', 'Contrôle anti-fraude ··· OK', 'Votes pondérés ' + M.fmt.int(tot) + ' → ' + M.fmt.int(Math.round(tot * 0.93)), 'Bradley-Terry ··· ' + (10 + M.hash(m.id) % 6) + ' itérations', 'Glicko-2 ··· période S01'];
    return '<div class="bt-proc" role="status" aria-live="polite"><div class="bt-proc__in">' + M.regs() +
      '<p class="label label--red"><i class="live-dot" aria-hidden="true"></i> Dépouillement · ' + M.h(m.id) + '</p>' +
      '<ol class="bt-proc__l">' + lines.map(function (l, i) { return '<li style="--i:' + i + '">' + M.h(l) + '</li>'; }).join('') + '</ol>' +
      '<p class="bt-proc__big">Révélation</p>' +
      '<button type="button" class="btn btn--tertiary bt-proc__skip" data-act="skipanim">Passer l\u2019animation</button></div></div>';
  }

  function view(m) {
    if (!m) return M.topbar('Battle') + '<div class="bt-pad">' + M.empty({ k: 'BATTLE INTROUVABLE', t: 'Cette Battle n\u2019existe plus', p: 'Le défi a peut-être été annulé.', cta: '<button class="btn btn--secondary" type="button" data-go="arena">Retour à l\u2019Arena</button>' }) + '</div>';
    if (m.status === 'creating') return viewCreating(m);
    if (m.status === 'done') return viewResult(m);
    return viewVote(m);
  }

  /* ------------------------------------------------------------------ animations */
  var timers = [], raf = 0;
  function later(fn, ms) { timers.push(setTimeout(fn, ms)); }
  function clearAnims() { timers.forEach(clearTimeout); timers = []; cancelAnimationFrame(raf); }

  function countUp(el) {
    var nodes = M.$$('[data-count]', el), t0 = performance.now(), D = 900;
    nodes.forEach(function (n) { n.textContent = n.hasAttribute('data-sign') ? '+0' : '0'; });
    function step(t) {
      var k = M.clamp((t - t0) / D, 0, 1), e = 1 - Math.pow(1 - k, 3);
      nodes.forEach(function (n) {
        var v = +n.getAttribute('data-count'), cur = Math.round(v * e);
        n.textContent = n.hasAttribute('data-sign') ? (cur >= 0 ? '+' : '\u2212') + Math.abs(cur) : String(cur);
      });
      if (k < 1) raf = requestAnimationFrame(step);
    }
    raf = requestAnimationFrame(step);
  }

  /** Joue la révélation (overlay de dépouillement → identités → scores → tampon). */
  function playReveal(el, m) {
    clearAnims();
    if (M.reducedMotion()) return;
    var root = el.querySelector('.bt-res'); if (!root) return;
    root.classList.add('is-revealing');
    var ov = M.el(procOverlay(m));
    el.appendChild(ov);
    el.scrollTop = 0;
    function finish() {
      if (!ov.parentNode) return;
      clearAnims();
      M.flash(); M.haptic(24);
      ov.classList.add('is-out');
      later(function () { ov.remove(); }, 260);
      root.classList.remove('is-revealing');
      root.classList.add('is-reveal');
      later(function () { countUp(root); }, 380);
      later(function () { M.haptic(14); }, 1300);
    }
    ov.querySelector('[data-act="skipanim"]').addEventListener('click', finish);
    later(finish, 2100);
  }

  /* ------------------------------------------------------------------ écran */
  var tick = null, oppT = null;
  /* filet local (même cause que duel.js) : .phone peut défiler quand la nav est masquée → à corriger côté socle (overflow:clip) */
  function unscroll() { var ph = M.$('.phone'); if (ph && ph.scrollTop) ph.scrollTop = 0; }
  function draw(el, id, opts) {
    clearAnims(); unscroll();
    var m = model(id);
    el.innerHTML = view(m);
    AR.tick(el);
    if (opts && opts.reveal && m && m.status === 'done') playReveal(el, m);
    if (m && m.status === 'creating') startOpp(el);
    return m;
  }
  function startOpp(el) {
    clearInterval(oppT);
    var steps = ['Choisit ses pièces…', 'Garde la pièce imposée', 'Ajuste les proportions…', '4 pièces posées', 'Hésite sur les chaussures…'], i = 0;
    oppT = setInterval(function () { var n = el.querySelector('[data-oppstep]'); if (!n) return; i = (i + 1) % steps.length; n.textContent = steps[i]; }, 2200);
  }

  function simulateEnd(c) {
    var a = AR.get(), opp = M.data.user(c.opp);
    var win = M.hash(c.id + c.created) % 100 < 58;
    var tot = 240 + M.hash(c.id) % 380, share = win ? 0.53 + (M.hash(c.opp) % 12) / 100 : 0.36 + (M.hash(c.opp) % 12) / 100;
    var va = Math.round(tot * share), vb = tot - va;
    var me = a.rating, g1 = AR.glicko(me.r, me.rd, opp.rating, 60, win ? 1 : 0), g2 = AR.glicko(opp.rating, 60, me.r, me.rd, win ? 0 : 1);
    var res = { votes: { a: va, b: vb }, winner: win ? 'a' : 'b', win: win, date: AR.today(), upset: win ? me.r < opp.rating : me.r > opp.rating,
      rating: { a: { before: me.r, after: g1.r, rd: g1.rd }, b: { before: opp.rating, after: g2.r, rd: g2.rd } } };
    a.challenges = a.challenges.map(function (x) { return x.id === c.id ? Object.assign({}, x, { status: 'done', result: res }) : x; });
    a.rating = { r: g1.r, rd: g1.rd };
    AR.save(a);
    M.addXp(40, 'Battle jouée');
  }

  M.screen('battle', {
    title: 'Battle', nav: 'arena', tabbar: false, scroll: true,
    render: function (params) { return view(model((params && params.id) || DEF_ID)); },
    mount: function (el, params) {
      var id = (params && params.id) || DEF_ID;
      unscroll();
      AR.tick(el);
      tick = setInterval(function () { AR.tick(el); }, 1000);
      var m0 = model(id);
      if (m0 && m0.status === 'creating') startOpp(el);
      if (params && params.reveal && m0 && m0.status === 'done') playReveal(el, m0);

      el.addEventListener('click', function (e) {
        var t;
        if ((t = e.target.closest('[data-vote]'))) {
          var side = t.getAttribute('data-vote');
          var v = Object.assign({}, M.state.votes || {}); v[id] = side; M.set('votes', v);
          M.haptic(16); M.flash();
          M.addXp(1, 'Vote compté');
          draw(el, id);
          var crit = el.querySelector('.bt-crit'); if (crit) { crit.classList.add('is-in'); }
          var f = el.querySelector('.bt-tags .chip'); if (f) f.focus({ preventScroll: true });
        } else if ((t = e.target.closest('[data-tag]'))) {
          if (t.getAttribute('aria-disabled') === 'true') { M.toast('3 tags maximum'); return; }
          var a = AR.get(), cur = (a.myTags[id] || []).slice(), tg = t.getAttribute('data-tag'), k = cur.indexOf(tg);
          if (k >= 0) cur.splice(k, 1); else if (cur.length < 3) cur.push(tg);
          a.myTags[id] = cur; AR.save({ myTags: a.myTags });
          M.haptic(6);
          M.$$('.bt-tags .chip', el).forEach(function (c) {
            var on = cur.indexOf(c.getAttribute('data-tag')) >= 0;
            c.setAttribute('aria-pressed', on);
            if (!on && cur.length >= 3) c.setAttribute('aria-disabled', 'true'); else c.removeAttribute('aria-disabled');
          });
          var n = el.querySelector('.bt-crit [data-n]'); if (n) n.textContent = cur.length;
          if (cur.length === 3) M.toast('Critique envoyée, anonymement', { tone: 'acc' });
        } else if (e.target.closest('[data-act="skip"]')) {
          M.toast('Battle passée. Elle reste ouverte jusqu\u2019à la clôture.'); M.back();
        } else if (e.target.closest('[data-act="simreveal"]')) {
          var rv = AR.get().revealed; rv[id] = true; AR.save({ revealed: rv });
          draw(el, id, { reveal: true });
        } else if (e.target.closest('[data-act="simend"]')) {
          var c = challenge(id); if (!c) return;
          simulateEnd(c);
          draw(el, id, { reveal: true });
        } else if (e.target.closest('[data-act="cancel"]')) {
          var a2 = AR.get(); a2.challenges = a2.challenges.filter(function (x) { return x.id !== id; }); AR.save(a2);
          M.toast('Défi annulé, sans pénalité'); M.go('arena', {}, { dir: 'back', replace: true });
        } else if (e.target.closest('[data-act="replay"]')) {
          var mm = model(id);
          if (M.reducedMotion()) { M.toast('Animations réduites : révélation affichée directement'); return; }
          draw(el, id); playReveal(el, mm);
        } else if ((t = e.target.closest('[data-act="rechallenge"]'))) {
          AR.challengeSheet({ opp: t.getAttribute('data-opp') });
        }
      });
    },
    unmount: function () { clearInterval(tick); clearInterval(oppT); tick = oppT = null; clearAnims(); }
  });
})();
