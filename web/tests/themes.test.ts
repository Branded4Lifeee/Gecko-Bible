import { describe, expect, it } from 'vitest';
import { contrast, themes, themeNames } from '../src/lib/themes';
import { isHeld } from '../worker/region';

describe('looks', () => {
  it('has the four looks of the app', () => {
    expect(themeNames).toEqual(['dark', 'light', 'sepia', 'woodsy']);
  });
  for (const name of themeNames) {
    it(`${name}: text is easy to read`, () => {
      const t = themes[name];
      expect(contrast(t.text, t.base)).toBeGreaterThanOrEqual(7);
      expect(contrast(t.muted, t.base)).toBeGreaterThanOrEqual(4.5);
    });
  }
});

describe('United Kingdom gate', () => {
  it('holds the King James back in the UK and its dependencies', () => {
    for (const c of ['GB', 'UK', 'GG', 'JE', 'IM', 'gb']) expect(isHeld('/StudyBible/data/kjv/1.json', c)).toBe(true);
  });
  it('serves it elsewhere and leaves other files alone', () => {
    expect(isHeld('/StudyBible/data/kjv/1.json', 'US')).toBe(false);
    expect(isHeld('/StudyBible/data/kjv/1.json', null)).toBe(false);
    expect(isHeld('/StudyBible/data/text/1.json', 'GB')).toBe(false);
  });
});
