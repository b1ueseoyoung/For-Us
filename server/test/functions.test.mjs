// 서버 함수의 규칙 검사. 바깥(데이터베이스, Apple, Google)은 흉내 낸다: node --test server/test/functions.test.mjs
import assert from "node:assert/strict";
import { generateKeyPairSync, verify } from "node:crypto";
import { test, beforeEach } from "node:test";

const { privateKey, publicKey } = generateKeyPairSync("ec", { namedCurve: "P-256" }), rsa = generateKeyPairSync("rsa", { modulusLength: 2048 });
Object.assign(process.env, {
  SUPABASE_URL: "http://db", SUPABASE_SERVICE_ROLE_KEY: "service", PUSH_SECRET: "ring", PRO_SECRET: "pay", GEMINI_KEY: "g",
  APPLE_TEAM: "TEAM", APPLE_KEY_ID: "KID", APPLE_KEY: privateKey.export({ type: "pkcs8", format: "pem" }).replaceAll("\n", "\\n"), APPLE_BUNDLE: "app.forus",
  S3_ENDPOINT: "https://r2.example/", S3_REGION: "auto", S3_KEY: "k", S3_SECRET: "s", S3_BUCKET: "photos",
  FIREBASE: JSON.stringify({ project_id: "forus", client_email: "bell@forus", token_uri: "https://oauth2.googleapis.com/token", private_key: rsa.privateKey.export({ type: "pkcs8", format: "pem" }) }),
});
const load = async (n) => (await import(`../supabase/functions/${n}/index.ts`)).default;
const [photo, remember, push, pro, join, erase, course] = await Promise.all(["photo", "remember", "push", "pro", "join", "erase", "course"].map(load));
const { sign } = await import("../supabase/functions/_shared/sign.ts");

let calls, answers;
beforeEach(() => { calls = []; answers = {}; });
globalThis.fetch = async (url, o = {}) => {
  url = String(url); calls.push({ url, ...o });
  const key = Object.keys(answers).find((k) => url.includes(k));
  const a = typeof answers[key] === "function" ? answers[key](url, o) : answers[key];
  return a instanceof Response ? a : new Response(JSON.stringify(a ?? null), { status: 200 });
};
const ask = (body, headers = { authorization: "Bearer me", apikey: "anon" }) => new Request("http://f/", { method: "POST", headers, body: JSON.stringify(body) });
const id = "3f0c6c1e-0000-4000-8000-000000000001", room = "aaaaaaaa-0000-4000-8000-000000000001";

test("웹에서도 부를 수 있게 답하고, 먼저 물을 때는 아무 일도 하지 않는다", async () => {
  for (const f of [remember, erase]) {
    const before = await f(new Request("http://f/", { method: "OPTIONS", headers: { origin: "https://web.example", "access-control-request-headers": "authorization,apikey,content-type" } }));
    assert.equal(before.status, 204); assert.equal(before.headers.get("access-control-allow-origin"), "*"); for (const h of ["authorization", "apikey", "content-type"]) assert.ok(before.headers.get("access-control-allow-headers").includes(h));
  }
  assert.equal(calls.length, 0); const out = await remember(ask({ text: "가", at: "x" }, {})); assert.equal(out.status, 401); assert.equal(out.headers.get("access-control-allow-origin"), "*", "거절할 때도 까닭이 웹에 보인다");
});

test("S3 서명은 AWS 문서의 예와 같다", async () => {
  const b = { endpoint: "https://examplebucket.s3.amazonaws.com", region: "us-east-1", key: "AKIAIOSFODNN7EXAMPLE", secret: "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY" };
  const url = await sign(b, "GET", "test.txt", 86400, {}, new Date("2013-05-24T00:00:00Z"));
  assert.match(url, /X-Amz-Signature=aeeed9bbccd4d02ee5c0109b86d86835f995330da4c265957d157751f604d404$/);
});

test("사진 주소는 우리 방 것만, 크기를 지켜서", async () => {
  answers = { "rpc/room": room };
  const { url } = await (await photo(ask({ do: "put", id: id.toUpperCase(), size: 1000 }))).json();
  assert.ok(url.startsWith(`https://r2.example/photos/${room}/${id}?`)); assert.match(url, /SignedHeaders=content-length%3Bhost/);
  assert.equal(calls[0].headers.authorization, "Bearer me");
  assert.equal((await photo(ask({ do: "put", id, size: 9e6 }))).status, 413);
  assert.equal((await photo(ask({ do: "get", id: "../../남의방" }))).status, 400);
  answers = {}; assert.equal((await photo(ask({ do: "get", id }))).status, 409);
  assert.equal((await photo(ask({ do: "get", id }, {}))).status, 401);
});

test("고른 말 하나만 보내고, 기록을 끄고, 횟수를 센다", async () => {
  const item = { kind: "note", list: "못 먹는 거", title: "복숭아 (알레르기)", about: "speaker", date: null, time: null, place: null };
  answers = { "rpc/spend": 29, generateContent: { candidates: [{ content: { parts: [{ text: JSON.stringify(item) }] } }] } };
  assert.deepEqual(await (await remember(ask({ text: "나 복숭아 알레르기 있잖아", at: "2026-12-29 화요일 14:05" }))).json(), { item, left: 29 });
  const sent = JSON.parse(calls[1].body); assert.equal(sent.store, false); assert.match(sent.contents[0].parts[0].text, /복숭아/); assert.equal(calls.length, 2);
  answers["rpc/spend"] = -1; calls = [];
  const over = await remember(ask({ text: "가", at: "x" })); assert.equal(over.status, 429); assert.equal((await over.json()).error, "used_up"); assert.equal(calls.length, 1, "다 썼으면 AI 를 부르지 않는다");
  answers["rpc/spend"] = -2; calls = [];
  const young = await remember(ask({ text: "가", at: "x" })); assert.equal(young.status, 403); assert.equal((await young.json()).error, "age"); assert.equal(calls.length, 1, "나이를 확인하지 않은 계정의 글은 AI 로 보내지 않는다");
  answers = { "rpc/spend": 3, generateContent: { promptFeedback: { blockReason: "SAFETY" } } };
  assert.equal((await remember(ask({ text: "가", at: "x" }))).status, 502);
  assert.equal((await remember(ask({ text: "가".repeat(1001), at: "x" }))).status, 400);
});

test("데이트 코스: 적은 장소만 순서를 바꿔 돌려주고, 지어내거나 빠뜨린 답은 쓰지 않는다", async () => {
  const say = (stops) => ({ candidates: [{ content: { parts: [{ text: JSON.stringify({ stops }) }] } }] }), want = { places: ["서울숲", "우동집"], gaps: [[0, 12], [12, 0]], at: "2027-01-02 토요일 14:00" };
  answers = { "rpc/spend": 28, generateContent: say([{ i: 1, stay: 70, tip: " 배부터 채우기 좋아요 " }, { i: 0, stay: 9999, tip: null }]) };
  assert.deepEqual(await (await course(ask(want))).json(), { stops: [{ i: 1, stay: 70, tip: "배부터 채우기 좋아요" }, { i: 0, stay: 300, tip: null }], left: 28 });
  const sent = JSON.parse(calls[1].body); assert.equal(sent.store, false); assert.match(sent.contents[0].parts[0].text, /우동집/);
  for (const bad of [[{ i: 0, stay: 60 }], [{ i: 0, stay: 60 }, { i: 0, stay: 60 }], [{ i: 0, stay: 60 }, { i: 7, stay: 60 }], [{ i: 0, stay: 60 }, { i: 1, stay: 60 }, { i: 1, stay: 60 }], null]) { answers.generateContent = say(bad); assert.equal((await course(ask(want))).status, 502); }
  calls = []; for (const bad of [{ ...want, places: ["하나"] }, { ...want, places: ["가", ""] }, { ...want, gaps: [[0, 1]] }, { ...want, gaps: [[0, 1.5], [1, 0]] }, { ...want, places: ["가", "나".repeat(41)] }, { ...want, at: null }]) assert.equal((await course(ask(bad))).status, 400);
  assert.equal(calls.length, 0, "잘못된 부탁에는 횟수를 쓰지 않는다"); answers["rpc/spend"] = -1; assert.equal((await course(ask(want))).status, 429); assert.equal(calls.length, 1); answers["rpc/spend"] = -2; assert.equal((await course(ask(want))).status, 403); assert.equal(calls.length, 2);
});

test("AI 가 바쁘면 다시 묻고, 끝내 답이 없으면 쓴 횟수를 돌려준다", async () => {
  const seen = [], keep = console.error; console.error = (...a) => seen.push(a.join(" "));
  const good = { candidates: [{ content: { parts: [{ text: '{"kind":"note"}' }] } }] }, me = { authorization: `Bearer x.${Buffer.from(JSON.stringify({ sub: id })).toString("base64url")}.y` };
  const run = async (left, ...codes) => { calls = []; answers = { "rpc/spend": left, generateContent: () => { const c = codes.shift(); return c === 200 ? good : new Response("비밀 이야기", { status: c }); } }; const a = await remember(ask({ text: "비밀 이야기", at: "x" }, me)); return [a.status, calls.filter((c) => c.url.includes("generateContent")).length, calls.filter((c) => c.url.includes("giveback"))]; };
  const [ok, no, plus, wrong] = [await run(5, 503, 200), await run(5, 429, 503, 429), await run(null, 400), await run(5, 403)];
  console.error = keep;
  assert.deepEqual(ok, [200, 2, []]);
  assert.equal(no[0], 502); assert.equal(no[1], 3); assert.equal(no[2].length, 1); assert.deepEqual(JSON.parse(no[2][0].body), { who: id }); assert.equal(no[2][0].headers.apikey, "service");
  assert.deepEqual(plus, [502, 1, []], "구독 중이면 세지 않으므로 돌려줄 것도 없다"); assert.equal(wrong[1], 1, "거절은 다시 묻지 않는다"); assert.equal(wrong[2].length, 1);
  assert.deepEqual(seen, ["ai 429", "ai 400", "ai 403"], "까닭은 번호만 남긴다");
});

test("실패해도 받은 글을 기록에 남기지 않는다", async () => {
  const seen = [], keep = console.error; console.error = (...a) => seen.push(a.join(" "));
  answers = { "rpc/spend": () => { throw new TypeError("비밀 이야기"); } };
  assert.equal((await remember(ask({ text: "비밀 이야기", at: "x" }))).status, 500); console.error = keep;
  assert.deepEqual(seen, ["failed TypeError"]);
});

test("알림: 봉투를 읽어 Apple 에 넘기고, 지운 휴대폰은 뺀다", async () => {
  const token = "ab".repeat(32), dead = "cd".repeat(32);
  answers = {
    "rpc/letter": { kind: "text", text: "토요일 7시?", badge: 2, devices: [{ token, sandbox: true }, { token: dead, sandbox: false }] },
    [dead]: () => new Response('{"reason":"Unregistered"}', { status: 410 }), [token]: () => new Response(null, { status: 200 }),
  };
  assert.deepEqual(await (await push(ask({ id, to: id }, { "x-forus-key": "ring" }))).json(), { sent: 1 });
  assert.equal(calls[0].headers.authorization, "Bearer service");
  const one = calls.find((c) => c.url === `https://api.sandbox.push.apple.com/3/device/${token}`), load = JSON.parse(one.body);
  assert.deepEqual(load.aps, { alert: { title: "ForUS", body: "토요일 7시?" }, sound: "default", badge: 2, "mutable-content": 1, "thread-id": "chat" });
  assert.equal(one.headers["apns-topic"], "app.forus"); assert.ok(calls.some((c) => c.url.endsWith("rpc/deafen") && c.body.includes(dead)));
  calls = []; answers["rpc/letter"] = { kind: "photo", text: null, badge: 1, devices: [{ token, sandbox: true, shows: false }] }; await push(ask({ id, to: id }, { "x-forus-key": "ring" }));
  assert.equal(JSON.parse(calls.at(-1).body).aps.alert.body, "메시지를 보냈어요");
  calls = []; answers["rpc/letter"] = { kind: "text", text: "비밀 이야기", badge: 1, devices: [{ token, sandbox: true, shows: false }] }; await push(ask({ id, to: id }, { "x-forus-key": "ring" }));
  assert.equal(JSON.parse(calls.at(-1).body).aps.alert.body, "메시지를 보냈어요"); assert.ok(!calls.at(-1).body.includes("비밀"), "내용을 숨기면 Apple 에도 보내지 않는다");
  const [h, c, s] = one.headers.authorization.slice(7).split(".");
  assert.ok(verify("sha256", Buffer.from(`${h}.${c}`), { key: publicKey, dsaEncoding: "ieee-p1363" }, Buffer.from(s, "base64url")), "Apple 이 확인할 수 있는 서명");
  assert.deepEqual(JSON.parse(Buffer.from(h, "base64url")), { alg: "ES256", kid: "KID" });
  assert.equal((await push(ask({ id, to: id }, { "x-forus-key": "no" }))).status, 401);
  answers = {}; assert.deepEqual(await (await push(ask({ id, to: id }, { "x-forus-key": "ring" }))).json(), { sent: 0 });
});

test("알림: 안드로이드에는 Google 로 내용만 보내고, 한쪽이 막혀도 다른 쪽에는 보낸다", async () => {
  const token = "fcm:APA91b_" + "x".repeat(140), dead = "old:APA91b-" + "y".repeat(140), iphone = "ab".repeat(32), ring = () => push(ask({ id, to: id }, { "x-forus-key": "ring" }));
  answers = {
    "rpc/letter": { kind: "text", text: "토요일 7시?", badge: 2, devices: [{ token, sandbox: false, android: true }, { token: dead, sandbox: false, android: true }, { token: iphone, sandbox: true }] },
    "oauth2.googleapis.com": { access_token: "pass" }, "messages:send": (_, o) => o.body.includes(dead) ? new Response("{}", { status: 404 }) : new Response("{}"), [iphone]: () => { throw new TypeError("끊김"); },
  };
  const seen = [], keep = console.error; console.error = (...a) => seen.push(a.join(" ")); assert.deepEqual(await (await ring()).json(), { sent: 1 }); console.error = keep; assert.deepEqual(seen, ["apns TypeError"]);
  const one = calls.find((c) => c.url === "https://fcm.googleapis.com/v1/projects/forus/messages:send" && c.body.includes(token));
  assert.equal(one.headers.authorization, "Bearer pass"); assert.deepEqual(JSON.parse(one.body), { message: { token, data: { kind: "text", id, body: "토요일 7시?" }, android: { priority: "HIGH", ttl: "604800s" } } });
  assert.ok(calls.some((c) => c.url.endsWith("rpc/deafen") && c.body.includes(dead)), "앱을 지운 휴대폰은 뺀다"); assert.equal(calls.filter((c) => c.url.endsWith("rpc/deafen")).length, 1);
  const asked = calls.filter((c) => c.url.includes("oauth2")); const [h, c, s] = asked[0].body.get("assertion").split(".");
  assert.ok(verify("sha256", Buffer.from(`${h}.${c}`), rsa.publicKey, Buffer.from(s, "base64url")), "Google 이 확인할 수 있는 서명"); assert.equal(JSON.parse(Buffer.from(c, "base64url")).scope, "https://www.googleapis.com/auth/firebase.messaging");
  calls = []; answers["rpc/letter"] = { kind: "text", text: "비밀 이야기", badge: 1, devices: [{ token, sandbox: false, android: true, shows: false }] }; await ring();
  assert.equal(calls.filter((c) => c.url.includes("oauth2")).length, 0, "받은 표를 다시 쓴다"); assert.equal(JSON.parse(calls.at(-1).body).message.data.body, "메시지를 보냈어요"); assert.ok(!calls.at(-1).body.includes("비밀"));
});

test("구독: 끝나는 때를 적고, 다른 권한은 지나친다", async () => {
  const e = { type: "RENEWAL", app_user_id: id, entitlement_ids: ["pro"], expiration_at_ms: 2e12, event_timestamp_ms: 1.9e12 }, go = (event, key = "pay") => pro(ask({ event }, { authorization: key }));
  await go(e); assert.deepEqual(JSON.parse(calls[0].body), { who: id, until_ms: 2e12, heard_ms: 1.9e12 });
  calls = []; await go({ ...e, app_user_id: "$RCAnonymousID:x", original_app_user_id: "y", aliases: [id] }); assert.equal(JSON.parse(calls[0].body).who, id);
  calls = []; await go({ ...e, entitlement_ids: ["other"] }); await go({ ...e, entitlement_ids: null }); assert.equal(calls.length, 0);
  await go({ type: "TRANSFER", transferred_from: [id], transferred_to: ["z"], event_timestamp_ms: 5 }); assert.deepEqual(JSON.parse(calls[0].body), { who: id, until_ms: 5, heard_ms: 5 });
  assert.equal((await go(e, "no")).status, 401);
});

test("초대 링크는 휴대폰에서 앱을 연다", async () => {
  const go = (c, agent) => join(new Request(`http://f/join?c=${c}`, { headers: { "user-agent": agent } }));
  assert.equal((await go("482913", "iPhone")).headers.get("location"), "forus://join/482913");
  assert.match(await (await go("482913", "Windows")).text(), /482913/);
  assert.equal((await go("4829%0d%0a", "iPhone")).status, 404); assert.equal((await go("4829%0d%0a", "Android")).status, 404);
  assert.equal((await go("482913", "Linux; Android 16")).headers.get("location"), "intent://join/482913#Intent;scheme=forus;package=com.b1ueseoyoung.forus;S.browser_fallback_url=http%3A%2F%2Fdb%2Ffunctions%2Fv1%2Fjoin%3Fc%3D482913%26web%3D1;end");
  assert.match(await (await go("482913&web=1", "Linux; Android 16")).text(), /482913/, "앱이 없으면 코드를 보여 준다");
});

test("계정 지우기: Apple 연결도 끊고, Apple 이 답하지 않아도 지운다", async () => {
  answers = { "auth/token": { refresh_token: "r" }, "auth/revoke": {} };
  assert.deepEqual(await (await erase(ask({ apple: "code" }))).json(), { revoked: true }); assert.ok(calls.at(-1).url.endsWith("rpc/erase"));
  answers = { "auth/token": () => { throw new Error(); } }; assert.deepEqual(await (await erase(ask({ apple: "code" }))).json(), { revoked: false }); assert.ok(calls.at(-1).url.endsWith("rpc/erase"));
  calls = []; await erase(ask({})); assert.equal(calls.length, 1);
});
