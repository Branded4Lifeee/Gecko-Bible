// Fetches verses for the content script and the popup from branded4life.net,
// keeping the last few hundred answers so a passage is fetched once.
/* global chrome */
const SITE = 'https://branded4life.net/StudyBible/api/';
const kept = new Map();

async function ask(path) {
  if (kept.has(path)) return kept.get(path);
  try {
    const r = await fetch(SITE + path);
    const answer = await r.json();
    if (r.ok) {
      kept.set(path, answer);
      if (kept.size > 300) kept.delete(kept.keys().next().value);
    }
    return answer;
  } catch {
    return { error: 'The verse could not be fetched. Are you online?' };
  }
}

/** Days since 1970 by this computer's clock, so the verse changes at local midnight. */
function today() {
  const now = new Date();
  return Math.floor((now.getTime() - now.getTimezoneOffset() * 60000) / 86400000);
}

chrome.runtime.onMessage.addListener((message, _sender, reply) => {
  if (message?.type === 'verse' && typeof message.ref === 'string') {
    ask(`verse?ref=${encodeURIComponent(message.ref.slice(0, 80))}`).then(reply);
    return true;
  }
  if (message?.type === 'today') {
    ask(`today?day=${today()}`).then(reply);
    return true;
  }
  return false;
});
