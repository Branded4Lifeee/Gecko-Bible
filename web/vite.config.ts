import { defineConfig, type Plugin } from 'vite';
import { createHash } from 'node:crypto';
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join, relative } from 'node:path';

/** Every file under a folder, as paths relative to [root]. */
function filesIn(dir: string, root: string): string[] {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    return statSync(path).isDirectory() ? filesIn(path, root) : [relative(root, path).replaceAll('\\', '/')];
  });
}

/** Writes sw.js with this build's files and a version made from them. */
function serviceWorker(): Plugin {
  return {
    name: 'service-worker',
    apply: 'build',
    generateBundle(_, bundle) {
      const pub = join(__dirname, 'public');
      const files = [
        ...Object.keys(bundle).filter((f) => !f.endsWith('.map')),
        ...['fonts', 'icons', 'brand'].flatMap((d) => filesIn(join(pub, d), pub)),
        'manifest.webmanifest',
      ].sort();
      const version = createHash('sha256').update(files.join('\n')).digest('hex').slice(0, 12);
      const source = readFileSync(join(__dirname, 'sw', 'sw.js'), 'utf8')
        .replace('__VERSION__', JSON.stringify(version))
        .replace('__APP_FILES__', JSON.stringify(files.filter((f) => f !== 'index.html')));
      this.emitFile({ type: 'asset', fileName: 'sw.js', source });
    },
  };
}
import { svelte } from '@sveltejs/vite-plugin-svelte';

export default defineConfig({
  // The study Bible is served at /StudyBible/; the landing page (landing/) at /.
  base: '/StudyBible/',
  plugins: [svelte(), serviceWorker()],
  build: { target: 'es2022', outDir: 'dist/StudyBible', emptyOutDir: true, assetsInlineLimit: 0 },
  test: { include: ['tests/**/*.test.ts'], environment: 'node' },
});
