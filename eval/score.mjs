// 정답과 견주어 점수를 낸다: node eval/score.mjs <답이 있는 폴더> [--gate]
// 답: phone.jsonl(휴대폰 안의 규칙), mask.jsonl(개인정보 가리기), ai.jsonl(AI). 있는 것만 채점한다.
// 세 문장 가운데 하나(hold)는 고칠 때 보지 않는 문제다. 틀린 내용은 적지 않고 점수만 낸다.
// rough 는 줄여 쓰고 띄어쓰기를 안 한 채팅 말투, seen 은 고칠 때 이미 본 문장이다.
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const here = fileURLToPath(new URL(".", import.meta.url));
export const lines = (f) => readFileSync(f, "utf8").split("\n").filter(Boolean).map((l) => JSON.parse(l));
export const gold = () => lines(here + "remember.jsonl").map((x, i) => ({ ...x, hold: !x.seen && i % 3 === 2 }));
const flat = (s) => (s ?? "").normalize("NFC").toLowerCase().replace(/[\s.,!?~()]/g, "");
const day = (s) => s ?? null;

/** 한 문장의 답이 항목마다 맞았는지. 채점하지 않는 항목은 없다 */
export const grade = (want, got) => {
  const r = { kind: got.kind === want.kind };
  if (want.kind === "plan") {
    r.date = r.kind && want.date.includes(day(got.date));
    r.time = r.kind && want.time.includes(got.time ?? null);
    r.place = r.kind && want.place.some((p) => p === null ? !got.place : flat(got.place) === flat(p));
  } else {
    r.list = r.kind && want.list.includes(got.list);
    if (want.about) r.about = r.kind && got.about === want.about;
  }
  const t = flat(got.title), short = [...(got.title ?? "").trim()].length <= 20;
  r.title = r.kind && t.length > 0 && short && want.title.every((any) => any.some((w) => t.includes(flat(w))));
  r.all = Object.values(r).every(Boolean);
  return r;
};
const pct = (xs) => xs.length ? { n: xs.length, ok: xs.filter(Boolean).length, rate: xs.filter(Boolean).length / xs.length } : null;
const show = (p) => p ? `${(p.rate * 100).toFixed(1).padStart(5)}% (${p.ok}/${p.n})` : "-";
const names = { kind: "약속인지 메모인지", date: "날짜", time: "시각", place: "장소", list: "메모 제목", about: "누구 얘기인지", title: "이름", all: "모두 맞음" };

const fields = (rows) => Object.fromEntries(Object.keys(names).map((k) => [k, pct(rows.map((r) => r.mark[k]).filter((v) => v !== undefined))]));
export const table = (rows) => {
  const all = fields(rows), rough = fields(rows.filter((r) => r.rough)), hold = fields(rows.filter((r) => r.hold));
  return Object.keys(names).filter((k) => all[k]).map((k) => `| ${names[k]} | ${show(all[k])} | ${show(rough[k])} | ${show(hold[k])} |`);
};

function main(dir, gate) {
  const out = [], sum = {}, xs = gold(), fails = [];
  const say = (...l) => out.push(...l);
  const from = (f) => { const m = new Map(lines(f).map((x) => [x.said, x])); return (x) => m.get(x.said); };
  for (const [file, name] of [["phone.jsonl", "휴대폰 안의 규칙"], ["ai.jsonl", "AI"]]) {
    if (!existsSync(`${dir}/${file}`)) continue;
    const at = from(`${dir}/${file}`);
    const rows = xs.filter((x) => x.kind).map((x) => ({ ...x, got: at(x) })).filter((x) => x.got && !x.got.error).map((x) => ({ ...x, mark: grade(x, x.got) }));
    say(`## ${name}`, "", "| 항목 | 전체 | 채팅 말투 | 숨긴 문제 |", "|---|---|---|---|", ...table(rows), "");
    sum[file] = fields(rows);
    if (file === "phone.jsonl") {
      const seen = xs.map((x) => ({ ...x, got: at(x) })), stat = (ys) => {
        const hit = ys.filter((x) => x.kind && x.got.suggest).length, wrong = ys.filter((x) => !x.kind && x.got.suggest).length, miss = ys.filter((x) => x.kind && !x.got.suggest).length;
        return { precision: hit / (hit + wrong), recall: hit / (hit + miss), hit, wrong, miss };
      };
      const sets = [seen, seen.filter((x) => x.rough), seen.filter((x) => x.hold)].map(stat); [sum.suggest, sum.suggestRough] = sets;
      const cell = (k, of) => sets.map((t) => ` ${(t[k] * 100).toFixed(1)}% (${t.hit}/${t.hit + t[of]}) |`).join("");
      say("### 기억하기를 권할지 고르기", "", "| 항목 | 전체 | 채팅 말투 | 숨긴 문제 |", "|---|---|---|---|",
        `| 권한 것 가운데 맞게 권한 비율 |${cell("precision", "wrong")}`, `| 권해야 할 것 가운데 찾아낸 비율 |${cell("recall", "miss")}`, "");
      for (const x of seen.filter((x) => !x.hold)) if (!!x.kind !== !!x.got.suggest) fails.push(`${x.kind ? "놓침" : "잘못 권함"}\t${x.said}`);
    } else {
      const got = xs.filter((x) => x.kind).map(at).filter(Boolean), bad = got.filter((x) => x.error), ms = got.filter((x) => !x.error).map((x) => x.ms).sort((a, b) => a - b);
      sum.answered = pct(got.map((x) => !x.error));
      const paid = got.map((x) => x.tokens).filter(Boolean), mean = (i) => Math.round(paid.reduce((n, t) => n + t[i], 0) / paid.length);
      if (paid.length) say(`한 번에 드는 토큰: 보내는 것 ${mean(0)}, 받는 것 ${mean(1)}`, "");
      say(`답을 받은 비율 ${show(sum.answered)}, 걸린 시간 가운뎃값 ${ms[ms.length >> 1]}ms, 95%는 ${ms[Math.floor(ms.length * 0.95)]}ms 안쪽`, ...(bad.length ? [`답을 못 받은 까닭: ${[...new Set(bad.map((x) => x.error))].join(", ")}`] : []), "");
    }
    for (const x of rows) if (!x.hold && !x.mark.all) fails.push(`${name}\t${x.said}\t틀린 것: ${Object.keys(names).filter((k) => k !== "all" && x.mark[k] === false).map((k) => names[k]).join(", ")}\t${JSON.stringify(Object.fromEntries(["kind", "list", "title", "about", "date", "time", "place"].map((k) => [k, x.got[k] ?? null])))}`);
  }
  if (existsSync(`${dir}/mask.jsonl`)) {
    const at = from(`${dir}/mask.jsonl`), m = lines(here + "mask.jsonl").map((x, i) => ({ ...x, hold: !x.seen && i % 3 === 2, got: at(x) }));
    const safe = (x) => x.hide.every((h) => !x.got.text.includes(h)), bad = m.filter((x) => x.what), ok = m.filter((x) => !x.what);
    say("## 개인정보 가리기", "", "| 종류 | 가린 비율 |", "|---|---|", ...[...new Set(bad.map((x) => x.what))].map((k) => `| ${k} | ${show(pct(bad.filter((x) => x.what === k).map(safe)))} |`), `| **모두** | ${show(pct(bad.map(safe)))} |`, `| 채팅 말투 | ${show(pct(bad.filter((x) => x.rough).map(safe)))} |`, `| 숨긴 문제 | ${show(pct(bad.filter((x) => x.hold).map(safe)))} |`, "", `가릴 것이 없는 말을 그대로 둔 비율 ${show(pct(ok.map((x) => x.got.text === x.said)))}`, "");
    sum.mask = pct(bad.map(safe)); sum.plain = pct(ok.map((x) => x.got.text === x.said));
    for (const x of m) if (!x.hold && (x.what ? !safe(x) : x.got.text !== x.said)) fails.push(`${x.what ? "못 가림" : "잘못 가림"}\t${x.said}\t${x.got.text}`);
  }
  if (existsSync(`${dir}/course.json`)) say("## 데이트 코스", "", readFileSync(`${dir}/course.md`, "utf8"));
  writeFileSync(`${dir}/score.md`, out.join("\n")); writeFileSync(`${dir}/score.json`, JSON.stringify(sum, null, 1)); writeFileSync(`${dir}/fails.tsv`, fails.join("\n") + "\n");
  console.log(out.join("\n"));
  if (gate) {
    const least = JSON.parse(readFileSync(here + "least.json", "utf8")); let low = 0;
    for (const [path, want] of Object.entries(least)) { const got = path.split("/").reduce((o, k) => o?.[k], sum); if (got !== undefined && got < want) { console.log(`::error::${path} 점수가 ${got.toFixed(3)}. ${want} 아래로 떨어지면 안 된다`); low = 1; } }
    process.exitCode = low;
  }
}
if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) main(process.argv[2], process.argv.includes("--gate"));
