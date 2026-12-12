// The code for reading with a friend, and the locking of what is sent.
//
// A room code is 11 random letters and digits and a check letter, shown as
// XXXX-XXXX-XXXX, short enough to read out over the phone. Two things come from
// it by HKDF-SHA-256: the room's name on the server and the AES-256-GCM key that
// locks every message. The code itself never leaves the device (links carry it
// after the #), so the server passes on bytes it cannot read. Rooms keep
// nothing and last only while someone is in them, which is why a shorter code
// than the sync code is enough.

import { msg } from '../i18n/msg';

const ALPHABET = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
const DIGITS = 11;
const MAGIC = new TextEncoder().encode('B4T1');
const SALT = new TextEncoder().encode('branded4life together');

export class RoomCodeError extends Error {}

const check = (digits: number[]) => digits.reduce((sum, d, i) => (sum + d * (2 * i + 1)) % 32, 0);

const show = (digits: number[]) => digits.map((d) => ALPHABET[d]).join('').match(/.{4}/g)!.join('-');

export function newRoomCode(): string {
  const digits = Array.from(crypto.getRandomValues(new Uint8Array(DIGITS)), (b) => b & 31);
  return show([...digits, check(digits)]);
}

/** The code as typed, cleaned (XXXX-XXXX-XXXX). Throws [RoomCodeError] when it is mistyped. */
export function parseRoomCode(typed: string): string {
  const clean = typed
    .toUpperCase()
    .replace(/[\s-]/g, '')
    .replace(/[IL]/g, '1')
    .replace(/O/g, '0');
  if (clean.length !== DIGITS + 1) throw new RoomCodeError(msg('A reading code has 12 letters and numbers'));
  const digits = [...clean].map((c) => ALPHABET.indexOf(c));
  if (digits.some((d) => d < 0)) throw new RoomCodeError(msg('That code has a letter that is not used in reading codes'));
  if (check(digits.slice(0, DIGITS)) !== digits[DIGITS]) throw new RoomCodeError(msg('That code has a mistake in it'));
  return show(digits);
}

/** The reading code in a pasted link (…#with=CODE) or on its own, or null. */
export function roomCodeFrom(text: string): string | null {
  const m = /(?:with=)?([0-9A-Za-z]{4}-?[0-9A-Za-z]{4}-?[0-9A-Za-z]{4})\s*$/.exec(text.trim());
  if (!m) return null;
  try {
    return parseRoomCode(m[1]);
  } catch {
    return null;
  }
}

export interface RoomKeys {
  /** The room's name on the server (32 hex digits). */
  id: string;
  key: CryptoKey;
}

const hex = (b: Uint8Array) => Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');

export async function roomKeys(code: string): Promise<RoomKeys> {
  const clean = parseRoomCode(code).replace(/-/g, '');
  const master = await crypto.subtle.importKey('raw', new TextEncoder().encode(clean), 'HKDF', false, ['deriveBits', 'deriveKey']);
  const params = (info: string) => ({ name: 'HKDF', hash: 'SHA-256', salt: SALT, info: new TextEncoder().encode(info) });
  const id = new Uint8Array(await crypto.subtle.deriveBits(params('b4l together id'), master, 128));
  const key = await crypto.subtle.deriveKey(params('b4l together key'), master, { name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt']);
  return { id: hex(id), key };
}

/** What each person in a room sends: who they are, where they are reading, and their highlights there. */
export interface Presence {
  v: 1;
  name: string;
  book: number;
  chapter: number;
  /** The verse they have picked, if any. */
  verse: number | null;
  /** [verse, highlight colour 0 to 3] for the chapter they are on. */
  marks: [number, number][];
}

export function checkedPresence(raw: unknown): Presence | null {
  if (!raw || typeof raw !== 'object') return null;
  const p = raw as Record<string, unknown>;
  const int = (n: unknown, lo: number, hi: number) => typeof n === 'number' && Number.isInteger(n) && n >= lo && n <= hi;
  if (p.v !== 1 || typeof p.name !== 'string' || !int(p.book, 1, 400) || !int(p.chapter, 1, 200)) return null;
  if (p.verse !== null && !int(p.verse, 0, 200)) return null;
  if (!Array.isArray(p.marks) || p.marks.length > 200) return null;
  const marks: [number, number][] = [];
  for (const m of p.marks) {
    if (!Array.isArray(m) || !int(m[0], 0, 200) || !int(m[1], 0, 3)) return null;
    marks.push([m[0], m[1]]);
  }
  return { v: 1, name: p.name.slice(0, 30), book: p.book as number, chapter: p.chapter as number, verse: p.verse as number | null, marks };
}

export async function lockPresence(keys: RoomKeys, p: Presence): Promise<Uint8Array> {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const sealed = new Uint8Array(
    await crypto.subtle.encrypt(
      { name: 'AES-GCM', iv, additionalData: new TextEncoder().encode(keys.id) },
      keys.key,
      new TextEncoder().encode(JSON.stringify(p)) as BufferSource,
    ),
  );
  const out = new Uint8Array(MAGIC.length + iv.length + sealed.length);
  out.set(MAGIC, 0);
  out.set(iv, MAGIC.length);
  out.set(sealed, MAGIC.length + iv.length);
  return out;
}

/** The presence in a message, or null when it is damaged or was locked with another code. */
export async function unlockPresence(keys: RoomKeys, bytes: Uint8Array): Promise<Presence | null> {
  if (bytes.length < MAGIC.length + 12 + 16 || MAGIC.some((b, i) => bytes[i] !== b)) return null;
  try {
    const plain = await crypto.subtle.decrypt(
      { name: 'AES-GCM', iv: bytes.slice(MAGIC.length, MAGIC.length + 12), additionalData: new TextEncoder().encode(keys.id) },
      keys.key,
      bytes.slice(MAGIC.length + 12) as BufferSource,
    );
    return checkedPresence(JSON.parse(new TextDecoder().decode(plain)));
  } catch {
    return null;
  }
}
