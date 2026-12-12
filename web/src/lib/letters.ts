// The letters course (Learn Hebrew and Greek): one letter at a time, traced by
// finger, with a quick check. The app does the same (lib/study/letter_course.dart).

/**
 * How much of a letter has been traced: the share of the letter's own pixels
 * that lie under a stroke. Both are alpha channels of the same size, one byte
 * a pixel (or RGBA, with [stride] 4).
 */
export function coverage(letter: ArrayLike<number>, drawn: ArrayLike<number>, stride = 1): number {
  let inside = 0;
  let covered = 0;
  for (let i = stride - 1; i < letter.length; i += stride) {
    if (letter[i] > 96) {
      inside++;
      if (drawn[i] > 0) covered++;
    }
  }
  return inside === 0 ? 0 : covered / inside;
}

/** Traced well enough to move on. */
export const TRACED = 0.6;

/**
 * Four names to choose from for letter [index]: its own and three others,
 * the same each time for the same letter, in a shuffled order.
 */
export function choices(names: string[], index: number): string[] {
  if (names.length < 4) return [...names];
  let seed = index * 7919 + 13;
  const next = () => {
    seed = (Math.imul(seed, 1103515245) + 12345) & 0x7fffffff;
    return seed;
  };
  const picked = new Set([index]);
  while (picked.size < 4) picked.add(next() % names.length);
  const out = [...picked].map((i) => names[i]);
  for (let i = out.length - 1; i > 0; i--) {
    const j = next() % (i + 1);
    [out[i], out[j]] = [out[j], out[i]];
  }
  return out;
}
