// 웹 버전을 한 폴더로 모은다: node web/build.mjs <폴더> [서버 주소] [공개 열쇠]
// 서버 주소와 공개 열쇠는 아이폰 앱과 같은 것(ios/Config.xcconfig)을 쓴다. 그림을 그리는 부분은 prototype 의 것을 그대로 가져온다
import { createHash } from "node:crypto";
import { cpSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
const root = new URL("../", import.meta.url), out = process.argv[2] ?? "site/app", read = (f) => readFileSync(new URL(f, root), "utf8").replaceAll("\r\n", "\n");
const set = (name) => new RegExp(`^${name}\\s*=\\s*(\\S+)`, "m").exec(read("ios/Config.xcconfig"))?.[1] ?? "";
const url = process.argv[3] ?? `https://${set("FORUS_HOST")}`, key = process.argv[4] ?? set("FORUS_KEY");
if (!key || !/^https?:\/\/[^/]+$/.test(url)) throw new Error("서버 주소나 공개 열쇠가 없다");
if (/secret|service_role/i.test(key)) throw new Error("비밀 열쇠를 웹에 담으려 했다");
const files = {
  "index.html": read("web/index.html").replace("{{SERVER}}", url).replace("{{BELL}}", url.replace(/^http/, "ws")), "app.webmanifest": read("web/app.webmanifest"),
  "config.js": `export const url = ${JSON.stringify(url)}, key = ${JSON.stringify(key)};\n`,
  ...Object.fromEntries(["app.js", "post.js", "rules.js", "kit.js", "app.css"].map((f) => [f, read(`web/${f}`)])), ...Object.fromEntries(["logic.js", "card.js", "story.js", "styles.css"].map((f) => [f, read(`prototype/${f}`)])),
};
const icon = new URL("ios/App/Assets.xcassets/AppIcon.appiconset/icon.png", root), hash = createHash("sha256"); for (const [n, t] of Object.entries(files)) hash.update(n + t); hash.update(readFileSync(icon)); hash.update(read("web/sw.js"));
files["sw.js"] = read("web/sw.js").replace("{{VERSION}}", hash.digest("hex").slice(0, 12)).replace("{{FILES}}", JSON.stringify(["./", "icon.png", ...Object.keys(files).filter((f) => f !== "index.html")]));
mkdirSync(out, { recursive: true }); for (const [n, t] of Object.entries(files)) writeFileSync(`${out}/${n}`, t); cpSync(icon, `${out}/icon.png`);
