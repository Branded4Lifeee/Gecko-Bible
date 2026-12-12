// Reading with a friend. Two or more people open the same chapter by a short
// code and see each other's highlights as they make them. No accounts, and
// nothing is kept: a room is a Durable Object that only passes locked
// messages from one open connection to the others. Each device locks what it
// sends with a key made from the code (src/lib/together/code.ts), and the code
// never reaches the server (it travels after the # of the link), so this
// server cannot read a word of it. When everyone has left, the room is gone.
//
// Frames sent to a device are bytes: [kind][member id, 4 bytes][locked state].
//   0 welcome: this device's own id, and how many are in the room
//   1 state:   a member's locked state
//   2 left:    a member went away
//   3 hello:   a member came in; send your state again so they see it

export const ROOM_ID = /^[0-9a-f]{32}$/;
/** A chapter's highlights are small; 16 KB is far more than Psalm 119 needs. */
export const MAX_FRAME = 16 * 1024;
export const MAX_MEMBERS = 8;
export const KIND = { welcome: 0, state: 1, left: 2, hello: 3 } as const;

/** What a room needs of a connection. */
export interface Member {
  id: number;
  send(data: Uint8Array): void;
}

export function frame(kind: number, id: number, body: Uint8Array = new Uint8Array(0)): Uint8Array {
  const out = new Uint8Array(5 + body.length);
  out[0] = kind;
  new DataView(out.buffer).setUint32(1, id >>> 0);
  out.set(body, 5);
  return out;
}

function others(members: Member[], from: number, data: Uint8Array) {
  for (const m of members) {
    if (m.id === from) continue;
    try {
      m.send(data);
    } catch {
      /* closing */
    }
  }
}

/** A member came in: greet them, and ask the others to send their state again. */
export function arrived(members: Member[], who: Member) {
  who.send(frame(KIND.welcome, who.id, new Uint8Array([members.length])));
  others(members, who.id, frame(KIND.hello, who.id));
}

/** A member sent their state: pass it on, unread. Returns false when it is not one. */
export function relay(members: Member[], from: number, data: ArrayBuffer | Uint8Array | string): boolean {
  if (typeof data === 'string') return false;
  const body = data instanceof Uint8Array ? data : new Uint8Array(data);
  if (body.length < 4 + 12 + 16 || body.length > MAX_FRAME) return false;
  others(members, from, frame(KIND.state, from, body));
  return true;
}

export function gone(members: Member[], who: number) {
  others(members, who, frame(KIND.left, who));
}

export const newMemberId = () => crypto.getRandomValues(new Uint32Array(1))[0] || 1;
