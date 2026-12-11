// Which words of one wording are not in another (lib/data/word_diff.dart), so
// two translations of a verse can be read with their differences marked.

const key = (word: string) => word.toLowerCase().replace(/[^\p{L}\p{N}']/gu, '');

/** The words of [other], each with whether it has no match in [base]. */
export function differences(base: string, other: string): [string, boolean][] {
  const a = base.split(/\s+/).map(key);
  const words = other.trim().split(/\s+/);
  const b = words.map(key);
  const lengths = Array.from({ length: a.length + 1 }, () => new Array<number>(b.length + 1).fill(0));
  for (let i = a.length - 1; i >= 0; i--) {
    for (let j = b.length - 1; j >= 0; j--) {
      lengths[i][j] = a[i] === b[j] && b[j] ? lengths[i + 1][j + 1] + 1 : Math.max(lengths[i + 1][j], lengths[i][j + 1]);
    }
  }
  const shared = new Set<number>();
  let i = 0;
  let j = 0;
  while (i < a.length && j < b.length) {
    if (a[i] === b[j] && b[j]) {
      shared.add(j);
      i++;
      j++;
    } else if (lengths[i + 1][j] >= lengths[i][j + 1]) i++;
    else j++;
  }
  return words.map((w, n) => [w, !shared.has(n)]);
}
