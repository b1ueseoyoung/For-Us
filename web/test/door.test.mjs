// 처음 여는 자리들: 아이폰 사파리, 카카오톡, 홈 화면. 로그인 창이 밖에서 열려도 들어올 수 있는지 본다
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdirSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, before, test } from "node:test";
import { fileURLToPath } from "node:url";
import { launch, nap } from "./browser.mjs";
import { start } from "./server.mjs";

const site = mkdtempSync(join(tmpdir(), "forus-web-")), shots = process.env.SHOTS, phone = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Mobile/15E148 Safari/604.1";
let net, all, url;
if (shots) mkdirSync(shots, { recursive: true });
const shot = async (p, name) => { if (shots) { await nap(450); await p.shot(join(shots, name + ".png")); } };
/** standalone 이 false 면 사파리, true 면 홈 화면에서 연 것 */
const iphone = async (standalone, more = {}, to = url) => { const p = await all.open(null, { agent: phone, ...more }); await p.to("Page.addScriptToEvaluateOnNewDocument", { source: `Object.defineProperty(Navigator.prototype, "standalone", { value: ${standalone}, configurable: true })` }); await p.go(to); return p; };

before(async () => {
  net = await start(site); url = `http://127.0.0.1:${net.port}/`;
  execFileSync(process.execPath, [fileURLToPath(new URL("../build.mjs", import.meta.url)), site, url.slice(0, -1), "key"]); all = await launch();
});
after(async () => { await all?.close(); net?.close(); rmSync(site, { recursive: true, force: true }); });

test("아이폰 사파리에서는 홈 화면에 추가하는 법부터 보이고, 그냥 써도 된다", async () => {
  const p = await iphone(false); assert.match(await p.text(), /홈 화면에 두면/); await shot(p, "30-home"); await p.press("사파리에서 그냥 쓰기"); await p.until(p.say("Google로 계속하기")); assert.deepEqual(p.faults, []); await p.close();
});

test("카카오톡 안에서 열면 밖에서 여는 길을 준다", async () => {
  const p = await iphone(false, { agent: phone + " KAKAOTALK 25.9.0" }); assert.match(await p.text(), /사파리로/); await shot(p, "31-kakao"); await p.close();
});

test("홈 화면에서 연 ForUS 의 로그인이 사파리에서 끝나도 글자를 옮겨 들어온다", async () => {
  const p = await iphone(true, { width: 375, height: 667 }); net.world.outside = true; await p.press("Google로 계속하기"); await p.until("!!localStorage.getItem('forus.secret')"); for (let i = 0; !net.world.back && i < 50; i++) await nap(50); net.world.outside = false;
  const safari = await iphone(false, {}, net.world.back); await safari.until("document.querySelector('.pass')", "로그인 글자"); await shot(safari, "32-outside"); const code = await safari.js("document.querySelector('.pass').textContent"); assert.ok(!(await safari.js("location.href")).includes("code="), "주소에 글자가 남지 않는다"); assert.equal(await safari.js("localStorage.getItem('forus.session')"), null);
  await p.js("document.dispatchEvent(new Event('visibilitychange'))"); await p.press("로그인 창이 따로 열렸다면"); await p.tap("document.querySelector('.sheet .line')"); await p.type(code); await shot(p, "33-paste"); await p.press("로그인", ".sheet .btn"); await p.until("document.querySelector('.join .text')", "이름 칸"); await shot(p, "34-small"); assert.deepEqual([...p.faults, ...safari.faults], []); await p.close(); await safari.close();
});

test("초대 링크로 열면 받은 코드가 이미 들어 있다", async () => {
  const mine = await iphone(true), yours = await all.open(url.replace("127.0.0.1", "localhost")), enter = async (p, n) => { await p.press("Google로 계속하기"); await p.tap("document.querySelector('.join .text')"); await p.type(n); await p.press("다음"); await p.until("/^\\d{6}$/.test(document.querySelector('.mycode')?.textContent)"); };
  await enter(mine, "지우"); const code = await mine.js("document.querySelector('.mycode').textContent"); await yours.close(); const p = await all.open(`${url.replace("127.0.0.1", "localhost")}#${code}`, { width: 1280, height: 860, touch: false, scale: 1 });
  await p.press("Google로 계속하기"); await p.tap("document.querySelector('.join .text')"); await p.type("민호"); await p.key("Enter"); await p.press("연결하기"); await p.until("document.querySelector('.band .you b')?.textContent === '지우'"); await mine.until("document.querySelector('.band .you b')?.textContent === '민호'");
  await p.tap("document.querySelector('.field textarea')"); await p.type("컴퓨터에서"); await p.key("Enter"); await mine.until("document.querySelector('.chatlist .bubble')?.textContent === '컴퓨터에서'"); await shot(p, "35-desktop");
  await mine.to("Emulation.setSafeAreaInsetsOverride", { insets: { top: 47, bottom: 34 } }).catch(() => {}); await shot(mine, "36-notch"); await mine.tap("document.querySelector('.field textarea')"); await mine.to("Emulation.setDeviceMetricsOverride", { width: 390, height: 460, deviceScaleFactor: 2, mobile: true }); await mine.type("긴 글을 쓰면 칸이 위로 자라고, 마지막 말은 그대로 보여야 해. 그래서 몇 줄 더 적어 본다. 이렇게."); await shot(mine, "37-keyboard");
  const at = await mine.js("const f = document.querySelector('.field').getBoundingClientRect(), b = document.querySelector('.chatlist .row:last-child').getBoundingClientRect(); return { field: f.bottom, last: b.bottom, top: f.top, tall: innerHeight };"); assert.ok(at.field <= at.tall && at.last <= at.top + 1, JSON.stringify(at)); assert.deepEqual([...p.faults, ...mine.faults], []);
});

test("휴대폰 화면의 어느 크기에서도 옆으로 넘치지 않는다", async () => {
  for (const [width, height] of [[320, 568], [375, 667], [430, 932]]) { const p = await iphone(true, { width, height }); assert.ok(await p.js("return document.documentElement.scrollWidth <= innerWidth && [...document.querySelectorAll('.join button, .join p')].every((e) => { const r = e.getBoundingClientRect(); return !r.width || (r.left >= 0 && r.right <= innerWidth + 0.5); })"), `${width}`); await p.close(); }
});
