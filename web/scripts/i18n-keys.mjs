// Finds every interface text passed to t(), tr() or msg() in src/, for the
// language lists in src/lib/i18n/lists/. Run on its own, it lists what each
// list is missing: node scripts/i18n-keys.mjs
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');

function files(dir) {
  return readdirSync(dir).flatMap((n) => {
    const p = join(dir, n);
    return statSync(p).isDirectory() ? files(p) : /\.(svelte|ts)$/.test(n) ? [p] : [];
  });
}

const CALL = /\b(?:t|tr|msg)\(\s*(?:'((?:[^'\\\n]|\\.)*)'|"((?:[^"\\\n]|\\.)*)")/g;
const unescape = (s) => s.replace(/\\(.)/g, '$1');

/** Every text, in the order first met. */
export function keys() {
  const out = new Set();
  for (const f of files(join(root, 'src'))) {
    for (const m of readFileSync(f, 'utf8').matchAll(CALL)) out.add(unescape(m[1] ?? m[2]));
  }
  return [...out];
}

export const LISTS = ['es', 'de', 'fr', 'it', 'vi'];
export const listPath = (code) => join(root, 'src/lib/i18n/lists', `${code}.json`);

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const all = keys();
  for (const code of LISTS) {
    let list = {};
    try {
      list = JSON.parse(readFileSync(listPath(code), 'utf8'));
    } catch {}
    const missing = all.filter((k) => !list[k]);
    console.log(`${code}: ${missing.length} missing of ${all.length}`);
    for (const k of missing) console.log(`  ${JSON.stringify(k)}`);
  }
}
