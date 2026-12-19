/* ==========================================================================
   js/screens/mutate.js — MUTATION (parcours critique < 30 s, 6 taps)
   Propriétaire : agent ÉCRANS feed/mutate. Styles : css/mutate.css (préfixe .mu-).
   params : { id } tenue parente (défaut : post vedette o_7k2q_g3)
            { drop:true } Daily Drop : la pièce imposée est pré-sélectionnée, l'étape 1 est sautée
            { keep } pièce gardée pré-sélectionnée (saute l'étape 1)
   Étapes : 1 GARDE (un tap) → 2 COMPOSE (3 suggestions / case, catalogue, règle en direct)
            → 3 APERÇU + légende → 4 NAISSANCE (G+1, enregistrée dans M.state.published).
   ========================================================================== */
(function () {
  'use strict';

  var D = M.data, h = M.h;
  var DEFAULT_ID = 'o_7k2q_g3';
  var FAM = { haut: 'Haut', couche: 'Couche extérieure', bas: 'Bas', chaussures: 'Chaussures', secondaire: 'Secondaire' };
  var FAM_UP = { haut: 'HAUT', couche: 'COUCHE', bas: 'BAS', chaussures: 'CHAUSSURES', secondaire: 'SECONDAIRE' };
  var CAPTIONS = {
    keep: function (p) { return p.name + ' continue sa route.'; },
    alt: ['Une seule pièce a survécu. Le reste, c\u2019est moi.', 'Même ADN, autre nuit.']
  };
  function P(o) { return h(JSON.stringify(o)); }
  function meHandle() { return M.me ? M.me().handle : 'toi'; }
  function handleOf(a) { return M.userOf ? M.userOf(a).handle : a; }
  /** Libellé court de catégorie (« Sneakers & chaussures » → « Chaussures ») pour tenir sur une ligne sous une vignette. */
  function catShort(p) { var l = (D.category(p.cat) || {}).label || ''; return l.split(/\s*&\s*/).pop(); }
  function piece(id) { return D.piece(id); }
  function famOf(id) { var p = piece(id); return p ? p.family : 'secondaire'; }

  /* ------------------------------------------------------------------ état d'une session de mutation */
  var st = null;   // { parent, drop, keep, picks:{slotKey:id}, slots:[], step, caption, born }
  var ctx = null;  // { el, timers:[] }

  function myMutationOf(id) { return (M.state.published || []).filter(function (o) { return o.parent === id; })[0] || null; }
  function myDrop() { return (M.state.published || []).filter(function (o) { return o.code === D.drop.id && !o.parent; })[0] || null; }

  function init(params) {
    params = params || {};
    var drop = !!params.drop || params.id === 'DROP';
    var parent = drop ? null : (D.outfit(params.id) || D.outfit(DEFAULT_ID));
    if (parent && parent.mode === 'battle') parent = D.outfit(DEFAULT_ID);
    st = { parent: parent, drop: drop, keep: null, picks: {}, slots: [], step: 1, caption: '', born: null, sugg: {} };
    if (drop) { st.keep = D.drop.piece; st.step = 2; }
    else if (params.keep && parentMains().indexOf(params.keep) >= 0) { st.keep = params.keep; st.step = 2; }
    if (st.keep) buildSlots();
  }

  function parentIds() { return st.parent ? D.ids(st.parent) : []; }
  function parentMains() { return parentIds().filter(D.isMain); }
  function nextGen() { return st.drop ? 0 : st.parent.gen + 1; }
  function code() { return st.drop ? D.drop.id : st.parent.code; }
  function genLabel() { return st.drop ? 'DROP' : 'G' + nextGen(); }
  function survival() {
    if (st.drop || !st.parent) return 1;
    var inf = D.inheritance(st.parent);
    return inf && inf.piece === st.keep ? inf.survived + 1 : 2;
  }
  function originGen() {
    if (st.drop || !st.parent) return 0;
    var inf = D.inheritance(st.parent);
    return inf && inf.piece === st.keep ? inf.originGen : st.parent.gen;
  }

  /* Cases à remplir : une par pièce principale retirée du parent (+ familles obligatoires manquantes), puis 2 cases facultatives. */
  function buildSlots() {
    var fams = st.drop ? ['bas', 'chaussures'] : parentMains().filter(function (id) { return id !== st.keep; }).map(famOf);
    var have = fams.concat([famOf(st.keep)]);
    function hasAny(list) { return list.some(function (f) { return have.indexOf(f) >= 0; }); }
    if (!hasAny(['haut', 'couche'])) fams.push('haut');
    if (!hasAny(['bas'])) fams.push('bas');
    if (!hasAny(['chaussures'])) fams.push('chaussures');
    var order = { couche: 0, haut: 1, bas: 2, chaussures: 3 };
    fams.sort(function (a, b) { return order[a] - order[b]; });
    var used = {}, old = st.picks, picks = {};
    st.slots = fams.map(function (f) { used[f] = (used[f] || 0) + 1; return { key: f + used[f], fam: f, main: true }; });
    if (st.drop) st.slots.push({ key: 'haut-opt', fam: 'haut', main: true, opt: true });
    else if (fams.indexOf('couche') < 0 && famOf(st.keep) !== 'couche') st.slots.push({ key: 'couche-opt', fam: 'couche', main: true, opt: true });
    st.slots.push({ key: 'sec', fam: 'secondaire', main: false, opt: true });
    // conserve les choix compatibles (changement de pièce gardée)
    st.slots.forEach(function (s) { if (old[s.key] && old[s.key] !== st.keep && famOf(old[s.key]) === s.fam) picks[s.key] = old[s.key]; });
    st.picks = picks;
    st.sugg = {};
  }

  function chosenIds() {
    var out = [st.keep];
    st.slots.forEach(function (s) { if (st.picks[s.key]) out.push(st.picks[s.key]); });
    return out;
  }
  /** Pièce interdite : toute pièce du parent (D-002, une seule survit), la pièce gardée, ou déjà posée ailleurs. */
  function blocked(id, slotKey) {
    if (id === st.keep) return 'GARDÉE';
    if (parentIds().indexOf(id) >= 0) return 'PARENT';
    for (var k in st.picks) if (k !== slotKey && st.picks[k] === id) return 'POSÉE';
    return null;
  }

  /** 3 suggestions par case : même famille, jamais une pièce du parent, au goût de l'univers du parent / de l'utilisateur. */
  function suggestions(slot) {
    if (st.sugg[slot.key]) return st.sugg[slot.key];
    var style = st.drop ? 'streetwear' : st.parent.style;
    var likes = (M.state.styles || []);
    var seed = (st.parent ? st.parent.id : 'drop') + slot.key;
    var taken = {};
    Object.keys(st.sugg).forEach(function (k) { st.sugg[k].forEach(function (id) { taken[id] = 1; }); });
    var c = D.pieces.filter(function (p) { return p.family === slot.fam && !blocked(p.id, slot.key) && !taken[p.id]; })
      .map(function (p) {
        var s = p.popularity + (p.universes.indexOf(style) >= 0 ? 40 : 0) + (p.universes.some(function (u) { return likes.indexOf(u) >= 0; }) ? 18 : 0) + M.hash(seed + p.id) % 30;
        return { id: p.id, s: s };
      }).sort(function (a, b) { return b.s - a.s; }).slice(0, 3).map(function (x) { return x.id; });
    st.sugg[slot.key] = c;
    return c;
  }

  /* ------------------------------------------------------------------ règle en direct (D-002 / D-021) */
  function rules() {
    var ids = chosenIds(), main = ids.filter(D.isMain);
    var f = function (x) { return main.filter(function (id) { return famOf(id) === x; }).length; };
    var top = f('haut') + f('couche') > 0, bas = f('bas') > 0, sh = f('chaussures') > 0;
    var cnt = main.length >= 3 && main.length <= 6;
    var miss = [];
    if (!top) miss.push('HAUT');
    if (!bas) miss.push('BAS');
    if (!sh) miss.push('CHAUSSURES');
    if (!miss.length && main.length < 3) miss.push((3 - main.length) + ' PIÈCE' + (3 - main.length > 1 ? 'S' : ''));
    return { ok: !miss.length && cnt, miss: miss, main: main.length, top: top, bas: bas, sh: sh, cnt: cnt, news: ids.length - 1 };
  }
  function needed(slot) {
    if (!slot.main || st.picks[slot.key]) return false;
    var r = rules();
    if (slot.fam === 'bas') return !r.bas;
    if (slot.fam === 'chaussures') return !r.sh;
    if (slot.fam === 'haut' || slot.fam === 'couche') return !r.top && !slot.opt;
    return !r.cnt && !slot.opt;
  }
  function firstMissingSlot() {
    var r = rules();
    return st.slots.filter(function (s) {
      if (st.picks[s.key]) return false;
      if (!r.top && (s.fam === 'haut' || s.fam === 'couche') && !s.opt) return true;
      if (!r.bas && s.fam === 'bas') return true;
      if (!r.sh && s.fam === 'chaussures') return true;
      return !r.cnt && s.main && !s.opt;
    })[0] || null;
  }

  function draft(caption) {
    var o = {
      id: 'u_' + Date.now(), code: code(), gen: nextGen(), parent: st.drop ? null : st.parent.id,
      author: 'toi', city: (D.me && D.me.city) || 'Lyon', country: (D.me && D.me.country) || 'FR',
      date: new Date().toISOString().slice(0, 10),
      style: st.drop ? 'streetwear' : (domStyle() || st.parent.style),
      items: chosenIds(), caption: caption || '', likes: 0, saves: 0, children: 0,
      floor: st.parent && st.parent.floor === 'concrete' ? 'concrete' : 'asphalt',
      mode: st.drop ? 'drop' : 'lineage', demo: true
    };
    o.inherited = st.drop ? null : D.computeInherited(o);
    return o;
  }
  function domStyle() {
    var score = {};
    chosenIds().forEach(function (id) { (piece(id).universes || []).forEach(function (u) { score[u] = (score[u] || 0) + 1; }); });
    var best = null; Object.keys(score).forEach(function (u) { if (!best || score[u] > score[best]) best = u; });
    return best;
  }

  /* ------------------------------------------------------------------ fragments */
  function head() {
    var seg = [1, 2, 3].map(function (i) { return '<b class="' + (i <= Math.min(st.step, 3) ? 'is-on' : '') + '"></b>'; }).join('');
    var from = st.drop ? D.drop.id : st.parent.code + '·G' + st.parent.gen;
    return '<header class="mu-top">' +
      '<button class="ibtn" type="button" data-mu="close" aria-label="Quitter la mutation">' + M.icon('close') + '</button>' +
      '<div class="mu-top__t"><span class="label label--tx">MUTATE · ' + h(from) + ' <span class="t-acc">→ ' + genLabel() + '</span></span>' +
      '<span class="progress progress--seg mu-top__p" aria-label="Étape ' + Math.min(st.step, 3) + ' sur 3">' + seg + '</span></div>' +
      '<span class="label label--sm mu-top__n" aria-hidden="true">0' + Math.min(st.step, 3) + '/03</span>' +
      '</header>';
  }

  function tileImg(id, extra) {
    return '<div class="mu-ph' + (extra ? ' ' + extra : '') + '"><figure class="pc">' + M.pieceImg(id, { eager: true }) + '</figure><span class="mu-ph__hot" aria-hidden="true"></span></div>';
  }

  /* ---------- étape 1 : GARDE ---------- */
  function step1() {
    var par = st.parent, u = D.user(par.author) || { handle: par.author };
    var inf = D.inheritance(par);
    var mains = parentMains(), secs = parentIds().filter(function (id) { return !D.isMain(id); });
    var tiles = mains.map(function (id, i) {
      var p = piece(id), isInh = inf && inf.piece === id, x = isInh ? inf.survived : 0;
      return '<button class="mu-keep' + (st.keep === id ? ' is-on' : '') + '" type="button" role="radio" aria-checked="' + (st.keep === id) + '" data-mu="keep" data-id="' + h(id) + '" aria-label="' +
          h('Garder ' + p.name + (isInh ? ', déjà héritée depuis G' + inf.originGen + ', elle survivrait ' + (x + 1) + ' générations' : '')) + '">' +
        tileImg(id, isInh ? 'is-inh' : '') + M.regs() +
        '<span class="mu-keep__no label label--sm">' + (isInh ? '' : String(i + 1).padStart(2, '0')) + '</span>' +
        (isInh ? '<span class="mu-keep__inh">' + M.inhTag(1, inf.originGen) + '</span>' : '') +
        '<span class="mu-keep__tx"><b>' + h(p.name) + '</b><span class="label label--sm">' + h(FAM_UP[p.family]) + (isInh ? ' · ×' + x + ' → <span class="t-acc">×' + (x + 1) + '</span>' : ' · NOUVELLE LIGNE ×2') + '</span></span>' +
        '<span class="mu-keep__stamp" aria-hidden="true">GARDÉE</span>' +
        '</button>';
    }).join('');
    return '<div class="mu-body" data-mu-scroll>' +
      '<div class="mu-parent">' +
        '<div class="mu-parent__fit">' + M.renderOutfit(par, { mode: 'thumb' }) + '</div>' +
        '<div class="mu-parent__tx"><span class="label">PARENT · ' + h(par.code) + '·G' + par.gen + '</span>' +
        '<b>@' + h(handleOf(par.author)) + '</b><span class="mu-parent__cap">' + h(par.caption || '') + '</span></div>' +
      '</div>' +
      '<h1 class="mu-h">Garde une pièce.<br><span class="t-acc">Une seule.</span></h1>' +
      '<p class="mu-ed">Elle traverse vers la G' + nextGen() + '. Tout le reste repart de zéro.</p>' +
      '<div class="mu-keeps" role="radiogroup" aria-label="Pièce principale à garder">' + tiles +
      (secs.length && mains.length % 2 ? '<div class="mu-keep mu-keep--sec" aria-label="' + h('Accessoires, ne se transmettent pas : ' + secs.map(function (id) { return piece(id).name; }).join(', ')) + '">' + tileImg(secs[0]) +
        '<span class="mu-keep__lock label label--sm">' + M.icon('lock', { size: 18 }) + 'NE SE TRANSMET PAS</span>' +
        '<span class="mu-keep__tx"><b>' + h(secs.map(function (id) { return piece(id).name; }).join(', ')) + '</b><span class="label label--sm">SECONDAIRE' + (secs.length > 1 ? 'S' : '') + ' · LIBRE</span></span></div>' : '') +
      '</div>' +
      (secs.length && !(mains.length % 2) ? '<p class="mu-secs label">' + M.icon('lock', { size: 14 }) + '<span>ACCESSOIRES · NE SE TRANSMETTENT PAS : ' + secs.map(function (id) { return h(piece(id).name); }).join(', ') + '</span></p>' : '') +
      '<p class="demo-mark mu-demo">' + h(D.label) + '</p>' +
      '</div>' +
      '<footer class="mu-foot mu-foot--hint"><span class="label">' + M.icon('bolt', { size: 14 }) + ' UN TAP SUR UNE PIÈCE = ELLE EST GARDÉE</span></footer>';
  }

  /* ---------- étape 2 : COMPOSE ---------- */
  function stageHTML() {
    var ids = [st.keep], ghosts = [];
    st.slots.forEach(function (s) {
      if (st.picks[s.key]) ids.push(st.picks[s.key]);
      else if (!s.opt) { var rep = suggestions(s)[0]; if (rep) { ids.push(rep); ghosts.push({ id: rep, slot: s }); } }
    });
    var lay = M.placeOutfit(ids);   // échelle réelle, cases vides comprises : la tenue garde ses proportions quand on les remplit
    var real = lay.filter(function (it) { return !ghosts.some(function (g) { return g.id === it.p; }); });
    var o = { id: 'mu-draft', parent: st.drop ? null : st.parent.id, gen: nextGen(), inherited: st.drop ? null : st.keep, items: real, floor: st.parent && st.parent.floor };
    var html = M.renderOutfit(o, { mode: 'flatlay', full: true, cls: 'mu-fit' });
    var g = ghosts.map(function (gh) {
      var it = lay.filter(function (x) { return x.p === gh.id; })[0];
      var miss = needed(gh.slot);
      var b = M.pieceBox(gh.id);   // la case vide épouse la silhouette réelle de la pièce suggérée (pas son carré d'image)
      var box = 'left:calc(' + it.x + ' + ' + it.w + ' * ' + b.x0 + ');top:calc(' + it.y + ' + ' + it.w + ' * ' + b.y0 + ');width:calc(' + it.w + ' * ' + (b.x1 - b.x0).toFixed(3) + ');height:calc(' + it.w + ' * ' + (b.y1 - b.y0).toFixed(3) + ')';
      return '<button type="button" class="mu-ghost' + (miss ? ' is-miss' : '') + '" data-mu="goto" data-slot="' + gh.slot.key + '" style="' + box + ';--r:' + it.r + 'deg" aria-label="Case vide : ' + h(FAM[gh.slot.fam]) + '">' +
        '<span>' + h(FAM_UP[gh.slot.fam]) + '<br>VIDE</span></button>';
    }).join('');
    var el = M.el(html);
    M.$('.fit__stage', el).insertAdjacentHTML('beforeend', g);
    if (st.drop) { var f = M.$('.pc[data-piece="' + st.keep + '"]', el); if (f) { f.classList.add('is-inh'); f.insertAdjacentHTML('beforeend', '<span class="inh-tag inh-tag--solid"><b aria-hidden="true">!</b>IMPOSÉE</span>'); } }
    var kept = M.$('.pc[data-piece="' + st.keep + '"]', el); if (kept) kept.classList.add('mu-kept');
    return el.outerHTML;
  }

  function ruleBar() {
    var r = rules();
    function it(ok, txt) { return '<li class="' + (ok ? 'is-ok' : '') + '">' + (ok ? M.icon('check', { size: 12, stroke: 2.6 }) : '<i aria-hidden="true"></i>') + '<span>' + txt + '</span></li>'; }
    return '<ul class="mu-rules" aria-label="Règle de mutation">' +
      it(r.cnt, '3 À 6 PIÈCES · ' + r.main) + it(r.top, 'HAUT') + it(r.bas, 'BAS') + it(r.sh, 'CHAUSSURES') +
      '</ul>';
  }

  function slotHTML(s, i) {
    var cur = st.picks[s.key], need = needed(s), sug = suggestions(s);
    if (cur && sug.indexOf(cur) < 0) sug = [cur].concat(sug.slice(0, 2));
    var status = cur ? '<span class="label label--acc">' + M.icon('check', { size: 12, stroke: 2.6 }) + ' POSÉE</span>'
      : need ? '<span class="label label--tx mu-req">REQUIS</span>' : '<span class="label">OPTIONNEL</span>';
    var count = D.pieces.filter(function (p) { return p.family === s.fam; }).length;
    return '<section class="mu-slot' + (need ? ' is-need' : '') + (cur ? ' is-done' : '') + '" id="mu-slot-' + s.key + '" data-slot="' + s.key + '" aria-label="' + h(FAM[s.fam]) + '">' +
      '<div class="mu-slot__hd"><span class="label label--tx">' + String(i + 2).padStart(2, '0') + ' · ' + h(FAM_UP[s.fam]) + (s.opt ? '' : '') + '</span>' + status + '</div>' +
      '<div class="mu-opts" role="radiogroup" aria-label="' + h('Choisir : ' + FAM[s.fam]) + '">' + sug.map(function (id) {
        var p = piece(id), on = cur === id;
        return '<button class="mu-opt' + (on ? ' is-on' : '') + '" type="button" role="radio" aria-checked="' + on + '" data-mu="pick" data-slot="' + s.key + '" data-id="' + h(id) + '">' +
          tileImg(id) + (on ? '<span class="mu-opt__ck" aria-hidden="true">' + M.icon('check', { size: 14, stroke: 2.8 }) + '</span>' : '') +
          '<span class="mu-opt__n">' + h(p.name) + '</span><span class="label label--sm mu-opt__m">' + h(catShort(p)) + ' · ' + M.fmt.price(p.price) + '</span></button>';
      }).join('') + '</div>' +
      '<button class="mu-all" type="button" data-mu="cat" data-slot="' + s.key + '">Voir tout le catalogue · ' + count + ' ' + h(FAM[s.fam].toLowerCase()) + M.icon('arrowR', { size: 16 }) + '</button>' +
      '</section>';
  }

  function step2() {
    var kp = piece(st.keep), x = survival();
    return '<div class="mu-body" data-mu-scroll>' +
      '<div class="mu-board">' +
        '<div class="mu-stage" data-mu-stage>' + stageHTML() + '</div>' +
        '<div class="mu-stage__lab" aria-hidden="true"><span class="mu-stage__g">' + genLabel() + '</span><span class="label label--tx">EN COURS</span></div>' +
      '</div>' +
      '<h1 class="mu-h mu-h--sm">' + (st.drop ? 'Elle est imposée.' : 'Une pièce reste.') + ' <span class="t-acc">Le reste change.</span></h1>' +
      '<div class="mu-lockrow">' +
        '<div class="mu-lock">' + M.icon('lock', { size: 16 }) + '<span><b>' + h(kp.name) + '</b><span class="label">' +
          (st.drop ? 'IMPOSÉE PAR LE DROP' : 'GARDÉE · ' + x + ' GÉNÉRATIONS') + '</span></span></div>' +
        (st.drop ? '' : '<button class="btn btn--secondary mu-change" type="button" data-mu="rekeep">Changer</button>') +
      '</div>' +
      '<div data-mu-rules>' + ruleBar() + '</div>' +
      '<p class="mu-note label">' + (st.drop ? '3 PROPOSITIONS PAR CASE · COMPOSE LE RESTE LIBREMENT' : '3 PROPOSITIONS PAR CASE · LES PIÈCES DU PARENT NE SONT PAS PROPOSÉES') + '</p>' +
      '<div data-mu-slots>' + st.slots.map(slotHTML).join('') + '</div>' +
      '<button class="btn btn--tertiary mu-builder" type="button" data-mu="builder">Composer librement dans le Fit Builder</button>' +
      '</div>' +
      '<footer class="mu-foot" data-mu-foot>' + foot2() + '</footer>';
  }
  function foot2() {
    var r = rules();
    return (st.drop ? '' : '<button class="btn btn--secondary mu-back" type="button" data-mu="rekeep" aria-label="Revenir au choix de la pièce gardée">' + M.icon('arrowL') + '</button>') +
      (r.ok ? '<button class="btn btn--primary btn--lg mu-go" type="button" data-mu="next">Aperçu de la ' + genLabel() + M.icon('arrowR') + '</button>'
        : '<button class="btn btn--lg mu-go mu-go--wait" type="button" data-mu="missing" aria-describedby="mu-miss">Il manque : ' + h(r.miss.join(' + ').toLowerCase()) + '</button>');
  }

  /* ---------- étape 3 : APERÇU + légende ---------- */
  function step3() {
    var o = draft(st.caption), kp = piece(st.keep), r = rules();
    var ids = D.ids(o);
    var rows = ids.map(function (id, i) {
      var p = piece(id), keep = id === st.keep;
      return '<tr class="' + (keep ? 'is-inh' : '') + '"><td>' + (keep ? '①' : String(i + 1).padStart(2, '0')) + '</td><td>' + h(p.name) + '</td><td>' + h(FAM_UP[p.family]) + '</td><td>' +
        (keep ? (st.drop ? 'IMPOSÉE' : 'HÉRITÉE · G' + originGen()) : 'NOUVELLE') + '</td></tr>';
    }).join('');
    var sugg = [CAPTIONS.keep(kp)].concat(CAPTIONS.alt);
    return '<div class="mu-body" data-mu-scroll>' +
      '<div class="mu-prev">' + M.renderOutfit(o, { mode: 'card', cls: 'mu-prev__fit' }) +
        '<div class="mu-prev__lab"><span class="mu-prev__g">' + genLabel() + '</span><span class="label label--tx">SPÉCIMEN ' + h(code()) + (st.drop ? '' : '·G' + nextGen()) + '</span>' +
        (st.drop ? '<span class="label">DAILY DROP · ' + h(D.drop.title.toUpperCase()) + '</span>' : '<span class="label">PARENT @' + h(handleOf(st.parent.author)) + ' · G' + st.parent.gen + '</span>') + '</div>' +
      '</div>' +
      '<p class="mu-check label label--box label--acc">' + M.icon('check', { size: 12, stroke: 2.6 }) + h(kp.name.toUpperCase()) + (st.drop ? ' IMPOSÉE' : ' GARDÉE') + ' · ' + r.news + ' PIÈCE' + (r.news > 1 ? 'S' : '') + ' NEUVE' + (r.news > 1 ? 'S' : '') + ' · TOUT EST BON</p>' +
      '<label class="mu-cap"><span class="label">LÉGENDE · FACULTATIVE</span>' +
        '<textarea data-mu-cap maxlength="120" rows="2" placeholder="Une ligne. Ou rien.">' + h(st.caption) + '</textarea>' +
        '<span class="label label--sm mu-cap__n" data-mu-capn>' + st.caption.length + ' / 120</span></label>' +
      '<div class="chips mu-capsug" role="group" aria-label="Suggestions de légende">' + sugg.map(function (c) { return '<button class="chip" type="button" data-mu="cap" data-v="' + h(c) + '">' + h(c) + '</button>'; }).join('') + '</div>' +
      '<table class="nomen mu-nomen"><thead><tr><th>N°</th><th>PIÈCE</th><th>CATÉG.</th><th>ORIGINE</th></tr></thead><tbody>' + rows + '</tbody></table>' +
      '<p class="demo-mark mu-demo">' + h(D.label) + ' · publication locale au prototype</p>' +
      '</div>' +
      '<footer class="mu-foot"><button class="btn btn--secondary mu-back" type="button" data-mu="edit" aria-label="Modifier la composition">' + M.icon('arrowL') + '</button>' +
      '<button class="btn btn--primary btn--lg mu-go" type="button" data-mu="publish">' + M.icon('mutate') + 'Publier la ' + genLabel() + '</button></footer>';
  }

  /* ---------- étape 4 : NAISSANCE ---------- */
  function step4() {
    var o = st.born, kp = piece(st.keep), x = survival();
    var newLay = M.placeOutfit(D.ids(o));   // échelle réelle ; la pièce gardée glisse de sa place chez le parent à sa place chez l'enfant
    var parLay = st.parent ? (typeof st.parent.items[0] === 'object' ? st.parent.items : M.placeOutfit(D.ids(st.parent))) : [];
    var html = M.renderOutfit({ id: o.id, parent: o.parent, gen: o.gen, inherited: st.drop ? null : st.keep, items: newLay, floor: o.floor }, { mode: 'flatlay', full: true, cls: 'mu-bfit' });
    var el = M.el(html), stage = M.$('.fit__stage', el);
    M.$$('.pc', el).forEach(function (f, i) {
      var id = f.getAttribute('data-piece');
      if (id === st.keep) {
        f.classList.add('mu-bkeep');
        var from = parLay.filter(function (it) { return it.p === id; })[0];
        var to = newLay.filter(function (it) { return it.p === id; })[0];
        if (from && to) { f.setAttribute('data-to', JSON.stringify(to)); f.style.left = M.posVal(from.x); f.style.top = M.posVal(from.y); f.style.width = M.posVal(from.w); f.style.setProperty('--r', (from.r || 0) + 'deg'); }
        if (st.drop) { f.classList.add('is-inh'); f.insertAdjacentHTML('beforeend', '<span class="inh-tag inh-tag--solid"><b aria-hidden="true">!</b>IMPOSÉE</span>'); }
      } else { f.classList.add('mu-bnew'); f.style.setProperty('--i', i); }
    });
    // anciennes pièces du parent : deux moitiés qui se découpent
    parLay.forEach(function (it, i) {
      if (it.p === st.keep) return;
      var pos = 'left:' + M.posVal(it.x) + ';top:' + M.posVal(it.y) + ';width:' + M.posVal(it.w) + ';--r:' + (it.r || 0) + 'deg;--z:' + (it.z || 1) + ';--i:' + i;
      stage.insertAdjacentHTML('beforeend',
        '<figure class="pc mu-bold mu-bold--a" style="' + pos + '">' + M.pieceFigure(it.p, { decorative: true, eager: true }) + '</figure>' +
        '<figure class="pc mu-bold mu-bold--b" style="' + pos + '">' + M.pieceFigure(it.p, { decorative: true, eager: true }) + '<i class="mu-cut" aria-hidden="true"></i></figure>');
    });
    var g0 = st.drop ? null : st.parent.gen;
    var trace = st.drop ? '' :
      '<svg class="mu-trace" viewBox="0 0 220 64" aria-hidden="true">' +
        '<path class="mu-trace__p" d="M14 52 V30 H110 V12 H206" style="--len:240"/>' +
        '<rect x="8" y="46" width="12" height="12" class="mu-trace__n"/>' +
        '<rect x="198" y="4" width="16" height="16" class="mu-trace__n is-new"/>' +
      '</svg>' +
      '<div class="mu-trace__lb"><span class="label">G' + g0 + ' · @' + h(handleOf(st.parent.author)) + '</span><span class="label label--acc">G' + o.gen + ' · @' + h(meHandle()) + '</span></div>';
    return '<div class="mu-birth" data-phase="0" role="dialog" aria-modal="false" aria-labelledby="mu-btitle">' +
      '<div class="mu-bstage">' + el.outerHTML + '<div class="mu-scan" aria-hidden="true"></div></div>' +
      '<div class="mu-bhead">' +
        '<p class="label label--acc mu-bcode">NAISSANCE · ' + h(o.code) + (st.drop ? '' : '·G' + o.gen) + '</p>' +
        '<h1 class="mu-bg" id="mu-btitle" tabindex="-1"><span>' + (st.drop ? 'DROP' : 'G' + o.gen) + '</span></h1>' +
        '<p class="mu-bed">' + h(kp.name) + (st.drop ? ' imposée. Le reste est à toi.' : ' traverse. Tout le reste est neuf.') + '</p>' +
      '</div>' +
      '<div class="mu-bfoot">' +
        '<div class="mu-btrace">' + trace + '</div>' +
        '<p class="label label--tx mu-bstat">' + h(kp.name.toUpperCase()) + (st.drop ? ' · ' + M.fmt.int(D.drop.participants + 1) + ' PARTICIPATIONS' : ' · ' + x + ' GÉNÉRATIONS') + ' · <span class="t-acc">+' + (st.drop ? 30 : 40) + ' XP</span></p>' +
        '<div class="mu-bcta">' +
          '<button class="btn btn--primary btn--lg mu-bshare" type="button" data-mu="share">' + M.icon('share') + 'Partager ma ' + (st.drop ? 'tenue' : 'G' + o.gen) + '</button>' +
          '<button class="btn btn--secondary btn--lg" type="button" data-mu="tree">' + M.icon('tree') + 'Voir l\u2019arbre</button>' +
        '</div>' +
        '<div class="mu-bend"><button class="btn btn--tertiary" type="button" data-mu="feed">Retour au fil</button><p class="demo-mark">' + h(D.label) + '</p></div>' +
      '</div>' +
      '</div>';
  }

  /* ---------- déjà muté (1 mutation par parent, D-002) ---------- */
  function doneHTML(mm) {
    return '<div class="mu-body" data-mu-scroll>' +
      '<p class="label label--acc">' + (st.drop ? 'DAILY DROP · DÉJÀ JOUÉ' : 'DÉJÀ MUTÉ · 1 MUTATION PAR TENUE') + '</p>' +
      '<h1 class="mu-h">Ta ' + (st.drop ? 'tenue' : 'G' + mm.gen) + '<br>est en ligne.</h1>' +
      '<div class="mu-donefit">' + M.renderOutfit(mm, { mode: 'card' }) + '</div>' +
      '<p class="mu-ed">' + (st.drop ? 'Un seul passage par Drop. Le prochain ouvre demain.' : 'Une seule mutation par tenue. Tu peux la supprimer et la refaire.') + '</p>' +
      '</div>' +
      '<footer class="mu-foot">' +
        '<button class="btn btn--secondary" type="button" data-mu="redo">' + M.icon('undo') + 'Supprimer et refaire</button>' +
        '<button class="btn btn--primary" style="flex:1" type="button" data-go="lineage" data-params="' + P({ id: mm.id }) + '">' + M.icon('tree') + 'Voir</button>' +
      '</footer>';
  }

  function screenHTML() {
    if (st.step < 4) {
      var mm = st.drop ? myDrop() : myMutationOf(st.parent.id);
      if (mm) return '<div class="mu" data-step="done">' + head() + doneHTML(mm) + '</div>';
    }
    var body = st.step === 1 ? step1() : st.step === 2 ? step2() : st.step === 3 ? step3() : step4();
    return '<div class="mu" data-step="' + st.step + '">' + (st.step < 4 ? head() : '') + body + '</div>';
  }

  /* ------------------------------------------------------------------ rendu / navigation interne */
  function draw(focusSel) {
    if (!ctx) return;
    ctx.el.innerHTML = screenHTML();
    var b = M.$('[data-mu-scroll]', ctx.el); if (b) b.scrollTop = 0;
    // un scrollIntoView (focus, puce de légende à moitié hors champ) peut décaler les conteneurs overflow:hidden : on les recale
    for (var n = ctx.el; n && n !== document.body; n = n.parentElement) if (n.scrollTop && n !== b) n.scrollTop = 0;
    if (st.step === 4) runBirth();
    var f = focusSel && M.$(focusSel, ctx.el);
    if (f) f.focus({ preventScroll: true });
  }
  /** Mise à jour partielle de l'étape 2 (sans perdre le défilement). */
  function patch2() {
    var s = M.$('[data-mu-stage]', ctx.el), r = M.$('[data-mu-rules]', ctx.el), sl = M.$('[data-mu-slots]', ctx.el), ft = M.$('[data-mu-foot]', ctx.el);
    if (s) s.innerHTML = stageHTML();
    if (r) r.innerHTML = ruleBar();
    if (sl) sl.innerHTML = st.slots.map(slotHTML).join('');
    if (ft) ft.innerHTML = foot2();
  }

  function later(fn, ms) { var t = setTimeout(fn, ms); ctx.timers.push(t); return t; }

  function pick(slotKey, id) {
    if (blocked(id, slotKey)) return;
    if (st.picks[slotKey] === id) delete st.picks[slotKey]; else st.picks[slotKey] = id;
    M.haptic(8);
    var before = rules().ok;
    patch2();
    var k = M.$('.mu-stage .pc[data-piece="' + id + '"]', ctx.el);
    if (k && st.picks[slotKey] === id && !M.reducedMotion()) k.classList.add('mu-drop-in');
    if (!before && rules().ok) { var g = M.$('.mu-go', ctx.el); if (g) g.classList.add('is-ready'); M.haptic(16); }
  }

  function openCatalog(slotKey) {
    var s = st.slots.filter(function (x) { return x.key === slotKey; })[0]; if (!s) return;
    var cats = D.categories.filter(function (c) { return c.family === s.fam; });
    var filter = null;
    function list() {
      var ps = D.pieces.filter(function (p) { return p.family === s.fam && (!filter || p.cat === filter); })
        .sort(function (a, b) { return (blocked(a.id, slotKey) ? 1 : 0) - (blocked(b.id, slotKey) ? 1 : 0) || b.popularity - a.popularity; });
      return ps.map(function (p) {
        var bl = blocked(p.id, slotKey), on = st.picks[slotKey] === p.id;
        var why = bl === 'PARENT' ? 'Déjà dans le parent : une seule pièce survit.' : bl === 'GARDÉE' ? 'C\u2019est ta pièce gardée.' : bl === 'POSÉE' ? 'Déjà posée dans une autre case.' : '';
        return '<li><button class="mu-cat' + (bl ? ' is-off' : '') + (on ? ' is-on' : '') + '" type="button" data-mu-cpick="' + h(p.id) + '"' + (bl ? ' aria-disabled="true"' : '') + ' aria-label="' + h(p.name + (why ? ' — ' + why : '')) + '">' +
          tileImg(p.id) +
          '<span class="mu-cat__tx"><b>' + h(p.name) + '</b><span class="label label--sm">' + h((D.category(p.cat) || {}).label || '') + ' · ' + M.fmt.price(p.price) + (p.isNew ? ' · NEW' : '') + '</span>' +
          (why ? '<span class="mu-cat__why">' + M.icon('lock', { size: 12 }) + h(why) + '</span>' : '') + '</span>' +
          (on ? '<span class="mu-cat__ck">' + M.icon('check', { size: 16, stroke: 2.6 }) + '</span>' : '') +
          '</button></li>';
      }).join('');
    }
    var body = '<div class="chips mu-cat__chips" role="group" aria-label="Catégories"><button class="chip" type="button" data-mu-cf="" aria-pressed="true">Tout</button>' +
      cats.map(function (c) { return '<button class="chip" type="button" data-mu-cf="' + c.id + '" aria-pressed="false">' + h(c.label) + '</button>'; }).join('') + '</div>' +
      '<ul class="mu-cats" data-mu-clist>' + list() + '</ul>' +
      '<p class="demo-mark">' + h(D.label) + '</p>';
    var sh = M.sheet({
      title: FAM[s.fam], label: 'Catalogue : ' + FAM[s.fam], body: body,
      onOpen: function (el) {
        el.addEventListener('click', function (e) {
          var cf = e.target.closest('[data-mu-cf]');
          if (cf) {
            filter = cf.getAttribute('data-mu-cf') || null;
            M.$$('[data-mu-cf]', el).forEach(function (b) { b.setAttribute('aria-pressed', b === cf); });
            M.$('[data-mu-clist]', el).innerHTML = list(); return;
          }
          var cp = e.target.closest('[data-mu-cpick]');
          if (cp) {
            var id = cp.getAttribute('data-mu-cpick');
            if (blocked(id, slotKey)) { M.haptic(30); M.toast(blocked(id, slotKey) === 'PARENT' ? 'Déjà dans le parent : une seule pièce survit.' : 'Pièce indisponible ici.', { tone: 'err' }); return; }
            // la pièce choisie rejoint les propositions visibles de la case
            var sg = suggestions(s); if (sg.indexOf(id) < 0) st.sugg[s.key] = [id].concat(sg.slice(0, 2));
            sh.close();
            if (st.picks[slotKey] !== id) pick(slotKey, id);
          }
        });
      }
    });
  }

  function publish() {
    var ta = M.$('[data-mu-cap]', ctx.el); if (ta) st.caption = ta.value.trim();
    var o = draft(st.caption);
    var v = D.validate(o);
    if (!v.ok) { M.toast('Règle non respectée : ' + v.errors[0], { tone: 'err' }); return; }
    M.set('published', (M.state.published || []).concat([o]));
    st.born = o; st.step = 4;
    M.addXp(st.drop ? 30 : 40);
    draw('#mu-btitle');
  }

  function runBirth() {
    var root = M.$('.mu-birth', ctx.el); if (!root) return;
    var keep = M.$('.mu-bkeep', root);
    function moveKeep() {
      if (!keep || !keep.getAttribute('data-to')) return;
      var to = JSON.parse(keep.getAttribute('data-to'));
      keep.style.left = M.posVal(to.x); keep.style.top = M.posVal(to.y); keep.style.width = M.posVal(to.w); keep.style.setProperty('--r', (to.r || 0) + 'deg');
    }
    if (M.reducedMotion()) { moveKeep(); root.setAttribute('data-phase', '4'); M.haptic([12, 60, 24]); return; }
    later(function () { root.setAttribute('data-phase', '1'); M.haptic(8); }, 260);              // découpe
    later(function () { root.setAttribute('data-phase', '2'); moveKeep(); }, 760);                // la pièce gardée se replace
    later(function () { root.setAttribute('data-phase', '3'); M.flash(); M.haptic([12, 60, 24]); }, 1120);   // naissance
    later(function () { root.setAttribute('data-phase', '4'); }, 1600);                           // CTA visibles à 1,6 s
  }

  function onClick(e) {
    var t = e.target.closest('[data-mu]'); if (!t || !ctx.el.contains(t)) return;
    var a = t.getAttribute('data-mu');
    switch (a) {
      case 'close': M.haptic(8); M.back(); break;
      case 'keep':
        st.keep = t.getAttribute('data-id');
        M.$$('.mu-keep', ctx.el).forEach(function (b) { var on = b === t; b.classList.toggle('is-on', on); b.setAttribute('aria-checked', on); });
        M.haptic(14);
        buildSlots(); st.step = 2;
        later(function () { draw('.mu-h'); }, M.reducedMotion() ? 0 : 260);
        break;
      case 'rekeep': if (st.drop) break; st.step = 1; draw('.mu-keep.is-on'); break;
      case 'pick': pick(t.getAttribute('data-slot'), t.getAttribute('data-id')); break;
      case 'cat': openCatalog(t.getAttribute('data-slot')); break;
      case 'goto':
        var sl = M.$('#mu-slot-' + t.getAttribute('data-slot'), ctx.el);
        if (sl) { scrollToEl(sl); flashSlot(sl); }
        break;
      case 'missing':
        var ms = firstMissingSlot();
        M.haptic(30);
        if (ms) { var el = M.$('#mu-slot-' + ms.key, ctx.el); if (el) { scrollToEl(el); flashSlot(el); } }
        break;
      case 'next': if (rules().ok) { M.haptic(10); st.step = 3; draw('.mu-go'); } break;
      case 'edit': var ta = M.$('[data-mu-cap]', ctx.el); if (ta) st.caption = ta.value; st.step = 2; draw('.mu-go'); break;
      case 'cap':
        var c = M.$('[data-mu-cap]', ctx.el); c.value = t.getAttribute('data-v'); st.caption = c.value;
        M.$('[data-mu-capn]', ctx.el).textContent = c.value.length + ' / 120'; M.haptic(6); break;
      case 'publish': M.haptic(14); publish(); break;
      case 'builder': M.go('create', st.drop ? { draft: { items: chosenIds() } } : { parent: st.parent.id, keep: st.keep }); break;
      case 'tree': M.go('lineage', { id: st.born.id }, { replace: true }); break;
      case 'share': M.haptic(10); if (M.sharePoster) M.sharePoster(D.outfit(st.born.id) || st.born); break;
      case 'feed': M.go('feed', { fresh: st.born.id }, { dir: 'tab' }); break;
      case 'redo':
        var mm = st.drop ? myDrop() : myMutationOf(st.parent.id);
        if (mm) {
          M.set('published', (M.state.published || []).filter(function (o) { return o.id !== mm.id; }));
          M.toast('Mutation supprimée. À toi de refaire.', { icon: '✓' });
        }
        draw('.mu-h');
        break;
    }
  }
  function scrollToEl(el) {
    var body = M.$('[data-mu-scroll]', ctx.el); if (!body || !el) return;
    var top = el.getBoundingClientRect().top - body.getBoundingClientRect().top;
    body.scrollTo({ top: body.scrollTop + top / (M.scale || 1) - 90, behavior: M.reducedMotion() ? 'auto' : 'smooth' });
  }
  function flashSlot(el) { el.classList.remove('is-ping'); void el.offsetWidth; el.classList.add('is-ping'); }
  function onInput(e) {
    if (e.target.matches('[data-mu-cap]')) { st.caption = e.target.value; var n = M.$('[data-mu-capn]', ctx.el); if (n) n.textContent = e.target.value.length + ' / 120'; }
  }
  function onKey(e) {
    if (!ctx || M.sheet.isOpen()) return;
    if (e.key === 'Escape' && st.step < 4) { e.preventDefault(); M.back(); }
  }

  M.screen('mutate', {
    title: 'Mutation', nav: 'create', tabbar: false, scroll: false,
    render: function (params) {
      init(params);
      return '';
    },
    mount: function (el) {
      ctx = { el: el, timers: [] };
      draw();
      el.addEventListener('click', onClick);
      el.addEventListener('input', onInput);
      document.addEventListener('keydown', onKey);
    },
    unmount: function () {
      if (!ctx) return;
      ctx.timers.forEach(clearTimeout);
      document.removeEventListener('keydown', onKey);
      ctx = null;
    }
  });
})();
