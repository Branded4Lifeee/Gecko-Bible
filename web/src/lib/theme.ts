// Follow a theme: every passage a topic lists, in the order of the books, so a
// reader can step through the whole Bible on one subject.

export type ThemePart = [number, string, string, string];
export type ThemeStep = { book: number; chapter: number; verse: number; endChapter: number; endVerse: number };

/** Reads a topic's references: "43.3.16 43.3.16-43.3.18 19.23.0". */
export function readRefs(refs: string): ThemeStep[] {
  return refs
    .split(' ')
    .filter(Boolean)
    .map((text) => {
      const ends = text.split('-');
      const [book, chapter, verse] = ends[0].split('.').map(Number);
      const [endChapter, endVerse] = ends.length > 1 ? ends[1].split('.').map(Number) : [chapter, verse];
      return { book, chapter, verse, endChapter, endVerse };
    })
    .filter((s) => Number.isFinite(s.book) && Number.isFinite(s.chapter));
}

/**
 * Every passage of a topic once, in the order of [order] (book ids as the
 * books are listed), then by chapter and verse.
 */
export function themeSteps(parts: ThemePart[], order: number[]): ThemeStep[] {
  const rank = new Map(order.map((id, i) => [id, i]));
  const seen = new Set<string>();
  const steps: ThemeStep[] = [];
  for (const [, , , refs] of parts) {
    for (const s of readRefs(refs)) {
      const key = `${s.book}.${s.chapter}.${s.verse}-${s.endChapter}.${s.endVerse}`;
      if (seen.has(key)) continue;
      seen.add(key);
      steps.push(s);
    }
  }
  const at = (id: number) => rank.get(id) ?? order.length + id;
  steps.sort((a, b) => at(a.book) - at(b.book) || a.chapter - b.chapter || a.verse - b.verse || a.endChapter - b.endChapter || a.endVerse - b.endVerse);
  // Verses next to each other, or overlapping, are read as one passage.
  const joined: ThemeStep[] = [];
  for (const s of steps) {
    const last = joined.at(-1);
    const single = (x: ThemeStep) => x.verse > 0 && x.endChapter === x.chapter && x.endVerse > 0;
    if (last && single(last) && single(s) && last.book === s.book && last.chapter === s.chapter && s.verse <= last.endVerse + 1) {
      last.endVerse = Math.max(last.endVerse, s.endVerse);
    } else {
      joined.push({ ...s });
    }
  }
  return joined;
}

/** The verse numbers of a step to show inside its first chapter: a whole chapter shows its first [most]. */
export function stepVerses(s: ThemeStep, last: number, most = 8): number[] {
  const from = s.verse || 1;
  const to = s.verse === 0 ? last : s.endChapter !== s.chapter ? last : Math.max(from, s.endVerse || from);
  const out: number[] = [];
  for (let v = from; v <= Math.min(to, last) && out.length < most; v++) out.push(v);
  return out;
}
