// 검사용 서버. Supabase 의 로그인, 우편함, 종을 메모리에서 흉내 내고 웹 파일도 함께 내준다: node web/test/server.mjs <웹 폴더> [번호]
// 두 사람은 주소로 가른다(127.0.0.1 과 localhost). 브라우저가 저장소를 따로 쓴다. 로그인 창은 ?who= 로 고른 사람을 바로 들여보낸다
import { createHash, randomUUID } from "node:crypto";
import { readFileSync } from "node:fs";
import { createServer } from "node:http";

export function start(site, port = 0, opt = {}) {
  const people = new Map(), refresh = new Map(), codes = new Map(), rooms = [], invites = new Map(), mail = new Map(), bells = new Map(), log = [], life = opt.life ?? 3600;
  const world = { log, mail, people, rooms, down: false, thought: null, left: 30 };
  const room = (u) => rooms.find((r) => r.who.includes(u)), partner = (u) => room(u)?.who.find((x) => x !== u);
  const frame = (o) => { const b = Buffer.from(JSON.stringify(o)); return Buffer.concat([b.length < 126 ? Buffer.from([0x81, b.length]) : Buffer.from([0x81, 126, b.length >> 8, b.length & 255]), b]); };
  const ring = (u) => bells.get(u)?.forEach((s) => s.write(frame({ topic: `realtime:mail:${u}`, event: "broadcast", ref: null, payload: { type: "broadcast", event: "mail", payload: {} } })));
  const enter = (u) => { const access = randomUUID(), r = randomUUID(); people.set(access, { u, until: Date.now() + life * 1000 }); refresh.set(r, u); return { access_token: access, refresh_token: r, expires_in: life, user: { id: u } }; };
  const rpc = {
    invite: (u) => { const c = [...invites].find(([, x]) => x === u)?.[0] ?? String(100000 + invites.size * 111111); invites.set(c, u); return c; },
    accept: (u, { code }) => { if (room(u)) return "already_linked"; const h = invites.get(code); if (!h) return "not_found"; if (h === u) return "own"; rooms.push({ who: [h, u], at: Date.now() }); invites.delete(code); ring(h); return "ok"; },
    linked: (u) => room(u)?.at ?? null,
    send: (u, { id, body }) => { const p = partner(u); if (!p) return "not_linked"; const box = mail.get(p) ?? []; if (!world.seen.has(id)) { world.seen.add(id); box.push({ id, at: Date.now(), body }); mail.set(p, box); ring(p); } return "ok"; },
    pull: (u) => (mail.get(u) ?? []).slice(0, 200), ack: (u, { ids }) => { mail.set(u, (mail.get(u) ?? []).filter((x) => !ids.includes(x.id))); return ids.length; },
    leave: (u) => { const r = room(u); if (r) { rooms.splice(rooms.indexOf(r), 1); r.who.forEach((x) => mail.delete(x)); } return null; }, flag: () => "ok", quota: () => world.left, pro: () => null, grown: (u) => { world.grown = u; return null; },
  };
  world.seen = new Set();
  const type = { html: "text/html", js: "text/javascript", css: "text/css", png: "image/png", webmanifest: "application/manifest+json" };
  const s = createServer(async (q, a) => {
    const u = new URL(q.url, "http://x"), cors = { "access-control-allow-origin": "*", "access-control-allow-headers": "authorization, apikey, content-type" };
    const say = (o, code = 200) => { a.writeHead(code, { ...cors, "content-type": "application/json" }); a.end(o === undefined ? "" : JSON.stringify(o)); };
    if (world.down) return q.socket.destroy(); // 화면 파일도 내주지 않는다
    if (q.method === "OPTIONS") return say(undefined, 204);
    let raw = ""; for await (const c of q) raw += c; const body = raw ? JSON.parse(raw) : {};
    if (/^\/(auth|rest|functions)\//.test(u.pathname)) {
      if (u.pathname === "/auth/v1/settings") return say({ external: { google: true, apple: false, kakao: false } });
      if (u.pathname === "/auth/v1/authorize") { const code = randomUUID(); codes.set(code, { seal: u.searchParams.get("code_challenge"), u: (u.searchParams.get("redirect_to").startsWith("http://127") ? "00000000-0000-4000-8000-00000000000a" : "00000000-0000-4000-8000-00000000000b") }); const back = `${u.searchParams.get("redirect_to")}?code=${code}`; if (world.outside) { world.back = back; a.writeHead(204); return a.end(); } a.writeHead(302, { location: back }); return a.end(); }
      if (u.pathname === "/auth/v1/token") {
        if (u.searchParams.get("grant_type") === "refresh_token") { const w = refresh.get(body.refresh_token); refresh.delete(body.refresh_token); return w ? say(enter(w)) : say({ error: "invalid_grant" }, 400); }
        const c = codes.get(body.auth_code); codes.delete(body.auth_code);
        return c && c.seal === createHash("sha256").update(body.code_verifier).digest("base64url") ? say(enter(c.u)) : say({ error: "invalid_grant" }, 400);
      }
      const me = people.get(q.headers.authorization?.slice(7)); if (!me || me.until < Date.now()) return say({ message: "JWT expired" }, 401);
      const name = u.pathname.split("/").at(-1); log.push({ who: me.u, name, body });
      if (u.pathname.startsWith("/auth")) return say(undefined, 204);
      if (name === "remember") return world.thought ? say({ item: world.thought(body), left: --world.left }) : say({ error: "off" }, 503);
      if (name === "erase") { rpc.leave(me.u); return say({ revoked: null }); }
      return rpc[name] ? say(rpc[name](me.u, body)) : say({}, 404);
    }
    try { const f = u.pathname.endsWith("/") ? u.pathname + "index.html" : u.pathname; const b = readFileSync(site + f.replaceAll("..", "")); a.writeHead(200, { "content-type": type[f.split(".").at(-1)] ?? "text/plain" }); a.end(b); } catch { a.writeHead(404); a.end(); }
  });
  s.on("upgrade", (q, k) => {
    k.on("error", () => {}); if (world.down) return k.destroy();
    k.write(`HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: ${createHash("sha1").update(q.headers["sec-websocket-key"] + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").digest("base64")}\r\n\r\n`);
    k.on("data", (b) => {
      const op = b[0] & 15; if (op === 8) return k.end(); if (op !== 1) return;
      const short = b[1] & 127, at = short === 126 ? 4 : 2, n = short === 126 ? b.readUInt16BE(2) : short, mask = b.subarray(at, at + 4), t = Buffer.from(b.subarray(at + 4, at + 4 + n)); for (let i = 0; i < t.length; i++) t[i] ^= mask[i % 4];
      const m = JSON.parse(t); if (m.event !== "phx_join") return;
      const me = people.get(m.payload.access_token), ok = me && m.topic === `realtime:mail:${me.u}` && m.payload.config.private;
      k.write(frame({ topic: m.topic, event: "phx_reply", ref: m.ref, payload: { status: ok ? "ok" : "error", response: {} } })); if (!ok) return;
      (bells.get(me.u) ?? bells.set(me.u, new Set()).get(me.u)).add(k); k.on("close", () => bells.get(me.u).delete(k));
    });
  });
  world.cut = () => bells.forEach((x) => x.forEach((k) => k.destroy()));
  return new Promise((yes) => s.listen(port, () => yes({ ...world, world, port: s.address().port, close: () => { s.closeAllConnections(); s.close(); world.cut(); } })));
}
if (process.argv[1]?.endsWith("server.mjs")) { const s = await start(process.argv[2], +(process.argv[3] ?? 8140)); console.log(`http://127.0.0.1:${s.port}/ 과 http://localhost:${s.port}/`); }
