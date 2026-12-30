// Google 의 AI 에 한 번 묻는다. 묻는 글과 답은 어디에도 적지 않는다.
import { admin, env, need, rpc, Stop } from "./kit.ts";

/** AI 를 한 번 쓰고 남은 횟수를 돌려준다. 만 18세 이상이라고 확인한 계정만 쓸 수 있다 */
const spend = async (r: Request) => {
  const left = await rpc(r, "spend");
  if (left === -2) throw new Stop(403, "age");
  if (left === -1) throw new Stop(429, "used_up");
  return left;
};

/** AI 를 한 번 쓴다. 답을 받지 못하면 그 한 번을 돌려준다 */
export const once = async <T extends object>(r: Request, work: () => Promise<T>) => {
  const left = await spend(r);
  try { return { ...await work(), left }; } catch (e) {
    if (typeof left === "number") try { // 횟수를 쓸 때 데이터베이스가 이 표를 이미 확인했다
      const who = JSON.parse(atob(r.headers.get("authorization")!.split(".")[1].replaceAll("-", "+").replaceAll("_", "/"))).sub;
      await admin("giveback", { who });
    } catch { /* 돌려주지 못해도 실패했다고는 알린다 */ }
    throw e;
  }
};

/** 열쇠가 있는지 먼저 확인하고, 묻는 함수를 돌려준다. 열쇠가 없는데 횟수를 쓰지 않게 한다 */
export const gemini = () => {
  const key = need("GEMINI_KEY"), base = env("GEMINI_URL") ?? "https://generativelanguage.googleapis.com", model = env("GEMINI_MODEL") ?? "gemini-3.5-flash-lite";
  return async (rules: string, text: string, shape: unknown, most: number) => {
    const end = Date.now() + 11_000; // 휴대폰은 15초까지 기다린다
    const send = () => fetch(`${base}/v1beta/models/${model}:generateContent`, {
      method: "POST",
      headers: { "content-type": "application/json", "x-goog-api-key": key },
      signal: AbortSignal.timeout(Math.min(8000, end - Date.now())),
      body: JSON.stringify({
        store: false, // Google 쪽 기록도 끈다
        systemInstruction: { parts: [{ text: rules }] },
        contents: [{ role: "user", parts: [{ text }] }],
        generationConfig: { temperature: 0, maxOutputTokens: most, responseMimeType: "application/json", responseSchema: shape },
      }),
    }).catch(() => { throw new Stop(502, "ai"); });
    let a = await send();
    for (const wait of [600, 1500]) { // 몰리거나 바쁘다고 하면 조금 뒤에 다시 묻는다
      const pause = wait * (1 + Math.random() / 2);
      if (![429, 503].includes(a.status) || Date.now() + pause + 2000 > end) break;
      await a.body?.cancel(); await new Promise((ok) => setTimeout(ok, pause)); a = await send();
    }
    if (!a.ok) { await a.body?.cancel(); console.error("ai", a.status); throw new Stop(502, "ai"); } // 까닭은 번호만 남긴다
    try { return JSON.parse((await a.json()).candidates[0].content.parts.map((p: { text?: string }) => p.text ?? "").join("")); } catch { console.error("ai", "unreadable"); throw new Stop(502, "ai"); }
  };
};
