// AI 의 정확도를 잰다. 서버에 올라가는 함수를 그대로 부르고, 로그인과 횟수 세기만 흉내 낸다: GEMINI_KEY=… node eval/ai.mjs <답을 적을 폴더>
// 지어낸 문장만 보낸다. 무료 등급은 1분에 부를 수 있는 횟수가 적어서 EVAL_GAP(밀리초)만큼 쉬며 부른다.
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { gold } from "./score.mjs";

const dir = process.argv[2], gap = +(process.env.EVAL_GAP ?? 4500), wait = (ms) => new Promise((r) => setTimeout(r, ms));
mkdirSync(dir, { recursive: true });
process.env.SUPABASE_URL = "http://db"; process.env.SUPABASE_SERVICE_ROLE_KEY = "x";
const real = globalThis.fetch; let status = 0, used = null, spent = false;
globalThis.fetch = async (url, o) => {
  if (String(url).startsWith("http://db/")) return new Response("99"); // 횟수를 세는 자리
  const a = await real(url, o); status = a.status;
  used = a.ok ? (await a.clone().json()).usageMetadata ?? null : null; return a;
};
const load = async (n) => (await import(`../server/supabase/functions/${n}/index.ts`)).default;
const [remember, course] = [await load("remember"), await load("course")];
const me = `x.${Buffer.from('{"sub":"me"}').toString("base64url")}.x`;
/** 1분 한도에 걸리면 쉬었다가 다시 부른다. 그래도 429 면 하루 한도를 다 쓴 것(spent)이라 거기까지만 잰다 */
const ask = async (f, body) => {
  for (let i = 0; ; i++) {
    const from = Date.now(), a = await f(new Request("http://f/", { method: "POST", headers: { authorization: `Bearer ${me}`, apikey: "x" }, body: JSON.stringify(body) })), ms = Date.now() - from, got = await a.json();
    if (a.ok) return { ...got, ms, tokens: used && [used.promptTokenCount, used.totalTokenCount - used.promptTokenCount] };
    if (![429, 503].includes(status) || i === 4) { spent = status === 429; return { error: `${got.error} ${status}` }; }
    await wait(20_000 * (i + 1));
  }
};
const spoken = (at) => { const [d, t] = at.split("T"); return `${d} ${"일월화수목금토"[new Date(`${d}T00:00:00Z`).getUTCDay()]}요일 ${t}`; };

// 중간에 멈춰도 쓸모 있게, 따로 떼어 둔 문장과 채팅 말투부터 잰다
const out = [], asks = gold().filter((x) => x.kind).sort((a, b) => b.hold - a.hold || !!b.rough - !!a.rough);
for (const x of asks) {
  const a = await ask(remember, { text: x.said, at: spoken(x.at) });
  if (spent) break;
  out.push(a.error ? { said: x.said, error: a.error } : { said: x.said, ...a.item, ms: a.ms, tokens: a.tokens });
  writeFileSync(`${dir}/ai.jsonl`, out.map((l) => JSON.stringify(l)).join("\n") + "\n");
  if (out.length >= 8 && out.every((l) => l.error)) { console.log(`::error::AI 가 답하지 않는다: ${a.error}`); process.exit(1); }
  await wait(gap);
}
if (spent) { console.log(`::warning::오늘 쓸 수 있는 횟수를 다 써서 ${asks.length}개 가운데 ${out.length}개만 쟀다`); process.exit(out.length ? 0 : 1); }

// 데이트 코스: 앱(Course)과 같은 셈으로 시각을 적어 보고, 지켜야 할 것을 지켰는지 본다
const min = (s) => { const [h, m] = s.split(":"); return +h * 60 + +m; }, rad = Math.PI / 180;
const km = (a, b) => 12742 * Math.asin(Math.min(1, Math.sqrt(Math.sin((b[0] - a[0]) * rad / 2) ** 2 + Math.cos(a[0] * rad) * Math.cos(b[0] * rad) * Math.sin((b[1] - a[1]) * rad / 2) ** 2)));
const travel = (a, b) => { if (!a || !b) return -1; const d = km(a, b) * 1.3; return d < 1.6 ? Math.max(1, Math.ceil(d / 4.2 * 60)) : Math.ceil((d < 40 ? 12 + d / 22 * 60 : 40 + d / 70 * 60) / 5) * 5; };
const stay = (s) => /놀이공원|롯데월드|에버랜드|아쿠아리움/.test(s) ? 240 : /영화|뮤지컬|연극|공연|콘서트|경기|야구|축구/.test(s) ? 130 : /전시|미술관|박물관|방탈출|노래방|보드게임|볼링/.test(s) ? 90 : /밥|식당|맛집|고기|초밥|파스타|우동|라멘|브런치|레스토랑|술집|와인|포차/.test(s) ? 75 : 60;
const orders = (n) => n ? orders(n - 1).flatMap((p) => Array.from({ length: n }, (_, i) => [...p.slice(0, i), n - 1, ...p.slice(i)])) : [[]];
const check = (c, gaps, stops) => {
  let now = min(c.at.split(" ")[2]), last = null, moved = 0; const r = [];
  for (const s of stops) {
    const p = c.places[s.i];
    if (last) { const g = gaps[last.i][s.i]; moved += Math.max(g, 0); now = Math.ceil((now + last.stay + (g < 0 ? 20 : g)) / 10) * 10; }
    if (p.by) { r.push(["정한 시각에 늦지 않기", now <= min(p.by)]); now = Math.max(now, min(p.by)); }
    if (p.want) r.push(["식사와 야경의 때 맞추기", now >= min(p.want[0]) && now <= min(p.want[1])]);
    last = s;
  }
  return { r, moved };
};
const cases = JSON.parse(readFileSync(new URL("course.json", import.meta.url), "utf8")), tally = { ai: {}, near: {} }, notes = [], kept = [], ratio = [];
const add = (t, k, ok) => { (t[k] ??= []).push(ok); };
for (const c of cases) {
  const gaps = c.places.map((a, i) => c.places.map((b, j) => i === j ? 0 : travel(a.at, b.at))), a = await ask(course, { places: c.places.map((p) => p.name), gaps, at: c.at });
  if (spent) { console.log(`::warning::오늘 쓸 수 있는 횟수를 다 써서 코스는 ${kept.length}개만 쟀다`); break; }
  add(tally.ai, "빠짐없이 순서 정하기", !a.error); add(tally.near, "빠짐없이 순서 정하기", true);
  const cost = (p) => p.slice(1).reduce((s, i, k) => s + (gaps[p[k]][i] < 0 ? 1000 : gaps[p[k]][i]), 0), clock = (p) => p.filter((i) => c.places[i].by).every((i, k, l) => !k || min(c.places[l[k - 1]].by) <= min(c.places[i].by));
  const near = orders(c.places.length).filter(clock).sort((x, y) => cost(x) - cost(y))[0].map((i) => ({ i, stay: stay(c.places[i].name) }));
  for (const [k, ok] of check(c, gaps, near).r) add(tally.near, k, ok);
  if (a.error) { kept.push({ at: c.at, error: a.error }); continue; }
  const mine = check(c, gaps, a.stops); for (const [k, ok] of mine.r) add(tally.ai, k, ok);
  if (!mine.r.every(([, ok]) => ok)) notes.push(c.at + ": " + a.stops.map((s) => c.places[s.i].name).join(" → "));
  const best = check(c, gaps, near).moved; if (best) ratio.push(mine.moved / best);
  for (const s of a.stops) if (s.tip) { add(tally.ai, "한마디: 25자 안쪽, ~요로 끝", [...s.tip].length <= 25 && /요[.!~]?$/.test(s.tip)); add(tally.ai, "한마디: 모르는 것을 지어내지 않기", !/영업|가격|\d원|유명|인기|맛집|메뉴|웨이팅|무료|할인/.test(s.tip) && !/세요[.!~]?$/.test(s.tip)); }
  kept.push({ at: c.at, ms: a.ms, stops: a.stops.map((s) => ({ name: c.places[s.i].name, stay: s.stay, tip: s.tip })) });
  await wait(gap);
}
const show = (l) => l ? `${(100 * l.filter(Boolean).length / l.length).toFixed(1)}% (${l.filter(Boolean).length}/${l.length})` : "-";
writeFileSync(`${dir}/course.json`, JSON.stringify(kept, null, 1));
if (ratio.length) writeFileSync(`${dir}/course.md`, ["| 항목 | AI | AI 없이 가까운 순서 |", "|---|---|---|", ...Object.keys(tally.ai).map((k) => `| ${k} | ${show(tally.ai[k])} | ${show(tally.near[k])} |`), "", `이동 시간은 가장 짧은 순서의 ${(ratio.reduce((a, b) => a + b, 0) / ratio.length).toFixed(2)}배`, "", ...notes.map((n) => `- 때를 맞추지 못한 코스 ${n}`), ""].join("\n"));
