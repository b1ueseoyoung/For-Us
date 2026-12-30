// 서버가 얼마나 빠르고, 몇 명까지 버티는지 잰다. 검사용 서버(up.sh)에만 쓴다. 실제 서버에는 쓰지 않는다:
// API_URL=… ANON_KEY=… JWT_SECRET=… node server/test/load.mjs <결과를 적을 폴더>
import { execFileSync } from "node:child_process";
import { createHash, createHmac } from "node:crypto";
import { mkdirSync, writeFileSync } from "node:fs";

const { API_URL: url, ANON_KEY: key, JWT_SECRET: secret } = process.env, dir = process.argv[2];
if (!/^http:\/\/(127\.0\.0\.1|localhost):/.test(url ?? "")) throw new Error("검사용 서버가 아니다");
mkdirSync(dir, { recursive: true });
const out = [], say = (...l) => { out.push(...l); console.log(l.join("\n")); writeFileSync(`${dir}/load.md`, out.join("\n") + "\n"); };
const wait = (ms) => new Promise((r) => setTimeout(r, ms)), b64 = (s) => Buffer.from(s).toString("base64url");
const sql = (q) => execFileSync("psql", ["postgresql://postgres:postgres@127.0.0.1:54322/postgres", "-XAtq", "-v", "ON_ERROR_STOP=1", "-c", q], { encoding: "utf8", maxBuffer: 1e8 }).trim();
const uuid = (s) => createHash("md5").update(s).digest("hex").replace(/(.{8})(.{4})(.{4})(.{4})(.{12})/, "$1-$2-$3-$4-$5");
const token = (id) => { const t = `${b64('{"alg":"HS256","typ":"JWT"}')}.${b64(JSON.stringify({ sub: id, role: "authenticated", aud: "authenticated", iss: `${url}/auth/v1`, exp: Math.floor(Date.now() / 1000) + 7200 }))}`; return `${t}.${createHmac("sha256", secret).update(t).digest("base64url")}`; };
const person = (i) => { const id = uuid(`u${i}`); return { id, token: token(id) }; };
const PEOPLE = 20_000; // 짝수 번호와 그다음 번호가 한 쌍

let log = null; // 부른 것마다 [이름, 걸린 시간, 됐는지]
const call = async (who, name, args = {}) => {
  const from = performance.now(); let ok = false, body = null;
  try {
    const a = await fetch(`${url}/${name.startsWith("fn:") ? `functions/v1/${name.slice(3)}` : `rest/v1/rpc/${name}`}`, { method: "POST", headers: { apikey: key, "content-type": "application/json", authorization: `Bearer ${who.token}` }, body: JSON.stringify(args), signal: AbortSignal.timeout(15_000) });
    const t = await a.text(); body = t ? JSON.parse(t) : null; ok = a.ok;
  } catch { /* 끊겼다 */ }
  log?.push([name, performance.now() - from, ok]);
  return { ok, body };
};
const at = (xs, p) => xs.length ? xs[Math.min(xs.length - 1, Math.floor(xs.length * p))] : NaN;
const spread = (ms) => { const s = [...ms].sort((a, b) => a - b); return [0.5, 0.95, 0.99].map((p) => at(s, p).toFixed(0)); };
const text = () => ({ kind: "text", text: "오늘 저녁에 뭐 먹을까? 나는 따뜻한 거 먹고 싶어" });

async function single(title) {
  const [a, b] = [person(0), person(1)]; log = [];
  for (let i = 0; i < 200; i++) { await call(a, "send", { id: crypto.randomUUID(), body: text() }); const { body } = await call(b, "pull"); await call(b, "ack", { ids: body.map((x) => x.id) }); await call(a, "linked"); }
  say(`### ${title}`, "", "| 부르는 것 | 가운뎃값 | 95% | 99% |", "|---|---|---|---|");
  for (const [k, n] of [["send", "보내기"], ["pull", "받기"], ["ack", "받았다고 알리기"], ["linked", "이어졌는지 묻기"]]) { const [x, y, z] = spread(log.filter((l) => l[0] === k).map((l) => l[1])); say(`| ${n} | ${x}ms | ${y}ms | ${z}ms |`); }
  say(""); log = null;
}

// 사람과 쌍을 만든다. 로그인 과정은 재지 않으므로 데이터베이스에 바로 넣는다
sql(`insert into auth.users (instance_id, id, aud, role, email, created_at, updated_at) select '00000000-0000-0000-0000-000000000000', md5('u' || i)::uuid, 'authenticated', 'authenticated', 'u' || i || '@example.com', now(), now() from generate_series(0, ${PEOPLE - 1}) i`);
sql(`insert into public.couples (id) select md5('c' || i)::uuid from generate_series(0, ${PEOPLE / 2 - 1}) i; insert into public.members select md5('u' || i)::uuid, md5('c' || i / 2)::uuid from generate_series(0, ${PEOPLE - 1}) i; analyze`);
for (let i = 0; i < 30; i++) await call(person(0), "linked"); // 데우기
say(`사람 ${PEOPLE.toLocaleString()}명, 쌍 ${(PEOPLE / 2).toLocaleString()}개로 쟀다. 서버와 부르는 쪽이 같은 컴퓨터(코어 ${(await import("node:os")).availableParallelism()}개)에 있다.`, "");
await single("한 사람이 쓸 때");

const big = 500_000, half = PEOPLE / 2;
sql(`alter table public.mail disable trigger ring; insert into public.mail (id, recipient, couple_id, body, at) select gen_random_uuid(), md5('u' || i % ${half} + ${half})::uuid, md5('c' || (i % ${half} + ${half}) / 2)::uuid, jsonb_build_object('kind', 'text', 'text', repeat('가', 60)), now() - (i % 336) * interval '1 hour' from generate_series(1, ${big}) i; alter table public.mail enable trigger ring; analyze public.mail`);
await single(`배달하지 못한 봉투가 ${big.toLocaleString()}개 쌓였을 때`);
const plan = sql(`explain (analyze, format json) select * from public.mail m where m.recipient = md5('u${half}')::uuid order by m.at, m.id limit 200`), p = JSON.parse(plan)[0];
say(`받기의 조회는 ${/Seq Scan/.test(plan) ? "**표를 처음부터 끝까지 읽는다**" : "색인만 읽는다"} (${p["Execution Time"].toFixed(1)}ms)`);
let t = performance.now(); sql("select public.sweep()"); say(`이레 지난 봉투 ${(big / 2).toLocaleString()}개쯤을 한 번에 치우는 시간 ${((performance.now() - t) / 1000).toFixed(1)}초, 남은 것 ${Number(sql("select count(*) from public.mail")).toLocaleString()}개`, "");

// 쉬지 않고 주고받는 쌍을 늘려 간다. 한 번 = 보내기, 받기, 지우기, 읽음 보내기, 받기, 지우기
say("### 한꺼번에 몰릴 때", "", "| 쉬지 않고 주고받는 쌍 | 1초에 배달한 말 | 1초에 부른 수 | 가운뎃값 | 95% | 99% | 실패 |", "|---|---|---|---|---|---|---|");
for (const n of [5, 20, 50, 100, 200, 400]) {
  log = []; const end = performance.now() + 10_000; let said = 0;
  await Promise.all(Array.from({ length: n }, async (_, i) => {
    const a = person(i * 2 + 2), b = person(i * 2 + 3);
    const turn = async (x, y, body) => { await call(x, "send", { id: crypto.randomUUID(), body }); const got = await call(y, "pull"); if (got.ok && got.body.length) await call(y, "ack", { ids: got.body.map((m) => m.id) }); return got.ok && got.body.length; };
    while (performance.now() < end) { if (await turn(a, b, text())) said++; await turn(b, a, { kind: "read", refs: [crypto.randomUUID()] }); }
  }));
  const [x, y, z] = spread(log.map((l) => l[1])), bad = log.filter((l) => !l[2]).length;
  say(`| ${n} | ${(said / 10).toFixed(0)} | ${(log.length / 10).toFixed(0)} | ${x}ms | ${y}ms | ${z}ms | ${bad} (${(bad / log.length * 100).toFixed(2)}%) |`); log = null; await wait(2000);
}

// 종: 앱을 켜 둔 사람에게 새 말이 왔다고 알리기까지
say("", "### 앱을 켜 둔 사람에게 닿기까지", "", "| 앱을 켜 둔 사람 | 이어진 수 | 1초에 보낸 말 | 가운뎃값 | 95% | 99% | 울리지 않은 종 |", "|---|---|---|---|---|---|---|");
const listen = (who, heard) => new Promise((done) => {
  const ws = new WebSocket(`${url.replace("http", "ws")}/realtime/v1/websocket?apikey=${encodeURIComponent(key)}&vsn=1.0.0`), late = setTimeout(() => done({ ws, on: false }), 15_000);
  ws.onopen = () => ws.send(JSON.stringify({ topic: `realtime:mail:${who.id}`, event: "phx_join", ref: "1", join_ref: "1", payload: { config: { private: true, broadcast: { ack: false, self: false }, presence: { enabled: false } }, access_token: who.token } }));
  ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.event === "phx_reply" && d.ref === "1") { clearTimeout(late); done({ ws, on: d.payload.status === "ok" }); } else if (d.event === "broadcast") heard(performance.now()); };
  ws.onerror = () => { clearTimeout(late); done({ ws, on: false }); };
});
for (const [n, rate] of [[50, 10], [150, 30], [190, 50], [300, 50]]) {
  const pairs = Array.from({ length: n }, (_, i) => ({ a: person(1000 + i * 2), b: person(1001 + i * 2), sent: null })), delay = []; let missed = 0;
  const lines = []; for (let i = 0; i < n; i += 25) lines.push(...await Promise.all(pairs.slice(i, i + 25).map(async (p) => { p.line = await listen(p.b, (t) => { if (p.sent !== null) { delay.push(t - p.sent); p.sent = null; } }); return p.line; })));
  const on = pairs.filter((p) => p.line.on);
  for (let i = 0; i < rate * 15 && on.length; i++) { const p = on[i % on.length]; if (p.sent !== null) missed++; p.sent = performance.now(); void call(p.a, "send", { id: crypto.randomUUID(), body: text() }); await wait(1000 / rate); }
  await wait(3000); missed += on.filter((p) => p.sent !== null).length; const [x, y, z] = spread(delay);
  say(`| ${n} | ${on.length} | ${rate} | ${x}ms | ${y}ms | ${z}ms | ${missed}/${rate * 15} |`); for (const l of lines) l.ws.close(); await wait(3000);
}

// 함수(AI 자리에는 흉내 서버가 바로 답한다)
sql(`insert into public.grownups select md5('u' || i)::uuid from generate_series(3000, 3099) i on conflict do nothing`);
await call(person(3000), "fn:remember", { text: "가", at: "x" });
say("", "### AI 함수가 앞뒤로 쓰는 시간", "", "AI 가 바로 답한다고 치고 잰 것이다.", "", "| 한꺼번에 부른 수 | 가운뎃값 | 95% | 실패 |", "|---|---|---|---|");
for (const n of [1, 10, 30]) { log = []; await Promise.all(Array.from({ length: n }, async (_, i) => { for (let k = 0; k < 8; k++) await call(person(3000 + n + i), "fn:remember", { text: "나 복숭아 알레르기 있잖아", at: "2026-12-29 화요일 14:05" }); })); const [x, y] = spread(log.map((l) => l[1])); say(`| ${n} | ${x}ms | ${y}ms | ${log.filter((l) => !l[2]).length}/${log.length} |`); log = null; }

// 동시에 눌러도 셈이 틀리지 않는지
const me = person(3098), left = (await Promise.all(Array.from({ length: 60 }, () => call(me, "spend")))).map((r) => r.body), same = crypto.randomUUID();
const spent = left.filter((x) => x >= 0).length;
await Promise.all(Array.from({ length: 50 }, () => call(person(4000), "send", { id: same, body: text() })));
const copies = +sql(`select count(*) from public.mail where id = '${same}'`);
say("", "### 동시에 눌러도 셈이 맞는지", "", `- AI 를 60번 동시에 부르면 ${spent}번만 쓰인다 (한 달 30번)`, `- 같은 말을 50번 동시에 보내면 ${copies}개만 남는다`);
if (spent !== 30 || copies !== 1) { console.log("::error::동시에 부르면 셈이 틀린다"); process.exitCode = 1; }
process.exit();
