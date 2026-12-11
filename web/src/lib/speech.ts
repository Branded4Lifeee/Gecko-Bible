// The browser's own voices (the app's "phone's voice"): speechSynthesis.

export const canSpeak = typeof window !== 'undefined' && 'speechSynthesis' in window;

let voices: SpeechSynthesisVoice[] = [];
function refresh() {
  voices = speechSynthesis.getVoices();
}
if (canSpeak) {
  refresh();
  speechSynthesis.addEventListener?.('voiceschanged', refresh);
}

/** The best voice for a language ("en", "he", "el"), or null if the device has none. */
export function voiceFor(lang: string): SpeechSynthesisVoice | null {
  if (!canSpeak) return null;
  if (!voices.length) refresh();
  const mine = voices.filter((v) => v.lang.toLowerCase().startsWith(lang));
  return mine.find((v) => v.localService) ?? mine[0] ?? null;
}

/** Says [text] once, stopping anything already speaking. Resolves when it ends. */
export function say(text: string, lang = 'en', rate = 1): Promise<void> {
  if (!canSpeak) return Promise.resolve();
  speechSynthesis.cancel();
  return new Promise((resolve) => {
    const u = new SpeechSynthesisUtterance(text);
    const v = voiceFor(lang);
    if (v) u.voice = v;
    u.lang = v?.lang ?? lang;
    u.rate = rate;
    u.onend = u.onerror = () => resolve();
    speechSynthesis.speak(u);
  });
}

export function hush() {
  if (canSpeak) speechSynthesis.cancel();
}
