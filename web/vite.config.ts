import { defineConfig } from 'vite';
import { svelte } from '@sveltejs/vite-plugin-svelte';

export default defineConfig({
  // The study Bible is served at /StudyBible/; the landing page (landing/) at /.
  base: '/StudyBible/',
  plugins: [svelte()],
  build: { target: 'es2022', outDir: 'dist/StudyBible', emptyOutDir: true, assetsInlineLimit: 0 },
  test: { include: ['tests/**/*.test.ts'], environment: 'node' },
});
