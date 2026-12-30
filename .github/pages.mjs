// legal 에 적힌 글을 웹 페이지로 만든다. 앱 안에서 보는 글과 같은 파일이다: node .github/pages.mjs <폴더>
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
const out = process.argv[2] ?? "site";
const papers = { privacy: "개인정보 처리방침", terms: "이용약관", delete: "계정 지우기" };
const safe = (s) => s.replace(/[&<>]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;" })[c]);
const body = (name) => {
  let list = false;
  const html = readFileSync(new URL(`../legal/${name}.md`, import.meta.url), "utf8").split(/\r?\n/).filter((l) => l.trim()).map((l) => {
    const item = l.startsWith("- "), open = item && !list ? "<ul>" : !item && list ? "</ul>" : ""; list = item;
    return open + (item ? `<li>${safe(l.slice(2))}</li>` : l.startsWith("## ") ? `<h2>${safe(l.slice(3))}</h2>` : l.startsWith("# ") ? `<h1>${safe(l.slice(2))}</h1>` : `<p>${safe(l)}</p>`);
  });
  return html.join("\n") + (list ? "</ul>" : "");
};
const page = (title, main) => `<!doctype html>
<html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>${title}</title>
<style>
:root { color-scheme: light dark; --ink: #17181c; --sub: #5f616b; --back: #fff; --line: #e8e8ec }
@media (prefers-color-scheme: dark) { :root { --ink: #f3f3f5; --sub: #a5a7b0; --back: #131418; --line: #2a2b31 } }
body { margin: 0; background: var(--back); color: var(--sub); font: 16px/1.7 "SUITE", "Apple SD Gothic Neo", "Malgun Gothic", system-ui, sans-serif; word-break: keep-all; overflow-wrap: anywhere }
main, nav { max-width: 640px; margin: 0 auto; padding: 0 22px } nav { display: flex; flex-wrap: wrap; gap: 18px; padding-top: 24px; font-size: 14px; font-weight: 600 }
nav a { color: var(--sub); text-decoration: none; padding: 8px 0 } nav a[aria-current], nav a:hover { color: var(--ink) } main { padding-bottom: 72px }
h1 { color: var(--ink); font-size: 30px; line-height: 1.3; letter-spacing: -.045em; margin: 32px 0 8px } h2 { color: var(--ink); font-size: 19px; letter-spacing: -.03em; margin: 40px 0 8px }
p { margin: 0 0 10px } main a { color: var(--ink); font-weight: 650; text-underline-offset: 3px } ul { margin: 0; padding-left: 18px } li { margin-bottom: 8px }
</style></head><body>
<nav>${Object.entries(papers).map(([n, t]) => `<a href="${n}.html"${title.startsWith(t) ? ' aria-current="page"' : ""}>${t}</a>`).join("")}</nav>
<main>
${main}
</main></body></html>
`;
mkdirSync(out, { recursive: true });
for (const [name, title] of Object.entries(papers)) {
  const main = body(name); writeFileSync(`${out}/${name}.html`, page(`${title} · ForUS`, main));
  for (const blank of main.match(/\([^()]*적어 주세요\)/g) ?? []) console.log(`${process.env.CI ? "::warning::" : ""}legal/${name}.md 에 빈칸이 남아 있다: ${blank}`);
}
writeFileSync(`${out}/index.html`, page("ForUS", `<h1>ForUS</h1><p>두 사람만 쓰는 메신저입니다. 대화와 사진은 두 사람의 휴대폰에만 남습니다.</p><p><a href="app/">웹에서 열기</a></p>`));
