// Apple 과 Google 을 흉내 내는 서버. 서버 검사를 하는 동안 켜 둔다: node server/test/fake.mjs
import { createServer } from "node:http";

const pushed = [];
createServer((q, r) => {
  let s = "";
  q.on("data", (d) => s += d);
  q.on("end", () => {
    r.setHeader("content-type", "application/json");
    if (q.url === "/pushed") return r.end(JSON.stringify(pushed));
    if (q.url.startsWith("/3/device/")) { pushed.push({ path: q.url, headers: q.headers, body: JSON.parse(s) }); return r.end(); }
    if (q.url.includes(":generateContent")) {
      const item = { kind: "note", list: "못 먹는 거", title: "복숭아 (알레르기)", about: "speaker", date: null, time: null, place: null };
      return r.end(JSON.stringify({ candidates: [{ content: { parts: [{ text: JSON.stringify(item) }] } }] }));
    }
    r.statusCode = 404; r.end("{}");
  });
}).listen(9999, "0.0.0.0");
