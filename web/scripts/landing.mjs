// Puts the landing page (landing/) at the top of the site, beside /StudyBible/.
import { cpSync, readdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const web = join(dirname(fileURLToPath(import.meta.url)), '..');
for (const name of readdirSync(join(web, 'landing'))) cpSync(join(web, 'landing', name), join(web, 'dist', name), { recursive: true });
console.log('landing page copied');
