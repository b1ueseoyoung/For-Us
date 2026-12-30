// 진짜 Supabase(로컬)에 붙어서 실시간 종과 알림을 검사한다. Apple 과 Google 자리에는 흉내 서버(fake.mjs)를 켜 둔다.
import assert from "node:assert/strict";
import { test } from "node:test";

const { FORUS_URL: url, FORUS_KEY: key } = process.env, wait = (ms) => new Promise((r) => setTimeout(r, ms));
const post = async (path, body, token) => {
  const a = await fetch(`${url}/${path}`, { method: "POST", headers: { apikey: key, "content-type": "application/json", ...(token && { authorization: `Bearer ${token}` }) }, body: JSON.stringify(body) });
  const t = await a.text(); return { status: a.status, body: t ? JSON.parse(t) : null };
};
const someone = async () => { const { body } = await post("auth/v1/signup", { email: `${crypto.randomUUID()}@example.com`, password: crypto.randomUUID() }); return { id: body.user.id, token: body.access_token }; };
const pair = async () => { const a = await someone(), b = await someone(); const code = (await post("rest/v1/rpc/invite", {}, a.token)).body; assert.equal((await post("rest/v1/rpc/accept", { code }, b.token)).body, "ok"); return [a, b]; };
const listen = async (who, topic) => {
  const ws = new WebSocket(`${url.replace("http", "ws")}/realtime/v1/websocket?apikey=${encodeURIComponent(key)}&vsn=1.0.0`), heard = [];
  ws.onmessage = (m) => heard.push(JSON.parse(m.data)); await new Promise((ok, no) => { ws.onopen = ok; ws.onerror = no; });
  ws.send(JSON.stringify({ topic: `realtime:${topic}`, event: "phx_join", ref: "1", join_ref: "1", payload: { config: { private: true, broadcast: { ack: false, self: false }, presence: { enabled: false } }, access_token: who.token } }));
  for (let i = 0; i < 60 && !heard.some((m) => m.event === "phx_reply"); i++) await wait(250);
  return { ws, heard, status: heard.find((m) => m.event === "phx_reply")?.payload.status };
};

test("종은 내 우편함에 온 것만 울리고, 내용은 담지 않는다", async () => {
  const [a, b] = await pair(), c = await someone();
  const mine = await listen(b, `mail:${b.id}`); assert.equal(mine.status, "ok");
  const spy = await listen(c, `mail:${b.id}`); assert.notEqual(spy.status, "ok", "남의 종은 들을 수 없다");
  await post("rest/v1/rpc/send", { id: crypto.randomUUID(), body: { kind: "text", text: "비밀 이야기" } }, a.token);
  for (let i = 0; i < 40 && !mine.heard.some((m) => m.event === "broadcast"); i++) await wait(250);
  const ring = mine.heard.find((m) => m.event === "broadcast"); assert.equal(ring?.payload.event, "mail"); assert.ok(!JSON.stringify(mine.heard).includes("비밀"));
  mine.ws.close(); spy.ws.close();
});

test("앱이 꺼져 있으면 알림이 간다", async () => {
  const [a, b] = await pair(), token = "cd".repeat(32), droid = "fcm:APA91b_" + "xY9-".repeat(30), id = crypto.randomUUID();
  assert.ok((await post("rest/v1/rpc/device", { token, sandbox: true }, b.token)).status < 300); assert.ok((await post("rest/v1/rpc/device", { token: droid, android: true, shows: true }, b.token)).status < 300);
  await post("rest/v1/rpc/send", { id: crypto.randomUUID(), body: { kind: "read", refs: [] } }, a.token); // 읽었다는 봉투는 알리지 않는다
  await post("rest/v1/rpc/send", { id, body: { kind: "text", text: "집 도착했어" } }, a.token);
  let pushed = [], google = [];
  for (let i = 0; i < 80 && !(pushed.length && google.length); i++) { await wait(250); const all = await (await fetch("http://127.0.0.1:9999/pushed")).json(); pushed = all.filter((p) => p.path.endsWith(token)); google = all.filter((p) => p.body.message?.token === droid); }
  assert.equal(google.length, 1); assert.deepEqual(google[0].body.message.data, { kind: "text", id, body: "집 도착했어" }); assert.equal(google[0].headers.authorization, "Bearer pass");
  assert.equal(pushed.length, 1); assert.equal(pushed[0].path, `/3/device/${token}`); assert.equal(pushed[0].body.aps.alert.body, "집 도착했어"); assert.equal(pushed[0].body.id, id); assert.equal(pushed[0].body.aps.badge, 1);
});

test("결제 소식은 열쇠가 있어야 받고, 둘이 함께 쓴다", async () => {
  const [a, b] = await pair(), event = { type: "INITIAL_PURCHASE", app_user_id: a.id, entitlement_ids: ["pro"], expiration_at_ms: Date.now() + 1e9, event_timestamp_ms: Date.now() };
  assert.equal((await post("functions/v1/pro", { event }, "wrong")).status, 401); assert.equal((await post("rest/v1/rpc/pro", {}, b.token)).body, null);
  assert.equal((await post("functions/v1/pro", { event }, "local-pro")).status, 200);
  assert.equal((await post("rest/v1/rpc/pro", {}, b.token)).body, event.expiration_at_ms); 
  assert.equal((await post("rest/v1/rpc/spend", {}, b.token)).body, -2, "구독해도 나이를 확인하지 않으면 쓸 수 없다"); assert.ok((await post("rest/v1/rpc/grown", {}, b.token)).status < 300); assert.equal((await post("rest/v1/rpc/spend", {}, b.token)).body, null);
  await post("functions/v1/pro", { event: { ...event, type: "EXPIRATION", expiration_at_ms: Date.now() - 1, event_timestamp_ms: event.event_timestamp_ms - 5 } }, "local-pro"); // 늦게 온 옛 소식
  assert.equal((await post("rest/v1/rpc/pro", {}, a.token)).body, event.expiration_at_ms);
});
