// Builds the browser add-on (addon/) for Chrome and Edge, and for Firefox, in
// addon-dist/chrome and addon-dist/firefox. The two differ only in how the
// background script is given and in Firefox's id. Run: node scripts/addon.mjs
import { cpSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const web = join(dirname(fileURLToPath(import.meta.url)), '..');
const src = join(web, 'addon', 'src');
const base = JSON.parse(readFileSync(join(web, 'addon', 'manifest.json'), 'utf8'));
const names = JSON.parse(readFileSync(join(web, 'addon', 'names.json'), 'utf8'));

const targets = {
  chrome: { ...base, background: { service_worker: 'background.js' }, minimum_chrome_version: '111' },
  firefox: {
    ...base,
    background: { scripts: ['background.js'] },
    browser_specific_settings: {
      gecko: { id: 'verses@branded4life.net', strict_min_version: '140.0', data_collection_permissions: { required: ['none'] } },
      gecko_android: { strict_min_version: '140.0' },
    },
  },
};

for (const [name, manifest] of Object.entries(targets)) {
  const out = join(web, 'addon-dist', name);
  rmSync(out, { recursive: true, force: true });
  mkdirSync(out, { recursive: true });
  cpSync(src, out, { recursive: true });
  writeFileSync(join(out, 'names.js'), `// Made from addon/names.json by scripts/addon.mjs.\nvar B4L_NAMES = ${JSON.stringify(names)};\n`);
  writeFileSync(join(out, 'manifest.json'), `${JSON.stringify(manifest, null, 2)}\n`);
  console.log(`add-on for ${name}: addon-dist/${name} (version ${manifest.version})`);
}
