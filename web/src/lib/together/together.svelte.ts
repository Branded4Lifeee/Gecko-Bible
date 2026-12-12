// Reading with a friend: the room this device is in, who else is there, where
// they are reading and what they have highlighted. Everything sent is locked
// with the room code first (code.ts); the server only passes it on
// (worker/together.ts). Nothing about a room is saved, except the code for the
// rest of this visit (sessionStorage), so a reload goes back into the room.
import { at } from '../base';
import { lockPresence, unlockPresence, parseRoomCode, roomKeys, newRoomCode, type Presence, type RoomKeys } from './code';

export interface Friend {
  id: number;
  name: string;
  book: number;
  chapter: number;
  verse: number | null;
  marks: Map<number, number>;
}

type Status = 'off' | 'joining' | 'on' | 'lost' | 'full' | 'missing';

export const together = $state({
  code: '',
  status: 'off' as Status,
  friends: [] as Friend[],
  /** Go along when a friend turns to another chapter. */
  follow: true,
  /** The last chapter a friend turned to, for following them. */
  moved: null as { book: number; chapter: number; name: string; at: number } | null,
});

const SESSION = 'b4l.together';
const NAME = 'b4l.togetherName';

export function myName(): string {
  try {
    return localStorage.getItem(NAME) ?? '';
  } catch {
    return '';
  }
}
export function setMyName(name: string) {
  try {
    localStorage.setItem(NAME, name.trim().slice(0, 30));
  } catch {
    /* private mode */
  }
  sendSoon();
}

let keys: RoomKeys | null = null;
let ws: WebSocket | null = null;
let mine: Omit<Presence, 'v' | 'name'> | null = null;
let timer: ReturnType<typeof setTimeout> | undefined;
let ping: ReturnType<typeof setInterval> | undefined;
let retry: ReturnType<typeof setTimeout> | undefined;
let tries = 0;
const friends = new Map<number, Friend>();

const publish = () => (together.friends = [...friends.values()]);

/** A link that opens [place] and joins the room. */
export function roomLink(code: string, path: string) {
  return `${location.origin}${path}#with=${code}`;
}

/** Starts a new room and returns its code. */
export async function startRoom(): Promise<string> {
  const code = newRoomCode();
  await joinRoom(code);
  return code;
}

/** Joins the room of a typed or linked code. Throws when the code is mistyped. */
export async function joinRoom(typed: string) {
  const code = parseRoomCode(typed);
  leaveRoom();
  together.code = code;
  together.status = 'joining';
  keys = await roomKeys(code);
  try {
    sessionStorage.setItem(SESSION, code);
  } catch {
    /* private mode */
  }
  connect();
}

export function leaveRoom() {
  try {
    sessionStorage.removeItem(SESSION);
  } catch {
    /* private mode */
  }
  clearTimeout(retry);
  clearInterval(ping);
  const old = ws;
  ws = null;
  old?.close(1000);
  keys = null;
  friends.clear();
  publish();
  together.code = '';
  together.status = 'off';
  together.moved = null;
  tries = 0;
}

/** Goes back into the room of this visit, after a reload. */
export function resumeRoom() {
  let code: string | null = null;
  try {
    code = sessionStorage.getItem(SESSION);
  } catch {
    /* private mode */
  }
  if (code && !together.code) void joinRoom(code).catch(() => leaveRoom());
}

function connect() {
  if (!keys) return;
  const url = new URL(at(`api/together/${keys.id}`), location.href);
  url.protocol = url.protocol === 'http:' ? 'ws:' : 'wss:';
  const sock = new WebSocket(url);
  sock.binaryType = 'arraybuffer';
  ws = sock;
  sock.onopen = () => {
    if (ws !== sock) return;
    tries = 0;
    together.status = 'on';
    clearInterval(ping);
    ping = setInterval(() => sock.readyState === WebSocket.OPEN && sock.send('ping'), 30_000);
    void send();
  };
  sock.onmessage = (e) => {
    if (ws === sock && e.data instanceof ArrayBuffer) void received(new Uint8Array(e.data));
  };
  sock.onclose = (e) => {
    if (ws !== sock) return;
    clearInterval(ping);
    friends.clear();
    publish();
    if (e.code === 4001) {
      together.status = 'full';
      return;
    }
    together.status = 'lost';
    // The room is not on this copy of the site (a preview): stop after a few tries.
    if (++tries > 5) {
      together.status = 'missing';
      return;
    }
    retry = setTimeout(connect, Math.min(30_000, 1000 * 2 ** tries));
  };
}

async function received(data: Uint8Array) {
  if (data.length < 5 || !keys) return;
  const kind = data[0];
  const id = new DataView(data.buffer, data.byteOffset).getUint32(1);
  if (kind === 3) {
    void send();
  } else if (kind === 2) {
    friends.delete(id);
    publish();
  } else if (kind === 1) {
    const p = await unlockPresence(keys, data.slice(5));
    if (!p) return;
    const before = friends.get(id);
    friends.set(id, { id, name: p.name, book: p.book, chapter: p.chapter, verse: p.verse, marks: new Map(p.marks) });
    publish();
    if (before && (before.book !== p.book || before.chapter !== p.chapter)) {
      together.moved = { book: p.book, chapter: p.chapter, name: p.name, at: Date.now() };
    }
  }
}

async function send() {
  if (!keys || !mine || ws?.readyState !== WebSocket.OPEN) return;
  const sock = ws;
  const bytes = await lockPresence(keys, { v: 1, name: myName(), ...mine });
  if (sock.readyState === WebSocket.OPEN) sock.send(bytes as Uint8Array<ArrayBuffer>);
}
function sendSoon() {
  clearTimeout(timer);
  timer = setTimeout(() => void send(), 250);
}

/** Tells the room where this device is reading and what is highlighted there. */
export function share(book: number, chapter: number, verse: number | null, marks: Map<number, { highlight: number | null }>) {
  const list: [number, number][] = [];
  for (const [v, m] of marks) if (m.highlight !== null && m.highlight >= 0 && m.highlight <= 3) list.push([v, m.highlight]);
  const next = { book, chapter, verse, marks: list };
  if (JSON.stringify(next) === JSON.stringify(mine)) return;
  mine = next;
  if (together.code) sendSoon();
}

/** Friends reading this chapter. */
export const here = (book: number, chapter: number) => together.friends.filter((f) => f.book === book && f.chapter === chapter);

