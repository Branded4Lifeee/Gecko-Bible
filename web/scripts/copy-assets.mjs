// Copies the shared files the site uses from the app's folders, so there is
// one source for each (fonts, icons). The copies are not committed.
import { cpSync, mkdirSync, existsSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const web = join(dirname(fileURLToPath(import.meta.url)), '..');
const root = join(web, '..');
const out = join(web, 'public');

const copies = [
  ['assets/fonts/Spectral-Regular.ttf', 'fonts/Spectral-Regular.ttf'],
  ['assets/fonts/Spectral-SemiBold.ttf', 'fonts/Spectral-SemiBold.ttf'],
  ['assets/fonts/ZillaSlab-Regular.ttf', 'fonts/ZillaSlab-Regular.ttf'],
  ['assets/fonts/ZillaSlab-SemiBold.ttf', 'fonts/ZillaSlab-SemiBold.ttf'],
  ['assets/fonts/AtkinsonHyperlegible-Regular.ttf', 'fonts/AtkinsonHyperlegible-Regular.ttf'],
  ['assets/fonts/NotoSerifHebrew.ttf', 'fonts/NotoSerifHebrew.ttf'],
  ['assets/fonts/NotoSansSyriac.ttf', 'fonts/NotoSansSyriac.ttf'],
  ['assets/brand/mark.webp', 'brand/mark.webp'],
  ['assets/brand/web/icon-192.png', 'icons/icon-192.png'],
  ['assets/brand/web/icon-512.png', 'icons/icon-512.png'],
  ['assets/brand/web/icon-maskable-512.png', 'icons/icon-maskable-512.png'],
  ['assets/brand/web/apple-touch-icon.png', 'icons/apple-touch-icon.png'],
  ['assets/brand/web/favicon.png', 'icons/favicon.png'],
  ['assets/brand/web/social.jpg', 'icons/social.jpg'],
];
for (const n of ['today', 'read', 'study', 'library', 'yours']) {
  for (const f of [`${n}.png`, `${n}-on.png`]) copies.push([`assets/brand/nav/${f}`, `brand/nav/${f}`]);
}

for (const [from, to] of copies) {
  const src = join(root, from);
  if (!existsSync(src)) {
    console.error(`missing ${from}`);
    process.exit(1);
  }
  const dest = join(out, to);
  mkdirSync(dirname(dest), { recursive: true });
  cpSync(src, dest);
}
console.log(`copied ${copies.length} shared files`);
