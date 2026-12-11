// Finds Bible references such as "John 3:16" or "1 Cor. 13:4-7" in the page,
// underlines them with dots, and shows the verses in a small card on hover or
// tap. The verses come from the background script (background.js), which asks
// branded4life.net. B4L_NAMES (names.js, made from addon/names.json) lists the
// books and the short ways of writing them.
/* global B4L_NAMES, chrome */
(() => {
  if (window.__b4lVerses) return;
  window.__b4lVerses = true;

  const NUMBERED = { 1: ['1', '1st', 'I', 'First'], 2: ['2', '2nd', 'II', 'Second'], 3: ['3', '3rd', 'III', 'Third'] };
  const key = (s) => s.toLowerCase().replace(/[\s.]/g, '');
  const escape = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

  // Every way of writing each book, as a pattern and as a lookup to its name.
  const BOOK = new Map();
  const patterns = new Set();
  for (const [name, list] of Object.entries(B4L_NAMES)) {
    const n = /^([123]) (.+)$/.exec(name);
    for (const alias of [n ? n[2] : name, ...list]) {
      // Two letters with a vowel, such as "Is" or "Am", only count with a dot: "Is. 40:31".
      const dot = alias.length <= 2 && /[aeiou]/i.test(alias) ? '\\.' : '\\.?';
      const word = escape(alias).replace(/ /g, '\\s+') + dot;
      const prefixes = n ? NUMBERED[n[1]] : [''];
      for (const p of prefixes) {
        const k = key(p + alias);
        if (!BOOK.has(k)) BOOK.set(k, name);
        patterns.add(p ? `${escape(p)}${/\d$/.test(p) ? '\\s*' : '\\s+'}${word}` : word);
      }
    }
  }
  const alternatives = [...patterns].sort((a, b) => b.length - a.length).join('|');
  // Book, chapter, colon, verse, and an optional end verse ("John 3:16-18"),
  // but not the start of a range into another chapter ("3:16-4:2" stops at 16).
  const REF = new RegExp(
    `(?<![\\p{L}\\p{N}])(${alternatives})\\s*(\\d{1,3})\\s*:\\s*(\\d{1,3})(?:\\s*[-\\u2013\\u2014]\\s*(\\d{1,3})(?!\\s*:))?(?![\\p{L}\\p{N}])`,
    'gu',
  );
  const QUICK = /\d\s*:\s*\d/;
  const SKIP = new Set(['SCRIPT', 'STYLE', 'NOSCRIPT', 'TEXTAREA', 'INPUT', 'SELECT', 'OPTION', 'CODE', 'PRE', 'KBD', 'SAMP', 'SVG', 'MATH', 'TITLE', 'HEAD', 'IFRAME', 'B4L-VERSE-CARD']);
  const host = location.hostname;
  let enabled = false;

  function skipped(el) {
    for (let e = el; e && e !== document.body; e = e.parentElement) {
      if (SKIP.has(e.tagName.toUpperCase()) || e.isContentEditable || e.hasAttribute('data-b4l-ref')) return true;
    }
    return false;
  }

  /** Wraps each reference in one text node; returns how many were found. */
  function wrap(node) {
    const text = node.nodeValue;
    REF.lastIndex = 0;
    const found = [...text.matchAll(REF)];
    if (!found.length) return 0;
    const out = document.createDocumentFragment();
    let at = 0;
    for (const m of found) {
      const name = BOOK.get(key(m[1]));
      if (!name) continue;
      out.append(text.slice(at, m.index));
      const span = document.createElement('span');
      span.setAttribute('data-b4l-ref', `${name} ${m[2]}:${m[3]}${m[4] ? `-${m[4]}` : ''}`);
      span.style.cssText = 'border-bottom:1px dotted currentColor;cursor:help';
      span.textContent = m[0];
      out.append(span);
      at = m.index + m[0].length;
    }
    if (at === 0) return 0;
    out.append(text.slice(at));
    node.replaceWith(out);
    return found.length;
  }

  function scan(root) {
    if (!enabled || !root) return;
    if (root.nodeType === Node.TEXT_NODE) {
      if (QUICK.test(root.nodeValue) && root.parentElement && !skipped(root.parentElement)) wrap(root);
      return;
    }
    if (root.nodeType !== Node.ELEMENT_NODE || skipped(root)) return;
    const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT, {
      acceptNode: (n) => (QUICK.test(n.nodeValue) ? NodeFilter.FILTER_ACCEPT : NodeFilter.FILTER_REJECT),
    });
    const nodes = [];
    for (let n = walker.nextNode(); n && nodes.length < 5000; n = walker.nextNode()) nodes.push(n);
    for (const n of nodes) if (n.parentElement && !skipped(n.parentElement)) wrap(n);
  }

  function unwrapAll() {
    for (const span of document.querySelectorAll('[data-b4l-ref]')) span.replaceWith(span.textContent);
    document.body?.normalize();
    hide();
  }

  // New content on pages that change as they are read.
  let pending = new Set();
  let timer = 0;
  const observer = new MutationObserver((changes) => {
    for (const c of changes) {
      if (c.type === 'characterData') pending.add(c.target);
      else for (const n of c.addedNodes) pending.add(n);
    }
    clearTimeout(timer);
    timer = setTimeout(() => {
      const batch = pending;
      pending = new Set();
      observer.disconnect();
      for (const n of batch) if (n.isConnected) scan(n);
      if (enabled) observe();
    }, 400);
  });
  const observe = () => observer.observe(document.body, { childList: true, subtree: true, characterData: true });

  // The card ------------------------------------------------------------------

  let card = null;
  let shadow = null;
  let showing = null;
  let showTimer = 0;
  let hideTimer = 0;

  function makeCard() {
    card = document.createElement('b4l-verse-card');
    card.style.cssText = 'all:initial;position:fixed;z-index:2147483647;top:0;left:0;display:none';
    shadow = card.attachShadow({ mode: 'closed' });
    shadow.innerHTML = `<style>
      .c{box-sizing:border-box;width:min(380px,calc(100vw - 16px));max-height:min(60vh,420px);overflow:auto;padding:14px 16px 12px;border-radius:14px;
        background:#120a06;color:#f6ecdc;border:1px solid #5a3218;box-shadow:0 10px 40px rgb(0 0 0/.45),0 0 28px rgb(255 122 26/.18);
        font:16px/1.55 Georgia,'Times New Roman',serif;text-align:left}
      .r{display:flex;align-items:center;gap:8px;margin:0 0 6px;font:600 15px/1.3 system-ui,sans-serif;color:#f3c46a}
      .r img{width:20px;height:20px;border-radius:50%}
      .t{margin:0}
      sup{font:600 11px system-ui,sans-serif;color:#d9a050;margin-right:2px}
      .f{display:flex;flex-wrap:wrap;gap:6px 14px;align-items:center;margin-top:10px;padding-top:8px;border-top:1px solid #3a2414;font:13px/1.4 system-ui,sans-serif;color:#cdb89a}
      a,button{color:#f3c46a;font:inherit;background:none;border:0;padding:0;cursor:pointer;text-decoration:underline}
      .w{color:#cdb89a}
    </style><div class="c" role="dialog" aria-live="polite"><p class="r"><img alt=""><span></span></p><p class="t"></p>
      <div class="f"><span class="w"></span><a target="_blank" rel="noopener">Read the chapter</a><button type="button" data-copy>Copy</button><button type="button" data-off>Off on this site</button></div></div>`;
    shadow.querySelector('.r img').src = chrome.runtime.getURL('icons/icon-32.png');
    const box = shadow.querySelector('.c');
    box.addEventListener('mouseenter', () => clearTimeout(hideTimer));
    box.addEventListener('mouseleave', () => hideSoon());
    shadow.querySelector('[data-copy]').addEventListener('click', (e) => {
      if (!showing?.data) return;
      navigator.clipboard?.writeText(`${showing.data.text} (${showing.data.reference}${showing.data.translation ? `, ${abbreviation(showing.data.translation)}` : ''})`);
      e.target.textContent = 'Copied';
      setTimeout(() => (e.target.textContent = 'Copy'), 1500);
    });
    shadow.querySelector('[data-off]').addEventListener('click', () => {
      chrome.storage.sync.get({ off: [] }, ({ off }) => chrome.storage.sync.set({ off: [...new Set([...off, host])] }));
    });
    document.documentElement.append(card);
  }

  const abbreviation = (t) => ({ 'Berean Standard Bible': 'BSB', 'World English Bible': 'WEB' })[t] ?? t;

  function place(target) {
    // A reference split over two lines: place the card by its last line.
    const lines = target.getClientRects();
    const r = lines.length ? lines[lines.length - 1] : target.getBoundingClientRect();
    const box = shadow.querySelector('.c');
    const w = box.offsetWidth;
    const h = box.offsetHeight;
    const left = Math.max(8, Math.min(r.left, innerWidth - w - 8));
    const below = r.bottom + 8;
    const top = below + h > innerHeight - 8 && r.top - h - 8 > 8 ? r.top - h - 8 : below;
    card.style.transform = `translate(${Math.round(left)}px, ${Math.round(Math.max(8, top))}px)`;
  }

  function fill(state) {
    const ref = shadow.querySelector('.r span');
    const text = shadow.querySelector('.t');
    const link = shadow.querySelector('a');
    const which = shadow.querySelector('.w');
    const d = state.data;
    if (!d) {
      ref.textContent = state.ref;
      text.textContent = state.error ?? 'Finding the verse…';
      link.hidden = true;
      which.textContent = '';
      return;
    }
    ref.textContent = d.reference;
    text.textContent = '';
    d.verses.forEach(([n, t], i) => {
      if (d.verses.length > 1) {
        const sup = document.createElement('sup');
        sup.textContent = n;
        text.append(sup);
      }
      text.append(t + (i < d.verses.length - 1 ? ' ' : ''));
    });
    if (d.more) text.append(' …');
    link.hidden = false;
    link.href = d.link;
    which.textContent = abbreviation(d.translation);
  }

  function show(target) {
    if (!card) makeCard();
    clearTimeout(hideTimer);
    const ref = target.getAttribute('data-b4l-ref');
    if (showing?.target === target && card.style.display !== 'none') return;
    showing = { target, ref, data: null, error: null };
    const state = showing;
    card.style.display = 'block';
    fill(state);
    place(target);
    chrome.runtime.sendMessage({ type: 'verse', ref }, (answer) => {
      if (showing !== state) return;
      if (chrome.runtime.lastError || !answer) state.error = 'The verse could not be fetched. Are you online?';
      else if (answer.error) state.error = answer.error;
      else state.data = answer;
      fill(state);
      place(target);
    });
  }

  function hide() {
    clearTimeout(showTimer);
    clearTimeout(hideTimer);
    if (card) card.style.display = 'none';
    showing = null;
  }
  const hideSoon = () => {
    clearTimeout(hideTimer);
    hideTimer = setTimeout(hide, 300);
  };

  const refAt = (e) => (e.target instanceof Element ? e.target.closest('[data-b4l-ref]') : null);
  document.addEventListener('mouseover', (e) => {
    const t = refAt(e);
    if (!t) return;
    clearTimeout(showTimer);
    clearTimeout(hideTimer);
    showTimer = setTimeout(() => show(t), 250);
  });
  document.addEventListener('mouseout', (e) => {
    if (!refAt(e)) return;
    clearTimeout(showTimer);
    hideSoon();
  });
  // Tap on a phone (Firefox for Android) or click: show it, unless the reference is a link.
  document.addEventListener('click', (e) => {
    const t = refAt(e);
    if (t) {
      if (!t.closest('a')) show(t);
    } else if (card && !e.composedPath().includes(card)) hide();
  });
  document.addEventListener('keydown', (e) => e.key === 'Escape' && hide());
  addEventListener('scroll', () => showing && place(showing.target), { passive: true });

  // Settings: on everywhere unless turned off, or turned off for this site.
  function apply({ enabled: on, off }) {
    const now = on !== false && !(off ?? []).includes(host);
    if (now === enabled) return;
    enabled = now;
    if (enabled && document.body) {
      scan(document.body);
      observe();
    } else {
      observer.disconnect();
      unwrapAll();
    }
  }
  chrome.storage.sync.get({ enabled: true, off: [] }, apply);
  chrome.storage.onChanged.addListener((_, area) => {
    if (area === 'sync') chrome.storage.sync.get({ enabled: true, off: [] }, apply);
  });
})();
