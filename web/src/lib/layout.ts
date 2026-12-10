// How a verse is set: lines, room above and footnote marks. A port of
// lib/data/layout.dart and the reader's _spans in lib/reader/verse_tile.dart.

export interface Setting {
  g?: 1;
  l?: [number, number][];
  n?: [number, string][];
}

export type Piece = { text: string } | { note: number };

export interface Line {
  /** 0 runs from the margin, 1 to 4 are indents, 7 is set at the right, 8 centred. */
  level: number;
  pieces: Piece[];
}

/** The letter that marks note [index]: a to z, then aa, ab and so on. */
export function letter(index: number): string {
  return index < 26
    ? String.fromCharCode(97 + index)
    : String.fromCharCode(97 + Math.floor(index / 26) - 1) + String.fromCharCode(97 + (index % 26));
}

export function indent(level: number): number {
  return level >= 1 && level <= 4 ? level - 1 : 0;
}

/** The lines of a verse, one line for running text, with note marks in place. */
export function lines(text: string, setting: Setting | null, showNotes = true): Line[] {
  const starts = setting?.l?.length ? setting.l : [[0, 0] as [number, number]];
  const notes = showNotes ? (setting?.n ?? []) : [];
  const clamp = (n: number) => Math.max(0, Math.min(text.length, n));
  const out: Line[] = [];
  for (let i = 0; i < starts.length; i++) {
    const from = clamp(starts[i][0]);
    const next = i + 1 < starts.length ? clamp(starts[i + 1][0]) : text.length;
    let to = next;
    while (to > from && text[to - 1] === ' ') to--;
    const limit = i + 1 < starts.length ? starts[i + 1][0] : text.length;
    const pieces: Piece[] = [];
    let at = from;
    notes.forEach(([noteAt], n) => {
      if (noteAt > limit || (noteAt <= from && !(noteAt === 0 && from === 0))) return;
      const cut = Math.max(from, Math.min(to, noteAt));
      if (cut > at) pieces.push({ text: text.slice(at, cut) });
      at = cut;
      pieces.push({ note: n });
    });
    if (at < to) pieces.push({ text: text.slice(at, to) });
    out.push({ level: starts[i][1], pieces });
  }
  return out;
}
