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
    // pas de vibration avant le premier geste (sinon Chrome journalise une erreur « Blocked call to navigator.vibrate »)
    if (navigator.userActivation && !navigator.userActivation.hasBeenActive) return;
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

  /* ------------------------------------------------------------------ icônes
     Jeu maison (dessin original), grille 24, traits 1,75 px à extrémités et jonctions arrondies, géométrie nette.
     Les états actifs (onglet courant, like, enregistré…) ont une version pleine dédiée : M.icon(nom, {fill:true}). */
  var DOT = function (cx, cy) { return '<circle cx="' + cx + '" cy="' + cy + '" r="1.35" fill="currentColor" stroke="none"/>'; };
  var IC = {
    feed: '<rect x="4.5" y="3.5" width="15" height="17" rx="2.5"/><path d="M4.5 15.25h15"/>',
    explore: '<circle cx="12" cy="12" r="8.5"/><path d="M15.6 8.4l-2 5.2-5.2 2 2-5.2z"/>',
    create: '<path d="M12 5v14M5 12h14"/>',
    arena: '<path d="M3.5 6l6 6-6 6M20.5 6l-6 6 6 6"/><path d="M12 3.5v4M12 16.5v4"/>',
    profile: '<circle cx="12" cy="8.25" r="4"/><path d="M4.5 20.5c.9-3.9 3.9-6 7.5-6s6.6 2.1 7.5 6"/>',
    back: '<path d="M14.5 5.5L8 12l6.5 6.5"/>',
    close: '<path d="M6.5 6.5l11 11M17.5 6.5l-11 11"/>',
    heart: '<path d="M12 19.75s-7.75-4.7-7.75-10.2c0-2.45 1.9-4.3 4.2-4.3 1.55 0 2.8.8 3.55 2.05.75-1.25 2-2.05 3.55-2.05 2.3 0 4.2 1.85 4.2 4.3 0 5.5-7.75 10.2-7.75 10.2z"/>',
    save: '<path d="M6.5 5a1.5 1.5 0 0 1 1.5-1.5h8A1.5 1.5 0 0 1 17.5 5v15.5l-5.5-4-5.5 4z"/>',
    share: '<path d="M12 14.5V3.75M8 7.5l4-4 4 4M8.5 10.5H6.5a1 1 0 0 0-1 1v8a1 1 0 0 0 1 1h11a1 1 0 0 0 1-1v-8a1 1 0 0 0-1-1h-2"/>',
    dna: '<path d="M7 3c0 4.5 10 4.5 10 9s-10 4.5-10 9M17 3c0 4.5-10 4.5-10 9s10 4.5 10 9M8.4 4.9h7.2M7.6 12h8.8M8.4 19.1h7.2"/>',
    mutate: '<path d="M7.25 3.5h9.5l1.75 17h-4.25L12 9.5l-2.25 11H5.5z"/><path d="M7.5 7h9"/>',
    more: DOT(5.5, 12) + DOT(12, 12) + DOT(18.5, 12),
    check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
    plus: '<path d="M12 5v14M5 12h14"/>',
    search: '<circle cx="11" cy="11" r="6.75"/><path d="M20 20l-4.25-4.25"/>',
    filter: '<path d="M4 7h8.5M17.5 7H20M4 17h2.5M11.5 17H20"/><circle cx="15" cy="7" r="2.5"/><circle cx="9" cy="17" r="2.5"/>',
    bolt: '<path d="M13.5 3L5.5 13.5h5.75L10.5 21l8-10.5h-5.75z"/>',
    tree: '<rect x="9.5" y="3" width="5" height="5" rx="1"/><rect x="3.5" y="16" width="5" height="5" rx="1"/><rect x="15.5" y="16" width="5" height="5" rx="1"/><path d="M12 8v4M6 16v-1.5a2.5 2.5 0 0 1 2.5-2.5h7a2.5 2.5 0 0 1 2.5 2.5V16"/>',
    undo: '<path d="M8.5 14.5L4 10l4.5-4.5M4 10h10a5.25 5.25 0 0 1 0 10.5h-3"/>',
    redo: '<path d="M15.5 14.5L20 10l-4.5-4.5M20 10H10a5.25 5.25 0 0 0 0 10.5h3"/>',
    lock: '<rect x="5" y="10.5" width="14" height="10" rx="2"/><path d="M8.5 10.5v-3a3.5 3.5 0 0 1 7 0v3M12 14.5v2"/>',
    trash: '<path d="M4.5 6.5h15M9.5 6.5V4.5a1 1 0 0 1 1-1h3a1 1 0 0 1 1 1v2M6.5 6.5l.85 12.6a1.5 1.5 0 0 0 1.5 1.4h6.3a1.5 1.5 0 0 0 1.5-1.4l.85-12.6M10.25 10.5v6M13.75 10.5v6"/>',
    shuffle: '<path d="M3.5 7H6c4.5 0 6.5 10 11 10h3M3.5 17H6c1.3 0 2.4-.8 3.3-2M14.7 9c.9-1.2 2-2 3.3-2h2M17.5 4.5L20 7l-2.5 2.5M17.5 14.5L20 17l-2.5 2.5"/>',
    timer: '<circle cx="12" cy="13.5" r="7"/><path d="M12 10v3.5l2.25 1.75M10 3h4M18.25 6.75l1.25-1.25"/>',
    pin: '<path d="M12 21s-6.5-5.75-6.5-11a6.5 6.5 0 0 1 13 0c0 5.25-6.5 11-6.5 11z"/><circle cx="12" cy="10" r="2.25"/>',
    copy: '<rect x="8.5" y="8.5" width="11" height="11" rx="1.75"/><path d="M15.5 8.5V6a1.5 1.5 0 0 0-1.5-1.5H6A1.5 1.5 0 0 0 4.5 6v8A1.5 1.5 0 0 0 6 15.5h2.5"/>',
    flag: '<path d="M5.5 21V4.5M5.5 4.5h11.25l-2.25 4 2.25 4H5.5"/>',
    settings: '<path d="M12 3l1.55 1.95 2.45-.6.75 2.4 2.4.75-.6 2.45L20.5 11.5l-1.95 1.55.6 2.45-2.4.75-.75 2.4-2.45-.6L12 20.5l-1.55-1.95-2.45.6-.75-2.4-2.4-.75.6-2.45L3.5 11.5l1.95-1.55-.6-2.45 2.4-.75.75-2.4 2.45.6z"/><circle cx="12" cy="11.75" r="2.75"/>',
    bell: '<path d="M6 16.5V11a6 6 0 0 1 12 0v5.5l1.5 2h-15zM10 21h4"/>',
    eye: '<path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12z"/><circle cx="12" cy="12" r="3"/>',
    arrowR: '<path d="M4.5 12h15M13.5 6l6 6-6 6"/>',
    arrowL: '<path d="M19.5 12h-15M10.5 6l-6 6 6 6"/>',
    swap: '<path d="M16.5 3.5L20 7l-3.5 3.5M20 7H8M7.5 13.5L4 17l3.5 3.5M4 17h12"/>',
    crown: '<path d="M4 19h16M5 15.5L3.5 7.5l5 3.75L12 5l3.5 6.25 5-3.75-1.5 8z"/>',
    grid: '<rect x="4" y="4" width="6.5" height="6.5" rx="1"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="1"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="1"/><rect x="13.5" y="13.5" width="6.5" height="6.5" rx="1"/>'
  };
  // Versions pleines (états actifs). Les détails intérieurs sont évidés (fill-rule evenodd) pour rester lisibles.
  var ICF = {
    feed: '<path fill-rule="evenodd" d="M7 3.5h10A2.5 2.5 0 0 1 19.5 6v7.5h-15V6A2.5 2.5 0 0 1 7 3.5zM4.5 16.75h15V18a2.5 2.5 0 0 1-2.5 2.5H7A2.5 2.5 0 0 1 4.5 18z"/>',
    explore: '<path fill-rule="evenodd" stroke="none" d="M12 2.6a9.4 9.4 0 1 1 0 18.8 9.4 9.4 0 0 1 0-18.8zM16.4 7.6l-2.3 6.5-6.5 2.3 2.3-6.5z"/>',
    arena: '<path fill="none" stroke-width="2.5" d="M3.5 6l6 6-6 6M20.5 6l-6 6 6 6"/><path fill="none" stroke-width="2.5" d="M12 3.5v4M12 16.5v4"/>',
    profile: '<circle cx="12" cy="8.25" r="4"/><path d="M4.5 20.5c.9-3.9 3.9-6 7.5-6s6.6 2.1 7.5 6z"/>',
    heart: IC.heart, save: IC.save, bolt: IC.bolt, bell: '<path d="M6 16.5V11a6 6 0 0 1 12 0v5.5l1.5 2h-15z"/><path fill="none" d="M10 21h4"/>',
    lock: '<path fill-rule="evenodd" d="M7 10.5h10a2 2 0 0 1 2 2v6a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2v-6a2 2 0 0 1 2-2zM11.1 14.3h1.8v2.4h-1.8z"/><path fill="none" d="M8.5 10.5v-3a3.5 3.5 0 0 1 7 0v3"/>',
    pin: '<path fill-rule="evenodd" d="M12 21s-6.5-5.75-6.5-11a6.5 6.5 0 0 1 13 0c0 5.25-6.5 11-6.5 11zM12 7.9a2.1 2.1 0 1 0 0 4.2 2.1 2.1 0 0 0 0-4.2z"/>',
    flag: '<path fill="none" d="M5.5 21V4.5"/><path d="M5.5 4.5h11.25l-2.25 4 2.25 4H5.5z"/>',
    crown: '<path fill="none" d="M4 19h16"/><path d="M5 15.5L3.5 7.5l5 3.75L12 5l3.5 6.25 5-3.75-1.5 8z"/>',
    tree: '<rect x="9.5" y="3" width="5" height="5" rx="1"/><rect x="3.5" y="16" width="5" height="5" rx="1"/><rect x="15.5" y="16" width="5" height="5" rx="1"/><path fill="none" d="M12 8v4M6 16v-1.5a2.5 2.5 0 0 1 2.5-2.5h7a2.5 2.5 0 0 1 2.5 2.5V16"/>',
    check: '<path stroke-width="2.4" fill="none" d="M5 12.5l4.5 4.5L19 7.5"/>'
  };
  /** M.icon('heart', {fill:true, size:24, stroke:1.75}) → <svg> en chaîne. fill:true = version pleine (état actif). */
  M.icon = function (name, o) {
    o = o || {};
    var s = o.size || 24, full = !!o.fill && !!ICF[name];
    var body = full ? ICF[name] : (IC[name] || IC.more);
    return '<svg class="ic ic--' + M.h(name) + (o.fill ? ' is-full' : '') + '" viewBox="0 0 24 24" width="' + s + '" height="' + s + '" fill="' + (o.fill ? 'currentColor' : 'none') + '" stroke="currentColor" stroke-width="' + (o.stroke || 1.75) + '" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" focusable="false">' + body + '</svg>';
  };
  M.icons = IC;
  M.iconsFull = ICF;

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

  /* ------------------------------------------------------------------ échelle réelle + composition flat lay
     Chaque pièce est posée à sa taille réelle (cm à plat), puis la composition entière est mise à l'échelle
     pour remplir sa scène. Les marges transparentes des visuels sont neutralisées grâce à leur boîte
     englobante mesurée (pixels opaques) : un pantalon fait ~3,5 fois la longueur d'une basket, partout. */

  // Boîte englobante des pixels opaques (alpha > 24/255) de chaque visuel, en millièmes du carré de l'image :
  // [illustration SVG, photo détourée]. Mesurée une fois sur les fichiers (script de vérification, canvas).
  // Visuel absent du tableau (nouvelle photo non mesurée) : boîte par défaut (photos centrées à ~86 %).
  // Un autre script peut compléter ou corriger : M.pieceBoxes[id] = [[x0,y0,x1,y1] svg, [x0,y0,x1,y1] photo].
  var BB = M.pieceBoxes = {
    tee_white_heavy:[[105,195,903,875],[73,110,928,890]], tee_print_white:[[120,195,888,883],[70,118,928,883]], tee_stripe:[[125,195,883,875],[73,185,930,813]],
    tee_babytee_silver:[[210,178,800,775],[73,90,928,910]], jersey_green_vintage:[[100,180,908,883],[73,95,928,903]], jersey_stripe_blue:[[108,188,900,883],[73,110,928,890]],
    jersey_red_retro:[[135,195,878,883],[198,108,800,930]], hoodie_grey:[[115,110,885,920],[233,105,768,930]], hoodie_black_zip:[[128,90,883,850],[110,73,888,928]],
    knit_mohair_cream:[[78,195,925,868],[73,73,930,928]], knit_jacquard_brown:[[120,195,890,868],[73,148,928,853]], jacket_workwear_blue:[[113,180,900,875],[170,73,830,928]],
    bomber_orange:[[120,148,890,843],[73,135,928,865]], windbreaker_black:[[123,90,890,868],[183,148,818,928]], jacket_denim_light:[[123,180,890,825],[70,233,930,768]],
    jacket_varsity:[[120,148,890,843],[238,113,763,930]], puffer_black:[[85,120,925,825],[145,83,855,928]], coat_wool_grey:[[135,63,878,988],[83,73,915,928]],
    parka_khaki:[[105,40,908,950],[93,73,905,928]], jeans_lowrise_light:[[305,148,718,965],[273,73,728,928]], jeans_baggy_raw:[[248,88,775,958],[98,70,900,928]],
    jeans_straight_black:[[313,93,713,958],[258,70,743,930]], jeans_carpenter:[[268,88,755,958],[240,73,760,928]], baggy_black:[[230,78,795,965],[260,73,740,928]],
    baggy_cream:[[250,70,775,965],[115,73,885,930]], cargo_beige:[[260,113,755,955],[300,73,765,930]], cargo_tech_grey:[[305,88,720,950],[300,73,765,930]],
    cargo_olive:[[293,88,733,950],[235,73,700,930]], jogger_grey:[[298,100,725,948],[213,70,785,930]], trackpant_black:[[305,93,718,955],[165,70,833,930]],
    short_mesh_black:[[233,173,790,823],[70,88,928,913]], short_cargo_khaki:[[248,178,775,823],[73,180,928,820]], runner_silver:[[110,288,905,793],[198,73,803,928]],
    hightop_white_grey:[[108,115,955,775]], lowtop_white:[[108,305,955,770],[180,73,820,928]], derby_brown:[[73,385,938,770],[310,73,690,928]],
    platform_white:[[103,280,935,790]], skate_black:[[100,265,958,758],[70,88,930,913]], trail_khaki:[[105,280,910,808],[123,73,875,928]],
    chunky_grey:[[93,250,945,795],[155,73,845,928]], boot_black:[[88,43,955,795],[235,73,765,928]], cap_5panel_black:[[55,333,895,783],[243,73,758,928]],
    cap_red:[[48,315,873,783],[183,73,818,928]], beanie_red:[[175,233,825,853],[73,110,928,890]], beanie_navy:[[175,233,825,853],[70,163,928,838]],
    glasses_oval_tint:[[135,343,865,695],[70,215,930,783]], glasses_shield:[[110,315,890,708],[70,350,930,648]], bag_crossbody:[[155,125,845,868]],
    backpack_black:[[173,143,828,960],[160,70,838,930]], chain_silver:[[165,205,883,755]], scarf_football:[[118,100,893,960]]
  };
  var BB_DEF = [[100, 100, 900, 900], [70, 70, 930, 930]];
  function usesPhoto(id) { return !!(M.hasPhoto && M.hasPhoto(id)); }
  function hasImage(id) { return usesPhoto(id) || M.hasArt(id); }
  /** Boîte des pixels opaques du visuel affiché pour la pièce, en fraction du carré : {x0,y0,x1,y1}. */
  M.pieceBox = function (id) {
    var e = BB[id] || [], ph = usesPhoto(id);
    var b = (ph ? e[1] : e[0]) || BB_DEF[ph ? 1 : 0];
    return { x0: b[0] / 1000, y0: b[1] / 1000, x1: b[2] / 1000, y1: b[3] / 1000 };
  };

  // Dimensions réelles à plat (cm). h/w : hauteur et largeur maximale d'un vêtement (la plus contraignante gagne,
  // ce qui absorbe les manches écartées) ; L : plus grande dimension d'un objet (chaussure, casquette, sac…).
  var REAL = {
    tshirt: { h: 72, w: 76 }, maillot: { h: 74, w: 78 }, hoodie: { h: 76, w: 84 }, pull: { h: 70, w: 86 },
    veste: { h: 70, w: 86 }, manteau: { h: 96, w: 96 },
    jean: { h: 106, w: 90 }, baggy: { h: 106, w: 94 }, cargo: { h: 104, w: 90 }, jogging: { h: 100, w: 86 }, short: { h: 52, w: 66 },
    chaussures: { L: 30 }, casquette: { L: 27 }, bonnet: { L: 23 }, lunettes: { L: 14.5 }, sac: { L: 34 }, bijoux: { L: 25 }, accessoire: { L: 46 }
  };
  var REAL_ID = {
    coat_wool_grey: { h: 104, w: 100 }, parka_khaki: { h: 90, w: 100 }, puffer_black: { h: 68, w: 92 },
    tee_babytee_silver: { h: 50, w: 60 }, backpack_black: { L: 46 }, bag_crossbody: { L: 30 }, boot_black: { L: 31 }, scarf_football: { L: 48 }
  };
  M.realSizes = REAL;

  /** Mesures d'une pièce en cm : taille du carré image (k), décalage et taille de la partie visible, paire de chaussures. */
  function dims(id) {
    var p = (M.data && M.data.piece(id)) || { id: id, cat: 'accessoire', family: 'secondaire' };
    var b = M.pieceBox(id), bw = Math.max(.05, b.x1 - b.x0), bh = Math.max(.05, b.y1 - b.y0);
    var R = REAL_ID[id] || REAL[p.cat] || { L: 30 };
    var k = R.L ? R.L / Math.max(bw, bh) : Math.min(R.h / bh, R.w / bw);
    var d = { id: id, fam: p.family || 'secondaire', cat: p.cat, k: k, b: b, ox: b.x0 * k, oy: b.y0 * k, vw: bw * k, vh: bh * k, twin: null, tx: 0, ty: 0 };
    d.ux = 0; d.uy = 0; d.uw = d.vw; d.uh = d.vh;          // boîte de l'ensemble (paire comprise), relative à la partie visible
    if (d.fam === 'chaussures' && hasImage(id)) {
      var ar = bw / bh, photo = usesPhoto(id);
      // illustrations : toujours UNE chaussure de profil ; photos : en général déjà une paire vue de dessus
      if (!photo && ar > 1) {             // une chaussure vue de profil → la seconde derrière, décalée (paire posée côte à côte)
        d.twin = 'side'; d.tx = d.vw * .12; d.ty = -d.vh * .48;
        d.uy = d.ty; d.uw = d.vw + d.tx; d.uh = d.vh - d.ty;
      } else if (ar < .52) {              // une chaussure vue de dessus → sa jumelle en miroir à côté
        d.twin = 'mirror'; d.tx = d.vw + 1.5; d.ty = 0; d.uw = 2 * d.vw + 1.5;
      }
    }
    return d;
  }

  function jit(id, amp) { return ((M.hash(id) % 1000) / 999 * 2 - 1) * amp; }

  // Emplacements des accessoires autour des pièces principales, par ordre de préférence.
  var SEC_PREF = {
    casquette: ['headTR', 'headTL', 'hipR', 'hipL'], bonnet: ['headTR', 'headTL', 'hipR', 'hipL'],
    lunettes: ['chest', 'hipR', 'footR'], bijoux: ['neck', 'chest', 'hipR'],
    sac: ['hipR', 'footR', 'headTR'], accessoire: ['hipR', 'headTR', 'footR']
  };
  var SEC_ALL = ['hipR', 'headTR', 'headTL', 'footR', 'hipL', 'chest', 'neck'];

  /**
   * Composition flat lay en cm : haut(s) en haut (couche ouverte devant, haut décalé derrière ; manteau long tout derrière),
   * bas dessous qui passe sous l'ourlet à la taille, chaussures par paire au bas des jambes, accessoires autour.
   * → { W, H, list:[{ d, fx, fy, r, z }] } (fx, fy = coin haut-gauche du carré image, en cm depuis le coin de la composition).
   */
  function compose(ids, co) {
    var portrait = !!(co && co.portrait);
    var all = ids.map(dims);
    var up = all.filter(function (d) { return d.fam === 'haut' || d.fam === 'couche'; });
    var bas = all.filter(function (d) { return d.fam === 'bas'; });
    var sh = all.filter(function (d) { return d.fam === 'chaussures'; });
    var sec = all.filter(function (d) { return d.fam !== 'haut' && d.fam !== 'couche' && d.fam !== 'bas' && d.fam !== 'chaussures'; });
    function at(d, x, y, z, r) { d.X = x; d.Y = y; d.z = z; d.r = r; }

    /* hauts */
    var isLong = function (d) { return d.fam === 'couche' && d.uh > 86; };
    var longs = up.filter(isLong), shorts = up.filter(function (d) { return !isLong(d); });
    shorts.sort(function (a, b) { return ((a.fam === 'couche') - (b.fam === 'couche')) || (b.uw * b.uh - a.uw * a.uh); });
    var order = longs.concat(shorts), n = order.length;
    var maxW = order.reduce(function (m, d) { return Math.max(m, d.uw); }, 60);
    var OFF = [[-.06, 0], [.11, -9], [-.2, -14], [.22, -18]];
    order.forEach(function (d, i) {
      var depth = n - 1 - i, o = n === 1 ? [0, 0] : OFF[Math.min(depth, 3)];
      var cx = o[0] * maxW;
      at(d, cx - d.uw / 2, o[1], depth === 0 ? 5 : 4 - depth, (depth === 0 ? -1.6 : 2.6) + jit(d.id, 1.2));
      if (isLong(d)) d.z = 1;
    });
    var front = order[n - 1] || null;
    var waist, ov;
    var wl = shorts.length ? shorts[shorts.length - 1] : null;
    if (wl) { waist = wl.Y + wl.uh; ov = Math.min(12, wl.uh * .15); }
    else if (front) { waist = front.Y + front.uh * .6; ov = 0; }
    else { waist = 0; ov = 0; }
    var upCx = front ? front.X + front.uw / 2 : 0;

    /* bas */
    var pTop = waist - ov, pBot = waist, pX0 = upCx - 20, pX1 = upCx + 20;
    bas.forEach(function (d, i) {
      var cx = upCx + 3 + i * d.uw * .55;
      at(d, cx - d.uw / 2, pTop + i * 6, 2 - i * .5, jit(d.id, 1.4) + (i ? 4 : 0));
      pBot = Math.max(pBot, d.Y + d.uh);
      if (i === 0) { pX0 = d.X; pX1 = d.X + d.uw; } else { pX0 = Math.min(pX0, d.X); pX1 = Math.max(pX1, d.X + d.uw); }
    });

    /* chaussures : la paire posée au bas des jambes, côté gauche, sur l'ourlet (la tenue reste compacte et lisible) */
    var sX0 = 1e9, sX1 = -1e9, sY0 = 1e9, sY1 = -1e9;
    var pCx = (pX0 + pX1) / 2, pW = pX1 - pX0, pH0 = Math.max(20, pBot - pTop);
    sh.forEach(function (d, i) {
      var right = i === 0 ? pX0 + Math.min(d.uw * .48, pW * .4) : sX0 + d.uw * .2;
      var bottom = pTop + pH0 * .8 - (i ? d.uh * .9 : 0);
      if (portrait) {                     // cadre en hauteur : la paire sous l'ourlet, centrée (silhouette étroite et haute)
        right = pCx + d.uw / 2 + (i ? d.uw * .35 : 0);
        bottom = pBot + d.uh * .72 + (i ? d.uh * .55 : 0);
      }
      at(d, right - d.uw, bottom - d.uh, 7 + i, (d.twin === 'side' ? -4 : 4) + jit(d.id, 2));
      sX0 = Math.min(sX0, d.X); sX1 = Math.max(sX1, d.X + d.uw); sY0 = Math.min(sY0, d.Y); sY1 = Math.max(sY1, d.Y + d.uh);
    });
    if (!sh.length) { sX0 = pCx - 10; sX1 = pCx + 10; sY0 = pBot - 10; sY1 = pBot; }

    /* accessoires */
    var ux0 = 1e9, ux1 = -1e9, uy0 = 1e9;
    order.forEach(function (d) { ux0 = Math.min(ux0, d.X); ux1 = Math.max(ux1, d.X + d.uw); uy0 = Math.min(uy0, d.Y); });
    if (!order.length) { ux0 = pX0 - 10; ux1 = pX1 + 10; uy0 = pTop; }
    var F = front || { X: upCx - 20, Y: uy0, uw: 40, uh: 40 };
    var fCx = F.X + F.uw / 2, pH = Math.max(20, pBot - pTop);
    var ANCH = {
      headTL: function (d) { return [ux0 - d.uw * .08, uy0 - d.uh * .3]; },
      headTR: function (d) { return [ux1 - d.uw * .92, uy0 - d.uh * .3]; },
      neck: function (d) { return [fCx - d.uw / 2, F.Y + F.uh * .02]; },
      chest: function (d) { return [fCx - d.uw / 2 + F.uw * .17, F.Y + F.uh * .36]; },
      hipL: function (d) { return [pX0 - d.uw * (portrait ? .45 : .78), Math.min(pTop + pH * .12, sY0 - d.uh - 2)]; },
      hipR: function (d) { return [pX1 - d.uw * (portrait ? .6 : .32), pTop + pH * .22]; },
      footR: function (d) { return [pX1 - d.uw * .1, pBot - d.uh - pH * .06]; }
    };
    var used = {};
    sec.forEach(function (d, i) {
      var prefs = (SEC_PREF[d.cat] || []).concat(SEC_ALL), a = null;
      for (var j = 0; j < prefs.length; j++) if (!used[prefs[j]]) { a = prefs[j]; break; }
      if (!a) a = 'hipL';
      used[a] = true;
      var xy = ANCH[a](d), top = (a === 'neck' || a === 'chest');
      at(d, xy[0], xy[1], top ? 6 : 9 + i, (a === 'neck' ? 0 : (i % 2 ? 9 : -8)) + jit(d.id, 3));
    });

    /* boîte de la composition */
    var x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
    all.forEach(function (d) { x0 = Math.min(x0, d.X); y0 = Math.min(y0, d.Y); x1 = Math.max(x1, d.X + d.uw); y1 = Math.max(y1, d.Y + d.uh); });
    if (!all.length) { x0 = y0 = 0; x1 = y1 = 1; }
    return {
      W: x1 - x0, H: y1 - y0,
      list: all.map(function (d) { return { d: d, fx: d.X - x0 - d.ux - d.ox, fy: d.Y - y0 - d.uy - d.oy, r: d.r, z: d.z }; })
    };
  }
  M.composeOutfit = compose;

  /**
   * Disposition par défaut en % d'une scène de rapport largeur/hauteur `aspect` (défaut 0,8 = carte 4:5) → [{p,x,y,w,r,z}].
   * Même échelle réelle et même composition que M.renderOutfit. opts.fill : part de la scène occupée (défaut 0,94).
   */
  M.layoutOutfit = function (ids, opts) {
    opts = opts || {};
    var A = opts.aspect || .8, fill = opts.fill || .94;
    var c = compose(ids);
    var u = Math.min(fill * A / c.W, fill / c.H);
    function r1(v) { return Math.round(v * 10) / 10; }
    return c.list.map(function (it) {
      return { p: it.d.id, x: r1((A / 2 + (it.fx - c.W / 2) * u) / A * 100), y: r1((.5 + (it.fy - c.H / 2) * u) * 100), w: r1(it.d.k * u / A * 100), r: r1(it.r), z: Math.round(it.z * 2) };
    });
  };

  function pct(v) { return (Math.round(v * 1000) / 10) + '%'; }
  function r2(v) { return Math.round(v * 100) / 100; }
  /**
   * Placement à l'échelle réelle exprimé en unités de conteneur : à utiliser DANS un .fit__stage (container-type:size).
   * La composition remplit la scène quelle que soit sa forme (part --fill, défaut 0,96 ; 0,9 en carte et vignette).
   * → [{p, x, y, w, r, z}] où x, y, w sont des longueurs CSS (calc) prêtes pour left / top / width.
   */
  M.placeOutfit = function (ids, po) {
    var c = compose(ids, po);
    var u = 'min(100cqw / ' + r2(c.W) + ', 100cqh / ' + r2(c.H) + ') * var(--fill, .96)';
    return c.list.map(function (it) {
      return { p: it.d.id, x: 'calc(50cqw + ' + r2(it.fx - c.W / 2) + ' * ' + u + ')', y: 'calc(50cqh + ' + r2(it.fy - c.H / 2) + ' * ' + u + ')', w: 'calc(' + r2(it.d.k) + ' * ' + u + ')', r: r2(it.r), z: Math.round(it.z * 2) };
    });
  };
  /** Valeur CSS d'une coordonnée de disposition : nombre = %, chaîne = longueur CSS (M.placeOutfit). */
  M.posVal = function (v) { return typeof v === 'number' ? v + '%' : String(v); };
  /** Variables CSS d'une pièce : boîte visible (--bl --bt --br --bb, en % du carré, pour le pointillé et le tampon). */
  function boxVars(d) {
    var pad = .015, l = (d.ox + d.ux) / d.k - pad, t = (d.oy + d.uy) / d.k - pad;
    var r = 1 - (d.ox + d.ux + d.uw) / d.k - pad, b = 1 - (d.oy + d.uy + d.uh) / d.k - pad;
    return '--bl:' + pct(l) + ';--bt:' + pct(t) + ';--br:' + pct(r) + ';--bb:' + pct(b);
  }
  /** Seconde chaussure de la paire (même visuel, décalé ou en miroir), derrière la première. */
  function twinHTML(d, eager) {
    if (!d.twin) return '';
    var img = M.pieceImg(d.id, { decorative: true, eager: eager });
    if (img.indexOf('<img') !== 0) return '';
    var fx = d.twin === 'mirror' ? d.ox + d.tx - (1 - d.b.x1) * d.k : d.tx, fy = d.ty;
    return img.replace('<img ', '<img class="pc__twin' + (d.twin === 'mirror' ? ' pc__twin--m' : '') + '" style="left:' + pct(fx / d.k) + ';top:' + pct(fy / d.k) + '" aria-hidden="true" ');
  }
  /** Contenu d'une figure .pc : visuel + éventuelle seconde chaussure de la paire. */
  M.pieceFigure = function (id, o) { o = o || {}; return twinHTML(dims(id), o.eager) + M.pieceImg(id, o); };
  /** Style des variables de boîte visible d'une pièce (à ajouter au style d'une figure .pc). */
  M.pieceVars = function (id) { return boxVars(dims(id)); };
  /** Côté réel (cm) du carré image d'une pièce : rapport d'échelle exact entre deux pièces (Fit Builder). */
  M.pieceCm = function (id) { return dims(id).k; };

  /**
   * M.renderOutfit(outfit, { mode:'flatlay'|'card'|'thumb', highlightInherited:true, regs:true, full:false, floor:'asphalt'|'concrete'|'paper', cls:'' })
   * → chaîne HTML <div class="fit …"> avec sol au flash, pièces (img), vignettage, grain, croix de repérage.
   * outfit.items : ids de pièces → composition à l'échelle réelle qui remplit la scène quelle que soit sa forme
   * (M.placeOutfit) ; ou objets {p,x,y,w,r,z} (disposition libre du Fit Builder : nombres = %, chaînes = longueurs CSS).
   * La pièce héritée (outfit.inherited) reçoit le pointillé vert + ① HÉRITÉE · G<origine>.
   */
  M.renderOutfit = function (outfit, o) {
    o = o || {};
    var mode = o.mode || 'card';
    var hi = o.highlightInherited !== false;
    var items = (outfit.items || []);
    var layout = items.length && typeof items[0] === 'object' ? items : M.placeOutfit(items, { portrait: !!o.portrait });
    var inh = hi && outfit.inherited ? outfit.inherited : null;
    var inhInfo = inh && M.data.inheritance ? M.data.inheritance(outfit) : null;
    var floor = o.floor || outfit.floor || 'asphalt';
    var eager = mode === 'flatlay';
    var html = '<div class="fit fit--' + mode + (floor !== 'asphalt' ? ' fit--' + floor : '') + (o.full ? ' fit--full' : '') + (o.cls ? ' ' + o.cls : '') + '" data-outfit="' + M.h(outfit.id || '') + '">';
    html += '<div class="fit__stage">';
    layout.forEach(function (it) {
      var isInh = inh && it.p === inh, d = dims(it.p);
      html += '<figure class="pc' + (isInh ? ' is-inh' : '') + '" data-piece="' + M.h(it.p) + '" style="left:' + M.posVal(it.x) + ';top:' + M.posVal(it.y) + ';width:' + M.posVal(it.w) +
        ';--r:' + (Math.round((it.r || 0) * 10) / 10) + 'deg;--z:' + (it.z || 1) + ';' + boxVars(d) + '">' +
        twinHTML(d, eager) + M.pieceImg(it.p, { eager: eager }) +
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
      "<filter id='a' x='0' y='0'><feTurbulence type='fractalNoise' baseFrequency='.82' numOctaves='3' seed='4' stitchTiles='stitch'/><feColorMatrix values='0 0 0 0 .46  0 0 0 0 .46  0 0 0 0 .44  .62 0 0 0 -.26'/></filter>" +
      "<filter id='b' x='0' y='0'><feTurbulence type='fractalNoise' baseFrequency='1.3' numOctaves='1' seed='8' stitchTiles='stitch'/><feColorMatrix values='0 0 0 0 .86  0 0 0 0 .85  0 0 0 0 .82  9 0 0 0 -6.4'/></filter>" +
      "<filter id='c' x='0' y='0'><feTurbulence type='fractalNoise' baseFrequency='1.1' numOctaves='1' seed='2' stitchTiles='stitch'/><feColorMatrix values='0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 9 0 0 -6'/></filter>" +
      "<rect width='220' height='220' filter='url(#a)'/><rect width='220' height='220' filter='url(#c)' opacity='.32'/><rect width='220' height='220' filter='url(#b)' opacity='.14'/>"));
    R.setProperty('--floor-concrete', tile(600,
      "<filter id='a' x='0' y='0'><feTurbulence type='fractalNoise' baseFrequency='.006' numOctaves='3' seed='6' stitchTiles='stitch'/><feColorMatrix values='0 0 0 0 .6  0 0 0 0 .59  0 0 0 0 .56  .9 0 0 0 -.34'/></filter>" +
      "<filter id='b' x='0' y='0'><feTurbulence type='fractalNoise' baseFrequency='.9' numOctaves='2' seed='3' stitchTiles='stitch'/><feColorMatrix values='0 0 0 0 .1  0 0 0 0 .1  0 0 0 0 .1  1.1 0 0 0 -.42'/></filter>" +
      "<rect width='600' height='600' filter='url(#a)' opacity='.7'/><rect width='600' height='600' filter='url(#b)' opacity='.4'/>"));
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

  /* barre de nav : icônes du jeu M.icon, version pleine pour l'onglet courant (remplace les SVG statiques d'index.html) */
  function tabIcons() {
    M.$$('.tabbar [data-nav]').forEach(function (b) {
      var n = b.getAttribute('data-nav'), old = b.querySelector('svg'); if (!old || !IC[n]) return;
      var span = document.createElement('span');
      if (n === 'create') { span.className = 'tab__ic'; span.innerHTML = M.icon('create', { size: 22, stroke: 2.25 }); }
      else { span.className = 'tab__ic tab__ic--dual'; span.innerHTML = M.icon(n, { size: 24 }) + M.icon(n, { size: 24, fill: true }); }
      old.replaceWith(span);
    });
  }

  M.start = function () {
    phone = M.$('.phone'); host = M.$('.screen-host');
    installTextures(); fit(); clock(); tabIcons();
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
