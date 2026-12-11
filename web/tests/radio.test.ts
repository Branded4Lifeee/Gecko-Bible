import { describe, expect, it } from 'vitest';
import { tidy } from '../worker/radio';

const st = (o: Record<string, unknown>) => ({ stationuuid: 'a', name: 'Praise FM', url_resolved: 'https://x.example/stream', lastcheckok: 1, tags: 'christian,music', clickcount: 5, ...o });

describe('radio stations', () => {
  it('keeps working, secure stations, most chosen first, one of each', () => {
    const got = tidy([st({ stationuuid: 'b', name: 'Less', url_resolved: 'https://z.example/s', clickcount: 1 }), st({}), st({ stationuuid: 'c', name: 'Insecure', url_resolved: 'http://x.example/s' }), st({ stationuuid: 'd', name: 'Praise FM', url_resolved: 'https://y.example/s' }), st({ stationuuid: 'e', name: 'Broken', lastcheckok: 0 })]);
    expect(got.map((s) => s.name)).toEqual(['Praise FM', 'Less']);
  });
  it('drops talk, other faiths and television', () => {
    expect(tidy([st({ tags: 'christian,talk' }), st({ stationuuid: 'f', name: 'x', tags: 'islam' }), st({ stationuuid: 'g', name: 'tv', codec: 'H.264' })])).toEqual([]);
    expect(tidy([st({ tags: 'christian,talk,gospel music' })]).length).toBe(1);
    expect(tidy('nope')).toEqual([]);
  });
});
