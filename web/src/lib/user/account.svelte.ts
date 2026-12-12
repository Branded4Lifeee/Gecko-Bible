// The optional account, on the site's side: sign up or in with a passkey, and
// see or change what the account holds. Nothing is asked of the server until
// the reader opens the Account section or has signed in before, so readers
// without an account send nothing. The session is an HttpOnly cookie that
// scripts here cannot read.
import { at } from '../base';
import { msg } from '../i18n/index.svelte';

export interface AccountInfo {
  account: { id: string; name: string; colour: number; created: number };
  passkeys: { id: string; label: string; created: number; used: number }[];
  sessions: { id: string; label: string; created: number; seen: number; current: boolean }[];
}

/** Remembers only that this browser signed in, so the next visit asks the server. */
const FLAG = 'b4l.account';

export const accountState = $state<{ status: 'unknown' | 'out' | 'in' | 'unavailable'; info: AccountInfo | null }>({
  status: 'unknown',
  info: null,
});

export const passkeysWork = () => typeof window !== 'undefined' && typeof window.PublicKeyCredential === 'function';

// The passkey helpers load only when someone signs up or in.
const webauthn = () => import('@simplewebauthn/browser');

export class AccountError extends Error {}

// What the server can answer (worker/account.ts), so the reader sees it in their language.
msg('Too many tries. Wait an hour and try again.');
msg('Too many changes. Wait an hour and try again.');
msg('Choose a name of 2 to 40 letters.');
msg('Accounts are for people aged 13 and over.');
msg('This account has as many passkeys as it can have.');
msg('That took too long. Try again.');
msg('Sign in again first.');
msg('The passkey could not be checked. Try again.');
msg('That passkey is already in use.');
msg('This passkey is not linked to an account here. It may have been removed.');
msg('This is the only way into your account, so it cannot be removed. Delete the account instead.');

async function call(method: string, path: string, body?: unknown): Promise<any> {
  let r: Response;
  try {
    r = await fetch(at(`api/account${path}`), {
      method,
      credentials: 'same-origin',
      headers: { 'x-b4l': '1', ...(body === undefined ? {} : { 'content-type': 'application/json' }) },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
  } catch {
    throw new AccountError(msg('This needs a connection. Try again when you are online.'));
  }
  const data = await r.json().catch(() => ({}));
  if (r.status === 401) {
    signedOutHere();
    throw new AccountError(data.error ?? msg('Not signed in.'));
  }
  if (r.status === 503) {
    accountState.status = 'unavailable';
    throw new AccountError(msg('Accounts are not ready yet.'));
  }
  if (!r.ok) throw new AccountError(data.error ?? msg('That did not work. Try again.'));
  return data;
}

function signedIn(info: AccountInfo) {
  accountState.info = info;
  accountState.status = 'in';
  try {
    localStorage.setItem(FLAG, '1');
  } catch {
    /* Private mode: fine. */
  }
}

function signedOutHere() {
  accountState.info = null;
  accountState.status = 'out';
  try {
    localStorage.removeItem(FLAG);
  } catch {
    /* Nothing to remove. */
  }
}

/** A name for this device in the list of signed-in devices. */
export function deviceLabel(ua = navigator.userAgent): string {
  const browser = /Edg\//.test(ua) ? 'Edge' : /Firefox\//.test(ua) ? 'Firefox' : /SamsungBrowser/.test(ua) ? 'Samsung Internet' : /Chrome\//.test(ua) ? 'Chrome' : /Safari\//.test(ua) ? 'Safari' : 'A browser';
  const system = /Android/.test(ua) ? 'Android' : /iPhone|iPad/.test(ua) ? 'iPhone or iPad' : /Windows/.test(ua) ? 'Windows' : /Mac OS X/.test(ua) ? 'Mac' : /CrOS/.test(ua) ? 'Chromebook' : /Linux/.test(ua) ? 'Linux' : '';
  return system ? `${browser} on ${system}` : browser;
}

/** Asks the server who is signed in, if this browser signed in before (or [force]). */
export async function loadAccount(force = false) {
  let flagged = false;
  try {
    flagged = localStorage.getItem(FLAG) === '1';
  } catch {
    /* No storage. */
  }
  if (!flagged && !force) {
    accountState.status = 'out';
    return;
  }
  try {
    signedIn(await call('GET', ''));
  } catch {
    if (accountState.status === 'unknown') accountState.status = 'out';
  }
}

function passkeyError(e: unknown): never {
  if (e instanceof AccountError) throw e;
  const name = (e as { name?: string })?.name;
  if (name === 'NotAllowedError' || name === 'AbortError') throw new AccountError(msg('Cancelled.'));
  if (name === 'InvalidStateError') throw new AccountError(msg('This device already has a passkey for this account.'));
  throw new AccountError(msg('The passkey did not work here. Try again, or try another device.'));
}

export async function signUp(name: string, adult: boolean) {
  const o = await call('POST', '/register/options', { name, adult });
  let response;
  try {
    response = await (await webauthn()).startRegistration({ optionsJSON: o.options });
  } catch (e) {
    passkeyError(e);
  }
  signedIn(await call('POST', '/register/verify', { id: o.id, response, label: deviceLabel() }));
}

export async function signIn() {
  const o = await call('POST', '/login/options', {});
  let response;
  try {
    response = await (await webauthn()).startAuthentication({ optionsJSON: o.options });
  } catch (e) {
    passkeyError(e);
  }
  signedIn(await call('POST', '/login/verify', { id: o.id, response, label: deviceLabel() }));
}

export async function addPasskey() {
  const o = await call('POST', '/register/options', {});
  let response;
  try {
    response = await (await webauthn()).startRegistration({ optionsJSON: o.options });
  } catch (e) {
    passkeyError(e);
  }
  signedIn(await call('POST', '/register/verify', { id: o.id, response, label: deviceLabel() }));
}

export const rename = async (name: string) => signedIn(await call('PATCH', '', { name }));
export const setColour = async (colour: number) => signedIn(await call('PATCH', '', { colour }));
export const removePasskey = async (id: string) => signedIn(await call('DELETE', `/passkeys/${encodeURIComponent(id)}`));

export async function signOutDevice(id: string) {
  const current = accountState.info?.sessions.find((s) => s.current)?.id === id;
  const info = await call('DELETE', `/sessions/${encodeURIComponent(id)}`);
  if (current) signedOutHere();
  else signedIn(info);
}

export async function signOut() {
  await call('POST', '/logout', {}).catch(() => undefined);
  signedOutHere();
}

export async function downloadAccount() {
  const data = await call('GET', '/export');
  const blob = new Blob([JSON.stringify(data, null, 1)], { type: 'application/json' });
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = 'branded-4-life-account.json';
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 10_000);
}

export async function deleteAccount() {
  await call('DELETE', '', { confirm: 'delete' });
  signedOutHere();
}
