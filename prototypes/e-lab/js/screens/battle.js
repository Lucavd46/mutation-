/* ==========================================================================
   js/screens/battle.js — BATTLE 1 vs 1 · propriétaire : agent ARENA
   Mise en scène plein écran (sans barre d'onglets, sortie ✕ toujours visible) :
     · entrée en face-à-face (tenues depuis les bords, éclair VS, 3-2-1 sobre) ;
     · vote physique : glisser la tenue vers le haut, appui long, tap ou boutons « Voter A / B » ;
     · tendance en direct après ton vote, puis révélation : identités en volet, vainqueur au flash, poster ;
     · progression : division, série de victoires (une défaite ne retire rien d'acquis), prochain adversaire, revanche.
   Vues : défi en création (CH-xxxx) · Battle en direct simulée (LV-0420 : 2 stylistes composent, puis vote)
          · vote anonyme (BT-0412) · résultat (BT-0398, ou simulation de clôture).
   Score affiché = part brute des votes ; points de saison calculés par M.ar.glicko (jamais nommé à l'écran).
   ========================================================================== */
(function () {
  'use strict';
  var AR = M.ar;
  var DEF_ID = 'BT-0412';

  /* ------------------------------------------------------------------ modèle normalisé */
  function challenge(id) { return AR.get().challenges.filter(function (c) { return c.id === id; })[0] || null; }

  function resultFrom(v, A, B) {
    var w = v.a >= v.b ? 'a' : 'b';
    var ra = A.u.rating || 1500, rb = B.u.rating || 1500;
    var ga = AR.glicko(ra, 70, rb, 70, w === 'a' ? 1 : 0), gb = AR.glicko(rb, 70, ra, 70, w === 'b' ? 1 : 0);
    return { votes: v, winner: w, rating: { a: { before: ra, after: ga.r, rd: ga.rd }, b: { before: rb, after: gb.r, rd: gb.rd } }, upset: (w === 'a' ? ra < rb : rb < ra) };
  }

  /** → { id, kind:'bt'|'live'|'local', status:'compose'|'vote'|'voted'|'creating'|'done', title, seed, A:{o,u}, B:{o,u}, mine, votes, endsSec|deadline, result } */
  function model(id) {
    var b = M.data.battle(id), a = AR.get(), mine = M.state.votes && M.state.votes[id];
    if (b) {
      var A = M.data.outfit(b.a), B = M.data.outfit(b.b);
      var m = { id: b.id, kind: 'bt', title: AR.cap(b.title.replace('Point de départ : ', '')), seed: { type: 'piece', piece: b.start },
        A: { o: A, u: M.data.user(A.author) }, B: { o: B, u: M.data.user(B.author) }, mine: mine || null, rule: b.rule, endsSec: b.endsInSec, base: b.votes };
      if (b.status === 'done') {
        m.status = 'done'; m.date = b.endedAt;
        m.result = { votes: b.votes, winner: b.winner, rating: b.rating, upset: !!b.upset };
      } else {
        var v = { a: b.votes.a + (mine === 'a' ? 1 : 0), b: b.votes.b + (mine === 'b' ? 1 : 0) };
        m.status = a.revealed[b.id] ? 'done' : mine ? 'voted' : 'vote';
        if (m.status === 'done') { m.date = AR.today(); m.result = resultFrom(v, m.A, m.B); }
      }
      return m;
    }
    if (id === AR.LIVE.id) {
      var LV = AR.LIVE, S = AR.live;
      var lm = { id: LV.id, kind: 'live', title: 'En direct · ' + LV.title, seed: { type: 'piece', piece: LV.start },
        A: { o: LV.a, u: M.data.user(LV.a.author) }, B: { o: LV.b, u: M.data.user(LV.b.author) }, mine: S.mine, status: S.phase,
        rule: 'Battle en direct simulée : même pièce imposée, vote anonyme, résultat à la clôture.' };
      if (S.phase === 'done' && S.votes) { lm.date = AR.today(); lm.result = resultFrom(S.votes, lm.A, lm.B); }
      return lm;
    }
    var c = challenge(id); if (!c) return null;
    var oo = AR.challengeOutfits(c);
    var me = M.data.user('toi'), opp = M.data.user(c.opp);
    return { id: c.id, kind: 'local', c: c, title: 'Défi vs @' + c.opp, seed: c.seed, A: { o: oo.a, u: me }, B: { o: oo.b, u: opp }, mine: null,
      status: c.status, deadline: c.created + 864e5, result: c.result || null, date: c.result ? c.result.date : null,
      rule: 'Même point de départ, 3 à 6 pièces principales, vote anonyme de la communauté. Tu ne votes pas sur ta propre Battle.' };
  }

  /* ------------------------------------------------------------------ fragments */
  function seedName(m) {
    var s = m.seed;
    if (s.type === 'piece') return M.data.piece(s.piece).name;
    if (s.type === 'root') return 'Tenue racine ' + M.data.outfit(s.outfit).code;
    return 'Chaos · 3 pièces imposées';
  }
  function seedTile(m) {
    var s = m.seed;
    if (s.type === 'piece') return '<span class="piece-tile bt-sl__tile"><figure class="pc">' + M.pieceImg(s.piece, { decorative: true }) + '</figure></span>';
    if (s.type === 'root') return '<span class="bt-sl__tile bt-sl__tile--fit">' + M.renderOutfit(M.data.outfit(s.outfit), { mode: 'thumb' }) + '</span>';
    return '<span class="bt-sl__chaos">' + s.pieces.map(function (id) { return '<span class="piece-tile"><figure class="pc">' + M.pieceImg(id, { decorative: true }) + '</figure></span>'; }).join('') + '</span>';
  }
  function seedLine(m, lead) {
    return '<div class="bt-sl">' + seedTile(m) + '<p><span class="label label--sm">' + M.h(lead || 'Imposé aux deux') + '</span><b>' + M.h(seedName(m)) + '</b></p></div>';
  }

  function chrono(m) {
    if (m.status === 'vote' || m.status === 'voted') {
      if (m.kind === 'live') return '<span class="bt-chrono" role="timer"><i class="live-dot" aria-hidden="true"></i>En direct</span>';
      return '<span class="bt-chrono" role="timer" aria-label="Temps de vote restant"><i class="live-dot" aria-hidden="true"></i><b data-cd="s:' + m.endsSec + '">' + M.fmt.clock(AR.leftFrom(m.endsSec)) + '</b></span>';
    }
    if (m.status === 'compose') return '<span class="bt-chrono" role="timer"><i class="live-dot" aria-hidden="true"></i>En direct</span>';
    if (m.status === 'creating') return '<span class="bt-chrono" role="timer" aria-label="Temps restant pour répondre"><i class="live-dot" aria-hidden="true"></i><b data-cd="t:' + m.deadline + '">' + M.fmt.clock((m.deadline - Date.now()) / 1000) + '</b></span>';
    return '';
  }

  function top(m, k, sub) {
    return '<header class="bt-top"><button type="button" class="ibtn bt-x" data-act="exit" aria-label="Quitter la Battle">' + M.icon('close') + '</button>' +
      '<div class="bt-top__mid"><span class="label label--sm">' + M.h(k) + '</span><b>' + M.h(sub) + '</b></div>' + chrono(m) + '</header>';
  }

  function ring(m, cardsHtml, cls) {
    return '<div class="bt-ring ' + (cls || '') + '" data-ring>' + cardsHtml +
      '<span class="bt-vsx" aria-hidden="true"><i></i><b>VS</b></span>' +
      '<span class="bt-cd" data-cd-n aria-hidden="true"></span></div>';
  }

  /* ------------------------------------------------------------------ vue : FACE-À-FACE (composition en direct · vote · vote enregistré) */
  var tally = null;   // tendance en direct (après ton vote) : { a, b }

  function votersLine(m) {
    if (m.kind === 'live') return 'Vote anonyme · les noms sont cachés';
    return M.fmt.int(m.base.a + m.base.b) + ' votants · anonyme';
  }

  function dockVote(m) {
    return '<div class="bt-dock__in" data-dockv="vote">' +
      '<p class="bt-hint"><b>' + M.icon('arrowR', { size: 18 }) + 'Glisse ta tenue préférée vers le haut</b><span>ou maintiens-la appuyée · touche-la · ou choisis ici</span></p>' +
      '<div class="bt-pick"><button type="button" class="btn btn--secondary" data-pick="a">Voter A</button><button type="button" class="btn btn--secondary" data-pick="b">Voter B</button></div>' +
      '<div class="bt-dock__foot"><span class="label label--sm">' + votersLine(m) + '</span>' + (m.kind === 'bt' ? '<button type="button" class="btn btn--tertiary" data-act="skip">Passer</button>' : '') + '</div></div>';
  }

  function tallyHtml(m) {
    var t = tally || { a: 0, b: 0 }, tot = t.a + t.b, pa = tot ? Math.round(t.a / tot * 100) : 50;
    return '<div class="bt-tally" data-tally><div class="bt-tally__n"><b class="' + (m.mine === 'a' ? 'is-mine' : '') + '"><small>A</small><span data-ta>' + pa + '</span>\u202F%</b>' +
      '<span class="label label--sm bt-tally__k"><i class="live-dot" aria-hidden="true"></i>' + 'En direct · <span data-tt>' + M.fmt.int(tot) + '</span></span>' +
      '<b class="' + (m.mine === 'b' ? 'is-mine' : '') + '"><span data-tb>' + (100 - pa) + '</span>\u202F%<small>B</small></b></div>' +
      '<div class="bt-tally__bar" role="img" aria-label="Tendance provisoire" data-tbar><i style="--v:' + pa + '%"></i></div></div>';
  }

  function dockVoted(m) {
    var myTags = AR.get().myTags[m.id] || [], L = (m.mine || 'a').toUpperCase();
    var h = '<div class="bt-dock__in" data-dockv="voted">' +
      '<div class="bt-locked"><span class="bt-locked__s">' + M.icon('lock', { size: 15 }) + 'Ton vote · ' + L + '</span><span class="bt-xp" aria-label="1 XP gagné">+1\u202FXP</span>' +
      (m.kind === 'live' ? '<span class="grow"></span><span class="label label--sm">Clôture dans <b class="t-num" data-close>6</b>\u202Fs</span>'
        : '<span class="grow"></span><span class="label label--sm">Résultat dans <b class="t-num bt-red" data-cd="s:' + m.endsSec + '">' + M.fmt.clock(AR.leftFrom(m.endsSec)) + '</b></span>') + '</div>' +
      tallyHtml(m);
    if (m.kind === 'bt') {
      h += '<section class="bt-crit" aria-labelledby="bt-crit-t"><header class="bt-crit__h"><h3 id="bt-crit-t" class="label label--tx">Pourquoi la ' + L + ' ?</h3><span class="label label--sm">Facultatif · <b data-n>' + myTags.length + '</b>/3 · anonyme</span></header>' +
        '<div class="bt-tags" role="group" aria-label="Tags de critique, 3 au maximum">' + AR.TAGS.map(function (t) {
          var on = myTags.indexOf(t) >= 0;
          return '<button type="button" class="chip chip--acc" data-tag="' + M.h(t) + '" aria-pressed="' + on + '"' + (!on && myTags.length >= 3 ? ' aria-disabled="true"' : '') + '>' + M.h(t) + '</button>';
        }).join('') + '</div></section>' +
        '<button type="button" class="btn btn--primary btn--block" data-act="simreveal">' + M.icon('eye') + 'Voir la révélation · simulation</button>';
    } else {
      h += '<button type="button" class="btn btn--primary btn--block" data-act="livereveal">' + M.icon('eye') + 'Révéler maintenant</button>';
    }
    return h + '</div>';
  }

  function dockCompose() {
    return '<div class="bt-dock__in" data-dockv="compose">' +
      '<p class="bt-hint"><b><i class="bt-typing" aria-hidden="true"><i></i><i></i><i></i></i>Les deux stylistes composent</b><span>Même pièce imposée. Le vote s\u2019ouvre quand les deux tenues sont prêtes.</span></p>' +
      '<div class="bt-prog2"><span class="label label--sm">A</span><span class="progress--seg" data-seg="a">' + segs(AR.LIVE.a.items.length) + '</span><span class="progress--seg" data-seg="b">' + segs(AR.LIVE.b.items.length) + '</span><span class="label label--sm">B</span></div>' +
      '<button type="button" class="btn btn--tertiary" data-act="openvote">Ouvrir le vote maintenant</button></div>';
  }
  function segs(n) { var s = ''; for (var i = 0; i < n; i++) s += '<b></b>'; return s; }

  function viewStage(m) {
    var st = m.status, voteable = st === 'vote';
    var noteA = st === 'compose' ? '<i class="bt-typing" aria-hidden="true"><i></i><i></i><i></i></i><span data-step="a">Pose la pièce imposée…</span>' : '';
    var noteB = st === 'compose' ? '<i class="bt-typing" aria-hidden="true"><i></i><i></i><i></i></i><span data-step="b">Pose la pièce imposée…</span>' : '';
    function opt(s, note) {
      var o = { voteable: voteable, label: 'Voter pour la tenue ' + s.toUpperCase(), id: AR.ident(s, (s === 'a' ? m.A : m.B).u, true, note) };
      if (m.mine) { o.wcls = m.mine === s ? 'is-pick' : 'is-out'; if (m.mine === s) o.stamp = M.icon('lock', { size: 14 }) + 'Ton vote'; }
      return o;
    }
    var cards = AR.vcard('a', m.A.o, opt('a', noteA)) + AR.vcard('b', m.B.o, opt('b', noteB));
    var cls = 'bt-arena is-' + st + (m.mine ? ' is-locked pick-' + m.mine : '');
    var k = m.kind === 'live' ? 'Battle en direct · ' + m.id : 'Battle 1 vs 1 · ' + m.id;
    return '<div class="' + cls + '" data-arena>' +
      top(m, k, st === 'compose' ? 'Composition en cours' : st === 'voted' ? 'Vote verrouillé' : 'Laquelle ?') +
      seedLine(m, 'Pièce imposée aux deux') +
      ring(m, cards, st === 'compose' ? 'is-composing' : '') +
      '<div class="bt-dock" data-dock>' + (st === 'compose' ? dockCompose() : st === 'voted' ? dockVoted(m) : dockVote(m)) + '</div>' +
      '<p class="demo-mark bt-demo">' + M.h(M.data.label) + '</p>' +
      '<p class="bt-sr" role="status" aria-live="polite" data-sr></p></div>';
  }

  /* ------------------------------------------------------------------ vue : DÉFI EN CRÉATION (le tien) */
  function viewCreating(m) {
    var c = m.c, opp = m.B.u;
    var builderParams = c.seed.type === 'root' ? JSON.stringify({ parent: c.seed.outfit }) : '{}';
    var mineCard = '<div class="ar-vcw ar-vcw--a" data-side="a"><div class="ar-vc bt-todo">' +
      '<span class="bt-todo__in">' + M.icon('plus', { size: 28 }) + '<b>Ta tenue</b><span>à composer</span></span><span class="ar-vc__l" aria-hidden="true">A</span></div>' +
      '<div class="ar-id"><span class="ar-id__who"><b>Toi</b><span>En création</span></span></div></div>';
    var oppCard = '<div class="ar-vcw ar-vcw--b" data-side="b"><div class="ar-vc bt-veil">' + AR.tallFit(m.B.o) +
      '<span class="bt-veil__in"><i class="bt-typing" aria-hidden="true"><i></i><i></i><i></i></i><b data-oppstep>Choisit ses pièces…</b><span>Tenue cachée jusqu\u2019au vote</span></span><span class="ar-vc__l" aria-hidden="true">B</span></div>' +
      '<div class="ar-id">' + M.avatar(opp, 'sm') + '<span class="ar-id__who"><b>@' + M.h(opp.handle) + '</b><span>' + M.h(opp.city) + '</span></span></div></div>';
    return '<div class="bt-cre">' +
      '<div class="bt-arena is-creating" data-arena>' + top(m, (c.rematch ? 'Revanche · ' : 'Défi · ') + m.id, 'vs @' + opp.handle) + seedLine(m, 'Point de départ commun') +
      ring(m, mineCard + oppCard, 'is-creating') + '</div>' +
      '<div class="bt-pad">' +
      '<div class="bt-actions"><button type="button" class="btn btn--primary btn--block btn--lg" data-go="create" data-params=\'' + M.h(builderParams) + '\'>' + M.icon('create') + 'Composer ma tenue</button>' +
      '<button type="button" class="btn btn--secondary btn--block" data-act="simend">' + M.icon('bolt') + 'Simuler la fin du défi</button></div>' +
      '<ol class="bt-rules">' +
      '<li><span class="label">01</span>Même point de départ pour vous deux.</li>' +
      '<li><span class="label">02</span>3 à 6 pièces principales, 4 accessoires maximum.</li>' +
      '<li><span class="label">03</span>La communauté vote sans voir vos noms. Tu ne votes pas sur ta propre Battle.</li>' +
      '<li><span class="label">04</span>Identités et résultat révélés à la fin. Sans réponse en 24 h, le défi expire sans pénalité.</li></ol>' +
      '<button type="button" class="btn btn--tertiary bt-cancel" data-act="cancel">Annuler le défi</button>' +
      '<div class="bt-foot">' + AR.fair() + '<p class="demo-mark">' + M.h(M.data.label) + '</p></div></div></div>';
  }

  /* ------------------------------------------------------------------ vue : RÉSULTAT (+ révélation célébrée) */
  function pctOf(r) { var tot = r.votes.a + r.votes.b || 1; var pa = Math.round(r.votes.a / tot * 100); return { a: pa, b: 100 - pa, tot: r.votes.a + r.votes.b }; }
  function winnerName(W) { return W.u.me ? 'Tu l\u2019emportes' : '@' + W.u.handle; }

  function progBlock(m) {
    if (AR.calm()) return '';
    var a = AR.get(), d = AR.division(a.rating.r, a.rating.rd), sk = AR.streak();
    var pct = d.next ? M.clamp(1 - d.toNext / (d.next.min - d.div.min), 0, 1) : 1;
    var meIn = m.A.u.me || m.B.u.me, iWon = meIn && (m.result.winner === 'a' ? m.A : m.B).u.me;
    var boxes = '';
    for (var i = 0; i < 5; i++) boxes += '<i class="' + (i < sk.cur ? 'is-on' : '') + '"></i>';
    var streakTxt = sk.played === 0 ? 'Lance ton premier défi pour démarrer une série.'
      : sk.cur ? (sk.cur > 1 ? sk.cur + ' victoires d\u2019affilée' : '1 victoire') + (sk.best > sk.cur ? ' · record ' + sk.best : '')
        : 'Nouvelle série à lancer' + (sk.best ? ' · ton record de ' + sk.best + ' reste acquis' : '');
    var dl = '';
    if (meIn) { var x = m.result.rating[m.A.u.me ? 'a' : 'b'], dd = x.after - x.before; dl = '<span class="bt-dl ' + (dd >= 0 ? 'is-up' : 'is-down') + '" data-count="' + dd + '" data-sign="1">' + (dd >= 0 ? '+' : '\u2212') + Math.abs(dd) + '</span>'; }
    return '<section class="bt-prog" aria-label="Ta saison">' +
      '<div class="bt-prog__div"><div class="grow"><p class="label label--sm">Ta division · saison 01</p><p class="bt-prog__name">' + M.h(d.div.label) + '</p></div>' + dl + '</div>' +
      (d.next ? '<div class="progress bt-prog__bar" role="progressbar" aria-label="Progression vers ' + M.h(d.next.label) + '" aria-valuemin="0" aria-valuemax="100" aria-valuenow="' + Math.round(pct * 100) + '"><i style="--v:' + Math.round(pct * 100) + '%"></i></div>' +
        '<p class="t-sm bt-prog__k"><b class="t-num">' + d.toNext + ' pts</b> avant ' + M.h(d.next.label) + '</p>' : '<p class="t-sm bt-prog__k">Division maximale</p>') +
      '<div class="bt-streak"><span class="bt-streak__b" aria-hidden="true">' + boxes + '</span><span class="grow"><b>Série</b><span class="t-sm">' + M.h(streakTxt) + '</span></span></div>' +
      (meIn && !iWon ? '<p class="t-sm bt-prog__soft">Défaite serrée : elle coûte peu, et ta division ne descend jamais sur une seule Battle.</p>' : '') +
      '</section>';
  }

  function nextBlock(m, W) {
    var other = m.kind === 'local' ? m.B.u.handle : W.u.handle;
    var nx = AR.nextOpp(other), d = AR.division(nx.rating, 60);
    var mutParams = W.o && M.data.outfit(W.o.id) ? JSON.stringify({ id: W.o.id }) : null;
    var h = '<section class="bt-next" aria-label="Et maintenant"><p class="label label--tx">Et maintenant</p>';
    if (m.kind === 'local') {
      h += '<button type="button" class="bt-next__row is-main" data-act="rematch"><span class="bt-next__ic" aria-hidden="true">' + M.icon('undo') + '</span>' +
        '<span class="grow"><b>Revanche contre @' + M.h(m.B.u.handle) + '</b><span class="t-sm">Même point de départ, nouvelles tenues</span></span>' + M.icon('arrowR', { size: 18 }) + '</button>';
    }
    h += '<div class="bt-next__opp">' + M.avatar(nx, 'lg') + '<div class="grow"><p class="label label--sm">Prochain adversaire proposé</p><b>@' + M.h(nx.handle) + '</b>' +
      '<span class="t-sm">' + M.h(nx.city) + (AR.calm() ? '' : ' · ' + M.h(d.div.label)) + ' · niveau proche du tien</span></div>' +
      '<button type="button" class="btn btn--primary" data-act="challenge" data-opp="' + M.h(nx.handle) + '">' + M.icon('bolt') + 'Défier</button></div>';
    if (m.kind !== 'local' && AR.OPPONENTS.indexOf(W.u.handle) >= 0) {
      h += '<button type="button" class="bt-next__row" data-act="challenge" data-opp="' + M.h(W.u.handle) + '"><span class="bt-next__ic" aria-hidden="true">' + M.icon('crown') + '</span><span class="grow"><b>Défier le vainqueur</b><span class="t-sm">@' + M.h(W.u.handle) + '</span></span>' + M.icon('arrowR', { size: 18 }) + '</button>';
    }
    if (m.kind === 'live') h += '<button type="button" class="bt-next__row" data-act="liveagain"><span class="bt-next__ic" aria-hidden="true">' + M.icon('bolt') + '</span><span class="grow"><b>Battle en direct suivante</b><span class="t-sm">Regarde deux stylistes composer, puis vote</span></span>' + M.icon('arrowR', { size: 18 }) + '</button>';
    if (mutParams) h += '<button type="button" class="bt-next__row" data-go="mutate" data-params=\'' + M.h(mutParams) + '\'><span class="bt-next__ic" aria-hidden="true">' + M.icon('mutate') + '</span><span class="grow"><b>Muter la tenue gagnante</b><span class="t-sm">Garde une pièce, réinvente le reste</span></span>' + M.icon('arrowR', { size: 18 }) + '</button>';
    return h + '</section>';
  }

  function viewResult(m) {
    var r = m.result, calm = AR.calm();
    var p = pctOf(r), w = r.winner, W = w === 'a' ? m.A : m.B, L = w === 'a' ? m.B : m.A;
    var name = winnerName(W), fs = Math.max(30, Math.min(48, Math.floor(380 / (Math.max(6, name.length) * 0.52))));
    var mineLine = m.mine ? (m.mine === w ? 'Tu avais voté ' + m.mine.toUpperCase() + ' : comme la majorité.' : 'Tu avais voté ' + m.mine.toUpperCase() + ' : goût minoritaire assumé.') : '';
    var iWon = W.u.me;
    var burst = '<span class="bt-burst" aria-hidden="true">' + new Array(13).join('<i></i>') + '</span>';
    var stampW = '<span class="bt-vstamp">' + M.icon('crown', { size: 16 }) + 'Vainqueur</span>';
    var cards = AR.vcard('a', m.A.o, { id: AR.ident('a', m.A.u, false), extra: (w === 'a' ? stampW + burst : '') + (m.mine === 'a' ? '<span class="bt-myv">Ton vote</span>' : '') }) +
      AR.vcard('b', m.B.o, { id: AR.ident('b', m.B.u, false), extra: (w === 'b' ? stampW + burst : '') + (m.mine === 'b' ? '<span class="bt-myv">Ton vote</span>' : '') });
    var h = '<div class="bt-res win-' + w + (iWon ? ' is-mine' : '') + '">' +
      '<div class="bt-arena is-done" data-arena>' + top(m, (m.kind === 'live' ? 'Battle en direct · ' : 'Résultat · ') + m.id + (m.date ? ' · ' + M.fmt.date(m.date, 'short') : ''), m.title) +
      ring(m, cards, 'is-result') +
      '<div class="bt-score" aria-label="Score : A ' + p.a + ' %, B ' + p.b + ' %">' +
      '<div class="bt-score__n"><b class="' + (w === 'a' ? 'is-w' : '') + '"><small>A</small><span data-count="' + p.a + '">' + p.a + '</span>\u202F%</b>' +
      '<span class="label label--sm">' + M.fmt.int(p.tot) + ' votes</span>' +
      '<b class="' + (w === 'b' ? 'is-w' : '') + '"><span data-count="' + p.b + '">' + p.b + '</span>\u202F%<small>B</small></b></div>' +
      '<div class="bt-bar" aria-hidden="true"><i class="' + (w === 'a' ? 'is-w' : '') + '" style="--v:' + p.a + '%"></i><u class="' + (w === 'b' ? 'is-w' : '') + '"></u></div></div>' +
      '<section class="bt-win" aria-labelledby="bt-win-t">' +
      '<p class="label label--acc bt-win__k">' + M.icon('crown', { size: 14 }) + (iWon ? 'Victoire' : 'Vainqueur') + ' · tenue ' + w.toUpperCase() + ' · ' + (w === 'a' ? p.a : p.b) + '\u202F%</p>' +
      '<h2 id="bt-win-t" class="bt-win__t" style="font-size:' + fs + 'px">' + M.h(name) + '</h2>' +
      '<p class="bt-win__s">' + (iWon ? 'Ta tenue a convaincu la communauté.' : (L.u.me ? 'remporte la Battle contre toi. Belle Battle.' : 'remporte la Battle 1 vs 1.')) +
      (r.upset && !calm ? ' <span class="label label--box label--acc" title="Le styliste le moins bien classé a gagné">Exploit</span>' : '') + '</p>' +
      (mineLine ? '<p class="t-sm bt-win__mine">' + mineLine + '</p>' : '') +
      '<button type="button" class="btn btn--primary btn--block bt-win__share" data-act="share">' + M.icon('share') + (iWon ? 'Partager mon poster de victoire' : 'Partager le poster') + '</button>' +
      '</section></div>' +
      '<div class="bt-pad">' + progBlock(m) + nextBlock(m, W);
    if (!calm) {
      h += '<section class="bt-rating" aria-label="Points de saison"><header class="row"><span class="label label--tx">Points de saison</span><span class="grow"></span><span class="label label--sm">Saison 01</span></header>' +
        ['a', 'b'].map(function (s) {
          var e = s === 'a' ? m.A : m.B, x = r.rating[s], d1 = AR.division(x.before, 60), d2 = AR.division(x.after, 60), d = x.after - x.before;
          return '<div class="bt-rt"><span class="bt-rt__s">' + s.toUpperCase() + '</span><span class="grow"><b>' + (e.u.me ? 'Toi' : '@' + M.h(e.u.handle)) + '</b><span class="label label--sm">Division ' + M.h(d2.div.label) + (d2.i > d1.i ? ' · promotion' : '') + '</span></span>' +
            '<span class="bt-dl ' + (d >= 0 ? 'is-up' : 'is-down') + '">' + (d >= 0 ? '+' : '\u2212') + Math.abs(d) + '</span></div>';
        }).join('') +
        '<p class="t-sm t-2">Battre un styliste mieux classé rapporte plus ; une défaite serrée coûte peu.</p></section>';
    }
    h += '<section class="bt-recv"><header class="row"><span class="label label--tx">Ce qui a fait la différence</span><span class="grow"></span><span class="label label--sm">Anonyme</span></header><div class="bt-recv__g">' +
      ['a', 'b'].map(function (s) {
        var e = s === 'a' ? m.A : m.B;
        return '<div><p class="label label--sm">' + s.toUpperCase() + ' · ' + (e.u.me ? 'toi' : '@' + M.h(e.u.handle)) + '</p><ul class="bt-recv__l">' + AR.tagsFor(m.id + s, r.votes[s]).map(function (t) {
          return '<li><span>' + M.h(t.t) + '</span><b class="t-num">' + t.n + '</b></li>';
        }).join('') + '</ul></div>';
      }).join('') + '</div></section>' +
      '<div class="bt-actions"><button type="button" class="btn btn--tertiary" data-act="replay">' + M.icon('undo') + 'Rejouer la révélation</button></div>' +
      '<div class="bt-foot">' + AR.fair() + '<p class="demo-mark">' + M.h(M.data.label) + '</p></div></div></div>';
    return h;
  }

  function shareResult(m) {
    var r = m.result, p = pctOf(r), w = r.winner, W = w === 'a' ? m.A : m.B;
    AR.share({
      label: 'Partager le poster de la Battle',
      kicker: (W.u.me ? 'Victoire' : 'Vainqueur') + ' · Battle 1 vs 1',
      big: String(w === 'a' ? p.a : p.b), unit: '\u202F%',
      title: W.u.me ? 'J\u2019ai gagné ma Battle' : '@' + W.u.handle + ' remporte la Battle',
      sub: M.fmt.int(p.tot) + ' votes anonymes · ' + m.id,
      versus: { a: m.A.o, b: m.B.o, w: w, pa: p.a, pb: p.b }, link: 'mutation.app/b/' + m.id
    });
  }

  function procOverlay(m) {
    var tot = m.result.votes.a + m.result.votes.b;
    var lines = ['Clôture du vote', 'Contrôle anti-fraude ··· OK', M.fmt.int(tot) + ' votes vérifiés', 'Calcul du score ··· OK'];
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
    return viewStage(m);
  }

  /* ------------------------------------------------------------------ animations */
  var timers = [], raf = 0, stopIntro = null, unbind = null;
  function later(fn, ms) { timers.push(setTimeout(fn, ms)); }
  function clearAnims() {
    timers.forEach(clearTimeout); timers = []; cancelAnimationFrame(raf);
    if (stopIntro) { stopIntro(); stopIntro = null; }
  }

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

  /** Révélation : volets des identités (A puis B), barre et compteurs, puis le vainqueur claque au flash (tampon + éclats). */
  function celebrate(el, strong) {
    var root = el.querySelector('.bt-res'); if (!root) return;
    if (M.reducedMotion()) { root.classList.add('is-static'); return; }
    root.classList.remove('is-reveal'); void root.offsetWidth;
    root.classList.add('is-reveal');
    later(function () { countUp(root); }, 700);
    later(function () { if (strong) M.flash(); M.haptic(root.classList.contains('is-mine') ? [14, 40, 14, 40, 28] : strong ? 24 : 10); }, 1350);
  }

  function playReveal(el, m, short) {
    clearAnims();
    el.scrollTop = 0;
    if (M.reducedMotion()) return;
    var root = el.querySelector('.bt-res'); if (!root) return;
    if (short) { celebrate(el, true); return; }
    root.classList.add('is-revealing');
    var ov = M.el(procOverlay(m));
    el.appendChild(ov);
    function finish() {
      if (!ov.parentNode) return;
      clearAnims();
      ov.classList.add('is-out');
      later(function () { ov.remove(); }, 260);
      root.classList.remove('is-revealing');
      celebrate(el, true);
    }
    ov.querySelector('[data-act="skipanim"]').addEventListener('click', finish);
    later(finish, 1700);
  }

  /* ------------------------------------------------------------------ tendance en direct, composition en direct */
  var tallyT = null, composeT = null, closeT = null, oppT = null;
  function stopLoops() { clearInterval(tallyT); clearInterval(composeT); clearInterval(closeT); clearInterval(oppT); tallyT = composeT = closeT = oppT = null; }

  function paintTally(el) {
    var t = tally, tot = t.a + t.b, pa = tot ? Math.round(t.a / tot * 100) : 50;
    var n;
    if ((n = el.querySelector('[data-ta]'))) n.textContent = pa;
    if ((n = el.querySelector('[data-tb]'))) n.textContent = 100 - pa;
    if ((n = el.querySelector('[data-tt]'))) n.textContent = M.fmt.int(tot);
    if ((n = el.querySelector('[data-tbar] > i'))) n.style.setProperty('--v', pa + '%');
  }
  function startTally(el, m) {
    clearInterval(tallyT);
    var live = m.kind === 'live';
    if (!tally) tally = live ? { a: m.mine === 'a' ? 1 : 0, b: m.mine === 'b' ? 1 : 0 } : { a: m.base.a + (m.mine === 'a' ? 1 : 0), b: m.base.b + (m.mine === 'b' ? 1 : 0) };
    paintTally(el);
    var share = live ? AR.LIVE.crowd : m.base.a / (m.base.a + m.base.b);
    tallyT = setInterval(function () {
      var n = live ? 3 + Math.floor(Math.random() * 7) : 1 + Math.floor(Math.random() * 3);
      for (var i = 0; i < n; i++) { if (Math.random() < share) tally.a++; else tally.b++; }
      paintTally(el);
    }, live ? 260 : 900);
    if (live) {
      var left = 6;
      closeT = setInterval(function () {
        left--; var c = el.querySelector('[data-close]'); if (c) c.textContent = Math.max(0, left);
        if (left <= 0) { clearInterval(closeT); closeT = null; liveReveal(el); }
      }, 1000);
    }
  }

  function liveReveal(el) {
    stopLoops();
    var t = tally || { a: 60, b: 70 };
    if (t.a === t.b) t.b++;
    AR.live = Object.assign({}, AR.live, { phase: 'done', votes: { a: t.a, b: t.b } });
    tally = null;
    draw(el, AR.LIVE.id, { reveal: 'short' });
  }

  function startCompose(el) {
    clearInterval(composeT);
    var LV = AR.LIVE, k = { a: 0, b: 0 }, turn = 0, rm = M.reducedMotion();
    function place(side) {
      var o = LV[side], i = k[side]; if (i >= o.items.length) return;
      var card = el.querySelector('.ar-vcw--' + side);
      var pcs = card ? M.$$('.pc', card) : [];
      var id = o.items[i];
      pcs.forEach(function (p) { if (p.getAttribute('data-piece') === id) p.classList.add('is-in'); });
      var seg = M.$$('[data-seg="' + side + '"] b', el)[i]; if (seg) seg.classList.add('is-on');
      k[side]++;
      var step = el.querySelector('[data-step="' + side + '"]');
      if (step) step.textContent = k[side] >= o.items.length ? 'Tenue prête' : 'Choisit ' + AR.famLabel(o.items[k[side]]) + '…';
      if (card && k[side] >= o.items.length) card.classList.add('is-ready');
      M.haptic(4);
    }
    composeT = setInterval(function () {
      var side = turn % 2 ? 'b' : 'a'; turn++;
      if (k[side] >= LV[side].items.length) side = side === 'a' ? 'b' : 'a';
      place(side);
      if (k.a >= LV.a.items.length && k.b >= LV.b.items.length) {
        clearInterval(composeT); composeT = null;
        later(function () { openVote(el); }, rm ? 300 : 900);
      }
    }, rm ? 380 : 720);
  }

  function openVote(el) {
    stopLoops();
    AR.live = Object.assign({}, AR.live, { phase: 'vote' });
    draw(el, AR.LIVE.id, { intro: 'open' });
  }

  /* ------------------------------------------------------------------ vote */
  function lock(el, id, side, how) {
    var m = model(id); if (!m || m.status !== 'vote') return;
    if (m.kind === 'live') AR.live = Object.assign({}, AR.live, { phase: 'voted', mine: side });
    else { var v = Object.assign({}, M.state.votes || {}); v[id] = side; M.set('votes', v); }
    if (stopIntro) { stopIntro(); stopIntro = null; }
    M.flash();
    if (how !== 'swipe' && how !== 'hold') M.haptic(16);
    M.addXp(1);   /* gain affiché dans le dock (« +1 XP ») : pas de toast */
    var ar = el.querySelector('[data-arena]');
    m = model(id);
    ar.classList.remove('is-vote'); ar.classList.add('is-voted', 'is-locked', 'pick-' + side);
    var w = ar.querySelector('.ar-vcw--' + side);
    if (w) { w.classList.add('is-pick'); var s = w.querySelector('.ar-vc__stamp'); if (s) s.innerHTML = M.icon('lock', { size: 14 }) + 'Ton vote'; }
    var ow = ar.querySelector('.ar-vcw--' + (side === 'a' ? 'b' : 'a')); if (ow) ow.classList.add('is-out');
    var t = ar.querySelector('.bt-top__mid b'); if (t) t.textContent = 'Vote verrouillé';
    var dock = ar.querySelector('[data-dock]');
    dock.innerHTML = dockVoted(m);
    dock.classList.remove('is-swap'); void dock.offsetWidth; dock.classList.add('is-swap');
    var sr = ar.querySelector('[data-sr]'); if (sr) sr.textContent = 'Vote enregistré pour la tenue ' + side.toUpperCase() + '.';
    AR.tick(el);
    tally = null;
    startTally(el, m);
    var f = dock.querySelector('.bt-tags .chip, [data-act="livereveal"]'); if (f) f.focus({ preventScroll: true });
  }

  /* ------------------------------------------------------------------ écran */
  var tick = null;
  /* filet local : .phone peut défiler quand la nav est masquée → à corriger côté socle (overflow:clip) */
  function unscroll() { var ph = M.$('.phone'); if (ph && ph.scrollTop) ph.scrollTop = 0; }

  function after(el, m, opts) {
    opts = opts || {};
    if (unbind) { unbind(); unbind = null; }
    var ar = el.querySelector('[data-arena]');
    if (!m) return;
    if (m.status === 'vote' || m.status === 'voted') {
      unbind = AR.bindVote(ar, function (side, how) { lock(el, m.id, side, how); });
      if (m.status === 'vote' && opts.intro) stopIntro = AR.intro(ar, { countdown: true, slide: opts.intro !== 'open', go: 'Vote' });
      if (m.status === 'voted') startTally(el, m);
    }
    if (m.status === 'compose') {
      if (opts.intro) stopIntro = AR.intro(ar, { countdown: false });
      startCompose(el);
    }
    if (m.status === 'creating') {
      if (opts.intro) stopIntro = AR.intro(ar, { countdown: false });
      startOpp(el);
    }
    if (m.status === 'done') {
      if (opts.reveal) playReveal(el, m, opts.reveal === 'short');
      else celebrate(el, false);
    }
  }

  function draw(el, id, opts) {
    clearAnims(); stopLoops(); unscroll();
    var m = model(id);
    el.innerHTML = view(m);
    el.scrollTop = 0;
    AR.tick(el);
    after(el, m, opts);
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
    render: function (params) {
      var id = (params && params.id) || DEF_ID;
      if (id === AR.LIVE.id && params && params.fresh && (AR.live.phase === 'done' || AR.live.phase === 'compose')) AR.liveReset();
      return view(model(id));
    },
    mount: function (el, params) {
      var id = (params && params.id) || DEF_ID;
      unscroll();
      AR.tick(el);
      tick = setInterval(function () { AR.tick(el); }, 1000);
      var m0 = model(id);
      tally = null;
      after(el, m0, { intro: true, reveal: params && params.reveal });

      el.addEventListener('click', function (e) {
        var t, ar = el.querySelector('[data-arena]');
        if ((t = e.target.closest('[data-vote]'))) {
          if (ar && AR.gestured(ar)) return;          // le glissé / l'appui long a déjà voté
          lock(el, id, t.getAttribute('data-vote'), 'tap');
        } else if ((t = e.target.closest('[data-pick]'))) {
          lock(el, id, t.getAttribute('data-pick'), 'button');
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
        } else if (e.target.closest('[data-act="exit"]')) {
          M.back();
        } else if (e.target.closest('[data-act="skip"]')) {
          M.toast('Battle passée. Elle reste ouverte jusqu\u2019à la clôture.'); M.back();
        } else if (e.target.closest('[data-act="simreveal"]')) {
          var rv = AR.get().revealed; rv[id] = true; AR.save({ revealed: rv });
          draw(el, id, { reveal: true });
        } else if (e.target.closest('[data-act="livereveal"]')) {
          liveReveal(el);
        } else if (e.target.closest('[data-act="openvote"]')) {
          openVote(el);
        } else if (e.target.closest('[data-act="liveagain"]')) {
          AR.liveReset(); draw(el, id, { intro: true });
        } else if (e.target.closest('[data-act="simend"]')) {
          var c = challenge(id); if (!c) return;
          simulateEnd(c);
          draw(el, id, { reveal: true });
        } else if (e.target.closest('[data-act="cancel"]')) {
          var a2 = AR.get(); a2.challenges = a2.challenges.filter(function (x) { return x.id !== id; }); AR.save(a2);
          M.toast('Défi annulé, sans pénalité'); M.go('arena', {}, { dir: 'back', replace: true });
        } else if (e.target.closest('[data-act="replay"]')) {
          if (M.reducedMotion()) { M.toast('Animations réduites : révélation affichée directement'); return; }
          draw(el, id, { reveal: true });
        } else if (e.target.closest('[data-act="share"]')) {
          var ms = model(id); if (ms && ms.result) { M.haptic(8); shareResult(ms); }
        } else if (e.target.closest('[data-act="rematch"]')) {
          var mc = model(id); if (mc && mc.c) AR.createChallenge(mc.c.opp, mc.c.seed, { rematch: true, replace: true });
        } else if ((t = e.target.closest('[data-act="challenge"]'))) {
          AR.challengeSheet({ opp: t.getAttribute('data-opp') });
        }
      });
    },
    unmount: function () { clearInterval(tick); tick = null; stopLoops(); clearAnims(); if (unbind) { unbind(); unbind = null; } tally = null; }
  });
})();
