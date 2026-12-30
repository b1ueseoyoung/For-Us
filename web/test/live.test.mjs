// 진짜 Supabase 에 붙어서 두 사람이 웹으로 대화한다. Google 로그인 한 걸음만 검사용 계정으로 바꾼다: FORUS_URL=… FORUS_KEY=… node --test web/test/live.test.mjs
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdirSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { launch } from "./browser.mjs";
import { start } from "./server.mjs";

const { FORUS_URL: url, FORUS_KEY: key, SHOTS: shots } = process.env;
test("진짜 서버로 가입하고, 잇고, 주고받고, 기억하고, 끊는다", { skip: !url && "FORUS_URL 이 없다" }, async () => {
  assert.match(url, /^http:\/\/(127\.0\.0\.1|localhost):/, "검사용 서버에서만 돈다");
  const site = mkdtempSync(join(tmpdir(), "forus-web-")), net = await start(site), all = await launch(); execFileSync(process.execPath, [fileURLToPath(new URL("../build.mjs", import.meta.url)), site, url, key]); if (shots) mkdirSync(shots, { recursive: true });
  let a, b; const bubbles = "[...document.querySelectorAll('.chatlist .bubble')].map((e) => e.textContent)", last = "document.querySelector('.chatlist .row:last-child')", write = async (p, t) => { await p.tap("document.querySelector('.field textarea')"); await p.type(t); await p.press("보내기"); };
  const enter = async (host, name, tint) => {
    const p = await all.open(null), pass = await (await fetch(`${url}/auth/v1/signup`, { method: "POST", headers: { apikey: key, "content-type": "application/json" }, body: JSON.stringify({ email: `${crypto.randomUUID()}@example.com`, password: crypto.randomUUID() }) })).json(); assert.ok(pass.access_token);
    p.hear = (m) => { if (m.method === "Fetch.requestPaused") p.to("Fetch.fulfillRequest", { requestId: m.params.requestId, responseCode: m.params.request.method === "OPTIONS" ? 204 : 200, responseHeaders: [["access-control-allow-origin", "*"], ["access-control-allow-headers", "*, authorization, apikey, content-type"], ["content-type", "application/json"]].map(([name, value]) => ({ name, value })), body: Buffer.from(JSON.stringify(pass)).toString("base64") }).catch(() => {}); };
    await p.to("Fetch.enable", { patterns: [{ urlPattern: "*grant_type=pkce*" }] }); await p.go(`http://${host}:${net.port}/`); await p.js("localStorage.setItem('forus.secret', 'x')"); await p.go(`http://${host}:${net.port}/?code=x`);
    await p.press(tint); await p.tap("document.querySelector('.join .text')"); await p.type(name); await p.press("다음"); await p.until("/^\\d{6}$/.test(document.querySelector('.mycode')?.textContent)", "초대 코드"); return p;
  };
  try {
    a = await enter("127.0.0.1", "지우", "살구"); b = await enter("localhost", "민호", "차콜"); await b.tap("document.querySelector('.cells input')"); await b.type(await a.js("document.querySelector('.mycode').textContent"));
    await a.until("document.querySelector('.band .you b')?.textContent === '민호'", "민호의 이름", 30000); await b.until("document.querySelector('.band .you b')?.textContent === '지우'", "지우의 이름", 30000);
    await write(a, "토요일 7시에 성수에서 우동 먹을까?"); await a.until(`${last}?.querySelector('.meta')?.textContent.endsWith('읽음')`, "읽음", 30000); assert.deepEqual(await b.js(bubbles), ["토요일 7시에 성수에서 우동 먹을까?"]);
    const from = Date.now(); await write(b, "좋아"); await a.until(`${bubbles}.length === 2`, "답장"); const took = Date.now() - from; assert.ok(took < 6000, `종이 울려서 바로 온다: ${took}ms`);
    await a.tap(`${last}.querySelector('.bubble')`, 500); await a.tap("document.querySelector('.bar button')"); await b.until("document.querySelector('.react')?.textContent === '❤️'", "반응", 20000);
    await b.press("✦약속으로 기억하기"); await b.press("동의하고 AI로 정리하기"); const born = "document.querySelector('.sheet input[type=date]')"; await b.until(born); await b.js(`const e = ${born}; e.value = '1999-05-05'; e.dispatchEvent(new Event('input'));`); await b.press("확인"); await b.until("document.querySelector('.toast')", "기억한 뒤의 알림", 30000);
    await b.tap("document.querySelector('.mebtn')"); await b.press("설정"); await b.until("document.body.innerText.includes('이번 달 29번 남았어요')", "AI 를 한 번 썼다", 20000); if (shots) for (const [n, p] of [["40-live-a", a], ["41-live-b", b]]) await p.shot(join(shots, n + ".png"));
    await b.press("신고하기"); await b.press("다른 이유예요"); await b.press("신고하기"); await b.until("document.body.innerText.includes('신고를 받았어요')", "신고", 20000); await b.press("연결 끊기", ".sheet .btn"); await b.press("연결 끊기", ".sheet .btn.main"); await b.until("document.querySelector('.mycode')", "새 코드", 20000);
    await write(a, "안녕"); await a.until("document.querySelector('.over')", "끊긴 것을 안다", 40000); assert.deepEqual([...a.faults, ...b.faults], []);
  } catch (e) { if (shots) for (const [n, p] of [["fail-a", a], ["fail-b", b]]) await p?.shot(join(shots, n + ".png")).catch(() => {}); console.log("화면 오류:", a?.faults, b?.faults); throw e; } finally { await all.close(); net.close(); rmSync(site, { recursive: true, force: true }); }
});
