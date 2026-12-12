// Optional accounts (notes/ACCOUNTS_DESIGN.md). An account is a name and the
// passkeys that sign in to it; it holds nothing about a reader's own notes.
// Everything on the site works without one.
//
// Sign-in sets one cookie on the site (HttpOnly, only sent to /StudyBible/api/).
// The Android app asks for the token in the answer instead and sends it as
// `Authorization: Bearer`. Only the SHA-256 of a token is kept.

import {
  generateRegistrationOptions,
  verifyRegistrationResponse,
  generateAuthenticationOptions,
  verifyAuthenticationResponse,
} from '@simplewebauthn/server';
import type { RegistrationResponseJSON, AuthenticationResponseJSON } from '@simplewebauthn/server';

/** The little of D1 used here (the tests run it on SQLite). */
interface D1Statement {
  bind(...values: unknown[]): D1Statement;
  first<T = Record<string, unknown>>(): Promise<T | null>;
  all<T = Record<string, unknown>>(): Promise<{ results: T[] }>;
  run(): Promise<unknown>;
}
export interface D1Database {
  prepare(sql: string): D1Statement;
  batch(statements: D1Statement[]): Promise<unknown>;
}

export interface Env {
  DB?: D1Database;
}

const COOKIE = 'b4l_session';
const COOKIE_PATH = '/StudyBible/api/';
const SESSION_DAYS = 180;
const DAY = 86_400_000;
const CHALLENGE_MS = 5 * 60_000;
const MAX_BODY = 20_000;
const COLOURS = 8;
const MAX_PASSKEYS = 10;
const MAX_SESSIONS = 20;

/** Requests per hour from one address, by action. */
export const LIMITS: Record<string, number> = { register: 10, login: 30, change: 120 };

const json = (body: unknown, status = 200, headers: Record<string, string> = {}) =>
  Response.json(body, { status, headers: { 'cache-control': 'private, no-store', ...headers } });
const fail = (error: string, status: number) => json({ error }, status);

const b64url = (bytes: Uint8Array) => btoa(String.fromCharCode(...bytes)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const fromB64url = (s: string) => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));
const random = (n: number) => b64url(crypto.getRandomValues(new Uint8Array(n)));
export async function sha256(text: string): Promise<string> {
  const d = new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text)));
  return Array.from(d, (b) => b.toString(16).padStart(2, '0')).join('');
}

/** A display name as kept: trimmed, single spaces, no control characters. Null when not allowed. */
export function cleanName(raw: unknown): string | null {
  if (typeof raw !== 'string') return null;
  const name = raw.normalize('NFC').replace(/[\p{Cc}\p{Cf}\u2028\u2029]/gu, '').replace(/\s+/g, ' ').trim();
  const length = [...name].length;
  return length >= 2 && length <= 40 ? name : null;
}

const cleanLabel = (raw: unknown) => (typeof raw === 'string' ? raw.replace(/[\p{Cc}\p{Cf}]/gu, '').trim().slice(0, 60) : '') || 'A device';

/** The passkey's site: branded4life.net for it and www, otherwise the address itself (previews). */
export function rpId(hostname: string): string {
  return hostname === 'branded4life.net' || hostname.endsWith('.branded4life.net') ? 'branded4life.net' : hostname;
}

async function overLimit(db: D1Database, action: string, request: Request, now: number): Promise<boolean> {
  const who = request.headers.get('cf-connecting-ip') ?? 'unknown';
  const key = `${action}:${(await sha256(`b4l limit ${who}`)).slice(0, 24)}`;
  const row = await db.prepare('SELECT count, reset FROM limits WHERE key = ?').bind(key).first<{ count: number; reset: number }>();
  if (!row || row.reset <= now) {
    await db.prepare('INSERT OR REPLACE INTO limits (key, count, reset) VALUES (?, 1, ?)').bind(key, now + 3_600_000).run();
    return false;
  }
  if (row.count >= (LIMITS[action] ?? 60)) return true;
  await db.prepare('UPDATE limits SET count = count + 1 WHERE key = ?').bind(key).run();
  return false;
}

const UNUSED_DAYS = 730;

/** Clears what has run out: challenges, limits, old sessions, and accounts unused for 2 years. */
export async function tidy(db: D1Database, now: number) {
  const gone = now - UNUSED_DAYS * DAY;
  await db.batch([
    db.prepare('DELETE FROM challenges WHERE expires < ?').bind(now),
    db.prepare('DELETE FROM limits WHERE reset < ?').bind(now),
    db.prepare('DELETE FROM sessions WHERE seen < ?').bind(now - SESSION_DAYS * DAY),
    db.prepare('DELETE FROM sessions WHERE user IN (SELECT id FROM users WHERE seen < ?)').bind(gone),
    db.prepare('DELETE FROM passkeys WHERE user IN (SELECT id FROM users WHERE seen < ?)').bind(gone),
    db.prepare('DELETE FROM users WHERE seen < ?').bind(gone),
  ]);
}

interface Session {
  id: string;
  user: string;
  seen: number;
}

function token(request: Request): string | null {
  const auth = request.headers.get('authorization');
  if (auth?.startsWith('Bearer ')) return auth.slice(7).trim() || null;
  const cookie = request.headers.get('cookie') ?? '';
  const m = cookie.match(/(?:^|;\s*)b4l_session=([A-Za-z0-9_-]{20,100})/);
  return m ? m[1] : null;
}

async function currentSession(db: D1Database, request: Request, now: number): Promise<Session | null> {
  const t = token(request);
  if (!t) return null;
  const s = await db.prepare('SELECT id, user, seen FROM sessions WHERE hash = ?').bind(await sha256(t)).first<Session>();
  if (!s) return null;
  if (s.seen < now - SESSION_DAYS * DAY) {
    await db.prepare('DELETE FROM sessions WHERE id = ?').bind(s.id).run();
    return null;
  }
  if (s.seen < now - DAY) {
    await db.batch([
      db.prepare('UPDATE sessions SET seen = ? WHERE id = ?').bind(now, s.id),
      db.prepare('UPDATE users SET seen = ? WHERE id = ?').bind(now, s.user),
    ]);
  }
  return s;
}

const cookieHeader = (value: string, maxAge: number) =>
  `${COOKIE}=${value}; Path=${COOKIE_PATH}; HttpOnly; Secure; SameSite=Lax; Max-Age=${maxAge}`;

/** Makes a session and answers with it: a cookie for the site, the token itself for the app. */
async function signedIn(db: D1Database, request: Request, user: string, label: string, now: number, extra: Record<string, unknown> = {}): Promise<Response> {
  const t = random(32);
  const id = random(9);
  // Keep the newest sessions only, so a lost list cannot grow without end.
  const old = await db.prepare('SELECT id FROM sessions WHERE user = ? ORDER BY seen DESC LIMIT -1 OFFSET ?').bind(user, MAX_SESSIONS - 1).all<{ id: string }>();
  await db.batch([
    ...old.results.map((r) => db.prepare('DELETE FROM sessions WHERE id = ?').bind(r.id)),
    db.prepare('INSERT INTO sessions (id, hash, user, label, created, seen) VALUES (?, ?, ?, ?, ?, ?)').bind(id, await sha256(t), user, label, now, now),
    db.prepare('UPDATE users SET seen = ? WHERE id = ?').bind(now, user),
  ]);
  const app = request.headers.get('x-b4l-client') === 'app';
  return json({ ...(await me(db, user, id)), ...extra, ...(app ? { token: t } : {}) }, 200, app ? {} : { 'set-cookie': cookieHeader(t, SESSION_DAYS * 86_400) });
}

async function me(db: D1Database, user: string, sessionId: string) {
  const u = await db.prepare('SELECT id, name, colour, created FROM users WHERE id = ?').bind(user).first<{ id: string; name: string; colour: number; created: number }>();
  const keys = await db.prepare('SELECT id, label, created, used FROM passkeys WHERE user = ? ORDER BY created').bind(user).all<{ id: string; label: string; created: number; used: number }>();
  const sessions = await db.prepare('SELECT id, label, created, seen FROM sessions WHERE user = ? ORDER BY seen DESC').bind(user).all<{ id: string; label: string; created: number; seen: number }>();
  return {
    account: u,
    passkeys: keys.results,
    sessions: sessions.results.map((s) => ({ ...s, current: s.id === sessionId })),
  };
}

async function readBody(request: Request): Promise<Record<string, unknown> | null> {
  const text = await request.text();
  if (text.length > MAX_BODY) return null;
  try {
    const v = JSON.parse(text || '{}');
    return v && typeof v === 'object' && !Array.isArray(v) ? v : null;
  } catch {
    return null;
  }
}

async function takeChallenge(db: D1Database, id: unknown, kind: string, now: number) {
  if (typeof id !== 'string' || id.length > 40) return null;
  const c = await db.prepare('SELECT challenge, kind, user, name, expires FROM challenges WHERE id = ?').bind(id).first<{ challenge: string; kind: string; user: string | null; name: string | null; expires: number }>();
  // Used once, whatever happens next.
  await db.prepare('DELETE FROM challenges WHERE id = ? OR expires < ?').bind(id, now).run();
  return c && c.kind === kind && c.expires > now ? c : null;
}

/** Answers /StudyBible/api/account…; [rest] is the path after "account". */
export async function account(request: Request, rest: string, env: Env, now = Date.now()): Promise<Response> {
  const db = env.DB;
  if (!db) return fail('Accounts are not ready yet.', 503);
  const url = new URL(request.url);
  const parts = rest.split('/').filter(Boolean);
  const method = request.method;
  const rp = rpId(url.hostname);
  const origin = url.origin;

  // Anything that changes something must carry this header. Other sites cannot
  // add it without the browser asking first, and this API allows no other site.
  if (method !== 'GET' && request.headers.get('x-b4l') !== '1') return fail('Not allowed.', 403);

  const session = await currentSession(db, request, now);

  // Sign up, or add a passkey to the account you are signed in to.
  if (parts[0] === 'register' && parts[1] === 'options' && method === 'POST') {
    if (await overLimit(db, 'register', request, now)) return fail('Too many tries. Wait an hour and try again.', 429);
    const body = await readBody(request);
    if (!body) return fail('That did not work. Try again.', 400);
    let userName: string;
    let userId: string;
    let exclude: { id: string }[] = [];
    if (session) {
      const count = await db.prepare('SELECT COUNT(*) AS n FROM passkeys WHERE user = ?').bind(session.user).first<{ n: number }>();
      if ((count?.n ?? 0) >= MAX_PASSKEYS) return fail('This account has as many passkeys as it can have.', 400);
      const u = await db.prepare('SELECT name FROM users WHERE id = ?').bind(session.user).first<{ name: string }>();
      userName = u?.name ?? 'Reader';
      userId = session.user;
      exclude = (await db.prepare('SELECT id FROM passkeys WHERE user = ?').bind(session.user).all<{ id: string }>()).results;
    } else {
      const name = cleanName(body.name);
      if (!name) return fail('Choose a name of 2 to 40 letters.', 400);
      if (body.adult !== true) return fail('Accounts are for people aged 13 and over.', 400);
      userName = name;
      userId = random(12);
    }
    const options = await generateRegistrationOptions({
      rpName: 'Branded 4 Life',
      rpID: rp,
      userName,
      userID: new TextEncoder().encode(userId),
      attestationType: 'none',
      excludeCredentials: exclude,
      authenticatorSelection: { residentKey: 'required', userVerification: 'preferred' },
    });
    const id = random(12);
    await db
      .prepare('INSERT INTO challenges (id, challenge, kind, user, name, expires) VALUES (?, ?, ?, ?, ?, ?)')
      .bind(id, options.challenge, 'register', userId, session ? null : userName, now + CHALLENGE_MS)
      .run();
    return json({ id, options });
  }

  if (parts[0] === 'register' && parts[1] === 'verify' && method === 'POST') {
    const body = await readBody(request);
    if (!body) return fail('That did not work. Try again.', 400);
    const c = await takeChallenge(db, body.id, 'register', now);
    if (!c?.user) return fail('That took too long. Try again.', 400);
    if (!session && !c.name) return fail('Sign in again first.', 401);
    if (session && c.user !== session.user) return fail('Sign in again first.', 401);
    let result;
    try {
      result = await verifyRegistrationResponse({
        response: body.response as RegistrationResponseJSON,
        expectedChallenge: c.challenge,
        expectedOrigin: origin,
        expectedRPID: rp,
        requireUserVerification: false,
      });
    } catch {
      return fail('The passkey could not be checked. Try again.', 400);
    }
    if (!result.verified) return fail('The passkey could not be checked. Try again.', 400);
    const cred = result.registrationInfo.credential;
    if (await db.prepare('SELECT 1 FROM passkeys WHERE id = ?').bind(cred.id).first()) return fail('That passkey is already in use.', 409);
    const label = cleanLabel(body.label);
    const add = db
      .prepare('INSERT INTO passkeys (id, user, public_key, counter, transports, label, created, used) VALUES (?, ?, ?, ?, ?, ?, ?, ?)')
      .bind(cred.id, c.user, b64url(cred.publicKey), cred.counter, JSON.stringify(cred.transports ?? []), label, now, now);
    if (session) {
      await add.run();
      return json(await me(db, session.user, session.id));
    }
    await db.batch([
      db.prepare('INSERT INTO users (id, name, colour, created, seen) VALUES (?, ?, ?, ?, ?)').bind(c.user, c.name, crypto.getRandomValues(new Uint8Array(1))[0] % COLOURS, now, now),
      add,
    ]);
    return signedIn(db, request, c.user, label, now);
  }

  if (parts[0] === 'login' && parts[1] === 'options' && method === 'POST') {
    if (await overLimit(db, 'login', request, now)) return fail('Too many tries. Wait an hour and try again.', 429);
    await tidy(db, now);
    const options = await generateAuthenticationOptions({ rpID: rp, userVerification: 'preferred' });
    const id = random(12);
    await db.prepare('INSERT INTO challenges (id, challenge, kind, expires) VALUES (?, ?, ?, ?)').bind(id, options.challenge, 'login', now + CHALLENGE_MS).run();
    return json({ id, options });
  }

  if (parts[0] === 'login' && parts[1] === 'verify' && method === 'POST') {
    const body = await readBody(request);
    if (!body) return fail('That did not work. Try again.', 400);
    const c = await takeChallenge(db, body.id, 'login', now);
    if (!c) return fail('That took too long. Try again.', 400);
    const response = body.response as AuthenticationResponseJSON;
    const credId = typeof response?.id === 'string' ? response.id : '';
    const key = await db.prepare('SELECT id, user, public_key, counter, transports FROM passkeys WHERE id = ?').bind(credId).first<{ id: string; user: string; public_key: string; counter: number; transports: string }>();
    if (!key) return fail('This passkey is not linked to an account here. It may have been removed.', 404);
    let result;
    try {
      result = await verifyAuthenticationResponse({
        response,
        expectedChallenge: c.challenge,
        expectedOrigin: origin,
        expectedRPID: rp,
        credential: { id: key.id, publicKey: fromB64url(key.public_key), counter: key.counter, transports: JSON.parse(key.transports) },
        requireUserVerification: false,
      });
    } catch {
      return fail('The passkey could not be checked. Try again.', 400);
    }
    if (!result.verified) return fail('The passkey could not be checked. Try again.', 400);
    await db.prepare('UPDATE passkeys SET counter = ?, used = ? WHERE id = ?').bind(result.authenticationInfo.newCounter, now, key.id).run();
    return signedIn(db, request, key.user, cleanLabel(body.label), now);
  }

  // Everything below needs a signed-in session.
  if (!session) return fail('Not signed in.', 401);

  if (parts.length === 0 && method === 'GET') return json(await me(db, session.user, session.id));

  if (parts.length === 0 && method === 'PATCH') {
    if (await overLimit(db, 'change', request, now)) return fail('Too many changes. Wait an hour and try again.', 429);
    const body = await readBody(request);
    if (!body) return fail('That did not work. Try again.', 400);
    if (body.name !== undefined) {
      const name = cleanName(body.name);
      if (!name) return fail('Choose a name of 2 to 40 letters.', 400);
      await db.prepare('UPDATE users SET name = ? WHERE id = ?').bind(name, session.user).run();
    }
    if (body.colour !== undefined) {
      if (!Number.isInteger(body.colour) || (body.colour as number) < 0 || (body.colour as number) >= COLOURS) return fail('That did not work. Try again.', 400);
      await db.prepare('UPDATE users SET colour = ? WHERE id = ?').bind(body.colour, session.user).run();
    }
    return json(await me(db, session.user, session.id));
  }

  if (parts[0] === 'logout' && method === 'POST') {
    await db.prepare('DELETE FROM sessions WHERE id = ?').bind(session.id).run();
    return json({ ok: true }, 200, { 'set-cookie': cookieHeader('', 0) });
  }

  if (parts[0] === 'sessions' && parts[1] && method === 'DELETE') {
    await db.prepare('DELETE FROM sessions WHERE id = ? AND user = ?').bind(parts[1], session.user).run();
    const headers: Record<string, string> = parts[1] === session.id ? { 'set-cookie': cookieHeader('', 0) } : {};
    return json(await me(db, session.user, session.id), 200, headers);
  }

  if (parts[0] === 'passkeys' && parts[1] && method === 'DELETE') {
    const count = await db.prepare('SELECT COUNT(*) AS n FROM passkeys WHERE user = ?').bind(session.user).first<{ n: number }>();
    if ((count?.n ?? 0) <= 1) return fail('This is the only way into your account, so it cannot be removed. Delete the account instead.', 400);
    await db.prepare('DELETE FROM passkeys WHERE id = ? AND user = ?').bind(decodeURIComponent(parts[1]), session.user).run();
    return json(await me(db, session.user, session.id));
  }

  if (parts[0] === 'export' && method === 'GET') {
    const data = await me(db, session.user, session.id);
    return json(
      { what: 'Your Branded 4 Life account', made: new Date(now).toISOString(), ...data, notes: 'Your notes, highlights and journal are not part of an account. They are in your backup file.' },
      200,
      { 'content-disposition': 'attachment; filename="branded-4-life-account.json"' },
    );
  }

  if (parts.length === 0 && method === 'DELETE') {
    const body = await readBody(request);
    if (body?.confirm !== 'delete') return fail('That did not work. Try again.', 400);
    await db.batch([
      db.prepare('DELETE FROM sessions WHERE user = ?').bind(session.user),
      db.prepare('DELETE FROM passkeys WHERE user = ?').bind(session.user),
      db.prepare('DELETE FROM challenges WHERE user = ?').bind(session.user),
      db.prepare('DELETE FROM users WHERE id = ?').bind(session.user),
    ]);
    return json({ ok: true }, 200, { 'set-cookie': cookieHeader('', 0) });
  }

  return fail('Not found', 404);
}
