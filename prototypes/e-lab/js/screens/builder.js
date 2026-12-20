/* ==========================================================================
   js/screens/builder.js — FIT BUILDER (#create)  · propriétaire : agent ÉCRANS (builder/explore/piece)
   Canvas flat lay au flash, pièces manipulables (glisser, pincer, pivoter, poignées + boutons),
   calques, verrou, annuler/rétablir (50 pas), ranger, tirage cohérent, catalogue (18 catégories),
   brouillons (M.state.drafts), comparaison A/B, publication G0 (ou Gn en mode mutation).
   Params : {parent, keep} mode mutation · {draft} ouvrir un brouillon · {add} ajouter une pièce.
   Mode focus : pas de tabbar, bouton Quitter en haut à gauche. Deux barres : une barre principale (Ajouter, Ranger,
   Tirage, Comparer, Sol + Publier) et un panneau contextuel pour la pièce sélectionnée (au-dessus de la planche).
   ========================================================================== */
(function () {
  'use strict';
  var D = M.data;
  var MAX_HIST = 50;
  /* largeur par défaut de chaque famille (en % de la scène) : bornes 50 %–200 % (UX §5.3) */
  var FAMLBL = { haut: 'Haut', couche: 'Couche', bas: 'Bas', chaussures: 'Chaussures', secondaire: 'Accessoire' };
  var FLOORS = [['asphalt', 'Asphalte'], ['concrete', 'Béton'], ['paper', 'Papier']];
  var SNAP_R = [0, 15, -15, 90, -90, 180, -180];

  /* icônes locales (même trait que M.icon) */
  var IC = {
    rotL: '<path d="M4.5 4.5v4.75h4.75"/><path d="M5.6 14.5a7 7 0 1 0 1.6-7.1L4.5 9.25"/>',
    rotR: '<path d="M19.5 4.5v4.75h-4.75"/><path d="M18.4 14.5a7 7 0 1 1-1.6-7.1l2.7 1.85"/>',
    sizeDn: '<rect x="4" y="4" width="16" height="16" rx="2.5"/><path d="M8.5 12h7"/>',
    sizeUp: '<rect x="4" y="4" width="16" height="16" rx="2.5"/><path d="M8.5 12h7M12 8.5v7"/>',
    front: '<path d="M4 14.5V6a2 2 0 0 1 2-2h8.5"/><rect x="9" y="9" width="11" height="11" rx="2" fill="currentColor"/>',
    back: '<rect x="4" y="4" width="11" height="11" rx="2" fill="currentColor"/><path d="M15 9h3a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2h-7a2 2 0 0 1-2-2v-3"/>',
    unlock: '<rect x="5" y="10.5" width="14" height="10" rx="2"/><path d="M8.5 10.5V7.5a3.5 3.5 0 0 1 6.75-1.3"/>',
    grid: '<rect x="4" y="4" width="6.5" height="6.5" rx="1.25"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="1.25"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="1.25"/><rect x="13.5" y="13.5" width="6.5" height="6.5" rx="1.25"/>',
    compare: '<rect x="3.5" y="5" width="7" height="14" rx="1.5"/><rect x="13.5" y="5" width="7" height="14" rx="1.5"/><path d="M12 2.5v19" stroke-dasharray="2 2.5"/>',
    floor: '<path d="M2.5 15.5l9.5-5 9.5 5-9.5 5z"/><path d="M2.5 11L12 6l9.5 5" opacity=".55"/>',
    silhouette: '<circle cx="12" cy="5.5" r="2.5"/><path d="M6.5 21v-8.5a2 2 0 0 1 2-2h7a2 2 0 0 1 2 2V21M10 15v6M14 15v6"/>',
    drafts: '<path d="M6.5 3.5h8l4 4v11.5a1.5 1.5 0 0 1-1.5 1.5H6.5A1.5 1.5 0 0 1 5 19V5a1.5 1.5 0 0 1 1.5-1.5z"/><path d="M14.5 3.5v4h4M8.5 12h7M8.5 16h5"/>'
  };

  function ic(n, s) {
    if (!IC[n]) return M.icon(n, { size: s || 20 });
    var z = s || 20;
    return '<svg viewBox="0 0 24 24" width="' + z + '" height="' + z + '" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" focusable="false">' + IC[n] + '</svg>';
  }

  /* ------------------------------------------------------------------ état de travail (module : survit aux changements d'onglet) */
  var S = null, uidN = 0;
  function uid() { return 'i' + (++uidN); }
  function mk(l, extra) {
    var it = { uid: uid(), p: l.p, x: +l.x || 0, y: +l.y || 0, w: +l.w || 40, r: +l.r || 0, z: +l.z || 1, locked: !!l.locked, inh: !!l.inh };
    if (extra) for (var k in extra) it[k] = extra[k];
    return it;
  }
  function fresh(parentId, keep) {
    var s = { items: [], parent: null, keep: null, draftId: null, floor: 'asphalt', past: [], future: [], sel: null, ghost: false, msg: '' };
    var par = parentId && D.outfit(parentId);
    if (par) {
      s.parent = par.id;
      s.floor = par.floor || 'asphalt';
      var k = keep && D.ids(par).indexOf(keep) >= 0 && D.isMain(keep) ? keep : (par.inherited || D.ids(par).filter(D.isMain)[0]);
      s.keep = k;
      s.items.push(mk(refLayout([k]).items[0], { inh: true, z: 1 }));
      s.sel = null;
    }
    return s;
  }
  function byUid(u) { for (var i = 0; i < S.items.length; i++) if (S.items[i].uid === u) return S.items[i]; return null; }
  function ids() { return S.items.map(function (it) { return it.p; }); }
  function parentOutfit() { return S.parent ? D.outfit(S.parent) : null; }
  function excluded() {   /* mutation : les autres pièces principales du parent sont interdites (D-002) */
    var par = parentOutfit(); if (!par) return [];
    return D.ids(par).filter(function (id) { return D.isMain(id) && id !== S.keep; });
  }
  function r1(v) { return Math.round(v * 10) / 10; }
  function asOutfit(items) {
    var par = parentOutfit();
    var list = (items || S.items).slice().sort(function (a, b) { return a.z - b.z; });
    var o = { id: 'wip', parent: par ? par.id : null, code: par ? par.code : null, gen: par ? par.gen + 1 : 0, floor: S.floor,
      items: list.map(function (it) { return { p: it.p, x: r1(it.x), y: r1(it.y), w: r1(it.w), r: Math.round(it.r), z: it.z }; }), demo: true };
    o.inherited = par ? D.computeInherited(o) : null;
    return o;
  }
  function counts(items) {
    var c = { main: 0, sec: 0, haut: 0, couche: 0, bas: 0, chaussures: 0, secondaire: 0 };
    (items || S.items).forEach(function (it) { var p = D.piece(it.p); if (!p) return; c[p.family]++; if (p.family === 'secondaire') c.sec++; else c.main++; });
    return c;
  }
  /** Premier manque, par ordre de priorité (UX §5.5) → {label, fam} ou null si valide. */
  function firstMissing(items) {
    var c = counts(items);
    if (c.haut + c.couche < 1) return { label: 'Il manque un haut', short: 'Un haut', fam: 'haut' };
    if (c.bas < 1) return { label: 'Il manque un bas', short: 'Un bas', fam: 'bas' };
    if (c.chaussures < 1) return { label: 'Il manque des chaussures', short: 'Chaussures', fam: 'chaussures' };
    if (c.main < 3) return { label: 'Encore ' + (3 - c.main) + ' pièce', short: (3 - c.main) + ' pièce' + (3 - c.main > 1 ? 's' : ''), fam: null };
    if (c.main > 6) return { label: '6 principales max', short: '6 max', fam: null, err: true };
    if (c.sec > 4) return { label: '4 accessoires max', short: '4 acc. max', fam: null, err: true };
    var v = D.validate(asOutfit(items));
    if (!v.ok) return { label: v.errors[0], short: 'À corriger', fam: null, err: true };
    return null;
  }
  function dominantUniverse(items) {
    var sc = {};
    (items || S.items).forEach(function (it) { var p = D.piece(it.p); if (p) p.universes.forEach(function (u, i) { sc[u] = (sc[u] || 0) + (3 - Math.min(i, 2)); }); });
    var best = null; Object.keys(sc).forEach(function (u) { if (!best || sc[u] > sc[best]) best = u; });
    return best;
  }
  /* taille de référence d'une pièce sur la planche = sa taille réelle dans une tenue type (≈ 170 cm de haut) */
  function famDefault(id) { return M.pieceCm(id) * 94 / (170 * stageRatio()); }
  /** Rapport entre l'échelle en cours sur la planche et celle de la composition calculée (médiane des pièces présentes). */
  function boardScale(lay) {
    var r = S.items.map(function (it, i) { return lay[i] && lay[i].w ? it.w / lay[i].w : 0; }).filter(Boolean).sort(function (a, b) { return a - b; });
    return r.length ? M.clamp(r[Math.floor(r.length / 2)], .5, 2) : 0;
  }
  function clampW(it, w) { var d = famDefault(it.p); return M.clamp(w, d * 0.5, d * 2); }
  /* Planche incomplète : on compose avec des pièces de référence invisibles pour les familles manquantes,
     afin que chaque pièce garde sa taille réelle dans une tenue complète (un cargo seul ne remplit pas la planche). */
  var REF = { haut: ['tee_white_heavy', 'hoodie_grey'], bas: ['cargo_beige', 'jeans_straight_black'], chaussures: ['lowtop_white', 'runner_silver'] };
  function refLayout(list) {
    var fam = {}; list.forEach(function (id) { var p = D.piece(id); if (p) fam[p.family === 'couche' ? 'haut' : p.family] = 1; });
    var extra = [], efam = [];
    ['haut', 'bas', 'chaussures'].forEach(function (f) {
      if (fam[f]) return;
      var r = REF[f].filter(function (id) { return list.indexOf(id) < 0 && D.piece(id); })[0];
      if (r) { extra.push(r); efam.push(f); }
    });
    var lay = M.layoutOutfit(list.concat(extra), { aspect: stageRatio() });
    return { items: lay.slice(0, list.length), ghosts: lay.slice(list.length).map(function (l, i) { l.fam = efam[i]; return l; }) };
  }
  function snapR(r) {
    r = ((r + 180) % 360 + 360) % 360 - 180;
    for (var i = 0; i < SNAP_R.length; i++) if (Math.abs(r - SNAP_R[i]) < 3) return { r: SNAP_R[i], snapped: true };
    return { r: r, snapped: false };
  }
  function normZ() { S.items.slice().sort(function (a, b) { return a.z - b.z; }).forEach(function (it, i) { it.z = i + 1; }); }
  function plane(it) { return it.z + '/' + S.items.length; }

  /* ------------------------------------------------------------------ historique : pile de commandes {label, before, after} */
  function snap() { return JSON.stringify(S.items); }
  function commit(label, before) {
    var after = snap(); if (after === before) return false;
    S.past.push({ label: label, before: before, after: after });
    if (S.past.length > MAX_HIST) S.past.shift();
    S.future = []; S.msg = label;
    return true;
  }
  function act(label, fn, opt) {
    var b = snap(); fn();
    if (commit(label, b)) { if (opt && opt.anim) animNext = true; draw(); }
    else drawChrome();
  }
  function undo() {
    var c = S.past.pop(); if (!c) { M.haptic(4); return; }
    S.items = JSON.parse(c.before); S.future.push(c); S.msg = 'Annulé · ' + c.label;
    if (S.sel && !byUid(S.sel)) S.sel = null;
    animNext = true; M.haptic(8); draw();
  }
  function redo() {
    var c = S.future.pop(); if (!c) { M.haptic(4); return; }
    S.items = JSON.parse(c.after); S.past.push(c); S.msg = 'Rétabli · ' + c.label;
    if (S.sel && !byUid(S.sel)) S.sel = null;
    animNext = true; M.haptic(8); draw();
  }

  /* ------------------------------------------------------------------ opérations */
  function canAdd(pid) {
    var p = D.piece(pid); if (!p) return { ok: false, why: 'Pièce inconnue' };
    if (ids().indexOf(pid) >= 0) return { ok: false, why: 'Déjà dans la tenue', inFit: true };
    if (excluded().indexOf(pid) >= 0) return { ok: false, why: 'Pièce du parent : une mutation n’en garde qu’une', parent: true };
    var c = counts();
    if (p.family !== 'secondaire' && c.main >= 6) return { ok: false, why: '6 pièces principales maximum' };
    if (p.family === 'secondaire' && c.sec >= 4) return { ok: false, why: '4 accessoires maximum' };
    return { ok: true };
  }
  function maxZ() { return S.items.reduce(function (m, it) { return Math.max(m, it.z); }, 0); }
  function addPiece(pid, quiet) {
    var ok = canAdd(pid);
    if (!ok.ok) {
      if (ok.inFit) { var ex = S.items.filter(function (it) { return it.p === pid; })[0]; if (ex) { S.sel = ex.uid; drawChrome(); } }
      if (!quiet) M.toast(ok.why, { tone: ok.inFit ? null : 'err' });
      return false;
    }
    // place et échelle réelle de la pièce dans la composition complète, ramenées à l'échelle déjà en cours sur la planche
    var lay = refLayout(ids().concat([pid])).items;
    var l = lay[lay.length - 1];
    var it = mk(l, { z: maxZ() + 1 });
    var rho = boardScale(lay);
    if (rho) { var R0 = stageRatio(), cx = l.x + l.w / 2, cy = l.y + l.w / 2 * R0; it.w = l.w * rho; it.x = cx - it.w / 2; it.y = cy - it.w / 2 * R0; }
    act('Ajout · ' + D.piece(pid).name, function () { S.items.push(it); S.sel = it.uid; normZ(); }, { anim: true });
    M.haptic(10);
    return true;
  }
  function replacePiece(u, pid) {
    var it = byUid(u); if (!it) return;
    var p = D.piece(pid), old = D.piece(it.p);
    if (ids().indexOf(pid) >= 0) { M.toast('Déjà dans la tenue'); return; }
    if (excluded().indexOf(pid) >= 0) { M.toast('Pièce du parent : une mutation n’en garde qu’une', { tone: 'err' }); return; }
    var c = counts();
    if (old.family === 'secondaire' && p.family !== 'secondaire' && c.main >= 6) { M.toast('6 pièces principales maximum', { tone: 'err' }); return; }
    if (old.family !== 'secondaire' && p.family === 'secondaire' && c.sec >= 4) { M.toast('4 accessoires maximum', { tone: 'err' }); return; }
    act('Remplacement · ' + p.name, function () {
      // position, rotation et plan conservés ; échelle réelle conservée (une sneaker ne dépasse jamais un hoodie)
      var cx = it.x + it.w / 2, cyW = it.y + it.w / 2 * stageRatio();
      it.w = it.w * M.pieceCm(pid) / M.pieceCm(old.id);
      it.x = cx - it.w / 2; it.y = cyW - it.w / 2 * stageRatio();
      it.p = pid; it.locked = false;
    });
  }
  function removeItem(u) {
    var it = byUid(u); if (!it) return;
    if (it.inh) { M.toast('La pièce héritée ne se retire pas : change de pièce gardée.', { tone: 'err' }); return; }
    var name = D.piece(it.p).name;
    act('Retrait · ' + name, function () { S.items = S.items.filter(function (x) { return x.uid !== u; }); S.sel = null; normZ(); });
    M.toast(name + ' retiré', { action: { label: 'Annuler', run: undo }, ms: 3000 });
  }
  function layer(u, dir) {
    var it = byUid(u); if (!it) return;
    act(dir > 0 ? 'Plan avant' : 'Plan arrière', function () {
      normZ();
      var sorted = S.items.slice().sort(function (a, b) { return a.z - b.z; });
      var i = sorted.indexOf(it), j = M.clamp(i + dir, 0, sorted.length - 1);
      if (i === j) return;
      var other = sorted[j]; var t = other.z; other.z = it.z; it.z = t;
    });
  }
  function toggleLock(u) {
    var it = byUid(u); if (!it) return;
    act(it.locked ? 'Déverrouillage' : 'Verrouillage', function () { it.locked = !it.locked; });
    M.haptic(12);
  }
  function nudge(u, k, v) {
    var it = byUid(u); if (!it || it.locked) { if (it && it.locked) lockedHint(); return; }
    var labels = { r: 'Rotation', w: 'Échelle', x: 'Déplacement', y: 'Déplacement' };
    act(labels[k], function () {
      if (k === 'r') it.r = snapR(it.r + v).r;
      else if (k === 'w') { var nw = clampW(it, it.w * (1 + v)); var cy = it.y + it.w / 2 * stageRatio(); it.x += (it.w - nw) / 2; it.w = nw; it.y = cy - nw / 2 * stageRatio(); }
      else if (k === 'x') it.x = M.clamp(it.x + v, -it.w / 2, 100 - it.w / 2);
      else if (k === 'y') it.y = M.clamp(it.y + v, -10, 95);
    });
  }
  var hintAt = 0;
  function lockedHint() { if (Date.now() - hintAt > 1500) { hintAt = Date.now(); M.toast('Pièce verrouillée · déverrouille-la pour la déplacer'); } }

  /** Ranger : grille flat lay propre (gabarit par famille), pièces verrouillées laissées en place. */
  function tidy() {
    if (!S.items.length) return;
    var lay = refLayout(ids()).items;   // échelle réelle par catégorie, composition flat lay (cases manquantes réservées)
    act('Rangement', function () {
      S.items.forEach(function (it, i) { if (it.locked) return; var l = lay[i]; it.x = l.x; it.y = l.y; it.w = l.w; it.r = l.r; it.z = l.z; });
      normZ();
    }, { anim: true });
    M.haptic(10);
  }

  /* ------------------------------------------------------------------ tirage aléatoire cohérent */
  function weighted(list, wf) {
    var tot = 0, ws = list.map(function (x) { var w = Math.max(0, wf(x)); tot += w; return w; });
    if (!tot) return null;
    var r = Math.random() * tot;
    for (var i = 0; i < list.length; i++) { r -= ws[i]; if (r <= 0) return list[i]; }
    return list[list.length - 1];
  }
  /** Renvoie { items, universe } : garde les pièces verrouillées/héritées, complète selon D-002 dans un univers cohérent. */
  function genRandom() {
    var keep = S.items.filter(function (it) { return it.locked || it.inh; });
    var have = keep.map(function (it) { return it.p; });
    var banned = excluded();
    var U = dominantUniverse(keep);
    if (!U) {
      var pool = (M.state.styles && M.state.styles.length ? M.state.styles : D.universes.map(function (u) { return u.id; }));
      U = pool[Math.floor(Math.random() * pool.length)];
    }
    var usedCats = {}; have.forEach(function (id) { usedCats[D.piece(id).cat] = 1; });
    var hexes = have.map(function (id) { return D.piece(id).hex; });
    function pick(fam) {
      var cand = D.pieces.filter(function (p) {
        return (fam.indexOf(p.family) >= 0) && have.indexOf(p.id) < 0 && banned.indexOf(p.id) < 0 && !usedCats[p.cat];
      });
      var p = weighted(cand, function (p) {
        var w = 0.6 + p.popularity / 60;
        var i = p.universes.indexOf(U);
        if (i === 0) w *= 6; else if (i > 0) w *= 3.5;
        return w;
      });
      if (p) { have.push(p.id); usedCats[p.cat] = 1; hexes.push(p.hex); }
      return p;
    }
    var c = counts(keep);
    if (c.haut + c.couche < 1) pick(['haut']);
    if (c.bas < 1) pick(['bas']);
    if (c.chaussures < 1) pick(['chaussures']);
    var c2 = counts(have.map(function (p) { return { p: p }; }));
    if (c2.couche < 1 && c2.main < 6 && Math.random() < 0.45) pick(['couche']);
    var nAcc = Math.max(0, Math.floor(Math.random() * 3) - c2.sec);
    for (var a = 0; a < nAcc; a++) pick(['secondaire']);
    var lay = M.layoutOutfit(have, { aspect: stageRatio() });
    var items = have.map(function (id, i) {
      var k = keep.filter(function (it) { return it.p === id; })[0];
      return k ? JSON.parse(JSON.stringify(k)) : mk(lay[i]);
    });
    items.slice().sort(function (a, b) { return a.z - b.z; }).forEach(function (it, i) { it.z = i + 1; });
    return { items: items, universe: U };
  }
  function randomize() {
    var g = genRandom();
    var u = D.universe(g.universe);
    act('Tirage · ' + (u ? u.label : 'aléatoire'), function () { S.items = g.items; S.sel = null; }, { anim: true });
    M.haptic(14);
  }

  /* ------------------------------------------------------------------ rendu */
  var root = null, animNext = false, offs = [], gest = null, ptrs = {};

  function render(params) {
    setup(params || {});
    return '<div class="fb" data-fb>' + shell() + '</div>';
  }
  function setup(params) {
    if (!S) S = fresh();
    if (params.parent && (params.parent !== S.parent || (params.keep && params.keep !== S.keep))) S = fresh(params.parent, params.keep);
    if (params.draft) {
      var d = (M.state.drafts || []).filter(function (x) { return x.id === params.draft; })[0];
      if (d) {
        S = fresh(d.parent, d.keep);
        S.items = d.items.map(function (l) { return mk(l, { locked: !!l.locked, inh: !!l.inh }); });
        S.floor = d.floor || 'asphalt'; S.draftId = d.id; S.msg = 'Brouillon ouvert';
      }
    }
    if (params.add && D.piece(params.add)) pendingAdd = params.add;
  }
  var pendingAdd = null;

  function shell() {
    var par = parentOutfit();
    var title = par ? 'Mutation' : 'Fit Builder';
    return '' +
      '<header class="fb-top">' +
        '<button class="ibtn fb-quit" type="button" data-act="quit" aria-label="Quitter le Fit Builder (ta planche est gardée)">' + M.icon('close', { size: 22 }) + '</button>' +
        '<div class="fb-top__t"><p class="label fb-top__k" data-spec></p><h1 class="fb-top__h">' + M.h(title) + '</h1></div>' +
        (par ? '<button class="ibtn fb-ghostbtn" type="button" data-act="ghost" aria-pressed="' + (S.ghost ? 'true' : 'false') + '" aria-label="Superposer la tenue parente">' + ic('eye', 20) + '<span>Parent</span></button>' : '') +
        '<button class="ibtn" type="button" data-act="undo" aria-label="Annuler (Ctrl+Z)">' + M.icon('undo', { size: 22 }) + '</button>' +
        '<button class="ibtn" type="button" data-act="redo" aria-label="Rétablir (Ctrl+Maj+Z)">' + M.icon('redo', { size: 22 }) + '</button>' +
        '<button class="ibtn" type="button" data-act="drafts" aria-label="Brouillons">' + ic('drafts', 22) + '</button>' +
      '</header>' +
      '<div class="fb-canvas" data-canvas>' +
        '<div class="fit fb-fit" data-fit>' +
          '<div class="fit__stage fb-stage" data-stage></div>' +
          '<div class="fb-ghost" data-ghostlayer aria-hidden="true"></div>' +
          '<div class="fit__hot"></div><div class="fit__vig"></div><div class="fit__grain"></div>' + M.regs('photo') +
          '<div class="fb-hint" data-hint></div>' +
          '<div class="fb-ovl" data-ovl></div>' +
          '<p class="demo-mark fb-demo">' + M.h(D.label) + '</p>' +
          '<div class="fb-guide fb-guide--v" data-guide-v></div><div class="fb-guide fb-guide--h" data-guide-h></div>' +
          '<div class="fb-bin" data-bin aria-hidden="true">' + M.icon('trash', { size: 18 }) + '<span>Glisser ici pour retirer</span></div>' +
        '</div>' +
        '<div class="fb-under" data-under></div>' +
      '</div>' +
      '<div class="fb-slots" data-slots role="group" aria-label="Cases de la tenue"></div>' +
      '<footer class="fb-bar" data-foot><div class="fb-tools" data-tools role="toolbar" aria-label="Outils de la planche"></div><div class="fb-pubwrap" data-pub></div></footer>';
  }

  function stageEl() { return root && root.querySelector('[data-stage]'); }
  function stageRatio() { var st = stageEl(); return st && st.offsetHeight ? st.offsetWidth / st.offsetHeight : 0.8; }

  function draw() { if (!root) return; drawStage(); drawChrome(); }
  function figHTML(it, inhInfo) {
    var p = D.piece(it.p);
    var lab = p.name + (it.inh ? ', pièce héritée, déplaçable mais non retirable' : '') + (it.locked ? ', verrouillée' : '') + ', plan ' + it.z + ' sur ' + S.items.length;
    return '<figure class="pc fb-pc' + (it.inh ? ' is-inh' : '') + (it.locked ? ' is-locked' : '') + (S.sel === it.uid ? ' is-sel' : '') + '" data-uid="' + it.uid + '" data-piece="' + M.h(it.p) + '" tabindex="0" role="button" aria-label="' + M.h(lab) + '" style="' + pos(it) + '">' +
      M.pieceFigure(it.p, { eager: true }) + '<i class="pc__hit" aria-hidden="true"></i>' +
      (it.inh ? M.inhTag(1, inhInfo ? inhInfo.originGen : null) : '') +
      (it.locked ? '<span class="fb-lockb" aria-hidden="true">' + M.icon('lock', { size: 12, stroke: 2.2 }) + '</span>' : '') +
      '</figure>';
  }
  /* tampon ① HÉRITÉE calé sur la partie visible de la pièce (pas sur son carré d'image) */
  function inhPos(it) { var R = stageRatio(), b = M.pieceBox(it.p); return 'left:' + r1(it.x + it.w * b.x0) + '%;top:' + r1(it.y + it.w * R * (b.y0 + (b.y1 - b.y0) * .2)) + '%'; }
  function pos(it) { return 'left:' + it.x + '%;top:' + it.y + '%;width:' + it.w + '%;--r:' + it.r + 'deg;--z:' + it.z + ';' + M.pieceVars(it.p); }

  function drawStage() {
    var st = stageEl(); if (!st) return;
    var fit = root.querySelector('[data-fit]');
    fit.className = 'fit fb-fit' + (S.floor !== 'asphalt' ? ' fit--' + S.floor : '') + (S.items.length ? '' : ' is-empty');
    var o = asOutfit();
    var info = o.inherited ? D.inheritance(o) : null;
    var html = S.items.map(function (it) { return figHTML(it, info); }).join('');
    var hint = '';
    if (S.items.length && firstMissing()) hint = ghostSlots();
    if (!S.items.length) hint = emptyHTML();
    root.querySelector('[data-hint]').innerHTML = hint;
    var ih = S.items.filter(function (it) { return it.inh; })[0];
    if (ih) html += '<span class="fb-inhtag" data-inhtag style="' + inhPos(ih) + '">' + M.inhTag(1, info ? info.originGen : null) + '</span>';
    st.innerHTML = html;
    if (animNext && !M.reducedMotion()) {
      st.classList.add('fb-anim'); clearTimeout(drawStage.t);
      drawStage.t = setTimeout(function () { if (st) st.classList.remove('fb-anim'); }, 380);
    }
    animNext = false;
    var gl = root.querySelector('[data-ghostlayer]');
    var par = parentOutfit();
    gl.innerHTML = par && S.ghost ? M.renderOutfit(par, { mode: 'thumb', regs: false, highlightInherited: false, cls: 'fb-ghost__fit' }) : '';
  }
  /* Départs rapides : 3 tenues éditables (pièces réelles) pour que la planche vide ne soit jamais muette.
     Ordre : univers choisis à l'onboarding d'abord. La planche vierge reste le défaut. */
  var KITS = [
    { id: 'k_arch', u: 'archive', t: 'Archive gris', items: ['hoodie_grey', 'cargo_beige', 'runner_silver'] },
    { id: 'k_wrk', u: 'workwear', t: 'Atelier bleu', items: ['jacket_workwear_blue', 'tee_white_heavy', 'jeans_carpenter', 'boot_black'] },
    { id: 'k_ftb', u: 'football', t: 'Tribune', items: ['jersey_red_retro', 'trackpant_black', 'lowtop_white'] },
    { id: 'k_opm', u: 'opium', t: 'Nuit noire', items: ['puffer_black', 'hoodie_black_zip', 'jeans_straight_black', 'boot_black'] },
    { id: 'k_y2k', u: 'y2k', t: 'Chrome 02', items: ['tee_babytee_silver', 'jeans_lowrise_light', 'platform_white'] }
  ];
  function kits() {
    var st = M.state.styles || [];
    var ok = KITS.filter(function (k) { return k.items.every(function (id) { return D.piece(id); }); });
    return ok.slice().sort(function (a, b) { return (st.indexOf(b.u) >= 0) - (st.indexOf(a.u) >= 0); }).slice(0, 3);
  }
  function emptyHTML() {
    return '<div class="fb-empty"><p class="label label--sm fb-empty__k">Planche vierge · 0/6 principales</p><p class="fb-empty__t">Pose ta<br>première pièce</p>' +
      '<p class="fb-empty__p">3 cases obligatoires. Le reste, c’est ton ADN.</p>' +
      '<div class="fb-empty__slots" role="group" aria-label="Ajouter une pièce">' +
        '<button type="button" data-act="catalog" data-fam="haut"><b>01</b>' + M.icon('plus', { size: 16 }) + '<span>Haut / couche</span></button>' +
        '<button type="button" data-act="catalog" data-fam="bas"><b>02</b>' + M.icon('plus', { size: 16 }) + '<span>Bas</span></button>' +
        '<button type="button" data-act="catalog" data-fam="chaussures"><b>03</b>' + M.icon('plus', { size: 16 }) + '<span>Chaussures</span></button>' +
      '</div>' +
      '<p class="label label--sm fb-empty__or">Ou pars d’un échantillon · modifiable</p>' +
      '<div class="fb-kits" role="group" aria-label="Échantillons de départ">' + kits().map(function (k, i) {
        var x = D.universe(k.u);
        return '<button class="fb-kit" type="button" data-act="kit" data-kit="' + k.id + '" aria-label="Partir de l’échantillon ' + M.h(k.t) + ', ' + k.items.length + ' pièces">' +
          '<span class="fb-kit__img">' + M.renderOutfit({ items: k.items, floor: 'asphalt', inherited: null }, { mode: 'thumb', highlightInherited: false, regs: false }) + '</span>' +
          '<span class="fb-kit__n">E-0' + (i + 1) + ' · ' + k.items.length + ' PCS</span>' +
          '<span class="fb-kit__t">' + M.h(k.t) + '</span><span class="fb-kit__u">' + M.h(x ? x.label : k.u) + '</span></button>';
      }).join('') + '</div>' +
      '<button class="btn btn--secondary btn--sm fb-empty__rnd" type="button" data-act="random">' + M.icon('shuffle', { size: 16 }) + 'Laisser le labo tirer au sort</button></div>';
  }
  function loadKit(id) {
    var k = KITS.filter(function (x) { return x.id === id; })[0]; if (!k) return;
    var lay = M.layoutOutfit(k.items, { aspect: stageRatio() });
    act('Échantillon · ' + k.t, function () { S.items = lay.map(function (l) { return mk(l); }); S.sel = null; normZ(); }, { anim: true });
    M.haptic(12);
    M.toast('Échantillon « ' + k.t + ' » posé · tout est modifiable', { action: { label: 'Annuler', run: undo } });
  }
  /** Cases fantômes en pointillés aux emplacements de famille manquants (UX §5.2). */
  function ghostSlots() {
    var c = counts(), out = '', R = stageRatio();
    var T = { haut: 'Haut ou couche', bas: 'Bas', chaussures: 'Chaussures' };
    var need = { haut: c.haut + c.couche < 1, bas: c.bas < 1, chaussures: c.chaussures < 1 };
    // emplacement et taille réels de la pièce manquante dans la tenue complète (même composition que « Ranger »)
    refLayout(ids()).ghosts.forEach(function (g) {
      if (!need[g.fam]) return;
      var b = M.pieceBox(g.p), w = g.w * (b.x1 - b.x0), hh = g.w * R * (b.y1 - b.y0);
      var st = 'left:' + r1(g.x + g.w * b.x0) + '%;top:' + r1(g.y + g.w * R * b.y0) + '%;width:' + r1(w) + '%;height:' + r1(hh) + '%';
      out += '<button class="fb-slotghost' + (g.fam === 'chaussures' ? ' fb-slotghost--sm' : '') + '" type="button" data-act="catalog" data-fam="' + g.fam + '" style="' + st + '" aria-label="Ajouter : ' + M.h(T[g.fam]) + '">' +
        '<span class="fb-slotghost__i">' + M.icon('plus', { size: 18 }) + '</span><span class="fb-slotghost__t">' + M.h(T[g.fam]) + '</span><span class="fb-slotghost__r">Requis</span></button>';
    });
    return out;
  }

  function drawChrome() {
    if (!root) return;
    var sel = S.sel && byUid(S.sel);
    root.querySelectorAll('.fb-pc').forEach(function (f) { f.classList.toggle('is-sel', !!sel && f.getAttribute('data-uid') === sel.uid); });
    drawOverlay();
    var c = counts();
    var par = parentOutfit();
    var fl = FLOORS.filter(function (f) { return f[0] === S.floor; })[0];
    var spec = root.querySelector('[data-spec]');
    if (spec) spec.textContent = (par ? 'G' + (par.gen + 1) + ' · de @' + par.author : 'G0 · ' + c.main + '/6 pièces · ' + fl[1]);
    drawUnder(sel);
    drawTools();
    drawSlots(c);
    drawFoot(c);
    var u = root.querySelector('[data-act="undo"]'), r = root.querySelector('[data-act="redo"]');
    if (u) u.disabled = !S.past.length;
    if (r) r.disabled = !S.future.length;
  }
  function readout(it) {
    return Math.round(it.r) + '° · taille ' + Math.round(it.w / famDefault(it.p) * 100) + ' %';
  }
  function pad(v) { var n = Math.round(v); return (n < 0 ? '−' : '') + String(Math.abs(n)).padStart(2, '0'); }

  /* Sous la planche : panneau contextuel de la pièce sélectionnée, sinon la dernière action / l'aide. */
  function drawUnder(sel) {
    var u = root.querySelector('[data-under]'); if (!u) return;
    if (!sel) {
      var msg = S.msg ? (S.msg.indexOf('Annulé') === 0 ? '↶ ' : S.msg.indexOf('Rétabli') === 0 ? '↷ ' : '') + S.msg : '';
      u.className = 'fb-under';
      u.innerHTML = S.items.length
        ? '<p class="fb-under__hint">Touche une pièce pour la régler.<span>Glisser pour déplacer · pincer pour la taille · deux doigts pour pivoter.</span></p>' + (msg ? '<p class="fb-under__msg label" aria-live="polite">' + M.h(msg) + '</p>' : '')
        : '';
      return;
    }
    var p = D.piece(sel.p), L = sel.locked;
    u.className = 'fb-under fb-ctx' + (sel.inh ? ' is-inh' : '');
    u.innerHTML =
      '<div class="fb-ctx__head">' +
        '<span class="fb-ctx__t"><b>' + M.h(p.name) + '</b><span class="label t-num" data-readout>' + (sel.inh ? '① Héritée · ' : '') + (L ? 'Verrouillée · ' : '') + readout(sel) + '</span></span>' +
        (sel.inh
          ? '<button class="fb-ctx__a" type="button" data-act="changeKeep" aria-label="Changer de pièce gardée">' + M.icon('swap', { size: 18 }) + 'Changer</button>'
          : '<button class="fb-ctx__a" type="button" data-act="replace">' + M.icon('swap', { size: 18 }) + 'Remplacer</button>' +
            '<button class="fb-ctx__a fb-ctx__a--danger" type="button" data-act="remove" aria-label="Retirer ' + M.h(p.name) + '">' + M.icon('trash', { size: 18 }) + '</button>') +
        '<button class="fb-ctx__x" type="button" data-act="deselect" aria-label="Fermer les réglages de la pièce">' + M.icon('close', { size: 18 }) + '</button>' +
      '</div>' +
      '<div class="fb-ctx__row" role="toolbar" aria-label="Régler ' + M.h(p.name) + '">' +
        tool('rotL', 'rotL', '−5°', { dis: L, aria: 'Pivoter de −5 degrés' }) +
        tool('rotR', 'rotR', '+5°', { dis: L, aria: 'Pivoter de +5 degrés' }) +
        tool('sizeDn', 'sizeDn', 'Réduire', { dis: L, aria: 'Réduire de 5 %' }) +
        tool('sizeUp', 'sizeUp', 'Agrandir', { dis: L, aria: 'Agrandir de 5 %' }) +
        tool('front', 'front', 'Devant', { aria: 'Passer devant (plan ' + plane(sel) + ')' }) +
        tool('back', 'back', 'Derrière', { aria: 'Passer derrière (plan ' + plane(sel) + ')' }) +
        tool('lock', L ? 'unlock' : 'lock', L ? 'Libérer' : 'Verrou', { pressed: L ? 'true' : 'false', cls: L ? 'is-on' : '', aria: L ? 'Déverrouiller la pièce' : 'Verrouiller la pièce' }) +
      '</div>';
  }

  function drawOverlay() {
    var ov = root.querySelector('[data-ovl]'); if (!ov) return;
    var it = S.sel && byUid(S.sel);
    if (!it) { ov.innerHTML = ''; return; }
    ov.innerHTML = '<div class="fb-sel' + (it.y < 9 ? ' is-flip' : '') + (it.locked ? ' is-locked' : '') + (it.inh ? ' is-inh' : '') + '" data-sel style="' + pos(it) + '"><div class="fb-sel__box">' +
      (it.locked ? '' :
        '<span class="fb-h fb-h--rot" data-h="rot" aria-hidden="true">' + ic('rotR', 14) + '</span>' +
        '<span class="fb-h fb-h--c fb-h--tl" data-h="res"></span><span class="fb-h fb-h--c fb-h--tr" data-h="res"></span>' +
        '<span class="fb-h fb-h--c fb-h--bl" data-h="res"></span><span class="fb-h fb-h--c fb-h--br" data-h="res"></span>') +
      '<span class="fb-sel__tag">' + (it.locked ? 'VERROUILLÉE' : 'PLAN ' + plane(it)) + '</span></div></div>';
  }
  function paint(it) {
    var f = root.querySelector('.fb-pc[data-uid="' + it.uid + '"]');
    if (f) { f.style.left = it.x + '%'; f.style.top = it.y + '%'; f.style.width = it.w + '%'; f.style.setProperty('--r', it.r + 'deg'); }
    var s = root.querySelector('[data-sel]');
    if (s) { s.classList.toggle('is-flip', it.y < 9); s.style.left = it.x + '%'; s.style.top = it.y + '%'; s.style.width = it.w + '%'; s.style.setProperty('--r', it.r + 'deg'); }
    var ro = root.querySelector('[data-readout]'); if (ro) ro.textContent = (it.inh ? '① Héritée · ' : '') + (it.locked ? 'Verrouillée · ' : '') + readout(it);
    if (it.inh) { var tg = root.querySelector('[data-inhtag]'); if (tg) tg.setAttribute('style', inhPos(it)); }
  }

  function tool(a, icon, label, o) {
    o = o || {};
    return '<button class="fb-tool' + (o.cls ? ' ' + o.cls : '') + '" type="button" data-act="' + a + '"' + (o.dis ? ' disabled' : '') + (o.pressed != null ? ' aria-pressed="' + o.pressed + '"' : '') + ' aria-label="' + M.h(o.aria || label) + '">' + ic(icon, 20) + '<span>' + M.h(label) + '</span></button>';
  }
  /* Barre principale : toujours la même (la pièce sélectionnée a son propre panneau). */
  function drawTools() {
    var t = root.querySelector('[data-tools]'), n = S.items.length;
    t.innerHTML = tool('catalog', 'plus', 'Ajouter', { cls: 'fb-tool--add', aria: 'Ajouter une pièce depuis le catalogue' }) +
      tool('tidy', 'grid', 'Ranger', { dis: !n, aria: 'Ranger la planche' }) +
      tool('random', 'shuffle', 'Tirage', { aria: 'Tirage au sort cohérent (les pièces verrouillées restent)' }) +
      tool('compare', 'compare', 'Comparer', { aria: 'Comparer deux tenues côte à côte' }) +
      tool('floor', 'floor', 'Sol', { aria: 'Changer le sol (' + FLOORS.filter(function (f) { return f[0] === S.floor; })[0][1] + ')' });
  }
  function drawSlots(c) {
    var s = root.querySelector('[data-slots]');
    var par = parentOutfit();
    var keepFam = par && S.keep ? D.piece(S.keep).family : null;
    function cell(fam, label, n, ok, req, inh) {
      return '<button class="fb-slot' + (ok ? ' is-ok' : '') + (req && !ok ? ' is-req' : '') + '" type="button" data-act="catalog" data-fam="' + fam + '" aria-label="' + M.h(label + (ok ? ', rempli' : req ? ', requis' : ', facultatif') + (inh ? ', pièce héritée' : '')) + '">' +
        '<span class="fb-slot__s" aria-hidden="true">' + (inh ? M.icon('lock', { size: 12, stroke: 2.2 }) : ok ? M.icon('check', { size: 12, stroke: 2.6 }) : M.icon('plus', { size: 12, stroke: 2.2 })) + '</span>' +
        '<span class="fb-slot__l">' + M.h(label) + '</span>' + (n !== '' ? '<span class="fb-slot__n t-num">' + n + '</span>' : '') + '</button>';
    }
    s.innerHTML =
      cell('haut', 'Haut', '', c.haut + c.couche > 0, true, keepFam === 'haut' || keepFam === 'couche') +
      cell('bas', 'Bas', '', c.bas > 0, true, keepFam === 'bas') +
      cell('chaussures', 'Chaussures', '', c.chaussures > 0, true, keepFam === 'chaussures') +
      cell('secondaire', 'Accessoires', c.sec + '/4', c.sec > 0, false, false);
  }
  function drawFoot(c) {
    var f = root.querySelector('[data-pub]');
    var miss = firstMissing();
    var par = parentOutfit();
    var gen = par ? par.gen + 1 : 0;
    f.innerHTML = miss
      ? '<button class="btn fb-pub fb-pub--miss' + (miss.err ? ' is-err' : '') + '" type="button" data-act="miss"' + (miss.fam ? ' data-fam="' + miss.fam + '"' : '') + ' aria-label="' + M.h(miss.label + (miss.fam ? ' — ouvrir le catalogue' : '')) + '">' +
          '<span class="fb-pub__k">' + (miss.err ? 'Limite' : 'Il manque') + '</span><span class="fb-pub__v">' + (miss.fam ? M.icon('plus', { size: 14, stroke: 2.4 }) : '') + M.h(miss.short || miss.label) + '</span></button>'
      : '<button class="btn btn--primary fb-pub" type="button" data-act="publish">Publier G' + gen + M.icon('arrowR', { size: 18 }) + '</button>';
  }

  /* ------------------------------------------------------------------ dimension de la scène (4:5, centrée) */
  function size() {
    if (!root) return;
    var cv = root.querySelector('[data-canvas]'), fit = root.querySelector('[data-fit]');
    if (!cv || !fit) return;
    /* la planche se cale en haut ; on garde ~112 px dessous pour le panneau de la pièce sélectionnée */
    var W = cv.clientWidth - 16, H = cv.clientHeight - 8 - 116;
    var w = Math.max(120, Math.min(W, H * 0.8));
    fit.style.width = Math.round(w) + 'px';
    fit.style.height = Math.round(w * 1.25) + 'px';
  }

  /* ------------------------------------------------------------------ gestes (pointer events : souris + tactile) */
  function pt(e) { return { x: e.clientX, y: e.clientY }; }
  function dist(a, b) { return Math.hypot(a.x - b.x, a.y - b.y); }
  function ang(a, b) { return Math.atan2(b.y - a.y, b.x - a.x) * 180 / Math.PI; }
  function centerOf(it) {
    var f = root.querySelector('.fb-pc[data-uid="' + it.uid + '"]');
    var r = f.getBoundingClientRect();
    return { x: r.left + r.width / 2, y: r.top + r.height / 2 };
  }
  function keepCenter(it, nw) {
    var R = stageRatio();
    var cx = it.x + it.w / 2, cy = it.y + it.w / 2 * R;
    it.w = nw; it.x = cx - nw / 2; it.y = cy - nw / 2 * R;
  }
  function select(u) { if (S.sel === u) return; S.sel = u; drawChrome(); }

  function onDown(e) {
    if (e.button != null && e.button > 0) return;
    var cv = e.currentTarget;
    ptrs[e.pointerId] = pt(e);
    var n = Object.keys(ptrs).length;
    var it = S.sel && byUid(S.sel);
    if (n === 2 && it && !it.locked) {
      // pincement / rotation à deux doigts sur la pièce sélectionnée
      var k = Object.keys(ptrs), a = ptrs[k[0]], b = ptrs[k[1]];
      gest = { type: 'pinch', uid: it.uid, before: (gest && gest.before) || snap(), d0: dist(a, b), a0: ang(a, b), w0: it.w, r0: it.r, x0: it.x, y0: it.y };
      hideBin();
      try { cv.setPointerCapture(e.pointerId); } catch (er) { }
      e.preventDefault();
      return;
    }
    if (n > 1) return;
    var h = e.target.closest('[data-h]');
    if (h && it && !it.locked) {
      var c = centerOf(it), p = pt(e);
      gest = { type: h.getAttribute('data-h') === 'rot' ? 'rotate' : 'resize', uid: it.uid, before: snap(), c: c, d0: Math.max(8, dist(c, p)), a0: ang(c, p), w0: it.w, r0: it.r };
      try { cv.setPointerCapture(e.pointerId); } catch (er) { }
      e.preventDefault();
      return;
    }
    var f = e.target.closest('.fb-pc');
    if (f) {
      var u = f.getAttribute('data-uid'); var t = byUid(u);
      select(u);
      if (t.locked) { gest = { type: 'locked', uid: u }; return; }
      gest = { type: 'drag', uid: u, before: snap(), sx: e.clientX, sy: e.clientY, x0: t.x, y0: t.y, moved: false };
      try { cv.setPointerCapture(e.pointerId); } catch (er) { }
      e.preventDefault();
      return;
    }
    if (!e.target.closest('button')) { gest = { type: 'tapEmpty', sx: e.clientX, sy: e.clientY }; }
  }
  function onMove(e) {
    if (!ptrs[e.pointerId]) return;
    ptrs[e.pointerId] = pt(e);
    if (!gest) return;
    var it = gest.uid && byUid(gest.uid);
    var st = stageEl(); if (!st) return;
    var W = st.offsetWidth, H = st.offsetHeight, k = M.scale || 1;
    if (gest.type === 'drag' && it) {
      var dx = (e.clientX - gest.sx) / k, dy = (e.clientY - gest.sy) / k;
      if (!gest.moved && Math.hypot(dx, dy) < 3) return;
      if (!gest.moved) { gest.moved = true; showBin(true); }
      var nx = gest.x0 + dx / W * 100, ny = gest.y0 + dy / H * 100;
      // aimant : centre de la pièce sur l'axe central (guide), à moins de 1,8 %
      var cx = nx + it.w / 2, snapV = Math.abs(cx - 50) < 1.8;
      if (snapV) nx = 50 - it.w / 2;
      if (snapV && !gest.sv) M.haptic(6);
      gest.sv = snapV;
      it.x = M.clamp(nx, -it.w / 2, 100 - it.w / 2);
      it.y = M.clamp(ny, -it.w / 2 * W / H, 100 - it.w / 4 * W / H);
      guide(snapV);
      paint(it);
      binHover(e);
    } else if (gest.type === 'pinch' && it) {
      var ks = Object.keys(ptrs); if (ks.length < 2) return;
      var a = ptrs[ks[0]], b = ptrs[ks[1]];
      var nw = clampW(it, gest.w0 * dist(a, b) / Math.max(10, gest.d0));
      keepCenter(it, nw);
      var sr = snapR(gest.r0 + (ang(a, b) - gest.a0));
      if (sr.snapped && !gest.rs) M.haptic(6); gest.rs = sr.snapped;
      it.r = sr.r;
      paint(it);
    } else if (gest.type === 'resize' && it) {
      keepCenter(it, clampW(it, gest.w0 * dist(gest.c, pt(e)) / gest.d0));
      paint(it);
    } else if (gest.type === 'rotate' && it) {
      var s2 = snapR(gest.r0 + (ang(gest.c, pt(e)) - gest.a0));
      if (s2.snapped && !gest.rs) M.haptic(6); gest.rs = s2.snapped;
      it.r = s2.r; paint(it);
    }
  }
  function onUp(e) {
    if (!ptrs[e.pointerId]) return;
    delete ptrs[e.pointerId];
    var left = Object.keys(ptrs).length;
    if (!gest) return;
    var g = gest;
    if (g.type === 'pinch') {
      if (left === 0 || left === 1) { gest = left ? { type: 'idle' } : null; if (commit('Pincement', g.before)) drawChrome(); }
      return;
    }
    if (left > 0) return;
    gest = null;
    guide(false);
    if (g.type === 'drag') {
      var over = g.moved && binHit(e);
      hideBin();
      if (over) { var it = byUid(g.uid); if (it && it.inh) { S.items = JSON.parse(g.before); draw(); M.toast('La pièce héritée ne se retire pas', { tone: 'err' }); return; } S.items = JSON.parse(g.before); removeItem(g.uid); return; }
      if (commit('Déplacement', g.before)) drawChrome();
    } else if (g.type === 'resize') { if (commit('Échelle', g.before)) drawChrome(); }
    else if (g.type === 'rotate') { if (commit('Rotation', g.before)) drawChrome(); }
    else if (g.type === 'locked') { lockedHint(); }
    else if (g.type === 'tapEmpty') { if (Math.hypot(e.clientX - g.sx, e.clientY - g.sy) < 6 && S.sel) { S.sel = null; drawChrome(); } }
  }
  function guide(on) { var g = root && root.querySelector('[data-guide-v]'); if (g) g.classList.toggle('is-on', !!on); }
  function showBin() { var b = root.querySelector('[data-bin]'); var it = gest && byUid(gest.uid); if (b) { b.classList.add('is-on'); b.classList.toggle('is-inh', !!(it && it.inh)); } }
  function hideBin() { var b = root && root.querySelector('[data-bin]'); if (b) b.classList.remove('is-on', 'is-hot'); }
  function binHit(e) { var b = root.querySelector('[data-bin]'); if (!b) return false; var r = b.getBoundingClientRect(); return e.clientX >= r.left && e.clientX <= r.right && e.clientY >= r.top - 6 && e.clientY <= r.bottom; }
  function binHover(e) { var b = root.querySelector('[data-bin]'); if (b) { var hot = binHit(e); if (hot && !b.classList.contains('is-hot')) M.haptic(10); b.classList.toggle('is-hot', hot); } }

  /* ------------------------------------------------------------------ clavier */
  function onKey(e) {
    if (!root || M.sheet.isOpen()) return;
    var tg = e.target; if (tg && (tg.tagName === 'INPUT' || tg.tagName === 'TEXTAREA')) return;
    var mod = e.ctrlKey || e.metaKey, key = e.key.toLowerCase();
    if (mod && key === 'z') { e.preventDefault(); if (e.shiftKey) redo(); else undo(); return; }
    if (mod && key === 'y') { e.preventDefault(); redo(); return; }
    var it = S.sel && byUid(S.sel);
    if (!it) {
      if ((e.key === 'Enter' || e.key === ' ') && tg && tg.classList && tg.classList.contains('fb-pc')) { e.preventDefault(); select(tg.getAttribute('data-uid')); }
      return;
    }
    var step = e.shiftKey ? 5 : 1;
    if (e.key === 'ArrowLeft') { e.preventDefault(); nudge(it.uid, 'x', -step); }
    else if (e.key === 'ArrowRight') { e.preventDefault(); nudge(it.uid, 'x', step); }
    else if (e.key === 'ArrowUp') { e.preventDefault(); nudge(it.uid, 'y', -step); }
    else if (e.key === 'ArrowDown') { e.preventDefault(); nudge(it.uid, 'y', step); }
    else if (e.key === 'Delete' || e.key === 'Backspace') { e.preventDefault(); removeItem(it.uid); }
    else if (e.key === 'Escape') { S.sel = null; drawChrome(); }
    else if (key === 'r') { e.preventDefault(); nudge(it.uid, 'r', e.shiftKey ? -5 : 5); }
    else if (e.key === '+' || e.key === '=') nudge(it.uid, 'w', 0.05);
    else if (e.key === '-') nudge(it.uid, 'w', -0.05);
    else if (e.key === ']') layer(it.uid, 1);
    else if (e.key === '[') layer(it.uid, -1);
    else if (key === 'l') toggleLock(it.uid);
    else if ((e.key === 'Enter' || e.key === ' ') && tg && tg.classList && tg.classList.contains('fb-pc')) { e.preventDefault(); select(tg.getAttribute('data-uid')); }
  }

  /* ------------------------------------------------------------------ clics (délégation) */
  function onClick(e) {
    var b = e.target.closest('[data-act]'); if (!b || !root.contains(b) || b.disabled) return;
    var a = b.getAttribute('data-act'), it = S.sel && byUid(S.sel);
    switch (a) {
      case 'quit': quit(); break;
      case 'undo': undo(); break;
      case 'redo': redo(); break;
      case 'drafts': openDrafts(); break;
      case 'ghost': S.ghost = !S.ghost; b.setAttribute('aria-pressed', S.ghost ? 'true' : 'false'); drawStage(); break;
      case 'deselect': S.sel = null; drawChrome(); break;
      case 'catalog': openCatalog({ fam: b.getAttribute('data-fam') }); break;
      case 'miss': if (b.getAttribute('data-fam')) openCatalog({ fam: b.getAttribute('data-fam') }); else M.toast(b.textContent, { tone: b.classList.contains('is-err') ? 'err' : null }); break;
      case 'tidy': tidy(); break;
      case 'random': randomize(); break;
      case 'kit': loadKit(b.getAttribute('data-kit')); break;
      case 'compare': openCompare(); break;
      case 'floor': {
        var i = FLOORS.map(function (f) { return f[0]; }).indexOf(S.floor);
        var nf = FLOORS[(i + 1) % FLOORS.length];
        S.floor = nf[0]; S.msg = 'Sol · ' + nf[1]; M.haptic(6); drawStage(); drawChrome(); break;
      }
      case 'publish': openPublish(); break;
      case 'rotL': if (it) nudge(it.uid, 'r', -5); break;
      case 'rotR': if (it) nudge(it.uid, 'r', 5); break;
      case 'sizeDn': if (it) nudge(it.uid, 'w', -0.05); break;
      case 'sizeUp': if (it) nudge(it.uid, 'w', 0.05); break;
      case 'front': if (it) layer(it.uid, 1); break;
      case 'back': if (it) layer(it.uid, -1); break;
      case 'lock': if (it) toggleLock(it.uid); break;
      case 'replace': if (it) openCatalog({ fam: D.piece(it.p).family, replace: it.uid }); break;
      case 'remove': if (it) removeItem(it.uid); break;
      case 'changeKeep': if (S.parent) M.go('mutate', { id: S.parent }); break;
    }
  }

  /* Quitter le mode focus : retour à l'écran précédent (la planche reste en mémoire). */
  function quit() {
    M.haptic(8);
    if (S.items.length && !S.draftId) M.toast('Planche gardée · tu la retrouves dans CREATE', { ms: 1800 });
    M.back();
  }

  /* ------------------------------------------------------------------ catalogue (tiroir, 18 catégories, recherche) */
  var FAMS = [['', 'Tout'], ['haut', 'Hauts'], ['couche', 'Couches'], ['bas', 'Bas'], ['chaussures', 'Chaussures'], ['secondaire', 'Accessoires']];
  function norm(s) { return String(s || '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, ''); }
  function openCatalog(o) {
    o = o || {};
    var st = { q: '', fam: o.fam === 'haut' && !o.replace ? 'hautcouche' : (o.fam || ''), cat: '' };
    var rep = o.replace && byUid(o.replace);
    var body = '<div class="fb-cat">' +
      '<label class="fb-cat__q">' + M.icon('search', { size: 18 }) + '<input type="search" placeholder="Rechercher : cargo, argent, Y2K…" aria-label="Rechercher une pièce" autocomplete="off" data-q></label>' +
      '<div class="chips fb-cat__fams" data-fams role="group" aria-label="Familles"></div>' +
      '<div class="chips fb-cat__cats" data-cats role="group" aria-label="Catégories"></div>' +
      '<p class="label label--sm fb-cat__n" data-n></p>' +
      '<div class="fb-cat__grid" data-grid></div></div>';
    M.sheet({
      title: rep ? 'Remplacer' : 'Catalogue', label: rep ? 'Remplacer ' + D.piece(rep.p).name : 'Catalogue des pièces', body: body,
      onOpen: function (sh) {
        var q = sh.querySelector('[data-q]');
        function famOk(p) { return !st.fam || (st.fam === 'hautcouche' ? (p.family === 'haut' || p.family === 'couche') : p.family === st.fam); }
        function paint() {
          sh.querySelector('[data-fams]').innerHTML = FAMS.map(function (f) {
            var on = st.fam === f[0] || (st.fam === 'hautcouche' && (f[0] === 'haut'));
            return '<button class="chip" type="button" data-fam="' + f[0] + '" aria-pressed="' + on + '">' + M.h(f[1]) + '</button>';
          }).join('');
          var cats = D.categories.filter(function (c) { return !st.fam || (st.fam === 'hautcouche' ? (c.family === 'haut' || c.family === 'couche') : c.family === st.fam); });
          sh.querySelector('[data-cats]').innerHTML = cats.map(function (c) {
            var n = D.pieces.filter(function (p) { return p.cat === c.id; }).length;
            return '<button class="chip" type="button" data-cat="' + c.id + '" aria-pressed="' + (st.cat === c.id) + '">' + M.h(c.label) + '<span class="chip__n">' + n + '</span></button>';
          }).join('');
          var nq = norm(st.q);
          var list = D.pieces.filter(function (p) {
            if (!famOk(p)) return false;
            if (st.cat && p.cat !== st.cat) return false;
            if (nq) {
              var hay = norm([p.name, p.cat, D.category(p.cat).label, p.colors.join(' '), p.fit, p.season, p.universes.map(function (u) { var x = D.universe(u); return x ? x.label : u; }).join(' ')].join(' '));
              return nq.split(/\s+/).every(function (w) { return hay.indexOf(w) >= 0; });
            }
            return true;
          }).sort(function (a, b) { return b.popularity - a.popularity; });
          sh.querySelector('[data-n]').textContent = list.length + ' pièce' + (list.length > 1 ? 's' : '') + ' · ' + D.label;
          sh.querySelector('[data-grid]').innerHTML = list.length ? list.map(function (p, i) {
            var ok = rep ? { ok: ids().indexOf(p.id) < 0 && excluded().indexOf(p.id) < 0, inFit: ids().indexOf(p.id) >= 0, parent: excluded().indexOf(p.id) >= 0 } : canAdd(p.id);
            var state = ok.inFit ? 'Dans la tenue' : ok.parent ? 'Pièce du parent' : !ok.ok ? 'Limite atteinte' : '';
            return '<button class="fb-cat__it' + (ok.ok ? '' : ' is-off') + (ok.inFit ? ' is-in' : '') + '" type="button" data-pick="' + M.h(p.id) + '" aria-label="' + M.h(p.name + (state ? ' — ' + state : '')) + '"' + (ok.ok || ok.inFit ? '' : ' aria-disabled="true"') + '>' +
              '<span class="fb-cat__img"><span class="pc">' + M.pieceImg(p.id) + '</span>' + (p.isNew ? '<span class="fb-cat__new">NEW</span>' : '') + '</span>' +
              '<span class="fb-cat__nm">' + M.h(p.name) + '</span>' +
              '<span class="fb-cat__meta">' + (state ? M.h(state) : M.h(D.category(p.cat).label) + ' · ' + M.fmt.price(p.price)) + '</span></button>';
          }).join('') : M.empty({ k: 'AUCUN SPÉCIMEN', t: 'Rien ici', p: 'Essaie un autre mot ou une autre catégorie.' });
        }
        paint();
        q.addEventListener('input', function () { st.q = q.value; paint(); });
        sh.addEventListener('click', function (e) {
          var f = e.target.closest('[data-fam]'); if (f && sh.contains(f) && f.closest('[data-fams]')) { st.fam = f.getAttribute('data-fam'); st.cat = ''; paint(); return; }
          var c = e.target.closest('[data-cat]'); if (c) { st.cat = st.cat === c.getAttribute('data-cat') ? '' : c.getAttribute('data-cat'); paint(); return; }
          var p = e.target.closest('[data-pick]'); if (!p) return;
          var id = p.getAttribute('data-pick');
          if (rep) { M.sheet.close(); replacePiece(rep.uid, id); return; }
          var ok = canAdd(id);
          if (!ok.ok) { if (ok.inFit) { M.sheet.close(); addPiece(id); } else M.toast(ok.why, { tone: 'err' }); return; }
          M.sheet.close(); addPiece(id);
        });
      }
    });
  }

  /* ------------------------------------------------------------------ brouillons */
  function draftObj() {
    return { id: S.draftId || ('d_' + Date.now().toString(36)), date: new Date().toISOString(), parent: S.parent, keep: S.keep, floor: S.floor,
      items: S.items.slice().sort(function (a, b) { return a.z - b.z; }).map(function (it) { return { p: it.p, x: r1(it.x), y: r1(it.y), w: r1(it.w), r: Math.round(it.r), z: it.z, locked: it.locked, inh: it.inh }; }), demo: true };
  }
  function saveDraft() {
    if (!S.items.length) { M.toast('Planche vide : rien à enregistrer'); return null; }
    var d = draftObj();
    var arr = (M.state.drafts || []).filter(function (x) { return x.id !== d.id; }).concat([d]);
    M.set('drafts', arr); S.draftId = d.id; S.msg = 'Brouillon enregistré';
    drawChrome();
    M.toast('Brouillon enregistré', { tone: 'acc', icon: '■' });
    return d;
  }
  function draftName(d, i) { return 'B-' + d.id.slice(-4).toUpperCase(); }
  function openDrafts() {
    function body() {
      var list = (M.state.drafts || []).slice().reverse();
      return '<div class="fb-dr">' +
        '<button class="btn btn--primary btn--block" type="button" data-save' + (S.items.length ? '' : ' disabled') + '>' + ic('drafts', 18) + (S.draftId ? 'Mettre à jour le brouillon' : 'Enregistrer la planche') + '</button>' +
        '<p class="label label--sm fb-dr__k">' + list.length + ' brouillon' + (list.length > 1 ? 's' : '') + ' · stockés sur cet appareil</p>' +
        (list.length ? '<ul class="fb-dr__list">' + list.map(function (d, i) {
          var par = d.parent && D.outfit(d.parent);
          return '<li class="fb-dr__it' + (d.id === S.draftId ? ' is-cur' : '') + '"><span class="fb-dr__th">' + M.renderOutfit({ items: d.items, floor: d.floor }, { mode: 'thumb', highlightInherited: false }) + '</span>' +
            '<span class="fb-dr__tx"><b>' + M.h(draftName(d)) + (d.id === S.draftId ? ' · ouvert' : '') + '</b><span class="label label--sm">' + M.h(M.fmt.date(d.date, 'short')) + ' · ' + d.items.length + ' pcs' + (par ? ' · MUT. G' + (par.gen + 1) : ' · G0') + '</span></span>' +
            '<button class="btn btn--secondary btn--sm" type="button" data-open="' + M.h(d.id) + '">Ouvrir</button>' +
            '<button class="ibtn" type="button" data-del="' + M.h(d.id) + '" aria-label="Supprimer le brouillon ' + M.h(draftName(d)) + '">' + M.icon('trash', { size: 20 }) + '</button></li>';
        }).join('') + '</ul>' : M.empty({ k: 'AUCUN BROUILLON', t: 'Rien en stock', p: 'Enregistre la planche pour la retrouver, ou pour la comparer à une autre.' })) +
        '</div>';
    }
    M.sheet({
      title: 'Brouillons', body: body(),
      onOpen: function (sh) {
        sh.addEventListener('click', function (e) {
          if (e.target.closest('[data-save]')) { saveDraft(); sh.querySelector('.sheet__body').innerHTML = body(); return; }
          var o = e.target.closest('[data-open]');
          if (o) { var id = o.getAttribute('data-open'); M.sheet.close(); setup({ draft: id }); draw(); return; }
          var d = e.target.closest('[data-del]');
          if (d) {
            var did = d.getAttribute('data-del');
            var keep = (M.state.drafts || []).filter(function (x) { return x.id === did; })[0];
            M.set('drafts', (M.state.drafts || []).filter(function (x) { return x.id !== did; }));
            if (S.draftId === did) S.draftId = null;
            sh.querySelector('.sheet__body').innerHTML = body(); drawChrome();
            M.toast('Brouillon supprimé', { action: { label: 'Annuler', run: function () { if (keep) M.set('drafts', (M.state.drafts || []).concat([keep])); } } });
          }
        });
      }
    });
  }

  /* ------------------------------------------------------------------ comparaison A / B côte à côte */
  function priceOf(items) { return items.reduce(function (s, it) { var p = D.piece(it.p); return s + (p ? p.price : 0); }, 0); }
  function openCompare() {
    /* le brouillon ouvert n'est proposé que s'il diffère de la planche (version enregistrée vs en cours) */
    var curItems = JSON.stringify(draftObj().items.map(function (l) { return [l.p, l.x, l.y, l.w, l.r]; }));
    var drafts = (M.state.drafts || []).filter(function (d) {
      return d.id !== S.draftId || JSON.stringify(d.items.map(function (l) { return [l.p, l.x, l.y, l.w, l.r]; })) !== curItems;
    }).slice(-4).reverse();
    var opts = drafts.map(function (d) { return { id: d.id, label: draftName(d) + (d.id === S.draftId ? ' · enregistré' : ''), items: d.items, floor: d.floor || 'asphalt' }; });
    var rnd = function () { var g = genRandom(); return { id: 'rnd', label: 'Tirage', items: g.items, floor: S.floor }; };
    opts.push(rnd());
    var cur = opts[0];
    function col(tag, name, items, floor) {
      var miss = firstMissing(items), c = counts(items), u = D.universe(dominantUniverse(items));
      return '<div class="fb-cmp__col"><p class="fb-cmp__tag"><b>' + tag + '</b>' + M.h(name) + '</p>' +
        M.renderOutfit({ items: items.map(function (it) { return { p: it.p, x: it.x, y: it.y, w: it.w, r: it.r, z: it.z }; }), floor: floor, inherited: null }, { mode: 'card', highlightInherited: false }) +
        '<dl class="fb-cmp__dl"><div><dt>Pièces</dt><dd class="t-num">' + c.main + '/6 · ' + c.sec + ' acc.</dd></div>' +
        '<div><dt>Univers</dt><dd>' + M.h(u ? u.code + ' · ' + u.label : '—') + '</dd></div>' +
        '<div><dt>Prix démo</dt><dd class="t-num">' + M.fmt.price(priceOf(items)) + '</dd></div>' +
        '<div><dt>Statut</dt><dd class="' + (miss ? 'is-bad' : 'is-ok') + '">' + (miss ? M.h(miss.label) : 'Publiable') + '</dd></div></dl></div>';
    }
    function body() {
      return '<div class="fb-cmp">' +
        '<div class="chips fb-cmp__opts" role="group" aria-label="Tenue B">' + opts.map(function (o) { return '<button class="chip" type="button" data-b="' + o.id + '" aria-pressed="' + (o === cur) + '">' + M.h(o.label) + '</button>'; }).join('') +
        (cur.id === 'rnd' ? '<button class="chip" type="button" data-reroll>' + M.icon('shuffle', { size: 14 }) + 'Relancer</button>' : '') + '</div>' +
        '<div class="fb-cmp__grid">' + col('A', 'En cours', S.items, S.floor) + '<span class="fb-cmp__vs" aria-hidden="true">VS</span>' + col('B', cur.label, cur.items, cur.floor) + '</div></div>';
    }
    var foot = '<button class="btn btn--secondary" type="button" data-sheet-close style="flex:1">Garder A</button><button class="btn btn--primary" type="button" data-takeb style="flex:1">Prendre B</button>';
    M.sheet({
      title: 'Comparer', label: 'Comparer deux tenues', body: body(), foot: foot,
      onOpen: function (sh) {
        sh.addEventListener('click', function (e) {
          var b = e.target.closest('[data-b]');
          if (b) { cur = opts.filter(function (o) { return o.id === b.getAttribute('data-b'); })[0] || cur; sh.querySelector('.sheet__body').innerHTML = body(); return; }
          if (e.target.closest('[data-reroll]')) { var r = rnd(); opts[opts.length - 1] = r; cur = r; sh.querySelector('.sheet__body').innerHTML = body(); return; }
          if (e.target.closest('[data-takeb]')) {
            var take = cur;
            M.sheet.close();
            act('Tenue B reprise', function () {
              S.items = take.items.map(function (l) { return mk(l, { locked: !!l.locked, inh: !!l.inh && l.p === S.keep }); });
              S.floor = take.floor; S.sel = null;
            }, { anim: true });
          }
        });
      }
    });
  }

  /* ------------------------------------------------------------------ publication */
  var CODE_CH = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  function newCode() {
    var used = {}; D.allOutfits().forEach(function (o) { used[o.code] = 1; });
    for (var t = 0; t < 50; t++) {
      var c = 'MT-'; for (var i = 0; i < 4; i++) c += CODE_CH[Math.floor(Math.random() * CODE_CH.length)];
      if (!used[c]) return c;
    }
    return 'MT-' + Date.now().toString(36).slice(-4).toUpperCase();
  }
  function openPublish() {
    var miss = firstMissing(); if (miss) { M.toast(miss.label, { tone: 'err' }); return; }
    var par = parentOutfit();
    var o = asOutfit();
    var code = par ? par.code : newCode();
    var gen = o.gen;
    var info = par ? D.inheritance(o) : null;
    var uDom = dominantUniverse();
    var unis = []; S.items.forEach(function (it) { D.piece(it.p).universes.forEach(function (u) { if (unis.indexOf(u) < 0) unis.push(u); }); });
    unis = unis.slice(0, 6);
    var style = uDom;
    var rows = o.items.map(function (it, i) {
      var p = D.piece(it.p), inh = o.inherited === it.p;
      return '<tr class="' + (inh ? 'is-inh' : '') + '"><td>' + String(i + 1).padStart(2, '0') + '</td><td>' + M.h(p.name) + '</td><td>' + M.h(FAMLBL[p.family]) + '</td><td>' + (inh ? M.fmt.circled(1) + ' HÉRITÉE · G' + (info ? info.originGen : gen - 1) : 'NOUVELLE') + '</td></tr>';
    }).join('');
    var body = '<div class="fb-pubs">' +
      '<div class="fb-pubs__head"><div class="fb-pubs__prev">' + M.renderOutfit(o, { mode: 'card' }) + '</div>' +
      '<div class="fb-pubs__spec"><p class="label label--sm">Spécimen</p><p class="fb-pubs__code">' + M.h(code) + '<span>·G' + gen + '</span></p>' +
      '<p class="label label--sm">' + (par ? 'Mutation de @' + M.h(par.author) : 'Création originale · racine') + '</p>' +
      '<p class="label label--sm">' + o.items.length + ' pièces · ' + M.fmt.date(new Date().toISOString()) + '</p></div></div>' +
      '<label class="fb-pubs__cap"><span class="label label--sm">Légende</span><textarea maxlength="140" rows="2" placeholder="Une phrase. Ce que la prochaine génération doit savoir." data-cap></textarea><span class="label label--sm fb-pubs__cnt" data-cnt>0/140</span></label>' +
      '<p class="label label--sm">Univers principal</p><div class="chips fb-pubs__uni" data-uni role="radiogroup" aria-label="Univers principal">' +
      unis.map(function (u) { var x = D.universe(u); return '<button class="chip" type="button" role="radio" data-u="' + u + '" aria-pressed="' + (u === style) + '" aria-checked="' + (u === style) + '">' + M.h(x ? x.label : u) + '</button>'; }).join('') + '</div>' +
      '<table class="nomen fb-pubs__nomen"><thead><tr><th>N°</th><th>Pièce</th><th>Famille</th><th>Origine</th></tr></thead><tbody>' + rows + '</tbody></table>' +
      '<p class="label label--sm fb-pubs__note">' + (par ? 'Tu gardes 1 pièce, tu changes tout le reste : la lignée ' + M.h(code) + ' passe en G' + gen + '.' : 'Ta tenue devient la racine G0 d’une nouvelle lignée. Les autres pourront la muter.') + '</p>' +
      '</div>';
    var foot = '<button class="btn btn--primary btn--block btn--lg" type="button" data-go-pub>Publier en G' + gen + M.icon('arrowR', { size: 18 }) + '</button>';
    M.sheet({
      title: 'Publier', label: 'Publier la tenue', body: body, foot: foot,
      onOpen: function (sh) {
        var cap = sh.querySelector('[data-cap]'), cnt = sh.querySelector('[data-cnt]');
        cap.addEventListener('input', function () { cnt.textContent = cap.value.length + '/140'; });
        sh.addEventListener('click', function (e) {
          var u = e.target.closest('[data-u]');
          if (u) { style = u.getAttribute('data-u'); sh.querySelectorAll('[data-u]').forEach(function (x) { var on = x === u; x.setAttribute('aria-pressed', on); x.setAttribute('aria-checked', on); }); return; }
          if (e.target.closest('[data-go-pub]')) doPublish(code, style, cap.value.trim());
        });
      }
    });
  }
  function doPublish(code, style, caption) {
    var par = parentOutfit();
    var base = asOutfit();
    var me = D.me || { city: 'Lyon', country: 'FR' };
    var o = { id: 'u_' + Date.now(), code: code, gen: base.gen, parent: par ? par.id : null, author: 'toi', city: me.city, country: me.country,
      date: new Date().toISOString().slice(0, 10), style: style || dominantUniverse() || 'streetwear', items: base.items,
      caption: caption || (par ? 'Mutation G' + base.gen + '.' : 'Nouvelle racine.'), likes: 0, saves: 0, children: 0, floor: S.floor,
      mode: par ? 'lineage' : 'original', demo: true };
    o.inherited = D.computeInherited(o);
    var v = D.validate(o);
    if (!v.ok) { M.toast('Refusé : ' + v.errors[0], { tone: 'err' }); return; }
    M.set('published', (M.state.published || []).concat([o]));
    if (S.draftId) M.set('drafts', (M.state.drafts || []).filter(function (x) { return x.id !== S.draftId; }));
    M.flash(); M.haptic(30);
    M.sheet.close();
    S = fresh();
    draw();
    M.addXp(par ? 40 : 30, par ? 'Mutation publiée' : 'Tenue publiée');
    setTimeout(function () { birth(o); }, M.reducedMotion() ? 0 : 340);
  }
  function birth(o) {
    var body = '<div class="fb-birth">' +
      '<p class="label label--acc">' + M.h(o.code) + ' · ' + (o.parent ? 'nouvelle génération' : 'nouvelle lignée') + '</p>' +
      '<p class="fb-birth__g">G' + (o.gen === 0 ? '<span class="fb-zero">0</span>' : o.gen) + '</p><p class="fb-birth__t">est née.</p>' +
      '<div class="fb-birth__card">' + M.renderOutfit(o, { mode: 'card' }) + '</div>' +
      '<p class="t-ed fb-birth__cap">« ' + M.h(o.caption) + ' »</p>' +
      '<p class="label label--sm">Enregistrée dans ton labo · ' + M.h(D.label) + '</p></div>';
    var foot = '<button class="btn btn--primary" type="button" data-fb-share style="flex:1.2">' + M.icon('share', { size: 18 }) + 'Partager</button>' +
      '<button class="btn btn--secondary" type="button" data-go="lineage" data-params=\'' + M.h(JSON.stringify({ id: o.id })) + '\' style="flex:1">' + M.icon('tree', { size: 18 }) + 'Voir l’arbre</button>';
    M.sheet({ title: 'Publié', label: 'Tenue publiée', body: body, foot: foot, onOpen: function (sh) {
      var b = sh.querySelector('[data-fb-share]');
      if (b) b.addEventListener('click', function () {
        M.sheet.close();
        setTimeout(function () {
          if (!M._fcShare) return;
          M._fcShare({ title: 'Partager', label: 'Partager ma tenue', outfit: o, kicker: (o.parent ? 'Mutation · ' : 'Nouvelle lignée · ') + o.code, big: 'G' + o.gen,
            sub: o.caption || (o.parent ? 'J’ai gardé une pièce et changé le reste.' : 'À vous de la muter.'), link: 'mutation.app/t/' + o.code.toLowerCase() + '-' + String(o.id).slice(-4) });
        }, 360);
      });
    } });
  }

  /* ------------------------------------------------------------------ écran */
  M.screen('create', {
    title: 'Fit Builder', nav: 'create', tabbar: false, scroll: false,
    render: render,
    mount: function (el) {
      root = el.querySelector('[data-fb]');
      var cv = root.querySelector('[data-canvas]');
      var h = { down: onDown, move: onMove, up: onUp };
      cv.addEventListener('pointerdown', h.down);
      cv.addEventListener('pointermove', h.move);
      cv.addEventListener('pointerup', h.up);
      cv.addEventListener('pointercancel', h.up);
      cv.addEventListener('lostpointercapture', function (e) { if (ptrs[e.pointerId]) h.up(e); });
      root.addEventListener('click', onClick);
      document.addEventListener('keydown', onKey);
      window.addEventListener('resize', size);
      offs = [function () { document.removeEventListener('keydown', onKey); window.removeEventListener('resize', size); }];
      size();
      draw();
      if (pendingAdd) { var p = pendingAdd; pendingAdd = null; if (ids().indexOf(p) < 0) addPiece(p); }
      // la taille réelle n'est connue qu'après la mise en page (polices, transition)
      requestAnimationFrame(size);
    },
    unmount: function () {
      offs.forEach(function (f) { f(); }); offs = [];
      ptrs = {}; gest = null; root = null;
    }
  });

  /* API de test / intégration (lecture seule + ajout) */
  M.builder = {
    state: function () { return S; },
    add: function (id) { if (!S) S = fresh(); if (root) return addPiece(id); pendingAdd = id; return true; },
    reset: function () { S = fresh(); if (root) draw(); }
  };
})();
