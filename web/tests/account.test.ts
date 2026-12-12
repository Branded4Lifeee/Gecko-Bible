// Optional accounts: sign up and sign in with a passkey (a real P-256 key made
// here, signing as a phone would), sessions, names, export and delete.
import { describe, expect, it } from 'vitest';
import { account, cleanName, rpId, type Env } from '../worker/account';
import { fakeD1 } from './d1';

const ORIGIN = 'https://branded4life.net';
const b64url = (b: Uint8Array) => Buffer.from(b).toString('base64url');
const sha = async (b: Uint8Array) => new Uint8Array(await crypto.subtle.digest('SHA-256', b as BufferSource));
const cat = (...parts: Uint8Array[]) => {
  const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0));
  let i = 0;
  for (const p of parts) (out.set(p, i), (i += p.length));
  return out;
};

// Just enough CBOR for an attestation object and a COSE key.
function cbor(v: unknown): Uint8Array {
  const head = (major: number, n: number) =>
    n < 24 ? Uint8Array.of((major << 5) | n) : n < 256 ? Uint8Array.of((major << 5) | 24, n) : Uint8Array.of((major << 5) | 25, n >> 8, n & 255);
  if (typeof v === 'number') return v >= 0 ? head(0, v) : head(1, -1 - v);
  if (typeof v === 'string') {
    const t = new TextEncoder().encode(v);
    return cat(head(3, t.length), t);
  }
  if (v instanceof Uint8Array) return cat(head(2, v.length), v);
  if (v instanceof Map) return cat(head(5, v.size), ...[...v].flatMap(([k, x]) => [cbor(k), cbor(x)]));
  throw new Error('cbor');
}

function der(raw: Uint8Array): Uint8Array {
  const int = (b: Uint8Array) => {
    let i = 0;
    while (i < b.length - 1 && b[i] === 0) i++;
    b = b.slice(i);
    if (b[0] & 0x80) b = cat(Uint8Array.of(0), b);
    return cat(Uint8Array.of(2, b.length), b);
  };
  const body = cat(int(raw.slice(0, 32)), int(raw.slice(32)));
  return cat(Uint8Array.of(0x30, body.length), body);
}

/** A phone's passkey for one site. */
async function makePasskey(rp = 'branded4life.net') {
  const keys = (await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify'])) as CryptoKeyPair;
  const jwk = await crypto.subtle.exportKey('jwk', keys.publicKey);
  const id = crypto.getRandomValues(new Uint8Array(16));
  const rpHash = await sha(new TextEncoder().encode(rp));
  let counter = 0;
  let userHandle = '';
  return {
    id: b64url(id),
    async create(options: { challenge: string; user: { id: string } }, origin = ORIGIN) {
      userHandle = options.user.id;
      const cose = cbor(new Map<number, unknown>([[1, 2], [3, -7], [-1, 1], [-2, new Uint8Array(Buffer.from(jwk.x!, 'base64url'))], [-3, new Uint8Array(Buffer.from(jwk.y!, 'base64url'))]]));
      const authData = cat(rpHash, Uint8Array.of(0x45), new Uint8Array(4), new Uint8Array(16), Uint8Array.of(0, id.length), id, cose);
      const clientData = new TextEncoder().encode(JSON.stringify({ type: 'webauthn.create', challenge: options.challenge, origin }));
      const att = cbor(new Map<string, unknown>([['fmt', 'none'], ['attStmt', new Map()], ['authData', authData]]));
      return { id: b64url(id), rawId: b64url(id), type: 'public-key', clientExtensionResults: {}, response: { clientDataJSON: b64url(clientData), attestationObject: b64url(att), transports: ['internal'] } };
    },
    async get(options: { challenge: string }, origin = ORIGIN) {
      counter++;
      const authData = cat(rpHash, Uint8Array.of(0x05), Uint8Array.of(0, 0, 0, counter));
      const clientData = new TextEncoder().encode(JSON.stringify({ type: 'webauthn.get', challenge: options.challenge, origin }));
      const raw = new Uint8Array(await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, keys.privateKey, cat(authData, await sha(clientData))));
      return {
        id: b64url(id), rawId: b64url(id), type: 'public-key', clientExtensionResults: {},
        response: { clientDataJSON: b64url(clientData), authenticatorData: b64url(authData), signature: b64url(der(raw)), userHandle },
      };
    },
  };
}

function setup() {
  const DB = fakeD1();
  const env = { DB } as unknown as Env;
  let now = Date.UTC(2026, 11, 12);
  let cookie = '';
  const call = async (method: string, path: string, body?: unknown, headers: Record<string, string> = {}) => {
    const r = await account(
      new Request(`${ORIGIN}/StudyBible/api/account${path}`, {
        method,
        headers: { 'x-b4l': '1', 'cf-connecting-ip': '1.2.3.4', ...(cookie ? { cookie } : {}), ...headers },
        body: body === undefined ? undefined : JSON.stringify(body),
      }),
      path,
      env,
      now,
    );
    const set = r.headers.get('set-cookie');
    if (set) cookie = set.split(';')[0].endsWith('=') ? '' : set.split(';')[0];
    return { status: r.status, body: (await r.json()) as any, set };
  };
  return { DB, env, call, later: (ms: number) => (now += ms), signOutLocally: () => (cookie = ''), cookie: () => cookie };
}

async function signUp(s: ReturnType<typeof setup>, key: Awaited<ReturnType<typeof makePasskey>>, name = 'Ruth') {
  const o = await s.call('POST', '/register/options', { name, adult: true });
  expect(o.status).toBe(200);
  return s.call('POST', '/register/verify', { id: o.body.id, response: await key.create(o.body.options), label: 'Android phone' });
}

describe('names', () => {
  it('tidies names and refuses empty or long ones', () => {
    expect(cleanName('  Ruth   of  Moab ')).toBe('Ruth of Moab');
    expect(cleanName('A')).toBeNull();
    expect(cleanName('x'.repeat(41))).toBeNull();
    expect(cleanName('Na\u202eme')).toBe('Name');
    expect(cleanName(7)).toBeNull();
  });
  it('uses one passkey site for branded4life.net and www', () => {
    expect(rpId('www.branded4life.net')).toBe('branded4life.net');
    expect(rpId('branded-4-life.ghostkrampus70.workers.dev')).toBe('branded-4-life.ghostkrampus70.workers.dev');
  });
});

describe('accounts', () => {
  it('says it is not ready without a database', async () => {
    const r = await account(new Request(`${ORIGIN}/StudyBible/api/account`), '', {});
    expect(r.status).toBe(503);
  });

  it('signs up with a passkey, sets a cookie only for the API, and signs in again', async () => {
    const s = setup();
    const key = await makePasskey();
    const up = await signUp(s, key);
    expect(up.status).toBe(200);
    expect(up.body.account.name).toBe('Ruth');
    expect(up.body.token).toBeUndefined();
    expect(up.set).toMatch(/HttpOnly; Secure; SameSite=Lax/);
    expect(up.set).toContain('Path=/StudyBible/api/');
    expect((await s.call('GET', '')).body.account.name).toBe('Ruth');

    // Only the hash of the token is kept.
    const token = s.cookie().split('=')[1];
    const rows = s.DB.raw.prepare('SELECT hash FROM sessions').all() as { hash: string }[];
    expect(rows.map((r) => r.hash)).not.toContain(token);

    s.signOutLocally();
    expect((await s.call('GET', '')).status).toBe(401);
    const o = await s.call('POST', '/login/options', {});
    const back = await s.call('POST', '/login/verify', { id: o.body.id, response: await key.get(o.body.options), label: 'Chrome' });
    expect(back.status).toBe(200);
    expect(back.body.account.name).toBe('Ruth');
    expect(back.body.sessions).toHaveLength(2);
  });

  it('gives the app its token in the answer instead of a cookie', async () => {
    const s = setup();
    const key = await makePasskey();
    const o = await s.call('POST', '/register/options', { name: 'Boaz', adult: true }, { 'x-b4l-client': 'app' });
    const r = await s.call('POST', '/register/verify', { id: o.body.id, response: await key.create(o.body.options) }, { 'x-b4l-client': 'app' });
    expect(r.set).toBeNull();
    expect(r.body.token).toMatch(/^[A-Za-z0-9_-]{43}$/);
    s.signOutLocally();
    expect((await s.call('GET', '', undefined, { authorization: `Bearer ${r.body.token}` })).body.account.name).toBe('Boaz');
  });

  it('refuses a wrong site, a reused challenge, a forged signature and a missing header', async () => {
    const s = setup();
    const key = await makePasskey();
    const o = await s.call('POST', '/register/options', { name: 'Ruth', adult: true });
    const wrong = await s.call('POST', '/register/verify', { id: o.body.id, response: await key.create(o.body.options, 'https://evil.example') });
    expect(wrong.status).toBe(400);
    // The challenge was used up by the failed try.
    expect((await s.call('POST', '/register/verify', { id: o.body.id, response: await key.create(o.body.options) })).status).toBe(400);

    await signUp(s, key);
    s.signOutLocally();
    const other = await makePasskey();
    const l = await s.call('POST', '/login/options', {});
    const forged = await other.get(l.body.options);
    forged.id = forged.rawId = key.id;
    expect((await s.call('POST', '/login/verify', { id: l.body.id, response: forged })).status).toBe(400);

    const r = await account(new Request(`${ORIGIN}/StudyBible/api/account/login/options`, { method: 'POST' }), '/login/options', s.env);
    expect(r.status).toBe(403);
  });

  it('needs a name and the age tick to sign up', async () => {
    const s = setup();
    expect((await s.call('POST', '/register/options', { name: 'R', adult: true })).status).toBe(400);
    expect((await s.call('POST', '/register/options', { name: 'Ruth' })).status).toBe(400);
  });

  it('limits sign-up tries from one address', async () => {
    const s = setup();
    for (let i = 0; i < 10; i++) expect((await s.call('POST', '/register/options', { name: 'Ruth', adult: true })).status).toBe(200);
    expect((await s.call('POST', '/register/options', { name: 'Ruth', adult: true })).status).toBe(429);
    s.later(3_600_001);
    expect((await s.call('POST', '/register/options', { name: 'Ruth', adult: true })).status).toBe(200);
  });

  it('changes the name, adds and removes passkeys, signs out other devices', async () => {
    const s = setup();
    const a = await makePasskey();
    await signUp(s, a);
    expect((await s.call('PATCH', '', { name: 'Naomi', colour: 3 })).body.account).toMatchObject({ name: 'Naomi', colour: 3 });
    expect((await s.call('PATCH', '', { colour: 9 })).status).toBe(400);
    // The only passkey cannot go.
    expect((await s.call('DELETE', `/passkeys/${a.id}`)).status).toBe(400);
    const b = await makePasskey();
    const o = await s.call('POST', '/register/options', {});
    const added = await s.call('POST', '/register/verify', { id: o.body.id, response: await b.create(o.body.options), label: 'Laptop' });
    expect(added.body.passkeys).toHaveLength(2);
    expect((await s.call('DELETE', `/passkeys/${a.id}`)).body.passkeys).toHaveLength(1);

    // Sign in on a second device, then sign it out from the first.
    const first = s.cookie();
    s.signOutLocally();
    const l = await s.call('POST', '/login/options', {});
    const second = await s.call('POST', '/login/verify', { id: l.body.id, response: await b.get(l.body.options), label: 'Tablet' });
    const tablet = second.body.sessions.find((x: any) => x.current).id;
    const secondCookie = s.cookie();
    s.signOutLocally();
    const firstCall = async (m: string, p: string) => {
      const r = await account(new Request(`${ORIGIN}/StudyBible/api/account${p}`, { method: m, headers: { 'x-b4l': '1', cookie: first } }), p, s.env);
      return r.status;
    };
    expect(await firstCall('DELETE', `/sessions/${tablet}`)).toBe(200);
    const r = await account(new Request(`${ORIGIN}/StudyBible/api/account`, { headers: { cookie: secondCookie } }), '', s.env);
    expect(r.status).toBe(401);
  });

  it('forgets sessions not used for 180 days', async () => {
    const s = setup();
    await signUp(s, await makePasskey());
    s.later(181 * 86_400_000);
    expect((await s.call('GET', '')).status).toBe(401);
  });

  it('deletes accounts not used for 2 years', async () => {
    const s = setup();
    await signUp(s, await makePasskey());
    s.signOutLocally();
    await signUp(s, await makePasskey(), 'Naomi');
    s.later(731 * 86_400_000);
    s.signOutLocally();
    await s.call('POST', '/login/options', {});
    expect((s.DB.raw.prepare('SELECT COUNT(*) AS n FROM users').get() as { n: number }).n).toBe(0);
    expect((s.DB.raw.prepare('SELECT COUNT(*) AS n FROM passkeys').get() as { n: number }).n).toBe(0);
  });

  it('exports the account and deletes everything about it', async () => {
    const s = setup();
    const key = await makePasskey();
    await signUp(s, key);
    const ex = await s.call('GET', '/export');
    expect(ex.body.account.name).toBe('Ruth');
    expect(JSON.stringify(ex.body)).not.toContain('public_key');
    expect((await s.call('DELETE', '', {})).status).toBe(400);
    const del = await s.call('DELETE', '', { confirm: 'delete' });
    expect(del.status).toBe(200);
    for (const table of ['users', 'passkeys', 'sessions']) {
      expect((s.DB.raw.prepare(`SELECT COUNT(*) AS n FROM ${table}`).get() as { n: number }).n).toBe(0);
    }
    const l = await s.call('POST', '/login/options', {});
    expect((await s.call('POST', '/login/verify', { id: l.body.id, response: await key.get(l.body.options) })).status).toBe(404);
  });
});
