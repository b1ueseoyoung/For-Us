// 두 사람이 가입하고, 잇고, 주고받는 것을 진짜 브라우저 둘로 해 본다: node --test web/test/two.test.mjs
// SHOTS=<폴더> 를 주면 화면도 찍는다
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdirSync, mkdtempSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, before, test as each } from "node:test";
import { fileURLToPath } from "node:url";
import { launch, nap } from "./browser.mjs";
import { start } from "./server.mjs";

const site = mkdtempSync(join(tmpdir(), "forus-web-")), shots = process.env.SHOTS, A = "00000000-0000-4000-8000-00000000000a", B = "00000000-0000-4000-8000-00000000000b";
let net, all, a, b, home, broken;
const test = (name, run) => each(name, async (t) => { if (broken) return t.skip(`먼저 실패함: ${broken}`); try { await run(t); } catch (e) { broken = name; if (shots) for (const [n, p] of [["a", a], ["b", b]]) await p?.shot(join(shots, `fail-${n}.png`)).catch(() => {}); console.log("화면 오류:", a?.faults, b?.faults); throw e; } }); // 앞에서 이어지는 순서라 하나가 막히면 나머지는 기다리지 않는다
if (shots) mkdirSync(shots, { recursive: true });
const shot = async (p, name) => { if (shots) { await nap(450); await p.shot(join(shots, name + ".png")); } };
const bubbles = "[...document.querySelectorAll('.chatlist .bubble')].map((e) => e.textContent)", last = "document.querySelector('.chatlist .row:last-child')";
const write = async (p, text) => { await p.tap("document.querySelector('.field textarea')"); await p.type(text); await p.press("보내기"); };
const hold = async (p, find) => { await p.until("!document.querySelector('.focus')"); await p.tap(find, 500); await p.until("document.querySelector('.focus .bar')", "꾹 누른 메뉴"); };
const sent = (who, kind) => net.log.filter((x) => x.who === who && x.name === "send" && x.body.body.kind === kind).map((x) => x.body.body);
const day = (n) => { const d = new Date(); d.setDate(d.getDate() + n); return d; }, iso = (d) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;

before(async () => {
  net = await start(site); home = { a: `http://127.0.0.1:${net.port}/`, b: `http://localhost:${net.port}/` };
  execFileSync(process.execPath, [fileURLToPath(new URL("../build.mjs", import.meta.url)), site, home.a.slice(0, -1), "key"]);
  all = await launch(); a = await all.open(home.a); b = await all.open(home.b);
});
after(async () => { await all?.close(); net?.close(); rmSync(site, { recursive: true, force: true }); });

test("가입하고 코드로 잇는다", async () => {
  await shot(a, "01-login");
  for (const [p, name, tint] of [[a, "지우", "살구"], [b, "민호", "하늘"]]) {
    await p.press("Google로 계속하기"); await p.until("document.querySelector('.join .text')", "이름 칸");
    await p.press(tint); await p.tap("document.querySelector('.join .text')"); await p.type(name); if (p === a) await shot(a, "02-name"); await p.press("다음");
    await p.until("/^\\d{6}$/.test(document.querySelector('.mycode')?.textContent)", "초대 코드");
  }
  await shot(a, "03-code");
  const code = await a.js("document.querySelector('.mycode').textContent"), mine = await b.js("document.querySelector('.mycode').textContent"), put = async (c) => { await b.tap("document.querySelector('.cells input')"); await b.type(c); };
  await put("999999"); await b.until("document.querySelector('.err').textContent.includes('맞지 않아요')"); await put(mine); await b.until("document.querySelector('.err').textContent.includes('내 코드예요')");
  await put(code); await b.until("document.querySelector('.band .you b')?.textContent === '지우'", "지우의 이름"); await a.until("document.querySelector('.band .you b')?.textContent === '민호'", "민호의 이름");
  assert.match(await a.text(), /민호와 연결됐어요/); await shot(a, "04-linked");
});

test("글을 주고받고, 전달됨과 읽음이 바뀐다", async () => {
  await b.press("기억함"); await write(a, "토요일 7시에 성수에서 우동 먹을까?"); await a.until(`${last}?.querySelector('.meta')?.textContent === '전달됨'`, "전달됨");
  assert.equal(await b.js("document.title"), "(1) ForUS"); await b.press("채팅"); await a.until(`${last}?.querySelector('.meta')?.textContent.endsWith('읽음')`, "읽음"); assert.deepEqual(await b.js(bubbles), ["토요일 7시에 성수에서 우동 먹을까?"]);
  await write(b, "좋아!\n거기서 보자"); await a.until(`${bubbles}.length === 2`); assert.equal((await a.js(bubbles))[1], "좋아!\n거기서 보자");
  assert.ok(net.log.every((x) => x.name !== "remember"), "기억하기를 누르지 않으면 아무 말도 AI 로 가지 않는다"); assert.equal(net.mail.get(A)?.length ?? 0, 0, "받은 봉투는 서버에서 지워진다"); await shot(b, "05-chat");
});

test("인터넷이 끊겨도 쓸 수 있고, 돌아오면 순서대로 한 번씩만 간다", async () => {
  net.world.down = true; net.world.cut(); await write(a, "하나"); await write(a, "둘"); await a.until(`${last}?.querySelector('.meta')?.textContent === '연결되면 보낼게요'`, "보내지 못한 표시"); await shot(a, "06-offline");
  await a.to("Page.reload"); await a.until(`document.querySelector('.stage')?.dataset.on && ${bubbles}.length === 4`, "다시 열어도 남아 있다"); // 서버가 꺼져도 화면은 담아 둔 것으로 열린다
  net.world.down = false; await b.until(`${bubbles}.length === 4`, "밀린 말", 40000); assert.deepEqual((await b.js(bubbles)).slice(2), ["하나", "둘"]); await a.until(`/읽음|전달됨/.test(${last}?.querySelector('.meta')?.textContent)`, "전달됨", 20000);
});

test("반응을 달고 거둔다", async () => {
  await hold(b, `${last}.querySelector('.bubble')`); await shot(b, "07-press"); await b.tap("document.querySelector('.bar button')");
  await a.until(`${last}.querySelector('.react')?.textContent === '❤️'`, "반응"); await hold(b, `${last}.querySelector('.bubble')`); await b.tap("document.querySelector('.bar button')"); await a.until(`!${last}.querySelector('.react')`, "거둔 반응");
});

test("AI 없이 약속을 기억하면 두 사람 달력에 들어가고, 지우면 함께 사라진다", async () => {
  await hold(b, "document.querySelector('.chatlist .bubble')"); await b.press("기억하기"); await b.until(b.say("AI 없이 정리하기")); await shot(b, "08-consent"); await b.press("AI 없이 정리하기");
  await b.until("document.querySelector('.toast')?.textContent.includes('두 사람 달력에 넣었어요')"); await b.press("보기"); await b.until("document.querySelector('.item')"); await shot(b, "09-calendar");
  await a.press("기억함"); await a.until("document.querySelector('.item')?.textContent.includes('우동')", "지우의 달력"); assert.match(await a.js("document.querySelector('.item').textContent"), /오후 7:00/); assert.ok(net.log.every((x) => x.name !== "remember"));
  await a.tap("document.querySelector('.item .open')"); await a.until("document.querySelector('.sheet')"); assert.match(await a.text(), /민호가 넣은 약속이에요/); await a.press("고치기"); await a.tap("document.querySelector('.sheet .line')"); await a.js("document.querySelector('.sheet .line').select()"); await a.type("우동 데이트"); await a.press("저장");
  await b.until("document.querySelector('.item')?.textContent.includes('우동 데이트')", "고친 이름"); await a.tap("document.querySelector('.item .open')"); await a.press("두 사람 달력에서 지우기"); await b.until("!document.querySelector('.item')", "지운 약속"); await a.press("되돌리기"); await b.until("document.querySelector('.item')", "되돌린 약속");
});

test("AI 에는 만 18세부터, 고른 말 하나만, 가려서 보낸다", async () => {
  await a.press("채팅"); await b.press("채팅"); await write(b, "나 복숭아 알레르기 있어. 병원은 010-1234-5678"); await a.until(`${bubbles}.length === 5`);
  net.world.thought = () => ({ kind: "note", list: "못 먹는 거", title: "복숭아 (알레르기)", about: "speaker", date: null, time: null, place: null });
  await hold(a, `${last}.querySelector('.bubble')`); await a.press("기억하기"); await a.press("동의하고 AI로 정리하기"); const born = "document.querySelector('.sheet input[type=date]')"; await a.until(born);
  await a.js(`const e = ${born}; e.value = '1999-05-05'; e.dispatchEvent(new Event('input'));`); await shot(a, "10-age"); await a.press("확인"); await a.until("document.querySelector('.toast')?.textContent.includes('못 먹는 거')");
  const asked = net.log.filter((x) => x.name === "remember"); assert.equal(asked.length, 1); assert.equal(asked[0].who, A); assert.doesNotMatch(asked[0].body.text, /1234|5678/); assert.match(asked[0].body.text, /복숭아/); assert.match(asked[0].body.at, /^\d{4}-\d\d-\d\d .요일 \d\d:\d\d$/); assert.equal(net.world.grown, A);
  const born99 = net.log.map((x) => JSON.stringify(x)).filter((x) => /(1999|2017)-05-05/.test(x) || (x.match(/-?\d+(\.\d+)?/g) ?? []).some((n) => [925830000, 925862400].some((s) => [s, s * 1000, s - 978307200].includes(+n)))); // 날짜로든, 센 초로든(한국 시각과 세계 시각)
  assert.deepEqual(born99, [], "생일은 서버로 가지 않는다"); assert.ok(sent(A, "card").every((x) => !x.card.birth)); assert.deepEqual(net.log.filter((x) => x.name === "grown").map((x) => x.body), [{}], "어른이라는 것만 알린다");
});

test("메모장에 적은 것은 이 기기에만 있고, 다시 열어도 있다", async () => {
  await a.press("기억함"); await a.press("메모장좋아하는 거, 가고 싶은 곳"); await a.until("document.querySelector('.pad')?.textContent.includes('복숭아 (알레르기)')", "민호 메모"); await shot(a, "11-memo"); await a.tap("document.querySelector('.pad .cover')");
  await a.press("가고 싶은 곳"); await a.type("비밀 장소"); await a.key("Enter"); await a.type("두 번째"); await shot(a, "12-write"); await a.tap("document.querySelector('.push .back')"); await a.until("!document.querySelector('.push')");
  await a.to("Page.reload"); await a.until("document.querySelector('.stage')?.dataset.on"); await a.press("기억함"); await a.press("메모장좋아하는 거, 가고 싶은 곳"); await a.until("/비밀 장소[^]*두 번째/.test(document.querySelector('.pad')?.innerText)", "다시 열어도 남는 메모");
  assert.ok(!JSON.stringify(net.log).includes("비밀 장소"));
});

test("내 모습을 바꾸면 닫을 때 한 번 보내고, 사귄 날은 함께 바뀐다", async () => {
  const n = sent(A, "card").length; await a.tap("document.querySelector('.mebtn')"); await a.until("document.querySelector('.mug')"); await a.tap("[...document.querySelectorAll('.push .line')][1]"); await a.type("오늘은 칼퇴"); await a.press("딥 블루"); await shot(a, "13-me"); assert.equal(sent(A, "card").length, n); await a.tap("document.querySelector('.push .back')");
  await b.until("document.querySelector('.band .you small')?.textContent === '오늘은 칼퇴'", "한마디"); assert.equal(sent(A, "card").length, n + 1); assert.equal(sent(A, "card").at(-1).card.tint, "navy");
  await a.press("채팅"); await a.tap("document.querySelector('.band .we')"); const field = "document.querySelector('.push input[type=date]')"; await a.until(field); await a.js(`const e = ${field}; e.value = '${iso(day(-99))}'; e.dispatchEvent(new Event('change'));`); await b.until("document.querySelector('.band .we b')?.textContent === '100일째'", "100일째"); await shot(a, "14-us"); await a.tap("document.querySelector('.push .back')"); await a.until("!document.querySelector('.push')"); await shot(a, "15-navy");
});

test("아이폰 앱이 보낸 봉투를 읽는다", async () => {
  const when = Date.now() / 1000 - 978307200, put = (id, body) => (net.mail.get(A) ?? net.mail.set(A, []).get(A)).push({ id, at: Date.now(), body });
  put("7E57AAAA-0000-4000-8000-000000000001", { kind: "text", text: "아이폰에서 보냄", play: { way: "wheel", items: ["우동", "피자"] } }); put("7E57AAAA-0000-4000-8000-000000000002", { kind: "photo", ratio: 1.5 });
  put("7E57AAAA-0000-4000-8000-000000000003", { kind: "plan", plan: { id: "7E57AAAA-0000-4000-8000-0000000000FF", title: "영화 볼까", when: { at: when + 86400, hasTime: true }, from: "7E57AAAA-0000-4000-8000-000000000001", changed: when } }); net.world.cut();
  await a.until(`${bubbles}.at(-1)?.startsWith('사진을 보냈어요')`, "사진 자리", 20000); assert.equal((await a.js(bubbles)).at(-2), "아이폰에서 보냄"); assert.match(await a.js("document.querySelector('.band .we small').textContent"), /영화/);
  const got = sent(A, "got").at(-1); assert.deepEqual(got.refs, ["7e57aaaa-0000-4000-8000-000000000001", "7e57aaaa-0000-4000-8000-000000000002"]); assert.ok(Math.abs(got.times[0] - when) < 60, "때는 2001년부터 센 초로 적는다");
});

test("끝난 계절이 있으면 리포트가 나온다", async () => {
  const from = [new Date().getFullYear(), new Date().getMonth()], q = new Date(from[0], Math.floor((from[1] + 1) / 3) * 3 - 1 - 3, 3), lines = ["보고 싶다 ㅋㅋㅋ", "저녁에 우동 먹을까?", "조심히 들어가", "내일 영화 볼까?", "잘 자"];
  const box = net.mail.get(A) ?? net.mail.set(A, []).get(A); for (let i = 0; i < 150; i++) box.push({ id: crypto.randomUUID(), at: +q + i * 36e5 * 7, body: { kind: "text", text: lines[i % 5] } }); net.world.cut(); await nap(2500); await a.until(`(${bubbles}).length > 50`, "지난 말", 20000);
  await a.tap("document.querySelector('.mebtn')"); await a.press("지난 리포트" + (await a.js("[...document.querySelectorAll('.push .act.leads b')][0].textContent"))); await a.until("document.querySelector('.push .news')", "지난 리포트"); await shot(a, "16-past"); await a.tap("document.querySelector('.push .news .open')"); await a.until("document.querySelector('.story .bars i')", "리포트"); await nap(1500); await shot(a, "17-story");
  await a.tap("document.querySelector('.story .forth')"); await nap(1800); await shot(a, "18-story"); await a.tap("document.querySelector('.story .shut')"); await a.press("채팅").catch(() => {});
});

test("설정: 글자 크기, 어둡게, 신고", async () => {
  await b.tap("document.querySelector('.mebtn')"); await b.press("설정"); await b.until(b.say("신고하기")); await shot(b, "19-settings"); await b.press("화면과 글자보통"); const bar = "document.querySelector('.slide input')"; await b.until(bar); await b.js(`const e = ${bar}; e.value = 3; e.dispatchEvent(new Event('input'));`); await b.press("어둡게"); await shot(b, "20-look");
  assert.equal(await b.js("getComputedStyle(document.querySelector('.chatlist .bubble')).fontSize"), "22.5px"); await b.tap("[...document.querySelectorAll('.push .back')].at(-1)"); await nap(400); await b.press("신고하기"); await b.press("다른 이유예요"); await shot(b, "21-flag"); await b.press("신고하기"); await b.until("document.body.innerText.includes('신고를 받았어요')");
  assert.deepEqual(net.log.findLast((x) => x.name === "flag").body, { why: "other" }); await b.press("확인"); await b.press("채팅").catch(() => {}); await b.js("document.querySelectorAll('.push').forEach((e) => e.remove())"); await shot(b, "22-dark");
});

test("다른 창에서 열면 먼저 연 창은 쉰다", async () => {
  const c = await all.open(home.b, { room: b.room }); await b.until("document.body.innerText.includes('다른 창에서 ForUS를 열었어요')", "쉬는 창"); await write(c, "새 창에서 보냄"); await a.until(`${bubbles}.includes('새 창에서 보냄')`, "새 창의 말", 20000); assert.deepEqual(c.faults, []); b = c;
});

test("로그아웃하면 대화는 남고, 끊으면 상대에게 알린다", async () => {
  await b.tap("document.querySelector('.mebtn')"); await b.press("설정"); await b.press("로그아웃"); await b.press("로그아웃", ".sheet .btn"); await b.until(b.say("Google로 계속하기")); await b.press("Google로 계속하기"); await b.until(`${bubbles}.includes('새 창에서 보냄')`, "다시 로그인");
  await b.tap("document.querySelector('.mebtn')"); await b.press("설정"); await b.press("연결 끊기"); await b.press("연결 끊기", ".sheet .btn"); await b.until("document.querySelector('.mycode')", "새 코드"); assert.ok(!(await b.text()).includes("새 창에서"));
  net.world.cut(); await a.js("document.querySelectorAll('.push').forEach((e) => e.remove())"); await write(a, "안녕"); await a.until("document.querySelector('.over')", "끊긴 화면", 20000); assert.match(await a.text(), /민호님이 연결을 끊었어요/); await shot(a, "23-ended");
});

test("보낸 것은 모두 아이폰과 안드로이드가 읽는 모양이다", () => {
  const known = JSON.parse(readFileSync(new URL("envelopes.json", import.meta.url), "utf8")), shape = (x) => (Array.isArray(x) ? [shape(x[0])] : x && typeof x === "object" ? Object.fromEntries(Object.entries(x).map(([k, v]) => [k, shape(v)])) : typeof x);
  const fits = (got, want) => typeof got === "string" ? got === want : Object.keys(got).every((k) => want[k] !== undefined && fits(got[k], want[k])), seen = net.log.filter((x) => x.name === "send").map((x) => x.body.body); // envelopes.json 은 두 앱의 검사가 실제로 읽는다
  for (const body of seen) assert.ok(known.some((k) => k.kind === body.kind && fits(shape(body), shape(k))), JSON.stringify(body)); assert.deepEqual([...new Set(seen.map((x) => x.kind))].sort(), [...new Set(known.map((x) => x.kind))].sort());
});

test("끝까지 오류가 없었다", () => { assert.deepEqual([...a.faults, ...b.faults], []); });
