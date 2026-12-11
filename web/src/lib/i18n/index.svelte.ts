// Menus and interface text in other languages. The Bible text is not translated.
//
// Interface text is written in English in the components and passed through t(),
// which looks it up in the chosen language's list (lists/<code>.json, keyed by the
// English text). Anything missing stays in English. tests/i18n.test.ts checks that
// every list has every t() text in the source, with the same {placeholders}.
export { msg } from './msg';

export const LANGUAGES = [
  { code: 'en', name: 'English' },
  { code: 'es', name: 'Español' },
  { code: 'de', name: 'Deutsch' },
  { code: 'fr', name: 'Français' },
  { code: 'it', name: 'Italiano' },
  { code: 'vi', name: 'Tiếng Việt' },
] as const;
export type Lang = (typeof LANGUAGES)[number]['code'];

// Each list is fetched only when its language is chosen.
const FILES = import.meta.glob<Record<string, string>>('./lists/*.json', { import: 'default' });
let list: Record<string, string> = $state({});
const KEY = 'b4l.lang';

const isLang = (x: unknown): x is Lang => LANGUAGES.some((l) => l.code === x);

/** The first of the browser's languages that the site has, else English. */
export function fromBrowser(tags: readonly string[] = typeof navigator === 'undefined' ? [] : navigator.languages ?? [navigator.language]): Lang {
  for (const tag of tags) {
    const code = tag.toLowerCase().split('-')[0];
    if (isLang(code)) return code;
  }
  return 'en';
}

function stored(): Lang | null {
  try {
    const v = localStorage.getItem(KEY);
    return isLang(v) ? v : null;
  } catch {
    return null;
  }
}

export const lang = $state({ code: stored() ?? fromBrowser(), chosen: stored() !== null });

function mark() {
  if (typeof document !== 'undefined') document.documentElement.lang = lang.code;
}

/** Loads a language's list, then switches to it. */
let asked: Lang = lang.code;
async function use(code: Lang) {
  asked = code;
  const got = code === 'en' ? {} : await FILES[`./lists/${code}.json`]().catch(() => ({}));
  if (asked !== code) return;
  list = got;
  lang.code = code;
  mark();
}
/** The first language's list; the page waits for it before it first shows. */
export const ready = use(lang.code);

/** Choose a language, or null to follow the browser again. */
export function setLang(code: Lang | null): Promise<void> {
  try {
    if (code) localStorage.setItem(KEY, code);
    else localStorage.removeItem(KEY);
  } catch {}
  lang.chosen = code !== null;
  return use(code ?? fromBrowser());
}

/** Interface text in the chosen language. {name} in the text is filled from vars.
 * "context|Text" tells apart the same English word used two ways (shown as "Text"). */
export function t(text: string, vars?: Record<string, string | number>): string {
  const out = (lang.code === 'en' ? undefined : list[text]) || text.slice(text.indexOf('|') + 1);
  return vars ? out.replace(/\{(\w+)\}/g, (m, k: string) => (k in vars ? String(vars[k]) : m)) : out;
}

/** Numbers and dates written the chosen language's way. */
export const locale = () => (lang.code === 'en' ? 'en-GB' : lang.code);
