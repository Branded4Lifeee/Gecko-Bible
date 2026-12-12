import { describe, expect, it } from 'vitest';
import { choices, coverage, TRACED } from '../src/lib/letters';

describe('letters course', () => {
  it('counts how much of the letter is under the strokes', () => {
    const letter = [255, 255, 255, 255, 0, 0];
    expect(coverage(letter, [9, 9, 0, 0, 9, 9])).toBe(0.5);
    expect(coverage(letter, [9, 9, 9, 0, 0, 0])).toBeGreaterThanOrEqual(TRACED);
    expect(coverage([0, 0], [9, 9])).toBe(0);
    // RGBA: only the alpha byte counts.
    expect(coverage([0, 0, 0, 255, 0, 0, 0, 0], [0, 0, 0, 1, 0, 0, 0, 0], 4)).toBe(1);
  });

  it('offers the right name among four, the same way each time', () => {
    const names = ['alpha', 'beta', 'gamma', 'delta', 'epsilon', 'zeta'];
    for (let i = 0; i < names.length; i++) {
      const c = choices(names, i);
      expect(c).toHaveLength(4);
      expect(new Set(c).size).toBe(4);
      expect(c).toContain(names[i]);
      expect(choices(names, i)).toEqual(c);
    }
  });

  it('offers the same names as the app', () => {
    const names = ['alpha', 'beta', 'gamma', 'delta', 'epsilon', 'zeta', 'eta', 'theta'];
    // test/letter_course_test.dart expects the same.
    expect([0, 3, 7].map((i) => choices(names, i))).toEqual([
      ['gamma', 'alpha', 'beta', 'delta'],
      ['delta', 'alpha', 'beta', 'eta'],
      ['theta', 'zeta', 'epsilon', 'gamma'],
    ]);
  });
});
