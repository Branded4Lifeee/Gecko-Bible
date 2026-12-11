import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
// @ts-expect-error A plain script, without types.
import { keys, LISTS, listPath } from '../scripts/i18n-keys.mjs';
import { t, setLang, fromBrowser, LANGUAGES } from '../src/lib/i18n/index.svelte';

const all: string[] = keys();
const placeholders = (s: string) => [...s.matchAll(/\{\w+\}/g)].map((m) => m[0]).sort();

describe('language lists', () => {
  it('finds the interface text', () => {
    expect(all).toContain('Reading display');
    expect(all).toContain('{n} verses to practice');
    expect(all.length).toBeGreaterThan(400);
  });

  for (const code of LISTS as string[]) {
    const list: Record<string, string> = JSON.parse(readFileSync(listPath(code), 'utf8'));
    it(`${code} has every text, with the same placeholders`, () => {
      expect(all.filter((k) => !list[k]?.trim())).toEqual([]);
      for (const k of all) expect([k, placeholders(list[k])]).toEqual([k, placeholders(k)]);
    });
    it(`${code} has nothing the site no longer uses`, () => {
      expect(Object.keys(list).filter((k) => !all.includes(k))).toEqual([]);
    });
    it(`${code} is offered in the picker`, () => {
      expect(LANGUAGES.some((l) => l.code === code)).toBe(true);
    });
  }
});

describe('t()', () => {
  it('translates, fills in and falls back to English', async () => {
    await setLang('de');
    expect(t('Reading display')).toBe('Leseansicht');
    expect(t('Day {n} of {all}', { n: 3, all: 90 })).toBe('Tag 3 von 90');
    expect(t('Not a text the site has')).toBe('Not a text the site has');
    await setLang('en');
    expect(t('Day {n} of {all}', { n: 3, all: 90 })).toBe('Day 3 of 90');
    expect(t('spacing|Close')).toBe('Close');
    await setLang('fr');
    expect(t('spacing|Close')).toBe('Serré');
    expect(t('Close')).toBe('Fermer');
    await setLang(null);
  });

  it('follows the browser to the first language it has', () => {
    expect(fromBrowser(['pt-BR', 'it-IT', 'es'])).toBe('it');
    expect(fromBrowser(['vi'])).toBe('vi');
    expect(fromBrowser(['ja-JP'])).toBe('en');
    expect(fromBrowser([])).toBe('en');
  });
});
