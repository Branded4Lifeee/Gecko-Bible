// The Durable Object behind a reading room (see together.ts). It keeps nothing
// in storage: only the open connections, which Cloudflare holds while the
// object sleeps between messages (WebSocket hibernation), so a quiet room
// costs nothing. Pings are answered without waking it.
import { DurableObject } from 'cloudflare:workers';
import { arrived, relay, gone, newMemberId, MAX_MEMBERS, type Member } from './together';

export class Room extends DurableObject {
  constructor(ctx: DurableObjectState, env: Cloudflare.Env) {
    super(ctx, env);
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair('ping', 'pong'));
  }

  private members(): Member[] {
    return this.ctx.getWebSockets().map((ws) => ({
      id: (ws.deserializeAttachment() as { id: number } | null)?.id ?? 0,
      send: (d: Uint8Array) => ws.send(d),
    }));
  }

  async fetch(request: Request): Promise<Response> {
    if (request.headers.get('upgrade')?.toLowerCase() !== 'websocket') return new Response('Expected a WebSocket', { status: 426 });
    const pair = new WebSocketPair();
    const [client, server] = Object.values(pair);
    this.ctx.acceptWebSocket(server);
    if (this.ctx.getWebSockets().length > MAX_MEMBERS) {
      server.close(4001, 'The room is full');
      return new Response(null, { status: 101, webSocket: client });
    }
    const id = newMemberId();
    server.serializeAttachment({ id });
    arrived(this.members(), { id, send: (d) => server.send(d) });
    return new Response(null, { status: 101, webSocket: client });
  }

  async webSocketMessage(ws: WebSocket, message: string | ArrayBuffer) {
    const id = (ws.deserializeAttachment() as { id: number } | null)?.id;
    if (id) relay(this.members(), id, message);
  }

  async webSocketClose(ws: WebSocket, code: number) {
    const id = (ws.deserializeAttachment() as { id: number } | null)?.id;
    if (id) gone(this.members(), id);
    try {
      ws.close(code === 1005 ? 1000 : code, 'Bye');
    } catch {
      /* already closed */
    }
  }

  async webSocketError(ws: WebSocket) {
    await this.webSocketClose(ws, 1011);
  }
}
