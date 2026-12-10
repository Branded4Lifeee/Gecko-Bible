// Finding by meaning works out the same as the app (lib/data/meaning.dart),
// checked with the app's own fixture (test/fixtures/meaning.json).
import { describe, expect, it } from 'vitest';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { MeaningIndex } from '../src/lib/meaning';

const root = join(__dirname, '..', '..');
const file = join(root, 'assets', 'meaning.bin');
const fixture = JSON.parse(readFileSync(join(root, 'test', 'fixtures', 'meaning.json'), 'utf8'));

describe.skipIf(!existsSync(file))('meaning', () => {
  const index = MeaningIndex.read(new Uint8Array(readFileSync(file)));

  it('holds every verse', () => {
    expect(index.dims).toBe(128);
    expect(index.verses).toBeGreaterThan(52000);
    expect(index.scale).toBeGreaterThan(1);
  });

  it('cuts words into pieces as the original does', () => {
    for (const [text, ids] of fixture.tokens) expect(index.pieceIds(text), text).toEqual(ids);
  });

  it('puts the same verses first as the Python check', () => {
    for (const { query, best } of fixture.answers) {
      const expected = (best as number[][]).map((b) => `${b[0]}.${b[1]}.${b[2]}`);
      const found = index.find(query, 10).map((h) => `${h.book}.${h.chapter}.${h.verse}`);
      if (!expected.length) {
        expect(found, query).toEqual([]);
        continue;
      }
      expect(found[0], query).toBe(expected[0]);
      expect(expected.slice(0, 5).filter((e) => found.slice(0, 5).includes(e)).length, query).toBeGreaterThanOrEqual(4);
    }
  });
});
