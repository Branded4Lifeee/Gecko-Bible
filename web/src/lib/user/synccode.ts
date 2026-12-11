// The sync code, and the locking of what is sent. The code is 120 random bits
// made on the device, shown as 25 letters and digits (the last one checks for
// typing mistakes). Three things come from it, each by HKDF-SHA-256: the name
// of the copy on the server, a password the server checks before it changes
// that copy, and the AES-256-GCM key that locks it. The key never leaves the
// device, so the server holds only locked bytes it cannot read.
//
// What is locked: the app's backup text (backup.ts) inside a little JSON
// envelope, gzipped. Any app that can read a backup can join in, given the code.

import { msg } from '../i18n/msg';

// Crockford's base 32: no I, L, O or U, so 1/I/L and 0/O read the same.
const ALPHABET = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
const SECRET_BYTES = 15;
const MAGIC = new TextEncoder().encode('B4L1');
const SALT = new TextEncoder().encode('branded4life sync');

export class SyncCodeError extends Error {}

function check(digits: number[]): number {
  let sum = 0;
  // Odd weights, so any one wrong letter changes the sum.
  digits.forEach((d, i) => (sum = (sum + d * (2 * i + 1)) % 32));
  return sum;
}

/** The code for [secret] (15 bytes), as XXXXX-XXXXX-XXXXX-XXXXX-XXXXX. */
export function formatCode(secret: Uint8Array): string {
  const digits: number[] = [];
  let bits = 0;
  let value = 0;
  for (const byte of secret) {
    value = (value << 8) | byte;
    bits += 8;
    while (bits >= 5) {
      digits.push((value >> (bits - 5)) & 31);
      bits -= 5;
    }
    value &= (1 << bits) - 1;
  }
  digits.push(check(digits));
  const s = digits.map((d) => ALPHABET[d]).join('');
  return s.match(/.{5}/g)!.join('-');
}

/** A new random code. */
export function newCode(): string {
  return formatCode(crypto.getRandomValues(new Uint8Array(SECRET_BYTES)));
}

/** The secret in a typed code. Throws [SyncCodeError] when it is mistyped. */
export function parseCode(typed: string): Uint8Array {
  const clean = typed
    .toUpperCase()
    .replace(/[\s-]/g, '')
    .replace(/[IL]/g, '1')
    .replace(/O/g, '0');
  if (clean.length !== 25) throw new SyncCodeError(msg('A sync code has 25 letters and numbers'));
  const digits = [...clean].map((c) => ALPHABET.indexOf(c));
  if (digits.some((d) => d < 0)) throw new SyncCodeError(msg('That code has a letter that is not used in sync codes'));
  if (check(digits.slice(0, 24)) !== digits[24]) throw new SyncCodeError(msg('That code has a mistake in it'));
  const out = new Uint8Array(SECRET_BYTES);
  let bits = 0;
  let value = 0;
  let i = 0;
  for (const d of digits.slice(0, 24)) {
    value = (value << 5) | d;
    bits += 5;
    if (bits >= 8) {
      out[i++] = (value >> (bits - 8)) & 255;
      bits -= 8;
      value &= (1 << bits) - 1;
    }
  }
  return out;
}

export interface SyncKeys {
  /** The copy's name on the server (32 hex digits). */
  id: string;
  /** The password the server checks (43 characters). */
  auth: string;
  key: CryptoKey;
}

const hex = (b: Uint8Array) => Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
const b64url = (b: Uint8Array) => btoa(String.fromCharCode(...b)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');

export async function deriveKeys(code: string): Promise<SyncKeys> {
  const secret = parseCode(code);
  const master = await crypto.subtle.importKey('raw', secret as BufferSource, 'HKDF', false, ['deriveBits', 'deriveKey']);
  const params = (info: string) => ({ name: 'HKDF', hash: 'SHA-256', salt: SALT, info: new TextEncoder().encode(info) });
  const id = new Uint8Array(await crypto.subtle.deriveBits(params('b4l sync id'), master, 128));
  const auth = new Uint8Array(await crypto.subtle.deriveBits(params('b4l sync auth'), master, 256));
  const key = await crypto.subtle.deriveKey(params('b4l sync key'), master, { name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt']);
  return { id: hex(id), auth: b64url(auth), key };
}

async function pipe(bytes: Uint8Array, stream: CompressionStream | DecompressionStream): Promise<Uint8Array> {
  const out = new Response(new Blob([bytes as BlobPart]).stream().pipeThrough(stream));
  return new Uint8Array(await out.arrayBuffer());
}

/** What is synced: a backup's text, and when and where it was written. */
export interface Envelope {
  v: 1;
  at: number;
  backup: string;
}

export async function lock(keys: SyncKeys, backup: string, at = Date.now()): Promise<Uint8Array> {
  const plain = await pipe(new TextEncoder().encode(JSON.stringify({ v: 1, at, backup } satisfies Envelope)), new CompressionStream('gzip'));
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const sealed = new Uint8Array(
    await crypto.subtle.encrypt({ name: 'AES-GCM', iv, additionalData: new TextEncoder().encode(keys.id) }, keys.key, plain as BufferSource),
  );
  const out = new Uint8Array(MAGIC.length + iv.length + sealed.length);
  out.set(MAGIC, 0);
  out.set(iv, MAGIC.length);
  out.set(sealed, MAGIC.length + iv.length);
  return out;
}

export async function unlock(keys: SyncKeys, bytes: Uint8Array): Promise<Envelope> {
  if (bytes.length < MAGIC.length + 12 + 16 || MAGIC.some((b, i) => bytes[i] !== b)) throw new SyncCodeError(msg('The synced copy is damaged'));
  const iv = bytes.slice(MAGIC.length, MAGIC.length + 12);
  let plain: Uint8Array;
  try {
    plain = new Uint8Array(
      await crypto.subtle.decrypt({ name: 'AES-GCM', iv, additionalData: new TextEncoder().encode(keys.id) }, keys.key, bytes.slice(MAGIC.length + 12) as BufferSource),
    );
  } catch {
    throw new SyncCodeError(msg('The synced copy could not be unlocked with this code'));
  }
  const env = JSON.parse(new TextDecoder().decode(await pipe(plain, new DecompressionStream('gzip')))) as Envelope;
  if (env.v !== 1 || typeof env.backup !== 'string') throw new SyncCodeError(msg('The synced copy was made by a newer version. Update the app.'));
  return env;
}
