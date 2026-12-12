// Reading with a friend: the code, the locking, and the room passing messages on.
import { describe, expect, it } from 'vitest';
import { newRoomCode, parseRoomCode, roomCodeFrom, roomKeys, lockPresence, unlockPresence, checkedPresence, RoomCodeError, type Presence } from '../src/lib/together/code';
import { arrived, relay, gone, frame, KIND, MAX_FRAME, ROOM_ID, type Member } from '../worker/together';

const me: Presence = { v: 1, name: 'Sam', book: 43, chapter: 3, verse: 16, marks: [[16, 0], [17, 2]] };

describe('reading codes', () => {
  it('makes codes that read back', () => {
    for (let i = 0; i < 200; i++) {
      const c = newRoomCode();
      expect(c).toMatch(/^[0-9A-Z]{4}-[0-9A-Z]{4}-[0-9A-Z]{4}$/);
      expect(parseRoomCode(c.toLowerCase().replace(/-/g, ' '))).toBe(c);
    }
  });
  it('catches a mistyped letter and reads I, L and O as 1, 1 and 0', () => {
    const c = newRoomCode();
    const wrong = c.slice(0, 2) + (c[2] === 'A' ? 'B' : 'A') + c.slice(3);
    expect(() => parseRoomCode(wrong)).toThrow(RoomCodeError);
    expect(() => parseRoomCode('ABC')).toThrow(RoomCodeError);
    expect(() => parseRoomCode('UUUU-UUUU-UUUU')).toThrow(RoomCodeError);
    const zeros = '0000-0000-0000';
    expect(parseRoomCode('oooo-OOOO-oooO')).toBe(zeros);
  });
  it('finds the code in a link', () => {
    const c = newRoomCode();
    expect(roomCodeFrom(`https://branded4life.net/StudyBible/read/jhn/3#with=${c}`)).toBe(c);
    expect(roomCodeFrom(c.replace(/-/g, ''))).toBe(c);
    expect(roomCodeFrom('hello')).toBeNull();
  });
});

describe('locking', () => {
  it('only the same code unlocks, and the room name says nothing of the code', async () => {
    const code = newRoomCode();
    const keys = await roomKeys(code);
    expect(keys.id).toMatch(ROOM_ID);
    expect((await roomKeys(code.toLowerCase())).id).toBe(keys.id);
    const bytes = await lockPresence(keys, me);
    expect(new TextDecoder().decode(bytes)).not.toContain('Sam');
    expect(await unlockPresence(keys, bytes)).toEqual(me);
    expect(await unlockPresence(await roomKeys(newRoomCode()), bytes)).toBeNull();
    const damaged = bytes.slice();
    damaged[damaged.length - 1] ^= 1;
    expect(await unlockPresence(keys, damaged)).toBeNull();
  });
  it('checks what comes in', () => {
    expect(checkedPresence(me)).toEqual(me);
    expect(checkedPresence({ ...me, marks: [[1, 9]] })).toBeNull();
    expect(checkedPresence({ ...me, book: 0 })).toBeNull();
    expect(checkedPresence({ ...me, name: 'x'.repeat(99) })?.name.length).toBe(30);
    expect(checkedPresence(null)).toBeNull();
  });
});

describe('a room', () => {
  const member = (id: number) => {
    const got: Uint8Array[] = [];
    return { id, send: (d: Uint8Array) => void got.push(d), got } as Member & { got: Uint8Array[] };
  };
  const kind = (f: Uint8Array) => f[0];
  const from = (f: Uint8Array) => new DataView(f.buffer).getUint32(1);

  it('greets, passes on, and says when someone leaves', async () => {
    const a = member(1);
    const b = member(2);
    arrived([a], a);
    expect(kind(a.got[0])).toBe(KIND.welcome);
    arrived([a, b], b);
    expect(kind(b.got[0])).toBe(KIND.welcome);
    expect(kind(a.got[1])).toBe(KIND.hello);

    const locked = await lockPresence(await roomKeys(newRoomCode()), me);
    expect(relay([a, b], 1, locked)).toBe(true);
    expect(b.got).toHaveLength(2);
    expect(kind(b.got[1])).toBe(KIND.state);
    expect(from(b.got[1])).toBe(1);
    expect(b.got[1].slice(5)).toEqual(locked);
    expect(a.got).toHaveLength(2); // Not sent back to the sender.

    expect(relay([a, b], 1, 'hello')).toBe(false);
    expect(relay([a, b], 1, new Uint8Array(10))).toBe(false);
    expect(relay([a, b], 1, new Uint8Array(MAX_FRAME + 1))).toBe(false);

    gone([b], 1);
    expect(kind(b.got.at(-1)!)).toBe(KIND.left);
    expect(from(frame(KIND.left, 0xfffffffe))).toBe(0xfffffffe);
  });
});
