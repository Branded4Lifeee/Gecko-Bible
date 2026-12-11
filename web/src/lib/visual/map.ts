// The map of the Bible lands (lib/study/bible_map.dart, atlas_screen.dart):
// coasts, rivers and lakes, drawn as SVG paths.
import { at } from '../base';
import { allNames, type NameUse } from '../search';

export type MapLines = Record<'coast' | 'river' | 'lake', number[][]>;

let loaded: Promise<MapLines> | null = null;
export function mapLines(): Promise<MapLines> {
  loaded ??= fetch(at('data/map.json')).then((r) => {
    if (!r.ok) throw new Error(`map: ${r.status}`);
    return r.json() as Promise<MapLines>;
  });
  loaded.catch(() => (loaded = null));
  return loaded;
}

/** The lands of the Bible, in degrees. */
export const BOUNDS = { south: 8, north: 46, west: 10, east: 52 };
/** Degrees of longitude are narrower than degrees of latitude here. */
export const NARROW = 0.85;

/** Map units: x is longitude squeezed, y is latitude turned over. */
export const project = (lat: number, lon: number): [number, number] => [(lon - BOUNDS.west) * NARROW, BOUNDS.north - lat];

/** Each layer as one SVG path. */
export function paths(lines: MapLines): Record<keyof MapLines, string> {
  const one = (ls: number[][]) =>
    ls
      .map((l) => {
        let d = '';
        for (let i = 0; i < l.length; i += 2) {
          const [x, y] = project(l[i + 1], l[i]);
          d += `${i ? 'L' : 'M'}${x.toFixed(3)} ${y.toFixed(3)}`;
        }
        return d;
      })
      .join('');
  return { coast: one(lines.coast), river: one(lines.river), lake: one(lines.lake) };
}

export const LANDMARKS: [string, number, number][] = [
  ['Jerusalem', 31.78, 35.23],
  ['Damascus', 33.51, 36.29],
  ['Babylon', 32.54, 44.42],
  ['Memphis', 29.85, 31.25],
  ['Rome', 41.89, 12.49],
  ['Athens', 37.98, 23.73],
  ['Antioch', 36.2, 36.16],
];

export type MappedPlace = NameUse & { lat: number; lon: number };

/** Every place that can be shown, the most often named first. */
export async function places(): Promise<MappedPlace[]> {
  return (await allNames()).filter((n): n is MappedPlace => n.kind === 'Place' && n.lat != null && n.lon != null).sort((a, b) => b.uses - a.uses);
}

/** Places on the map in the order the Bible first names them. */
export async function debuts(): Promise<MappedPlace[]> {
  const { south, north, west, east } = BOUNDS;
  return (await places())
    // As the app: places first named in the Bible's own books (1 to 83).
    .filter((p) => p.firstId != null && p.firstId < 84e7 && p.lat >= south && p.lat <= north && p.lon >= west && p.lon <= east)
    .sort((a, b) => a.firstId! - b.firstId! || a.name.localeCompare(b.name));
}

/** The view box around a place, wide enough to show Jerusalem too. */
export function viewAround(lat: number, lon: number): [number, number, number, number] {
  const far = Math.max(Math.abs(lat - 31.78), Math.abs(lon - 35.23));
  const span = Math.min(56, Math.max(5, far * 2.4));
  const [x, y] = project(lat, lon);
  return [x - span / 2, y - span / 2, span, span];
}
