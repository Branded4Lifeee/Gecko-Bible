/* global chrome */
const $ = (id) => document.getElementById(id);

function show(answer, textEl, refEl) {
  if (!answer || answer.error) {
    textEl.textContent = answer?.error ?? 'The verse could not be fetched. Are you online?';
    refEl.hidden = true;
    return;
  }
  textEl.textContent = '';
  const verses = answer.verses ?? [[0, answer.text]];
  verses.forEach(([n, t], i) => {
    if (verses.length > 1) {
      const sup = document.createElement('sup');
      sup.textContent = n;
      textEl.append(sup);
    }
    textEl.append(t + (i < verses.length - 1 ? ' ' : ''));
  });
  if (answer.more) textEl.append(' …');
  refEl.hidden = false;
  refEl.textContent = answer.reference;
  refEl.href = answer.link;
}

chrome.runtime.sendMessage({ type: 'today' }, (a) => show(a, $('today-text'), $('today-ref')));

$('look').addEventListener('submit', (e) => {
  e.preventDefault();
  const ref = $('ref').value.trim();
  if (!ref) return;
  $('found').hidden = false;
  $('found-text').textContent = 'Finding…';
  $('found-ref').hidden = true;
  chrome.runtime.sendMessage({ type: 'verse', ref }, (a) => show(a, $('found-text'), $('found-ref')));
});

// Switches: everywhere, and the site in the current tab.
let host = null;
function render({ enabled, off }) {
  $('on').checked = enabled !== false;
  $('site-row').hidden = !host || enabled === false;
  $('site').checked = !!host && !off.includes(host);
  $('off-list').hidden = !off.length;
  $('off-list').textContent = off.length ? `Off on: ${off.join(', ')}` : '';
}
const load = () => chrome.storage.sync.get({ enabled: true, off: [] }, render);

chrome.tabs.query({ active: true, currentWindow: true }, (tabs) => {
  try {
    const url = new URL(tabs?.[0]?.url ?? '');
    if (url.protocol === 'http:' || url.protocol === 'https:') {
      host = url.hostname;
      $('site-name').textContent = host;
    }
  } catch {
    host = null;
  }
  load();
});

$('on').addEventListener('change', (e) => chrome.storage.sync.set({ enabled: e.target.checked }, load));
$('site').addEventListener('change', (e) => {
  chrome.storage.sync.get({ off: [] }, ({ off }) => {
    const next = e.target.checked ? off.filter((h) => h !== host) : [...new Set([...off, host])];
    chrome.storage.sync.set({ off: next }, load);
  });
});
