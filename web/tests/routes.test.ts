// Every address the app answers is sent to the Worker first, so a reload or a
// shared link opens the app instead of a missing file.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { isAppPage } from '../worker/routes';

const config = readFileSync(join(__dirname, '..', 'wrangler.jsonc'), 'utf8');
const routes = JSON.parse(/"run_worker_first":\s*(\[[^\]]*\])/.exec(config)![1]) as string[];

describe('app addresses', () => {
  const pages = ['mine', 'search', 'plans', 'guide', 'prayer', 'feasts', 'light', 'paths', 'memory', 'connections', 'glance', 'maps', 'timeline', 'charts'];
  it('the Worker opens the app for each one, and reaches them all', () => {
    for (const p of pages) {
      expect(isAppPage(`/StudyBible/${p}`), p).toBe(true);
      expect(routes, p).toContain(`/StudyBible/${p}`);
    }
    for (const p of ['read/jhn/3', 'plans/own.1', 'paths/new/2', 'maps/atlas', 'charts/kings', 'mine/x']) {
      expect(isAppPage(`/StudyBible/${p}`), p).toBe(true);
      expect(routes, p).toContain(`/StudyBible/${p.split('/')[0]}/*`);
    }
    expect(isAppPage('/StudyBible/data/books.json')).toBe(false);
    expect(isAppPage('/StudyBible/mapsx')).toBe(false);
  });
});
