// Adds the accounts database to wrangler.jsonc for publishing, given its id
// (the Website workflow finds or makes it). Without an id the site is
// published without it, and the account API answers "not ready yet".
import { readFileSync, writeFileSync } from 'node:fs';

const id = process.argv[2];
if (!id || !/^[0-9a-f-]{36}$/.test(id)) {
  console.log('No accounts database; publishing without it.');
  process.exit(0);
}
const file = new URL('../wrangler.jsonc', import.meta.url);
const text = readFileSync(file, 'utf8');
if (text.includes('"d1_databases"')) process.exit(0);
const entry = `"d1_databases": [{ "binding": "DB", "database_name": "branded-4-life-accounts", "database_id": "${id}", "migrations_dir": "worker/migrations" }],\n  "observability"`;
if (!text.includes('"observability"')) throw new Error('wrangler.jsonc has changed; update scripts/d1-binding.mjs');
writeFileSync(file, text.replace('"observability"', entry));
console.log('Accounts database bound.');
