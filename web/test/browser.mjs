// 브라우저를 켜서 두 사람의 화면을 움직인다. 따로 설치하는 것 없이 Chrome 이나 Edge 에 바로 말을 건다
import { spawn } from "node:child_process";
import { existsSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
const PLACES = [process.env.CHROME, "/usr/bin/google-chrome", "/usr/bin/chromium", "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe", "C:/Program Files/Microsoft/Edge/Application/msedge.exe", "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"];
export const nap = (ms) => new Promise((r) => setTimeout(r, ms));

export async function launch() {
  const home = mkdtempSync(join(tmpdir(), "forus-")), bin = PLACES.find((p) => p && existsSync(p)); if (!bin) throw new Error("Chrome 이나 Edge 가 없다. CHROME 에 자리를 적는다");
  const run = spawn(bin, ["--headless=new", "--remote-debugging-port=0", `--user-data-dir=${home}`, "--no-first-run", "--no-default-browser-check", "--disable-background-timer-throttling", "--disable-renderer-backgrounding", "--disable-backgrounding-occluded-windows", ...(process.env.CI ? ["--no-sandbox"] : [])], { stdio: ["ignore", "ignore", "pipe"] });
  const where = await new Promise((yes, no) => { let s = ""; run.stderr.on("data", (d) => { s += d; const m = /DevTools listening on (\S+)/.exec(s); if (m) yes(m[1]); }); run.on("exit", () => no(new Error("브라우저가 켜지지 않았다\n" + s))); });
  const ws = new WebSocket(where), waiting = new Map(), pages = new Map(); let n = 0; await new Promise((r) => (ws.onopen = r));
  const ask = (method, params = {}, sessionId) => new Promise((yes, no) => { waiting.set(++n, { yes, no, method }); ws.send(JSON.stringify({ id: n, method, params, ...(sessionId && { sessionId }) })); });
  ws.onmessage = ({ data }) => {
    const m = JSON.parse(data); if (m.id) { const w = waiting.get(m.id); waiting.delete(m.id); return m.error ? w.no(new Error(`${w.method}: ${m.error.message}`)) : w.yes(m.result); }
    const p = pages.get(m.sessionId); if (!p) return; p.hear?.(m);
    if (m.method === "Runtime.exceptionThrown") p.faults.push(m.params.exceptionDetails.exception?.description ?? m.params.exceptionDetails.text);
    if (m.method === "Log.entryAdded" && m.params.entry.level === "error" && !/ERR_|Failed to load resource|WebSocket connection/.test(m.params.entry.text)) p.faults.push(m.params.entry.text);
  };
  /** 휴대폰 크기의 새 창. room 이 같으면 저장소도 같다 */
  async function open(url, { width = 390, height = 844, touch = true, room, dark = false, scale = 2, agent } = {}) {
    room ??= (await ask("Target.createBrowserContext")).browserContextId;
    const { targetId } = await ask("Target.createTarget", { url: "about:blank", browserContextId: room }), { sessionId } = await ask("Target.attachToTarget", { targetId, flatten: true }), to = (m, p) => ask(m, p, sessionId);
    const page = {
      room, faults: [], to,
      async js(code) { const r = await to("Runtime.evaluate", { expression: `(async () => { ${/\breturn\b|;/.test(code) ? code : `return (${code})`} })()`, awaitPromise: true, returnByValue: true, userGesture: true }); if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description ?? r.exceptionDetails.text); return r.result.value; },
      async until(code, what = code, ms = 9000) { const end = Date.now() + ms; for (;;) { const v = await page.js(code).catch(() => null); if (v) return v; if (Date.now() > end) throw new Error(`기다렸지만 되지 않았다: ${what}`); await nap(60); } },
      async box(find) { return page.until(`const e = ${find}; if (!e) return null; e.scrollIntoView({ block: "nearest" }); const at = () => { const r = e.getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2, r.width]; }, was = at(); await new Promise((r) => setTimeout(r, 50)); const now = at(); return e.isConnected && now[2] && was.every((v, i) => Math.abs(v - now[i]) < 0.5) ? { x: now[0], y: now[1] } : null;`, find); }, // 움직이는 동안에는 누르지 않는다
      async tap(find, hold = 40) { const { x, y } = await page.box(find); for (const type of ["mousePressed", "mouseReleased"]) { await to("Input.dispatchMouseEvent", { type, x, y, button: "left", clickCount: 1 }); if (type === "mousePressed") await nap(hold); } },
      say: (text, tag = "button, a, label") => `[...document.querySelectorAll(${JSON.stringify(tag)})].findLast((e) => e.checkVisibility() && e.textContent.trim() === ${JSON.stringify(text)})`,
      press: (text, tag) => page.tap(page.say(text, tag)),
      type: (text) => to("Input.insertText", { text }),
      async key(key, more = {}) { for (const type of ["keyDown", "keyUp"]) await to("Input.dispatchKeyEvent", { type, key, code: key, windowsVirtualKeyCode: { Enter: 13, Backspace: 8, Escape: 27 }[key], ...(key === "Enter" && type === "keyDown" && { text: "\r" }), ...more }); },
      text: () => page.js("document.body.innerText"),
      async shot(file) { writeFileSync(file, Buffer.from((await to("Page.captureScreenshot", { format: "png" })).data, "base64")); },
      go: async (u) => { await to("Page.navigate", { url: u }); await page.until("document.readyState === 'complete' && document.querySelector('.stage')?.dataset.on", "화면 열기"); },
      close: () => ask("Target.closeTarget", { targetId }),
    };
    pages.set(sessionId, page);
    for (const d of ["Page", "Runtime", "Log", "Network"]) await to(`${d}.enable`);
    await to("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: scale, mobile: touch }); await to("Emulation.setTouchEmulationEnabled", { enabled: touch });
    await to("Emulation.setEmulatedMedia", { features: [{ name: "prefers-color-scheme", value: dark ? "dark" : "light" }, ...(touch ? [{ name: "pointer", value: "coarse" }] : [])] }).catch(() => to("Emulation.setEmulatedMedia", { features: [{ name: "prefers-color-scheme", value: dark ? "dark" : "light" }] }));
    if (agent) await to("Emulation.setUserAgentOverride", { userAgent: agent });
    if (url) await page.go(url);
    return page;
  }
  return { open, async close() { await ask("Browser.close").catch(() => {}); await Promise.race([new Promise((r) => run.on("exit", r)), nap(3000)]); await nap(200); try { rmSync(home, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 }); } catch {} } };
}
