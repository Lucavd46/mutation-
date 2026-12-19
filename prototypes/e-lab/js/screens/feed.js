/* ==========================================================================
   js/screens/feed.js — FEED immersif (AFTERHOURS LAB, 85 % A)
   Propriétaire : agent ÉCRANS feed/mutate. Styles : css/feed.css (préfixe .fd-).
   - Plein cadre, scroll-snap vertical (molette = 1 post par cran, swipe, ↑/↓ PageUp/PageDown, J/K)
   - Onglets Pour toi / Suivis / Drop, bandeau Daily Drop au compte à rebours réel
   - Post = tenue au flash (M.renderOutfit), étiquettes spécimen, nomenclature, critique en 3 tags (D-006)
   - Rail D-022 : like (+ double-tap), enregistrer, partager (poster 9:16), ADN, MUTATE
   - Les tenues publiées par l'utilisateur (M.state.published) passent en tête.
   ========================================================================== */
(function () {
  'use strict';

  /* ------------------------------------------------------------------ état du module (survit aux re-rendus) */
  var S = { tab: 'foryou', idx: { foryou: 0, following: 0, drop: 0 } };
  var CRIT = ['Silhouette', 'Palette', 'Proportions', 'Audace', 'Cohérence', 'Textures', 'Superposition', 'Chaussures', 'Portable', 'Trop chargé', 'Couleurs ternes', 'Fit à revoir'];
  var TABS = [{ id: 'foryou', label: 'Pour toi' }, { id: 'following', label: 'Suivis' }, { id: 'drop', label: 'Drop' }];
  var FAM_SHORT = { haut: 'HAUT', couche: 'COUCHE', bas: 'BAS', chaussures: 'CHAUSS.', secondaire: 'SEC.' };

  var D = M.data;
  var h = M.h;
  function P(o) { return h(JSON.stringify(o)); }
  /* horloge unique du Daily Drop (core) ; repli sur la donnée de démo si le core est plus ancien */
  var DROP_FALLBACK = Date.now() + D.drop.endsInSec * 1000;
  function dropLeft() { return M.dropRemaining ? M.dropRemaining() : Math.max(0, Math.round((DROP_FALLBACK - Date.now()) / 1000)); }
  function dropDate() { return M.dropDate ? M.dropDate() : D.drop.date; }
  function isMe(a) { return M.isMe ? M.isMe(a) : a === 'toi'; }
  function userOf(a) { return M.userOf ? M.userOf(a) : (D.user(a) || { handle: a }); }

  /* ------------------------------------------------------------------ données dérivées */
  function mine() { return (M.state.published || []).slice().reverse(); }
  function myMutationOf(id) { return (M.state.published || []).filter(function (o) { return o.parent === id; })[0] || null; }
  function myDrop() { return (M.state.published || []).filter(function (o) { return o.code === D.drop.id && !o.parent; })[0] || null; }
  function mutCount(o) {
    var mineKids = (M.state.published || []).filter(function (p) { return p.parent === o.id; }).length;
    return (o.children || 0) + mineKids;
  }
  function critOf(id) { return (M.state.fdCrit && M.state.fdCrit[id]) || null; }

  function listFor(tab) {
    var out = [], seen = {};
    function add(id) { if (!seen[id] && (id === 'DROP' || id === 'END' || id === 'EMPTY' || D.outfit(id))) { seen[id] = 1; out.push(id); } }
    if (tab === 'foryou') {
      mine().forEach(function (o) { if (o.mode !== 'battle') add(o.id); });
      D.feed.forEach(add);
    } else if (tab === 'following') {
      var f = D.feedFollowing();
      if (!f.length) return ['EMPTY'];
      f.sort(function (a, b) { return (D.outfit(a).date < D.outfit(b).date) ? 1 : -1; }).forEach(add);
    } else {
      add('DROP');
      mine().forEach(function (o) { if (o.code === D.drop.id) add(o.id); });
      D.drop.outfits.forEach(add);
    }
    add('END');
    return out;
  }

  /** Branche : rang parmi les enfants du parent → « BRANCHE 2/4 » ; racine → null. */
  function branch(o) {
    if (!o.parent) return null;
    var sib = D.childrenOf(o.parent).sort(function (a, b) { return a.date < b.date ? -1 : 1; });
    var i = 0; sib.forEach(function (s, k) { if (s.id === o.id) i = k; });
    return { i: i + 1, n: sib.length };
  }
  function codeOf(o) {
    if (o.mode === 'drop' && !o.parent) return o.code;
    var b = branch(o);
    return o.code + '·G' + o.gen + (b ? '·B' + b.i : '');
  }

  /* ------------------------------------------------------------------ fragments */
  function frise(o) {
    var n = o.gen, s0 = Math.max(0, n - 5), t = '';
    if (s0 > 0) t += '<i class="fd-fr__more">G0…</i>';
    for (var g = s0; g <= n; g++) t += (g > s0 ? '<i class="fd-fr__cut"></i>' : '') + '<i class="fd-fr__t' + (g === n ? ' is-cur' : '') + '"></i>';
    t += '<i class="fd-fr__cut fd-fr__cut--next"></i><i class="fd-fr__t is-next"></i>';
    return '<span class="fd-fr" aria-hidden="true">' + t + '</span>';
  }

  function specimen(o) {
    var root = o.mode === 'drop' && !o.parent;
    var g = root ? '<span class="fd-g fd-g--drop">DROP</span>' : '<span class="fd-g">G' + o.gen + '</span>';
    return '<button class="fd-spec" type="button" data-go="lineage" data-params="' + P({ id: o.id }) + '" aria-label="Voir la lignée ' + h(o.code) + ', génération ' + o.gen + '">' +
      g +
      '<span class="fd-spec__r"><span class="label label--tx fd-spec__code">' + h(codeOf(o)) + '</span>' +
      (root ? '<span class="label fd-spec__sub">DAILY DROP</span>' : o.gen === 0 ? '<span class="label fd-spec__sub">RACINE · NOUVELLE LIGNÉE</span>' : frise(o)) +
      '</span></button>';
  }
  /** Ligne de méta (branche · ville · date) : vit dans la feuille des pièces, plus sur la photo. */
  function metaOf(o) {
    var b = branch(o), u = userOf(o.author);
    return [b ? 'BRANCHE ' + b.i + '/' + b.n : (o.mode === 'original' ? 'CRÉATION ORIGINALE' : o.mode === 'drop' ? 'DAILY DROP' : 'RACINE'),
      (o.city || (u && u.city) || '').toUpperCase(), M.fmt.date(o.date, 'short')].filter(Boolean).join(' · ');
  }

  /** Nomenclature complète (feuille des pièces) : la pièce héritée d'abord, puis principales, puis secondaires. */
  function nomenRows(o) {
    var ids = D.ids(o), inh = o.inherited, info = inh ? D.inheritance(o) : null;
    var main = ids.filter(D.isMain), sec = ids.filter(function (id) { return !D.isMain(id); });
    if (inh) main = [inh].concat(main.filter(function (id) { return id !== inh; }));
    var rows = [], n = 0;
    var imposed = o.code === D.drop.id ? D.drop.piece : null;
    main.forEach(function (id) {
      var p = D.piece(id); if (!p) return;
      var isInh = id === inh, isImp = id === imposed;
      if (!isInh) n++;
      rows.push('<li class="fd-n' + (isInh ? ' is-inh' : '') + (isImp ? ' is-imp' : '') + '"><button type="button" data-go="piece" data-params="' + P({ id: id }) + '">' +
        '<span class="fd-n__k">' + (isInh ? M.fmt.circled(1) : String(n + (inh ? 1 : 0)).padStart(2, '0')) + '</span>' +
        '<span class="fd-n__p">' + h(p.name) + '<small>' + h(M.fmt.price(p.price)) + '</small></span>' +
        '<span class="fd-n__o">' + (isInh ? 'HÉRITÉE · G' + (info ? info.originGen : o.gen - 1) + (info && info.survived > 1 ? ' ×' + info.survived : '') : isImp ? 'IMPOSÉE' : FAM_SHORT[p.family]) + '</span></button></li>');
    });
    sec.forEach(function (id) {
      var p = D.piece(id); if (!p) return;
      rows.push('<li class="fd-n is-sec"><button type="button" data-go="piece" data-params="' + P({ id: id }) + '"><span class="fd-n__k">—</span><span class="fd-n__p">' + h(p.name) + '<small>' + h(M.fmt.price(p.price)) + '</small></span><span class="fd-n__o">ACCESSOIRE</span></button></li>');
    });
    return '<ol class="fd-nomen" aria-label="Pièces de la tenue">' + rows.join('') + '</ol>';
  }

  /** Une seule ligne d'ADN sur la photo : la pièce héritée (ou imposée), puis « +N pièces » qui ouvre la feuille. */
  function dnaLine(o) {
    var ids = D.ids(o), inh = o.inherited, info = inh ? D.inheritance(o) : null;
    var imposed = o.code === D.drop.id ? D.drop.piece : null;
    var lead = inh || imposed, p = lead ? D.piece(lead) : null;
    var rest = ids.length - (p ? 1 : 0);
    var main;
    if (p && inh) {
      main = '<button class="fd-dna__inh" type="button" data-go="piece" data-params="' + P({ id: inh }) + '" aria-label="' + h('Pièce héritée : ' + p.name + ', depuis la génération ' + (info ? info.originGen : o.gen - 1) + (info && info.survived > 1 ? ', ' + info.survived + ' générations' : '')) + '">' +
        '<span class="fd-dna__k" aria-hidden="true">' + M.fmt.circled(1) + '</span><span class="fd-dna__p">' + h(p.name) + '</span>' +
        '<span class="fd-dna__o">HÉRITÉE · G' + (info ? info.originGen : o.gen - 1) + (info && info.survived > 1 ? ' ×' + info.survived : '') + '</span></button>';
    } else if (p) {
      main = '<button class="fd-dna__inh is-imp" type="button" data-go="piece" data-params="' + P({ id: imposed }) + '" aria-label="' + h('Pièce imposée par le Daily Drop : ' + p.name) + '">' +
        '<span class="fd-dna__k" aria-hidden="true">!</span><span class="fd-dna__p">' + h(p.name) + '</span><span class="fd-dna__o">IMPOSÉE</span></button>';
    } else {
      main = '<span class="fd-dna__root label label--tx">' + (o.gen === 0 ? 'G0 · TENUE D\u2019ORIGINE' : 'CRÉATION ORIGINALE') + '</span>';
    }
    return '<div class="fd-dna">' + main +
      '<button class="fd-dna__more" type="button" data-act="pieces" aria-label="Voir les ' + ids.length + ' pièces de la tenue">' + (p ? '+' + rest : ids.length) + '<span>' + ((p ? rest : ids.length) > 1 ? 'pièces' : 'pièce') + '</span></button></div>';
  }

  /** Synthèse critique (D-006) : 3 tags dominants, % déterministes + le choix de l'utilisateur. */
  function critSynth(o) {
    var seed = M.hash(o.id), picks = [], k = 0;
    while (picks.length < 3 && k < 20) { var t = CRIT[(seed >>> (k * 3)) % 9]; if (picks.indexOf(t) < 0) picks.push(t); k++; }
    var a = 38 + seed % 24, b = Math.round((100 - a) * .58), c = 100 - a - b;
    var mineTags = critOf(o.id);
    return { tags: picks, pct: [a, b, c], mine: mineTags };
  }
  function critRow(o) {
    var c = critSynth(o);
    return '<button class="fd-crit" type="button" data-act="crit" aria-label="Critique en 3 tags' + (c.mine ? ' (envoyée)' : '') + '">' +
      '<span class="label fd-crit__k">' + (c.mine ? 'TA CRITIQUE' : 'CRITIQUE') + '</span>' +
      (c.mine ? c.mine.map(function (t) { return '<span class="fd-tag is-mine">' + h(t) + '</span>'; }).join('')
        : c.tags.map(function (t) { return '<span class="fd-tag">' + h(t) + '</span>'; }).join('')) +
      '</button>';
  }

  /* glyphe « M à jambe transmise » de l'onboarding : la jambe droite, détachée, est celle qui traverse */
  var MGLYPH = '<svg class="fd-mut__g" viewBox="0 0 112 112" aria-hidden="true"><path d="M8 104V8h24l24 50 24-50h4v40L64 90H48L28 48v56z" fill="currentColor"/><rect class="fd-mut__leg" x="88" y="8" width="16" height="96" fill="currentColor"/></svg>';

  function rb(act, icon, label, n, pressed) {
    var tog = pressed != null;
    return '<button class="fd-rb" type="button" data-act="' + act + '"' + (tog ? ' aria-pressed="' + pressed + '"' : '') + ' aria-label="' + h(label) + '">' +
      '<span class="fd-rb__ic">' + M.icon(icon, { size: 28 }) + (tog ? '<span class="fd-rb__on">' + M.icon(icon, { size: 28, fill: true }) + '</span>' : '') + '</span>' +
      '<span class="fd-rb__n">' + h(n) + '</span></button>';
  }

  function rail(o) {
    var L = M.has('likes', o.id), Sv = M.has('saves', o.id), mm = myMutationOf(o.id), isMine = isMe(o.author);
    var nl = o.likes + (L ? 1 : 0), ns = o.saves + (Sv ? 1 : 0), nm = mutCount(o);
    return '<div class="fd-rail">' +
      rb('like', 'heart', 'J\u2019aime, ' + M.fmt.int(nl), M.fmt(nl), L) +
      rb('save', 'save', 'Enregistrer, ' + M.fmt.int(ns), M.fmt(ns), Sv) +
      rb('share', 'share', 'Partager le poster de lignée', 'PARTAGER') +
      '<button class="fd-rb" type="button" data-go="lineage" data-params="' + P({ id: o.id }) + '" aria-label="ADN : voir l\u2019arbre de la lignée ' + h(o.code) + '"><span class="fd-rb__ic">' + M.icon('dna', { size: 28 }) + '</span><span class="fd-rb__n">ADN</span></button>' +
      '<button class="fd-mut' + (mm ? ' is-done' : '') + (isMine ? ' is-mine' : '') + '" type="button" data-act="mutate" aria-label="' +
        (mm ? 'Déjà muté : voir ta G' + mm.gen : 'Muter cette tenue, ' + M.fmt.int(nm) + ' mutations') + '">' +
        '<span class="fd-mut__sq" aria-hidden="true">' + (mm ? M.icon('check', { size: 26, stroke: 2.6 }) : MGLYPH) +
          '<span class="fd-mut__lb">' + (mm ? 'MUTÉ' : 'MUTATE') + '</span></span>' +
        '<span class="fd-mut__n" data-fd-mn>' + M.fmt(nm) + '</span></button>' +
      '</div>';
  }

  function who(o) {
    var mine = isMe(o.author), u = userOf(o.author), F = M.has('follows', o.author);
    var style = (D.universe(o.style) || {}).label || o.style || '';
    return '<div class="fd-who">' + M.avatar(u, 'sm') +
      '<button class="fd-who__h" type="button" ' + (mine ? 'data-go="profile"' : 'data-go="user" data-params="' + P({ handle: u.handle }) + '"') + '>' +
        '<span class="fd-who__n">@' + h(u.handle) + (u.official ? ' <span class="badge-off" aria-label="officiel">✓</span>' : '') + '</span>' +
        '<span class="label label--sm fd-who__s">' + h(style) + '</span></button>' +
      (mine ? '' : '<button class="fd-follow" type="button" data-act="follow" data-handle="' + h(u.handle) + '" aria-pressed="' + F + '"><span>' + (F ? 'SUIVI' : 'SUIVRE') + '</span></button>') +
      '</div>';
  }

  function postHTML(id, i, n) {
    var o = D.outfit(id); if (!o) return '';
    var isMine = isMe(o.author);
    var u = userOf(o.author);
    return '<article class="fd-post' + (isMine ? ' is-mine' : '') + '" data-id="' + h(o.id) + '" aria-roledescription="publication" aria-label="' +
        h('Tenue de @' + u.handle + ', ' + (o.mode === 'drop' && !o.parent ? 'Daily Drop' : 'génération ' + o.gen) + ', lignée ' + o.code + ', ' + (i + 1) + ' sur ' + n) + '">' +
      M.renderOutfit(o, { mode: 'flatlay', cls: 'fd-fit' }) +
      '<div class="fd-veil" aria-hidden="true"></div>' +
      specimen(o) +
      (isMine ? '<span class="fd-mine label--solid">' + M.icon('bolt', { size: 12, fill: true }) + 'TA ' + (o.parent ? 'MUTATION' : 'TENUE') + '</span>' : '') +
      '<div class="fd-info">' + who(o) +
        (o.caption ? '<p class="fd-cap">' + h(o.caption) + '</p>' : '') +
        dnaLine(o) +
      '</div>' +
      rail(o) +
      '<span class="fd-burst" aria-hidden="true">' + M.icon('heart', { size: 120, fill: true }) +
        '<i class="fd-burst__rays"><b></b><b></b><b></b><b></b><b></b><b></b></i><em class="fd-burst__plus">+1</em></span>' +
      '</article>';
  }

  function dropHTML(i, n) {
    var d = D.drop, p = D.piece(d.piece), mineD = myDrop();
    var thumbs = d.outfits.map(function (oid, k) {
      var o = D.outfit(oid); if (!o) return '';
      return '<button class="fd-dthumb" type="button" data-act="drop-see" data-k="' + (k + 1 + (mineD ? 1 : 0)) + '" aria-label="Voir la participation de @' + h(userOf(o.author).handle) + '">' +
        M.renderOutfit(o, { mode: 'thumb', highlightInherited: false }) + '<span class="label label--sm">@' + h(userOf(o.author).handle) + '</span></button>';
    }).join('');
    return '<article class="fd-post fd-drop" data-id="DROP" aria-roledescription="publication" aria-label="Daily Drop du jour, ' + (i + 1) + ' sur ' + n + '">' +
      '<div class="fd-drop__floor fit" aria-hidden="true"><div class="fit__hot"></div><div class="fit__vig"></div><div class="fit__grain"></div></div>' +
      '<div class="fd-drop__in">' +
        '<p class="label label--acc fd-drop__k"><span class="fd-live" aria-hidden="true"></span>DAILY DROP · ' + h(M.fmt.date(dropDate(), 'short')) + ' · ' + h(d.id) + '</p>' +
        '<h2 class="fd-drop__t">' + h(d.title) + '</h2>' +
        '<div class="fd-drop__pc">' + M.regs('photo') +
          '<span class="fd-drop__frame" aria-hidden="true"></span><figure class="pc fd-drop__fig">' + M.pieceImg(d.piece, { eager: true }) + '</figure>' +
          '<span class="inh-tag inh-tag--solid fd-drop__imp"><b aria-hidden="true">!</b>PIÈCE IMPOSÉE</span>' +
          '<span class="label label--sm fd-drop__nm">' + h(p ? p.name : '') + ' · ' + h(M.fmt.price(p ? p.price : 0)) + '</span>' +
        '</div>' +
        '<div class="fd-drop__clock"><span class="label">FERMETURE DANS</span><b data-fd-clock>' + M.fmt.clock(dropLeft()) + '</b></div>' +
        '<p class="fd-drop__rule">' + h(d.rule) + '</p>' +
        '<div class="fd-drop__row"><span class="label label--tx">' + M.fmt.int(d.participants + (mineD ? 1 : 0)) + ' PARTICIPATIONS</span><span class="label">' + (mineD ? 'TU JOUES' : 'PROFONDEUR 6') + '</span></div>' +
        '<div class="fd-dthumbs">' + thumbs + '</div>' +
        (mineD
          ? '<button class="btn btn--secondary btn--lg btn--block" type="button" data-act="drop-mine">' + M.icon('check') + 'Voir ma participation</button>'
          : '<button class="btn btn--primary btn--lg btn--block fd-drop__cta" type="button" data-act="drop-play">' + M.icon('mutate') + 'Muter le drop</button>') +
      '</div></article>';
  }

  function endHTML() {
    return '<article class="fd-post fd-end" data-id="END" aria-label="Fin du flux">' +
      '<div class="fd-end__in">' + M.regs() +
        '<p class="label">FIN DE PELLICULE · ' + h(M.fmt.date(new Date().toISOString(), 'short')) + '</p>' +
        '<h2 class="fd-end__t">Tu as tout vu.</h2>' +
        '<p class="fd-end__p">Depuis ta dernière visite, plus rien de neuf ici. Le labo continue ailleurs.</p>' +
        '<div class="fd-end__cta">' +
          (myDrop() ? '' : '<button class="btn btn--primary btn--block" type="button" data-act="drop-play">' + M.icon('mutate') + 'Muter le drop</button>') +
          '<button class="btn btn--secondary btn--block" type="button" data-go="explore">' + M.icon('explore') + 'Explorer</button>' +
          '<button class="btn btn--tertiary" type="button" data-act="top">Revenir en haut</button>' +
        '</div>' +
        '<p class="demo-mark">' + h(D.label) + ' · aucune marque réelle</p>' +
      '</div></article>';
  }

  function emptyFollowHTML() {
    var sugg = ['nadia.wav', 'kenji.arc', 'lea.archv'].map(function (hd) {
      var u = D.user(hd);
      return '<li class="fd-sug">' + M.avatar(u) + '<button class="fd-sug__h" type="button" data-go="user" data-params="' + P({ handle: hd }) + '"><b>@' + h(hd) + '</b><span class="label label--sm">' + h(u.city) + ' · ' + M.fmt(u.followers) + ' ABONNÉS</span></button>' +
        '<button class="fd-follow" type="button" data-act="follow" data-handle="' + h(hd) + '" aria-pressed="false">SUIVRE</button></li>';
    }).join('');
    return '<article class="fd-post fd-end" data-id="EMPTY" aria-label="Aucun abonnement">' +
      '<div class="fd-end__in">' + M.regs() +
        '<p class="label">SUIVIS · 0 STYLISTE</p>' +
        '<h2 class="fd-end__t">Personne<br>encore.</h2>' +
        '<p class="fd-end__p">Suis un styliste depuis son pseudo : ses tenues et ses mutations arriveront ici.</p>' +
        '<ul class="fd-sugs">' + sugg + '</ul>' +
        '<button class="btn btn--tertiary" type="button" data-act="tab" data-tab="foryou">Revenir à « Pour toi »</button>' +
      '</div></article>';
  }

  function listHTML(list) {
    var n = list.length;
    return list.map(function (id, i) {
      if (id === 'DROP') return dropHTML(i, n);
      if (id === 'END') return endHTML();
      if (id === 'EMPTY') return emptyFollowHTML();
      return postHTML(id, i, n);
    }).join('');
  }

  function headHTML() {
    var d = D.drop, p = D.piece(d.piece);
    return '<header class="fd-head">' +
      '<div class="fd-tabs" role="tablist" aria-label="Flux">' + TABS.map(function (t) {
        return '<button class="fd-tab" type="button" role="tab" data-act="tab" data-tab="' + t.id + '" aria-selected="' + (S.tab === t.id) + '">' + h(t.label) + '</button>';
      }).join('') + '</div>' +
      '<span class="label label--sm fd-count" data-fd-count aria-hidden="true"></span>' +
      '<button class="ibtn" type="button" data-go="explore" aria-label="Rechercher une pièce ou une lignée">' + M.icon('search') + '</button>' +
      '</header>' +
      '<button class="fd-ban" type="button" data-act="tab" data-tab="drop" aria-label="Daily Drop : ' + h(p ? p.name : '') + ', fermeture dans ' + M.fmt.clock(dropLeft()) + '">' +
        '<span class="fd-live" aria-hidden="true"></span><span>DROP</span><i aria-hidden="true">·</i><span class="fd-ban__p">' + h((p ? p.name : '').toUpperCase()) + '</span><i aria-hidden="true">·</i><b data-fd-clock>' + M.fmt.clock(dropLeft()) + '</b>' +
        '<span class="fd-ban__go" aria-hidden="true">' + M.icon('arrowR', { size: 14 }) + '</span></button>';
  }

  /* ------------------------------------------------------------------ feuilles */
  function posterHTML(o) {
    var inf = o.inherited ? D.inheritance(o) : null, p = inf ? D.piece(inf.piece) : null;
    var title = p ? p.name + ' a survécu ' + inf.survived + ' génération' + (inf.survived > 1 ? 's' : '')
      : (o.mode === 'drop' ? 'Daily Drop · ' + D.drop.title : 'Nouvelle racine · G0');
    var u = userOf(o.author);
    return '<div class="fd-poster" aria-label="Aperçu du poster 9:16">' +
      M.renderOutfit(o, { mode: 'flatlay', full: true, cls: 'fd-poster__fit' }) +
      '<div class="fd-poster__top"><span class="fd-poster__wm">MUTATION</span><span class="label label--sm">' + h(codeOf(o)) + '</span></div>' +
      '<div class="fd-poster__bot">' +
        '<span class="label label--acc label--sm">' + (inf ? 'SURVIVANT' : 'SPÉCIMEN') + '</span>' +
        '<b class="fd-poster__g">' + (o.mode === 'drop' && !o.parent ? 'DROP' : 'G' + o.gen) + '</b>' +
        '<span class="fd-poster__t">' + h(title) + '</span>' +
        frise(o) +
        '<span class="label label--sm">@' + h(u.handle) + ' · ' + M.fmt.int(mutCount(o)) + ' MUTATIONS</span>' +
      '</div></div>';
  }
  function openShare(o) {
    var link = 'mutation.app/l/' + codeOf(o).replace(/·/g, '-');
    var body = '<div class="fd-share">' + posterHTML(o) +
      '<div class="fd-share__side">' +
        '<p class="label">POSTER DE LIGNÉE · 9:16</p>' +
        '<p class="fd-share__link label label--tx" data-fd-link>' + h(link) + '</p>' +
        '<button class="btn btn--primary btn--block" type="button" data-fd-copy>' + M.icon('copy') + 'Copier le lien</button>' +
        '<button class="list-btn" type="button" data-fd-fake="Story">' + M.icon('share') + 'Story</button>' +
        '<button class="list-btn" type="button" data-fd-fake="Export 9:16">' + M.icon('arrowR') + 'Exporter le poster</button>' +
        '<button class="list-btn" type="button" data-fd-fake="Autres apps">' + M.icon('more') + 'Plus</button>' +
      '</div></div>' +
      '<p class="label label--sm fd-share__note">Simulation : rien ne quitte ce prototype.</p>';
    M.sheet({
      title: 'Partager', label: 'Partager le poster de lignée', body: body,
      onOpen: function (sh) {
        sh.addEventListener('click', function (e) {
          var c = e.target.closest('[data-fd-copy]');
          if (c) {
            M.haptic(12);
            c.innerHTML = M.icon('check') + 'Lien copié';
            c.classList.add('is-ok');
            M.toast('Lien copié · simulation', { tone: 'acc', icon: '✓' });
            return;
          }
          var f = e.target.closest('[data-fd-fake]');
          if (f) { M.haptic(8); M.toast(f.getAttribute('data-fd-fake') + ' · simulation, rien n\u2019est publié'); }
        });
      }
    });
  }

  function openCrit(o, onDone) {
    var sel = (critOf(o.id) || []).slice();
    var syn = critSynth(o);
    var body = '<p class="label fd-critsh__k">SYNTHÈSE · ' + M.fmt.int(Math.round(o.likes / 7) + 3) + ' CRITIQUES</p>' +
      '<ul class="fd-synth mt-2">' + syn.tags.map(function (t, i) { return '<li>' + h(t) + '<i aria-hidden="true"><b style="--v:' + syn.pct[i] + '%"></b></i><span>' + syn.pct[i] + ' %</span></li>'; }).join('') + '</ul>' +
      '<p class="t-sm t-2 fd-critsh__p">Pas de commentaire libre : choisis jusqu\u2019à 3 mots. @' + h(userOf(o.author).handle) + ' voit la synthèse, jamais ton nom.</p>' +
      '<div class="fd-critsh__grid" role="group" aria-label="Tags de critique">' + CRIT.map(function (t) {
        return '<button class="chip" type="button" data-fd-tag="' + h(t) + '" aria-pressed="' + (sel.indexOf(t) >= 0) + '">' + h(t) + '</button>';
      }).join('') + '</div>' +
      '<p class="label fd-critsh__n" data-fd-n aria-live="polite">' + sel.length + ' / 3</p>';
    var foot = '<button class="btn btn--primary btn--block" type="button" data-fd-send>Envoyer la critique</button>';
    var sh = M.sheet({
      title: 'Critique en 3 tags', body: body, foot: foot,
      onOpen: function (el) {
        function sync() {
          M.$$('[data-fd-tag]', el).forEach(function (b) {
            var on = sel.indexOf(b.getAttribute('data-fd-tag')) >= 0;
            b.setAttribute('aria-pressed', on);
            b.disabled = !on && sel.length >= 3;
          });
          M.$('[data-fd-n]', el).textContent = sel.length + ' / 3';
          M.$('[data-fd-send]', el).disabled = !sel.length;
        }
        sync();
        el.addEventListener('click', function (e) {
          var t = e.target.closest('[data-fd-tag]');
          if (t) {
            var v = t.getAttribute('data-fd-tag'), k = sel.indexOf(v);
            if (k >= 0) sel.splice(k, 1); else if (sel.length < 3) sel.push(v);
            M.haptic(6); sync(); return;
          }
          if (e.target.closest('[data-fd-send]') && sel.length) {
            var m = Object.assign({}, M.state.fdCrit || {}); m[o.id] = sel.slice();
            M.set('fdCrit', m);
            sh.close();
            M.toast('Critique envoyée · ' + sel.join(', '), { tone: 'acc', icon: '✓' });
            if (onDone) onDone();
          }
        });
      }
    });
  }

  /** Feuille « pièces de la tenue » : nomenclature complète, méta (branche, ville, date) et critique en 3 mots. */
  function openPieces(o) {
    var u = userOf(o.author);
    var body = '<p class="label fd-pcs__meta">' + h(codeOf(o)) + ' · ' + h(metaOf(o)) + '</p>' +
      nomenRows(o) +
      (isMe(o.author) ? '' : '<div class="fd-pcs__crit">' + critRow(o) + '</div>') +
      '<p class="demo-mark fd-pcs__demo">' + h(D.label) + ' · aucune marque réelle</p>';
    M.sheet({
      title: D.ids(o).length + ' pièces', label: 'Pièces de la tenue de @' + u.handle, body: body,
      onOpen: function (sh) {
        sh.addEventListener('click', function (e) {
          if (e.target.closest('[data-go]')) { M.sheet.close(); return; }
          if (e.target.closest('[data-act="crit"]')) { e.stopPropagation(); openCrit(o); }
        });
      }
    });
  }

  function openDone(o, mm) {
    var body = '<div class="fd-done">' +
      '<div class="fd-done__fit">' + M.renderOutfit(mm, { mode: 'card' }) + '</div>' +
      '<div><p class="label label--acc">TA G' + mm.gen + ' · ' + h(mm.code) + '</p>' +
      '<p class="t-ed fd-done__ed">Tu as déjà muté cette tenue.</p>' +
      '<p class="t-sm t-2">Une seule mutation par tenue. Tu peux la refaire.</p></div></div>';
    var foot = '<button class="btn btn--secondary" type="button" data-sheet-close data-go="lineage" data-params="' + P({ id: mm.id }) + '">' + M.icon('tree') + 'Arbre</button>' +
      '<button class="btn btn--primary" style="flex:1" type="button" data-sheet-close data-go="mutate" data-params="' + P({ id: o.id }) + '">Voir / refaire</button>';
    M.sheet({ title: 'Déjà muté', body: body, foot: foot });
  }

  /** Partage du poster 9:16 réutilisable par les autres écrans (naissance d'une mutation, etc.). */
  M.sharePoster = function (o) { if (o) openShare(o); };

  /* ------------------------------------------------------------------ écran */
  var ctx = null;   // { el, scroller, list, timers, offs }

  function curIdx() { return S.idx[S.tab] || 0; }
  function posts() { return ctx ? M.$$('.fd-post', ctx.scroller) : []; }

  function updCount() {
    if (!ctx) return;
    var n = ctx.list.length, i = curIdx();
    var c = M.$('[data-fd-count]', ctx.el);
    if (c) c.textContent = String(Math.min(i + 1, n)).padStart(2, '0') + ' / ' + String(n).padStart(2, '0');
    posts().forEach(function (p, k) { p.classList.toggle('is-cur', k === i); p.setAttribute('aria-current', k === i ? 'true' : 'false'); });
    ctx.el.firstElementChild.classList.toggle('is-dropcur', ctx.list[i] === 'DROP');
  }

  /** Index visé : pendant un défilement animé, les appuis successifs s'enchaînent depuis la cible, pas depuis la position courante. */
  function navIdx() { return (ctx && ctx.target != null && Date.now() - ctx.targetAt < 700) ? ctx.target : curIdx(); }
  function goTo(i, instant) {
    if (!ctx) return;
    var n = ctx.list.length; i = M.clamp(i, 0, n - 1);
    ctx.target = i; ctx.targetAt = Date.now();
    var hgt = ctx.scroller.clientHeight;
    ctx.scroller.scrollTo({ top: i * hgt, behavior: instant || M.reducedMotion() ? 'auto' : 'smooth' });
  }

  function softFlash() {
    if (!ctx || M.reducedMotion() || (M.state.prefs && M.state.prefs.flash === false)) return;
    var f = M.$('.fd-flash', ctx.el); if (!f) return;
    f.classList.remove('go'); void f.offsetWidth; f.classList.add('go');
  }

  function fillList(keepPos) {
    ctx.list = listFor(S.tab);
    ctx.scroller.innerHTML = listHTML(ctx.list);
    if (!keepPos) S.idx[S.tab] = M.clamp(S.idx[S.tab] || 0, 0, ctx.list.length - 1);
    var i = curIdx();
    ctx.scroller.scrollTop = i * ctx.scroller.clientHeight;
    updCount();
  }

  function setTab(t) {
    if (!ctx) return;
    if (t === S.tab) { goTo(0); return; }
    S.tab = t;
    M.$$('.fd-tab', ctx.el).forEach(function (b) { b.setAttribute('aria-selected', b.getAttribute('data-tab') === t); });
    ctx.scroller.classList.add('is-switch');
    fillList();
    softFlash();
    requestAnimationFrame(function () { if (ctx) ctx.scroller.classList.remove('is-switch'); });
  }

  function syncPost(art, o) {
    var tmp = M.el('<div>' + rail(o) + '</div>').firstElementChild;
    var old = M.$('.fd-rail', art); if (old) old.replaceWith(tmp);
  }

  function like(art, o, forceOn, at) {
    var on = M.has('likes', o.id);
    if (forceOn && on) { burst(art, at); return; }
    on = M.toggle('likes', o.id);
    M.haptic(on ? 12 : 6);
    var b = M.$('[data-act="like"]', art);
    syncPost(art, o);
    b = M.$('[data-act="like"]', art);
    if (on) { b.classList.add('is-bump'); if (forceOn) burst(art, at); }
  }
  function burst(art, at) {
    var b = M.$('.fd-burst', art); if (!b) return;
    var r = art.getBoundingClientRect(), k = M.scale || 1;
    var x = at ? (at.x - r.left) / k : r.width / k / 2, y = at ? (at.y - r.top) / k : r.height / k / 2;
    b.style.left = x + 'px'; b.style.top = y + 'px';
    b.classList.remove('go'); void b.offsetWidth; b.classList.add('go');
  }

  function onClick(e) {
    var t = e.target.closest('[data-act]'); if (!t || !ctx.el.contains(t)) return;
    var act = t.getAttribute('data-act');
    var art = t.closest('.fd-post');
    var o = art ? D.outfit(art.getAttribute('data-id')) : null;
    switch (act) {
      case 'tab': M.haptic(8); setTab(t.getAttribute('data-tab')); break;
      case 'like': if (o) like(art, o); break;
      case 'save':
        if (!o) break;
        var on = M.toggle('saves', o.id); M.haptic(on ? 12 : 6); syncPost(art, o);
        M.$('[data-act="save"]', art).classList.add('is-bump');
        M.toast(on ? 'Enregistrée dans ton labo' : 'Retirée des enregistrements', on ? { icon: '✓', action: { label: 'Voir', run: function () { M.go('profile'); } } } : {});
        break;
      case 'share': if (o) { M.haptic(8); openShare(o); } break;
      case 'crit': if (o) openCrit(o); break;
      case 'pieces': if (o) { M.haptic(8); openPieces(o); } break;
      case 'follow':
        var hd = t.getAttribute('data-handle'), f = M.toggle('follows', hd); M.haptic(10);
        M.$$('.fd-follow[data-handle="' + hd + '"]', ctx.el).forEach(function (b) { b.setAttribute('aria-pressed', f); b.innerHTML = '<span>' + (f ? 'SUIVI' : 'SUIVRE') + '</span>'; });
        M.toast(f ? 'Tu suis @' + hd : 'Tu ne suis plus @' + hd);
        if (S.tab === 'following' && f) setTimeout(function () { if (ctx && S.tab === 'following') { S.idx.following = 0; fillList(); } }, 400);
        break;
      case 'mutate':
        if (!o) break;
        var mm = myMutationOf(o.id);
        if (mm) { openDone(o, mm); break; }
        M.haptic(14);
        t.classList.add('is-go');
        setTimeout(function () { M.go('mutate', { id: o.id }); }, M.reducedMotion() ? 0 : 140);
        break;
      case 'drop-play': M.haptic(14); M.go('mutate', { drop: true }); break;
      case 'drop-mine': var md = myDrop(); if (md) M.go('lineage', { id: md.id }); break;
      case 'drop-see': goTo(+t.getAttribute('data-k')); break;
      case 'top': goTo(0); break;
    }
  }

  /* tap simple sur une pièce = étiquette « nom · prix → » vers sa fiche ; double-tap = like.
     Le tap simple attend 260 ms pour laisser passer un éventuel second tap. */
  var lastTap = { t: 0, x: 0, y: 0 }, tagTimer = null;
  function pieceAt(art, x, y) {
    // la photo est sous le voile et le bloc info : on cherche la pièce par géométrie (la plus haute dans la pile)
    var best = null, bz = -1;
    M.$$('.fit__stage [data-piece]', art).forEach(function (f) {
      if (!f.classList.contains('pc') && f.closest('.pc')) return;
      // partie visible de la pièce (boîte --bl/--bt/--br/--bb posée par M.renderOutfit), pas son carré d'image
      var r = f.getBoundingClientRect(), cs = getComputedStyle(f);
      var v = function (k) { var n = parseFloat(cs.getPropertyValue(k)); return isNaN(n) ? 12 : n; };
      var L = r.left + r.width * v('--bl') / 100, R = r.right - r.width * v('--br') / 100, T = r.top + r.height * v('--bt') / 100, B = r.bottom - r.height * v('--bb') / 100;
      if (x >= L && x <= R && y >= T && y <= B) {
        var z = +(getComputedStyle(f).zIndex) || 0; if (z >= bz) { bz = z; best = f; }
      }
    });
    return best;
  }
  function hideTag() { if (!ctx) return; M.$$('.fd-ptag', ctx.el).forEach(function (t) { t.remove(); }); M.$$('.pc.is-picked', ctx.el).forEach(function (f) { f.classList.remove('is-picked'); }); }
  function showTag(art, fig, x, y) {
    hideTag();
    var id = fig.getAttribute('data-piece'), p = D.piece(id); if (!p) return;
    var r = art.getBoundingClientRect(), k = M.scale || 1;
    var lx = (x - r.left) / k, ly = (y - r.top) / k, W = r.width / k;
    var inh = art.querySelector('.pc.is-inh') === fig;
    var tag = M.el('<button class="fd-ptag' + (inh ? ' is-inh' : '') + '" type="button" data-go="piece" data-params="' + P({ id: id }) + '">' +
      (inh ? '<b aria-hidden="true">' + M.fmt.circled(1) + '</b>' : '') + '<span>' + h(p.name) + '</span><i>' + h(M.fmt.price(p.price)) + '</i>' + M.icon('arrowR', { size: 16 }) + '</button>');
    art.appendChild(tag);
    var tw = tag.offsetWidth;
    tag.style.left = M.clamp(lx - tw / 2, 12, W - tw - 84) + 'px';
    tag.style.top = M.clamp(ly - 64, 150, r.height / k - 220) + 'px';
    fig.classList.add('is-picked');
    M.haptic(8);
    clearTimeout(ctx.tagHide); ctx.tagHide = setTimeout(hideTag, 3600);
  }
  function onPointerUp(e) {
    if (e.pointerType === 'mouse' && e.button !== 0) return;
    if (e.target.closest('button, a, [data-go], [data-act]')) return;
    var art = e.target.closest('.fd-post'); if (!art || !ctx.scroller.contains(art)) return;
    var o = D.outfit(art.getAttribute('data-id')); if (!o) return;
    var now = Date.now(), x = e.clientX, y = e.clientY;
    if (now - lastTap.t < 320 && Math.abs(x - lastTap.x) < 30 && Math.abs(y - lastTap.y) < 30) {
      clearTimeout(tagTimer); hideTag();
      lastTap.t = 0; like(art, o, true, { x: x, y: y });
      return;
    }
    lastTap = { t: now, x: x, y: y };
    clearTimeout(tagTimer);
    var fig = pieceAt(art, x, y);
    if (!fig) { hideTag(); return; }
    tagTimer = setTimeout(function () { if (ctx) showTag(art, fig, x, y); }, 260);
  }

  /* molette : 1 cran = 1 post */
  var lastMove = 0;
  function onWheel(e) {
    if (M.sheet.isOpen()) return;
    if (Math.abs(e.deltaY) < Math.abs(e.deltaX)) return;
    e.preventDefault();
    var now = Date.now();
    if (Math.abs(e.deltaY) < 6 || now - lastMove < 420) return;
    lastMove = now;
    goTo(navIdx() + (e.deltaY > 0 ? 1 : -1));
  }

  function onKey(e) {
    if (!ctx || M.sheet.isOpen()) return;
    if (e.target && /INPUT|TEXTAREA|SELECT/.test(e.target.tagName)) return;
    var k = e.key, d = 0;
    if (k === 'ArrowDown' || k === 'PageDown' || k === 'j' || k === 'J') d = 1;
    else if (k === 'ArrowUp' || k === 'PageUp' || k === 'k' || k === 'K') d = -1;
    else if (k === 'Home') { e.preventDefault(); goTo(0); return; }
    else if (k === 'End') { e.preventDefault(); goTo(ctx.list.length - 1); return; }
    else if ((k === 'l' || k === 'L') && !e.metaKey && !e.ctrlKey) {
      var art = posts()[curIdx()], o = art && D.outfit(art.getAttribute('data-id'));
      if (o) like(art, o, true); return;
    }
    if (!d) return;
    e.preventDefault();
    goTo(navIdx() + d);
  }

  var scrollT = null;
  function onScroll() {
    if (!ctx) return;
    var hgt = ctx.scroller.clientHeight || 1;
    var i = Math.round(ctx.scroller.scrollTop / hgt);
    if (i !== curIdx()) { S.idx[S.tab] = i; updCount(); M.haptic(4); hideTag(); }
    clearTimeout(scrollT);
    scrollT = setTimeout(function () { if (ctx && Math.abs(ctx.scroller.scrollTop - curIdx() * hgt) < 4) softFlash(); }, 120);
  }

  /* pression sur MUTATE : la jambe transmise s'allonge */
  function onDown(e) { var m = e.target.closest('.fd-mut'); if (m) m.classList.add('is-press'); }
  function onUpAny() { if (ctx) M.$$('.fd-mut.is-press', ctx.el).forEach(function (b) { b.classList.remove('is-press'); }); }

  function tick() {
    if (!ctx) return;
    var s = M.fmt.clock(dropLeft());
    M.$$('[data-fd-clock]', ctx.el).forEach(function (n) { n.textContent = s; });
  }

  M.screen('feed', {
    title: 'Feed', nav: 'feed', tabbar: true, scroll: false,
    render: function (params) {
      if (params && params.fresh) { S.tab = 'foryou'; S.idx.foryou = 0; }
      if (params && params.tab && S.idx[params.tab] != null) S.tab = params.tab;
      return '<div class="fd">' +
        '<div class="fd-scroller" role="feed" aria-label="Tenues : flèches haut et bas pour changer, L pour aimer" tabindex="0"></div>' +
        '<div class="fd-topshade" aria-hidden="true"></div>' +
        headHTML() +
        '<div class="fd-flash" aria-hidden="true"></div>' +
        '</div>';
    },
    mount: function (el, params) {
      ctx = { el: el, scroller: M.$('.fd-scroller', el), list: [], offs: [] };
      fillList();
      if (params && params.fresh) {
        var first = M.$('.fd-post', ctx.scroller);
        if (first && first.getAttribute('data-id') === params.fresh) { first.classList.add('is-fresh'); }
      }
      el.addEventListener('click', onClick);
      el.addEventListener('pointerup', onPointerUp);
      el.addEventListener('pointerdown', onDown);
      el.addEventListener('pointerup', onUpAny);
      el.addEventListener('pointercancel', onUpAny);
      el.addEventListener('pointerleave', onUpAny);
      el.addEventListener('wheel', onWheel, { passive: false });
      ctx.scroller.addEventListener('scroll', onScroll, { passive: true });
      document.addEventListener('keydown', onKey);
      ctx.timer = setInterval(tick, 1000);
      ctx.offs.push(M.on('retap', function (r) { if (r === 'feed') goTo(0); }));
      // les onglets « Suivis » se mettent à jour si on suit quelqu'un ailleurs
      ctx.offs.push(M.on('follows', function () { if (ctx && S.tab === 'following') { /* rafraîchi au prochain changement d'onglet */ } }));
      // re-mesure si la fenêtre change (le scroll-snap doit rester calé)
      ctx.onResize = function () { if (ctx) ctx.scroller.scrollTop = curIdx() * ctx.scroller.clientHeight; };
      window.addEventListener('resize', ctx.onResize);
    },
    unmount: function (el) {
      if (!ctx) return;
      clearInterval(ctx.timer); clearTimeout(scrollT); clearTimeout(tagTimer); clearTimeout(ctx.tagHide);
      document.removeEventListener('keydown', onKey);
      window.removeEventListener('resize', ctx.onResize);
      ctx.offs.forEach(function (f) { f(); });
      ctx = null;
    }
  });
})();
