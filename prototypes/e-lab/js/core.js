/* ==========================================================================
   MUTATION — AFTERHOURS LAB · js/core.js  (propriété : FRONT-CORE)
   Objet global M : routeur hash simple, registre d'écrans, store persisté,
   utilitaires (h, haptic, toast, sheet, fmt, flash), rendu de tenue au flash.
   Scripts classiques uniquement (pas de modules ES) : fonctionne en file:// et en iframe sandboxé.
   Voir prototypes/e-lab/CONTRACT.md.
   ========================================================================== */
(function () {
  'use strict';

  var M = window.M = window.M || {};
  var RM = window.matchMedia ? window.matchMedia('(prefers-reduced-motion: reduce)') : { matches: false };
  M.reducedMotion = function () { return !!RM.matches; };

  /* ------------------------------------------------------------------ utilitaires */
  var ESC = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };
  /** Échappe une valeur pour insertion HTML. */
  M.h = function (v) { return v == null ? '' : String(v).replace(/[&<>"']/g, function (c) { return ESC[c]; }); };
  M.$ = function (sel, root) { return (root || document).querySelector(sel); };
  M.$$ = function (sel, root) { return Array.prototype.slice.call((root || document).querySelectorAll(sel)); };
  /** Crée un élément depuis une chaîne HTML (premier élément). */
  M.el = function (html) { var t = document.createElement('template'); t.innerHTML = String(html).trim(); return t.content.firstElementChild; };
  /** Hash déterministe d'une chaîne → entier positif. */
  M.hash = function (s) { var x = 2166136261; s = String(s); for (var i = 0; i < s.length; i++) { x ^= s.charCodeAt(i); x = Math.imul(x, 16777619); } return x >>> 0; };
  M.clamp = function (v, a, b) { return Math.max(a, Math.min(b, v)); };

  M.haptic = function (ms) {
    if (M.state && M.state.prefs && M.state.prefs.haptics === false) return;
    try { if (navigator.vibrate) navigator.vibrate(ms == null ? 10 : ms); } catch (e) { /* non supporté */ }
  };

  /* nombres FR : espace fine insécable pour les milliers, virgule décimale */
  var NNBSP = '\u202F';
  function grp(n) { return String(n).replace(/\B(?=(\d{3})+(?!\d))/g, NNBSP); }
  /** M.fmt(2400) → "2,4 k" ; M.fmt(1284) → "1,3 k" ; M.fmt(312) → "312" ; M.fmt(1250000) → "1,3 M". */
  M.fmt = function (n) {
    n = Number(n) || 0;
    var a = Math.abs(n);
    if (a < 1000) return String(Math.round(n));
    if (a < 1e6) return (n / 1000).toFixed(a < 1e4 ? 1 : 0).replace('.', ',').replace(',0', '') + NNBSP + 'k';
    return (n / 1e6).toFixed(1).replace('.', ',').replace(',0', '') + NNBSP + 'M';
  };
  /** M.fmt.int(1284) → "1 284" (entier complet). */
  M.fmt.int = function (n) { return grp(Math.round(Number(n) || 0)); };
  /** M.fmt.pct(0.62) → "62 %". */
  M.fmt.pct = function (r) { return Math.round((Number(r) || 0) * 100) + NNBSP + '%'; };
  /** M.fmt.price(85) → "85 €". */
  M.fmt.price = function (n) { return grp(Math.round(n)) + NNBSP + '€'; };
  /** M.fmt.date('2026-11-02') → "2 nov. 2026" ; M.fmt.date(iso, 'short') → "02.11.26" (style étiquette). */
  var MOIS = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
  M.fmt.date = function (iso, style) {
    var d = new Date(iso); if (isNaN(d)) return '';
    if (style === 'short') return [d.getDate(), d.getMonth() + 1, d.getFullYear() % 100].map(function (v) { return String(v).padStart(2, '0'); }).join('.');
    return d.getDate() + ' ' + MOIS[d.getMonth()] + ' ' + d.getFullYear();
  };
  /** M.fmt.clock(63720) → "17:42:00". */
  M.fmt.clock = function (sec) { sec = Math.max(0, Math.floor(sec)); return [Math.floor(sec / 3600), Math.floor(sec % 3600 / 60), sec % 60].map(function (v) { return String(v).padStart(2, '0'); }).join(':'); };
  /** M.fmt.gen(3) → "G3". */
  M.fmt.gen = function (g) { return 'G' + g; };
  /** M.fmt.circled(1) → "①" (1–20). */
  M.fmt.circled = function (i) { return i >= 1 && i <= 20 ? String.fromCharCode(0x2460 + i - 1) : '(' + i + ')'; };

  /* ------------------------------------------------------------------ store */
  var KEY = 'mutation.elab.v1';
  var DEFAULTS = {
    onboarded: false,
    styles: [],            // univers choisis à l'onboarding (ids de M.data.universes)
    likes: {},             // { outfitId: true }
    saves: {},             // { outfitId: true }  (tenues enregistrées)
    savedPieces: {},       // { pieceId: true }
    follows: {},           // { handle: true }
    published: [],         // tenues créées par l'utilisateur (objets tenue complets, voir CONTRACT)
    drafts: [],            // brouillons du Fit Builder
    votes: {},             // { battleId: 'a'|'b' }
    duel: { done: 0, agree: 0, history: [] },
    guess: { best: 0, played: 0 },
    xp: 0,
    prefs: { haptics: true, flash: true }
  };
  function clone(o) { return JSON.parse(JSON.stringify(o)); }
  function load() {
    var s = clone(DEFAULTS);
    try {
      var raw = window.localStorage && localStorage.getItem(KEY);
      if (raw) { var p = JSON.parse(raw); for (var k in p) if (Object.prototype.hasOwnProperty.call(p, k)) s[k] = p[k]; }
    } catch (e) { /* stockage indisponible (iframe sandboxé) : mémoire seule */ }
    return s;
  }
  M.state = load();
  var listeners = {};
  function persist() { try { localStorage.setItem(KEY, JSON.stringify(M.state)); } catch (e) { /* ignoré */ } }
  function emit(key, val) {
    (listeners[key] || []).slice().forEach(function (fn) { try { fn(val, key); } catch (e) { console.warn('[M.on]', key, e); } });
    (listeners['*'] || []).slice().forEach(function (fn) { try { fn(val, key); } catch (e) { console.warn('[M.on *]', e); } });
  }
  /** M.set('xp', 140) ou M.set({xp:140, onboarded:true}) — persiste et notifie. */
  M.set = function (key, val) {
    if (key && typeof key === 'object') { Object.keys(key).forEach(function (k) { M.state[k] = key[k]; }); persist(); Object.keys(key).forEach(function (k) { emit(k, key[k]); }); return; }
    M.state[key] = val; persist(); emit(key, val);
  };
  /** M.on('likes', fn) → renvoie une fonction de désabonnement. '*' = tout. */
  M.on = function (key, fn) {
    (listeners[key] = listeners[key] || []).push(fn);
    return function () { listeners[key] = (listeners[key] || []).filter(function (f) { return f !== fn; }); };
  };
  /** Bascule une entrée d'une table {id:true} (likes, saves, follows, savedPieces). Renvoie le nouvel état booléen. */
  M.toggle = function (mapKey, id) {
    var m = Object.assign({}, M.state[mapKey] || {});
    if (m[id]) delete m[id]; else m[id] = true;
    M.set(mapKey, m);
    return !!m[id];
  };
  M.has = function (mapKey, id) { return !!(M.state[mapKey] && M.state[mapKey][id]); };
  /** Ajoute de l'XP (toast optionnel). */
  M.addXp = function (n, reason) { M.set('xp', (M.state.xp || 0) + n); if (reason) M.toast('+' + n + ' XP · ' + reason, { tone: 'acc', ms: 1600 }); };
  /**
   * Identité de l'utilisateur courant : le pseudo choisi à l'onboarding (M.state.prefs.me.handle) signe ses tenues partout.
   * M.me() → { handle:'lucas.test', initials:'LU', name, city, me:true, … } (repli : 'toi').
   */
  M.me = function () {
    var base = (M.data && M.data.me) || { handle: 'toi', initials: 'TO' };
    var pm = (M.state.prefs && M.state.prefs.me) || {};
    var handle = String(pm.handle || base.handle || 'toi').replace(/^@/, '');
    var seg = handle.split(/[^a-zA-Z0-9]+/).filter(Boolean);   // lucas.test → LT ; nadia → NA
    var ini = (seg.length > 1 ? seg[0].charAt(0) + seg[1].charAt(0) : (seg[0] || 'to').slice(0, 2)).toUpperCase();
    return Object.assign({}, base, { handle: handle, initials: ini, city: pm.city || base.city || '', me: true, key: 'toi' });
  };
  /** true si ce pseudo / cette clé d'auteur désigne l'utilisateur courant ('toi' ou son pseudo). */
  M.isMe = function (handle) { return handle === 'toi' || (!!handle && handle === M.me().handle); };
  /** Utilisateur d'un auteur de tenue, l'auteur 'toi' résolu vers M.me(). */
  M.userOf = function (handle) {
    if (M.isMe(handle)) return M.me();
    return (M.data && M.data.user(handle)) || { handle: handle, initials: String(handle || '?').replace(/[^a-z0-9]/gi, '').slice(0, 2).toUpperCase() };
  };

  /* Daily Drop : une seule horloge pour tout le prototype. Le Drop du jour ferme à minuit (heure locale). */
  var DROP_END = (function () { var d = new Date(); d.setHours(24, 0, 0, 0); return d.getTime(); })();
  /** Secondes restantes avant la fermeture du Daily Drop (même valeur sur tous les écrans). */
  M.dropRemaining = function () { return Math.max(0, Math.round((DROP_END - Date.now()) / 1000)); };
  /** Date ISO (AAAA-MM-JJ) du Drop du jour = aujourd'hui. */
  M.dropDate = function () { var d = new Date(); return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0'); };

  /** Remet le prototype à zéro (utile pour les tests). */
  M.reset = function () { try { localStorage.removeItem(KEY); } catch (e) { } M.state = clone(DEFAULTS); emit('*', null); };

  /* ------------------------------------------------------------------ registre d'écrans + routeur */
  M.screens = {};
  /**
   * M.screen('feed', { title, nav:'feed'|'explore'|'create'|'arena'|'profile'|null, tabbar:true|false,
   *                    scroll:true|false, render(params) -> HTMLElement|string, mount(el, params), unmount(el) })
   */
  M.screen = function (name, def) { def.name = name; M.screens[name] = def; return def; };

  var host, phone, current = null;   // current = { name, params, el, def }
  M.stack = [];                       // pile d'historique [{name, params}]
  M.params = {};                      // derniers paramètres par route
  M.current = function () { return current; };

  function routeFromHash() { var h = (location.hash || '').replace(/^#/, ''); return h && M.screens[h] ? h : null; }
  function defaultRoute() { return M.state.onboarded ? 'feed' : 'onboarding'; }

  /** Navigue vers une route. params = objet en mémoire (jamais dans le hash). opts.replace, opts.dir ('push'|'back'|'tab'|'up'). */
  M.go = function (name, params, opts) {
    opts = opts || {};
    if (!M.screens[name]) { console.warn('[M.go] route inconnue :', name); name = 'feed'; }
    var def = M.screens[name];
    params = params || {};
    var dir = opts.dir;
    if (!dir) {
      if (current && def.nav && def.tabbar !== false && current.def.nav !== def.nav && isTabRoot(name)) dir = 'tab';
      else dir = def.tabbar === false ? 'up' : 'push';
    }
    if (dir === 'tab') M.stack = [];               // un onglet repart d'une pile neuve
    if (opts.replace && M.stack.length) M.stack.pop();
    M.stack.push({ name: name, params: params });
    M.params[name] = params;
    show(name, params, dir);
    setHash(name);
  };
  /** Revient à l'écran précédent (ou à l'onglet de l'écran courant / au feed). */
  M.back = function () {
    if (M.stack.length > 1) {
      M.stack.pop();
      var prev = M.stack[M.stack.length - 1];
      M.params[prev.name] = prev.params;
      show(prev.name, prev.params, 'back');
      setHash(prev.name);
    } else {
      var fallback = (current && current.def.nav && current.def.nav !== current.name && M.screens[current.def.nav]) ? current.def.nav : 'feed';
      M.stack = [];
      M.go(fallback, {}, { dir: 'back' });
    }
  };
  /** Rafraîchit l'écran courant (même params), sans transition. */
  M.refresh = function () { if (current) show(current.name, current.params, 'none'); };
  function isTabRoot(name) { return ['feed', 'explore', 'create', 'arena', 'profile'].indexOf(name) >= 0; }

  var settingHash = false;
  function setHash(name) {
    if (('#' + name) === location.hash) return;
    settingHash = true;
    try { location.hash = name; } catch (e) { /* ignoré */ }
    setTimeout(function () { settingHash = false; }, 0);
  }
  function onHash() {
    if (settingHash) return;
    var name = routeFromHash(); if (!name) return;
    if (current && name === current.name) return;
    // bouton « retour » du navigateur → si c'est l'écran précédent de la pile, c'est un retour
    var prev = M.stack[M.stack.length - 2];
    if (prev && prev.name === name) { M.stack.pop(); M.params[name] = prev.params; show(name, prev.params, 'back'); return; }
    // lien externe (légende, saisie) : pas de paramètres → l'écran prend sa donnée de démo par défaut
    M.go(name, {}, {});
  }

  function show(name, params, dir) {
    var def = M.screens[name];
    var old = current;
    var _tl = M.$('.toast-layer'); if (_tl) _tl.innerHTML = '';
    if (old) { try { old.def.unmount && old.def.unmount(old.el); } catch (e) { console.error('[unmount ' + old.name + ']', e); } }
    closeSheetNow();
    var el = document.createElement('section');
    el.className = 'scr' + (def.scroll ? ' is-scroll' : '');
    el.setAttribute('data-screen', name);
    el.setAttribute('aria-label', def.title || name);
    var out;
    try { out = def.render ? def.render(params || {}) : ''; }
    catch (e) { console.error('[render ' + name + ']', e); out = '<div class="scr-pad"><p class="label label--red">Erreur de rendu : ' + M.h(e.message) + '</p></div>'; }
    if (typeof out === 'string') el.innerHTML = out; else if (out) el.appendChild(out);
    host.appendChild(el);
    current = { name: name, params: params || {}, el: el, def: def };
    phone.classList.toggle('no-tabbar', def.tabbar === false);
    phone.className = phone.className.replace(/\broute-\S+/g, '').trim() + ' route-' + name;
    phone.classList.remove('is-scrolled');
    updateTabbar(def.nav);
    document.title = (def.title ? def.title + ' · ' : '') + 'MUTATION — Prototype AFTERHOURS LAB';
    M.$$('.lg-links a').forEach(function (a) { a.setAttribute('aria-current', a.getAttribute('href') === '#' + name ? 'true' : 'false'); });
    var anim = dir !== 'none' && !M.reducedMotion();
    if (old && old.el) {
      var oel = old.el;
      if (anim && dir === 'back') {
        el.classList.add('enter-back'); oel.classList.add('leave-back');
        setTimeout(function () { oel.remove(); }, 330);
      } else if (anim) {
        el.classList.add('enter-' + (dir === 'tab' ? 'tab' : dir === 'up' ? 'up' : 'push'));
        setTimeout(function () { oel.remove(); }, 330);
      } else oel.remove();
    }
    try { def.mount && def.mount(el, params || {}); } catch (e) { console.error('[mount ' + name + ']', e); }
    if (anim) setTimeout(function () { el.classList.remove('enter-push', 'enter-back', 'enter-tab', 'enter-up'); }, 340);
    emit('route', name);
  }

  function onAnyScroll(e) {
    if (!current || !phone) return;
    var t = e.target;
    if (!t || t.nodeType !== 1 || !phone.contains(t)) return;
    if (t !== current.el && !t.hasAttribute('data-sb-scroll')) return;
    phone.classList.toggle('is-scrolled', t.scrollTop > 4);
  }

  function updateTabbar(nav) {
    M.$$('.tabbar [data-nav]').forEach(function (b) {
      if (b.getAttribute('data-nav') === nav) b.setAttribute('aria-current', 'page'); else b.removeAttribute('aria-current');
    });
  }

  /* délégation globale : tout élément [data-go="route"] navigue ; [data-back] revient. */
  function onClick(e) {
    var g = e.target.closest('[data-go]');
    if (g && phone.contains(g)) {
      e.preventDefault();
      var p = {}; var raw = g.getAttribute('data-params');
      if (raw) { try { p = JSON.parse(raw); } catch (err) { console.warn('data-params invalide', raw); } }
      M.haptic(8);
      M.go(g.getAttribute('data-go'), p, g.hasAttribute('data-dir') ? { dir: g.getAttribute('data-dir') } : {});
      return;
    }
    var b = e.target.closest('[data-back]');
    if (b && phone.contains(b)) { e.preventDefault(); M.haptic(8); M.back(); return; }
    var n = e.target.closest('.tabbar [data-nav]');
    if (n) {
      e.preventDefault(); M.haptic(10);
      var route = n.getAttribute('data-nav');
      if (current && current.name === route) { var sc = current.el; if (sc.scrollTo) sc.scrollTo({ top: 0, behavior: M.reducedMotion() ? 'auto' : 'smooth' }); emit('retap', route); return; }
      M.go(route, {}, { dir: 'tab' });
    }
  }

  /* ------------------------------------------------------------------ toast */
  /** M.toast('Enregistré', { tone:'acc'|'err'|null, icon:'✓', action:{label:'Annuler', run:fn}, ms:2400 }) */
  M.toast = function (msg, o) {
    o = o || {};
    var layer = M.$('.toast-layer'); if (!layer) return;
    var t = document.createElement('div');
    t.className = 'toast' + (o.tone ? ' toast--' + o.tone : '');
    t.setAttribute('role', 'status');
    t.innerHTML = (o.icon ? '<span class="toast__ic" aria-hidden="true">' + M.h(o.icon) + '</span>' : '') + '<span>' + M.h(msg) + '</span>' +
      (o.action ? '<button class="toast__act" type="button">' + M.h(o.action.label) + '</button>' : '');
    if (o.action) t.querySelector('.toast__act').addEventListener('click', function () { try { o.action.run(); } finally { kill(); } });
    while (layer.children.length >= 2) layer.firstElementChild.remove();
    layer.appendChild(t);
    var timer = setTimeout(kill, o.ms || (o.tone === 'acc' && !o.action ? 1800 : 2400));
    function kill() { clearTimeout(timer); t.classList.add('is-out'); setTimeout(function () { t.remove(); }, 220); }
    return kill;
  };

  /* ------------------------------------------------------------------ feuille du bas */
  var sheetState = null;
  /**
   * M.sheet({ title, body: string|HTMLElement, foot: string|HTMLElement, label, onClose, onOpen(el) }) → { el, close }
   * Focus piégé dans la feuille, Échap ou tap sur le voile ferme, focus rendu à l'élément d'origine.
   */
  M.sheet = function (o) {
    o = o || {};
    closeSheetNow();
    var layer = M.$('.sheet-layer');
    var prevFocus = document.activeElement;
    layer.innerHTML =
      '<div class="sheet-scrim" data-sheet-close></div>' +
      '<div class="sheet" role="dialog" aria-modal="true" aria-label="' + M.h(o.label || o.title || 'Feuille') + '" tabindex="-1">' +
      '<div class="sheet__grip" aria-hidden="true"></div>' +
      (o.title != null ? '<div class="sheet__head"><h2 class="sheet__title">' + M.h(o.title) + '</h2><button class="ibtn" type="button" data-sheet-close aria-label="Fermer">' + M.icon('close') + '</button></div>' : '') +
      '<div class="sheet__body"></div>' + (o.foot ? '<div class="sheet__foot"></div>' : '') + '</div>';
    var sheet = layer.querySelector('.sheet');
    var body = sheet.querySelector('.sheet__body');
    if (typeof o.body === 'string') body.innerHTML = o.body; else if (o.body) body.appendChild(o.body);
    if (o.foot) { var f = sheet.querySelector('.sheet__foot'); if (typeof o.foot === 'string') f.innerHTML = o.foot; else f.appendChild(o.foot); }
    layer.hidden = false;
    // force reflow pour la transition
    void layer.offsetWidth;
    layer.classList.add('is-open');
    function onKey(e) {
      if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); close(); return; }
      if (e.key === 'Tab') {
        var f = M.$$('button,[href],input,select,textarea,[tabindex]:not([tabindex="-1"])', sheet).filter(function (x) { return !x.disabled && x.offsetParent !== null; });
        if (!f.length) { e.preventDefault(); sheet.focus(); return; }
        var first = f[0], last = f[f.length - 1];
        if (e.shiftKey && (document.activeElement === first || document.activeElement === sheet)) { e.preventDefault(); last.focus(); }
        else if (!e.shiftKey && document.activeElement === last) { e.preventDefault(); first.focus(); }
      }
    }
    function onClk(e) { if (e.target.closest('[data-sheet-close]')) { e.preventDefault(); close(); } }
    document.addEventListener('keydown', onKey, true);
    layer.addEventListener('click', onClk);
    var closed = false;
    function close(silent) {
      if (closed) return; closed = true;
      document.removeEventListener('keydown', onKey, true);
      layer.removeEventListener('click', onClk);
      layer.classList.remove('is-open');
      var done = function () { if (sheetState === st) { layer.innerHTML = ''; layer.hidden = true; sheetState = null; } };
      if (silent || M.reducedMotion()) done(); else setTimeout(done, 330);
      try { if (prevFocus && prevFocus.focus && document.contains(prevFocus)) prevFocus.focus(); } catch (e) { }
      if (o.onClose) try { o.onClose(); } catch (e) { console.error(e); }
    }
    var st = { el: sheet, close: close };
    sheetState = st;
    setTimeout(function () { var first = sheet.querySelector('button:not([data-sheet-close]),[href],input'); (first || sheet).focus(); }, 30);
    if (o.onOpen) try { o.onOpen(sheet); } catch (e) { console.error(e); }
    return st;
  };
  M.sheet.close = function () { if (sheetState) sheetState.close(); };
  M.sheet.isOpen = function () { return !!sheetState; };
  function closeSheetNow() { if (sheetState) sheetState.close(true); }

  /** Flash d'appareil photo plein téléphone (respecte prefs.flash et reduced-motion). */
  M.flash = function () {
    if (M.reducedMotion() || (M.state.prefs && M.state.prefs.flash === false)) return;
    var f = M.$('.camflash'); if (!f) return;
    f.classList.remove('go'); void f.offsetWidth; f.classList.add('go');
  };

  /* ------------------------------------------------------------------ icônes (traits 1.75, angles vifs) */
  var IC = {
    feed: '<path d="M4 4h16v16H4z"/><path d="M4 12h16"/>',
    explore: '<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4.5 4.5"/>',
    create: '<path d="M12 4v16M4 12h16" stroke-width="2.4"/>',
    arena: '<path d="M4 20L14 10M10 20L20 10M15 4h5v5M4 4l6 6"/>',
    profile: '<rect x="8" y="3.5" width="8" height="8"/><path d="M4 20.5c0-4 3.6-6.5 8-6.5s8 2.5 8 6.5"/>',
    back: '<path d="M15 5l-7 7 7 7"/>',
    close: '<path d="M6 6l12 12M18 6L6 18"/>',
    heart: '<path d="M12 20s-7.5-4.6-7.5-10A4.3 4.3 0 0112 7.3 4.3 4.3 0 0119.5 10c0 5.4-7.5 10-7.5 10z"/>',
    save: '<path d="M6 3.5h12v17l-6-4.5-6 4.5z"/>',
    share: '<path d="M12 15V3.5M7.5 8L12 3.5 16.5 8M5 12v8.5h14V12"/>',
    dna: '<path d="M7 3c0 6 10 6 10 12s-10 6-10 6M17 3c0 6-10 6-10 12M8 7h8M8 17h8"/>',
    mutate: '<path d="M8 3.5v6.5l-4 10.5M16 3.5v6.5l4 10.5M8 10h8"/>',
    more: '<circle cx="5" cy="12" r="1.2"/><circle cx="12" cy="12" r="1.2"/><circle cx="19" cy="12" r="1.2"/>',
    check: '<path d="M4.5 12.5l5 5 10-11"/>',
    plus: '<path d="M12 5v14M5 12h14"/>',
    search: '<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4.5 4.5"/>',
    filter: '<path d="M4 6h16M7 12h10M10 18h4"/>',
    bolt: '<path d="M13 3L5 13.5h6L10 21l8-10.5h-6z"/>',
    tree: '<path d="M12 21v-6M12 15L6 9M12 15l6-6M6 9V4M18 9V4"/><rect x="4" y="2" width="4" height="3"/><rect x="16" y="2" width="4" height="3"/>',
    undo: '<path d="M9 14L4 9l5-5"/><path d="M4 9h10a6 6 0 010 12h-3"/>',
    redo: '<path d="M15 14l5-5-5-5"/><path d="M20 9H10a6 6 0 000 12h3"/>',
    lock: '<rect x="5" y="10.5" width="14" height="10"/><path d="M8 10.5V7a4 4 0 018 0v3.5"/>',
    trash: '<path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13"/>',
    shuffle: '<path d="M4 7h3.5l9 10H20M4 17h3.5l2.2-2.4M14.3 9.4L16.5 7H20M17.5 4.5L20 7l-2.5 2.5M17.5 14.5L20 17l-2.5 2.5"/>',
    timer: '<circle cx="12" cy="13.5" r="7"/><path d="M12 9.5v4l2.5 2M9.5 3h5"/>',
    pin: '<path d="M12 21s-6.5-6.2-6.5-11A6.5 6.5 0 0112 3.5 6.5 6.5 0 0118.5 10c0 4.8-6.5 11-6.5 11z"/><circle cx="12" cy="10" r="2.2"/>',
    copy: '<rect x="8" y="8" width="12" height="12"/><path d="M16 8V4H4v12h4"/>',
    flag: '<path d="M5 21V4M5 4h12l-2.5 4L17 12H5"/>',
    settings: '<circle cx="12" cy="12" r="3"/><path d="M12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3M5.3 5.3l2.1 2.1M16.6 16.6l2.1 2.1M5.3 18.7l2.1-2.1M16.6 7.4l2.1-2.1"/>',
    bell: '<path d="M6 16.5V11a6 6 0 0112 0v5.5l1.5 2H4.5z"/><path d="M10 21h4"/>',
    eye: '<path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12z"/><circle cx="12" cy="12" r="2.8"/>',
    arrowR: '<path d="M5 12h14M13 6l6 6-6 6"/>',
    arrowL: '<path d="M19 12H5M11 6l-6 6 6 6"/>',
    swap: '<path d="M7 4L3.5 7.5 7 11M3.5 7.5H20M17 13l3.5 3.5L17 20M20.5 16.5H4"/>',
    crown: '<path d="M3.5 18.5h17M4.5 16L3 7l5.5 4L12 4.5 15.5 11 21 7l-1.5 9z"/>'
  };
  /** M.icon('heart', {fill:true, size:24}) → <svg> en chaîne. */
  M.icon = function (name, o) {
    o = o || {};
    var s = o.size || 24;
    return '<svg viewBox="0 0 24 24" width="' + s + '" height="' + s + '" fill="' + (o.fill ? 'currentColor' : 'none') + '" stroke="currentColor" stroke-width="' + (o.stroke || 1.75) + '" stroke-linecap="square" stroke-linejoin="miter" aria-hidden="true" focusable="false">' + (IC[name] || IC.more) + '</svg>';
  };
  M.icons = IC;

  /* ------------------------------------------------------------------ composants HTML partagés */
  /** Croix de repérage aux 4 coins : M.regs('photo') pour une zone photo. */
  M.regs = function (variant) { return '<span class="regs' + (variant ? ' regs--' + variant : '') + '" aria-hidden="true"><i></i><i></i><i></i><i></i></span>'; };
  /** Tampon pièce héritée : M.inhTag(1, 2) → ① HÉRITÉE · G2 */
  M.inhTag = function (n, gen, solid) { return '<span class="inh-tag' + (solid ? ' inh-tag--solid' : '') + '"><b aria-hidden="true">' + (n || 1) + '</b>HÉRITÉE' + (gen != null ? ' · G' + gen : '') + '</span>'; };
  /** Avatar carré : M.avatar(user, 'sm'|'lg'|'') */
  M.avatar = function (u, size) {
    if (typeof u === 'string') u = M.userOf(u);
    else if (u && (u.me || u.handle === 'toi')) u = Object.assign({}, u, { initials: M.me().initials });
    return '<span class="avatar' + (size ? ' avatar--' + size : '') + (u.official ? ' avatar--acc' : '') + '" aria-hidden="true">' + M.h(u.initials || (u.handle || '?').slice(0, 2)) + '</span>';
  };
  /** Squelette de chargement simple. */
  M.skeleton = function (lines) { var s = ''; for (var i = 0; i < (lines || 3); i++) s += '<div class="skel skel--line" style="width:' + (90 - i * 17) + '%"></div>'; return s; };
  /** État vide : M.empty({k:'AUCUN SPÉCIMEN', t:'Rien ici', p:'…', cta:'<button…>'}) */
  M.empty = function (o) { return '<div class="empty">' + (o.k ? '<p class="empty__k">' + M.h(o.k) + '</p>' : '') + '<p class="empty__t">' + M.h(o.t || '') + '</p>' + (o.p ? '<p class="empty__p">' + M.h(o.p) + '</p>' : '') + (o.cta || '') + '</div>'; };
  /** En-tête d'écran standard avec retour. */
  M.topbar = function (title, o) { o = o || {}; return '<header class="topbar' + (o.clear ? ' topbar--clear' : '') + '">' + (o.noBack ? '<span style="width:8px"></span>' : '<button class="ibtn" type="button" data-back aria-label="Retour">' + M.icon('back') + '</button>') + '<h1 class="topbar__title">' + M.h(title) + '</h1>' + (o.right || '') + '</header>'; };

  /* ------------------------------------------------------------------ rendu de tenue au flash */
  // Placeholders (silhouettes) par famille / catégorie, si le visuel n'existe pas encore.
  var PH = {
    haut: '<path d="M200 120l-90 40-40 110 60 25 25-55v240h290V240l25 55 60-25-40-110-90-40c-10 30-40 50-80 50s-70-20-80-50z"/>',
    couche: '<path d="M200 110l-95 40-45 290 70 10 20-150v190h300V290l20 150 70-10-45-290-95-40-50 60h-100z"/><path d="M300 170v310" stroke="#080808" stroke-width="6" fill="none"/>',
    bas: '<path d="M175 90h250l35 410h-110l-50-300-50 300h-110z"/>',
    chaussures: '<path d="M90 380c0-50 20-90 60-110 30-15 80-40 110-90l60 10c20 50 60 80 130 100 60 15 70 50 70 90v30H90z"/>',
    secondaire: '<path d="M140 330c0-90 70-160 160-160s160 70 160 160v20H140z"/><path d="M110 350h380v28H110z"/>'
  };
  var PH_CAT = {
    lunettes: '<circle cx="210" cy="300" r="70"/><circle cx="390" cy="300" r="70"/><path d="M280 300h40" stroke-width="16" stroke="currentColor"/>',
    sac: '<path d="M170 230h260l20 250H150z"/><path d="M220 230c0-60 30-90 80-90s80 30 80 90" fill="none" stroke="currentColor" stroke-width="18"/>',
    bijoux: '<path d="M170 170c0 140 60 230 130 230s130-90 130-230" fill="none" stroke="currentColor" stroke-width="18" stroke-dasharray="22 10"/>',
    bonnet: '<path d="M160 380c0-120 60-200 140-200s140 80 140 200z"/><path d="M150 380h300v60H150z"/>',
    accessoire: '<path d="M150 260h300v80H150z"/>'
  };
  var phColor = { haut: '#6f6f69', couche: '#5d5f63', bas: '#58564f', chaussures: '#77776f', secondaire: '#4c4c48' };

  function piecePlaceholder(p) {
    var path = (p && PH_CAT[p.cat]) || PH[(p && p.family) || 'haut'] || PH.haut;
    var col = (p && p.hex) || phColor[(p && p.family) || 'haut'];
    return '<div class="pc-ph" role="img" aria-label="' + M.h(p ? p.name : 'Pièce') + '"><svg viewBox="0 0 600 600" fill="' + M.h(col) + '" style="color:' + M.h(col) + '">' + path + '</svg><span>' + M.h(p ? p.name : 'Pièce') + '</span></div>';
  }
  M.piecePlaceholder = piecePlaceholder;

  /** true si le visuel de la pièce existe (manifeste js/assets.js tenu par l'agent visuels). */
  M.hasArt = function (id) { var a = M.assets; return a === 'all' || (Array.isArray(a) && a.indexOf(id) >= 0); };

  /** Visuel seul d'une pièce (img ou placeholder) : M.pieceImg('hoodie_grey') */
  M.pieceImg = function (id, o) {
    o = o || {};
    var p = M.data && M.data.piece(id);
    if (!p) return piecePlaceholder(null);
    if (!M.hasArt(id)) return piecePlaceholder(p);
    return '<img src="' + M.h(p.img) + '" alt="' + (o.decorative ? '' : M.h(p.name)) + '" data-piece="' + M.h(id) + '" draggable="false" loading="' + (o.eager ? 'eager' : 'lazy') + '" decoding="async">';
  };
  // Filet de sécurité : si une image de pièce manque malgré le manifeste, remplacement par le placeholder.
  document.addEventListener('error', function (e) {
    var t = e.target;
    if (t && t.tagName === 'IMG' && t.getAttribute('data-piece')) {
      var p = M.data && M.data.piece(t.getAttribute('data-piece'));
      var ph = M.el(piecePlaceholder(p));
      if (t.parentNode) t.parentNode.replaceChild(ph, t);
    }
  }, true);

  // Gabarit de flat lay par défaut (en % de la scène). Chaque emplacement : x, y (coin haut-gauche), w (largeur), r (rotation).
  var SLOTS = {
    couche: [{ x: 2, y: 0, w: 58, r: -4 }, { x: 40, y: 4, w: 52, r: 5 }],
    haut: [{ x: 38, y: 4, w: 56, r: 4 }, { x: 4, y: 8, w: 50, r: -6 }],
    hautSeul: [{ x: 16, y: 0, w: 64, r: -2 }, { x: 46, y: 6, w: 48, r: 6 }],
    bas: [{ x: 20, y: 34, w: 54, r: 2 }, { x: 52, y: 38, w: 44, r: -5 }],
    chaussures: [{ x: 46, y: 66, w: 50, r: -8 }, { x: 2, y: 72, w: 42, r: 10 }],
    secondaire: [{ x: 0, y: 52, w: 26, r: -10 }, { x: 74, y: 44, w: 24, r: 12 }, { x: 4, y: 78, w: 24, r: 6 }, { x: 76, y: 0, w: 22, r: -6 }]
  };
  /** Calcule une disposition par défaut pour une liste d'ids de pièces → [{p,x,y,w,r,z}]. */
  M.layoutOutfit = function (ids) {
    var used = { couche: 0, haut: 0, bas: 0, chaussures: 0, secondaire: 0 };
    var hasOuter = ids.some(function (id) { var p = M.data.piece(id); return p && p.family === 'couche'; });
    var zf = { couche: 1, haut: 2, bas: 3, chaussures: 5, secondaire: 6 };
    return ids.map(function (id) {
      var p = M.data.piece(id) || { family: 'secondaire' };
      var fam = p.family;
      var list = fam === 'haut' && !hasOuter ? SLOTS.hautSeul : SLOTS[fam];
      var s = list[used[fam] % list.length]; used[fam]++;
      var jit = (M.hash(id) % 5) - 2;
      return { p: id, x: s.x, y: s.y, w: s.w, r: s.r + jit, z: zf[fam] + (used[fam] - 1) };
    });
  };

  /**
   * M.renderOutfit(outfit, { mode:'flatlay'|'card'|'thumb', highlightInherited:true, regs:true, full:false, floor:'asphalt'|'concrete'|'paper', cls:'' })
   * → chaîne HTML <div class="fit …"> avec sol au flash, pièces (img), vignettage, grain, croix de repérage.
   * outfit.items : ids de pièces, ou objets {p,x,y,w,r,z} (disposition libre du Fit Builder).
   * La pièce héritée (outfit.inherited) reçoit le pointillé vert + ① HÉRITÉE · G<origine>.
   */
  M.renderOutfit = function (outfit, o) {
    o = o || {};
    var mode = o.mode || 'card';
    var hi = o.highlightInherited !== false;
    var items = (outfit.items || []);
    var layout = items.length && typeof items[0] === 'object' ? items : M.layoutOutfit(items);
    var inh = hi && outfit.inherited ? outfit.inherited : null;
    var inhInfo = inh && M.data.inheritance ? M.data.inheritance(outfit) : null;
    var floor = o.floor || outfit.floor || 'asphalt';
    var html = '<div class="fit fit--' + mode + (floor !== 'asphalt' ? ' fit--' + floor : '') + (o.full ? ' fit--full' : '') + (o.cls ? ' ' + o.cls : '') + '" data-outfit="' + M.h(outfit.id || '') + '">';
    html += '<div class="fit__stage">';
    layout.forEach(function (it) {
      var isInh = inh && it.p === inh;
      html += '<figure class="pc' + (isInh ? ' is-inh' : '') + '" data-piece="' + M.h(it.p) + '" style="left:' + it.x + '%;top:' + it.y + '%;width:' + it.w + '%;--r:' + (it.r || 0) + 'deg;--z:' + (it.z || 1) + '">' +
        M.pieceImg(it.p, { eager: mode === 'flatlay' }) +
        (isInh ? M.inhTag(1, inhInfo ? inhInfo.originGen : null) : '') + '</figure>';
    });
    html += '</div><div class="fit__hot"></div><div class="fit__vig"></div><div class="fit__grain"></div>';
    if (o.regs !== false && mode !== 'thumb') html += M.regs('photo');
    html += '</div>';
    return html;
  };

  /* ------------------------------------------------------------------ textures de sol au flash (data URI SVG) */
  function tile(size, inner) { return 'url("data:image/svg+xml;utf8,' + encodeURIComponent("<svg xmlns='http://www.w3.org/2000/svg' width='" + size + "' height='" + size + "'>" + inner + '</svg>') + '")'; }
  function installTextures() {
    var R = document.documentElement.style;
    R.setProperty('--floor-asphalt', tile(220,
      "<filter id='a' x='0' y='0'><feTurbulence type='fractalNoise' baseFrequency='.82' numOctaves='3' seed='4' stitchTiles='stitch'/><feColorMatrix values='0 0 0 0 .52  0 0 0 0 .52  0 0 0 0 .5  1.05 0 0 0 -.46'/></filter>" +
      "<filter id='b' x='0' y='0'><feTurbulence type='fractalNoise' baseFrequency='1.3' numOctaves='1' seed='8' stitchTiles='stitch'/><feColorMatrix values='0 0 0 0 .86  0 0 0 0 .85  0 0 0 0 .82  9 0 0 0 -6.4'/></filter>" +
      "<filter id='c' x='0' y='0'><feTurbulence type='fractalNoise' baseFrequency='1.1' numOctaves='1' seed='2' stitchTiles='stitch'/><feColorMatrix values='0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 9 0 0 -6'/></filter>" +
      "<rect width='220' height='220' filter='url(#a)'/><rect width='220' height='220' filter='url(#c)' opacity='.8'/><rect width='220' height='220' filter='url(#b)' opacity='.55'/>"));
    R.setProperty('--floor-concrete', tile(600,
      "<filter id='a' x='0' y='0'><feTurbulence type='fractalNoise' baseFrequency='.006' numOctaves='3' seed='6' stitchTiles='stitch'/><feColorMatrix values='0 0 0 0 .6  0 0 0 0 .59  0 0 0 0 .56  .9 0 0 0 -.34'/></filter>" +
      "<filter id='b' x='0' y='0'><feTurbulence type='fractalNoise' baseFrequency='.9' numOctaves='2' seed='3' stitchTiles='stitch'/><feColorMatrix values='0 0 0 0 .1  0 0 0 0 .1  0 0 0 0 .1  1.1 0 0 0 -.42'/></filter>" +
      "<rect width='600' height='600' filter='url(#a)'/><rect width='600' height='600' filter='url(#b)'/>"));
    R.setProperty('--floor-paper', tile(240,
      "<filter id='a' x='0' y='0'><feTurbulence type='fractalNoise' baseFrequency='.7' numOctaves='2' seed='9' stitchTiles='stitch'/><feColorMatrix values='0 0 0 0 .3  0 0 0 0 .29  0 0 0 0 .26  .5 0 0 0 -.15'/></filter><rect width='240' height='240' filter='url(#a)'/>"));
    R.setProperty('--grain', tile(256,
      "<filter id='g' x='0' y='0'><feTurbulence type='fractalNoise' baseFrequency='.95' numOctaves='2' seed='21' stitchTiles='stitch'/><feColorMatrix type='saturate' values='0'/><feComponentTransfer><feFuncA type='linear' slope='0' intercept='.6'/></feComponentTransfer></filter><rect width='256' height='256' filter='url(#g)'/>"));
  }

  /* ------------------------------------------------------------------ coquille : échelle, horloge, démarrage */
  M.scale = 1;   // facteur d'échelle du téléphone sur desktop (diviser les deltas clientX/Y par M.scale pour le drag)
  function fit() {
    var small = window.innerWidth <= 500;
    var k = small ? 1 : Math.min(1, (window.innerHeight - 40) / 915);
    M.scale = k;
    document.documentElement.style.setProperty('--k', k.toFixed(4));
  }
  function clock() {
    var el = M.$('[data-clock]'); if (!el) return;
    var d = new Date(); el.textContent = String(d.getHours()).padStart(2, '0') + ':' + String(d.getMinutes()).padStart(2, '0');
  }

  M.start = function () {
    phone = M.$('.phone'); host = M.$('.screen-host');
    installTextures(); fit(); clock();
    setInterval(clock, 15000);
    window.addEventListener('resize', fit);
    window.addEventListener('hashchange', onHash);
    // barre d'état opaque dès qu'un écran défilant quitte le haut : le contenu ne passe plus sous l'heure
    document.addEventListener('scroll', onAnyScroll, true);
    document.addEventListener('click', onClick);
    var first = routeFromHash() || defaultRoute();
    M.stack = [];
    M.go(first, {}, { dir: 'none' });
    if (('#' + first) !== location.hash) setHash(first);
  };

  // Démarrage automatique quand tous les scripts sont chargés (index.html charge core → data → assets → écrans).
  window.addEventListener('DOMContentLoaded', function () {
    if (!M.data) console.error('[M] js/data.js non chargé');
    M.start();
  });
})();
