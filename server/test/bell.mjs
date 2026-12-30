// 실시간 서버 흉내. 아이폰 쪽 연결(Server.bell)을 맥에서 검사할 때 켠다: node server/test/bell.mjs
// 들어오면 받아 주고, 한 번 울리고, 끊는다. 앱은 다시 걸어야 한다.
import { createHash } from "node:crypto";
import { createServer } from "node:http";

const frame = (o) => { const b = Buffer.from(JSON.stringify(o)); return Buffer.concat([b.length < 126 ? Buffer.from([0x81, b.length]) : Buffer.from([0x81, 126, b.length >> 8, b.length & 255]), b]); };
/** 앱이 보낸 글 한 조각. 앱이 보내는 것은 언제나 가려져(mask) 있다 */
const read = (b) => {
  const op = b[0] & 15, short = b[1] & 127, at = short === 126 ? 4 : 2, n = short === 126 ? b.readUInt16BE(2) : short, mask = b.subarray(at, at + 4), body = Buffer.from(b.subarray(at + 4, at + 4 + n));
  for (let i = 0; i < body.length; i++) body[i] ^= mask[i % 4];
  return op === 1 ? JSON.parse(body.toString()) : null;
};
createServer().on("upgrade", (q, s) => {
  const u = new URL(q.url, "http://x");
  s.on("error", () => {});
  if (u.pathname !== "/realtime/v1/websocket" || u.searchParams.get("vsn") !== "1.0.0" || u.searchParams.get("apikey") !== "key") return s.end("HTTP/1.1 403 Forbidden\r\n\r\n");
  s.write(`HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: ${createHash("sha1").update(q.headers["sec-websocket-key"] + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").digest("base64")}\r\n\r\n`);
  s.on("data", (b) => {
    const m = read(b); if (m?.event !== "phx_join") return;
    const ok = m.payload.access_token === "token" && m.payload.config.private === true && m.topic === "realtime:mail:00000000-0000-0000-0000-00000000000a";
    s.write(frame({ topic: m.topic, event: "phx_reply", ref: m.ref, payload: { status: ok ? "ok" : "error", response: {} } }));
    if (!ok) return;
    setTimeout(() => s.write(frame({ topic: m.topic, event: "broadcast", ref: null, payload: { type: "broadcast", event: "mail", payload: {} } })), 200);
    setTimeout(() => s.destroy(), 600);
  });
}).listen(9998, "127.0.0.1");
