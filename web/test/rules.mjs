// 웹의 규칙이 아이폰, 안드로이드의 것과 같은 답을 내는지 eval 의 문장으로 푼다: node web/test/rules.mjs <폴더> && node eval/score.mjs <폴더> --gate
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { detect, item, mask } from "../rules.js";
const out = process.argv[2] ?? "out", lines = (f) => readFileSync(new URL(`../../eval/${f}`, import.meta.url), "utf8").trim().split("\n").map((l) => JSON.parse(l));
const save = (f, all) => writeFileSync(`${out}/${f}`, all.map((x) => JSON.stringify(x)).join("\n") + "\n");
mkdirSync(out, { recursive: true });
save("phone.jsonl", lines("remember.jsonl").map(({ said, at }) => ({ said, suggest: !!detect(said, at.slice(0, 10)), ...item(said, at.slice(0, 10)) })));
save("mask.jsonl", lines("mask.jsonl").map(({ said }) => ({ said, text: mask(said).text })));
