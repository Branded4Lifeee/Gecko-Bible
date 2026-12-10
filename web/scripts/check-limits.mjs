// Fails the build if the site would break Cloudflare's static asset limits:
// 20,000 files per version and 25 MiB per file. We hold a margin under both.
import { readdirSync, statSync } from 'node:fs';
import { join, dirname, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

const dist = join(dirname(fileURLToPath(import.meta.url)), '..', 'dist');
const MAX_FILES = 18000;
const MAX_BYTES = 24 * 1024 * 1024;

let count = 0;
let total = 0;
const tooBig = [];
function walk(dir) {
  for (const name of readdirSync(dir)) {
    const p = join(dir, name);
    const s = statSync(p);
    if (s.isDirectory()) walk(p);
    else {
      count++;
      total += s.size;
      if (s.size > MAX_BYTES) tooBig.push(`${relative(dist, p)} (${(s.size / 1048576).toFixed(1)} MiB)`);
    }
  }
}
walk(dist);
console.log(`dist: ${count} files, ${(total / 1048576).toFixed(1)} MiB`);
if (count > MAX_FILES) {
  console.error(`too many files: ${count} (limit we hold: ${MAX_FILES})`);
  process.exit(1);
}
if (tooBig.length) {
  console.error(`files over ${MAX_BYTES / 1048576} MiB:\n  ${tooBig.join('\n  ')}`);
  process.exit(1);
}
