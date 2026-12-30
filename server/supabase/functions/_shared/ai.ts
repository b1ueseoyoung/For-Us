// Google 의 AI 에 한 번 묻는다. 묻는 글과 답은 어디에도 적지 않는다.
import { env, need, rpc, Stop } from "./kit.ts";

/** AI 를 한 번 쓰고 남은 횟수를 돌려준다. 만 18세 이상이라고 확인한 계정만 쓸 수 있다 */
export const spend = async (r: Request) => {
  const left = await rpc(r, "spend");
  if (left === -2) throw new Stop(403, "age");
  if (left === -1) throw new Stop(429, "used_up");
  return left;
};

/** 열쇠가 있는지 먼저 확인하고, 묻는 함수를 돌려준다. 열쇠가 없는데 횟수를 쓰지 않게 한다 */
export const gemini = () => {
  const key = need("GEMINI_KEY"), base = env("GEMINI_URL") ?? "https://generativelanguage.googleapis.com", model = env("GEMINI_MODEL") ?? "gemini-3.5-flash-lite";
  return async (rules: string, text: string, shape: unknown, most: number) => {
    const a = await fetch(`${base}/v1beta/models/${model}:generateContent`, {
      method: "POST",
      headers: { "content-type": "application/json", "x-goog-api-key": key },
      signal: AbortSignal.timeout(8000),
      body: JSON.stringify({
        store: false, // Google 쪽 기록도 끈다
        systemInstruction: { parts: [{ text: rules }] },
        contents: [{ role: "user", parts: [{ text }] }],
        generationConfig: { temperature: 0, maxOutputTokens: most, responseMimeType: "application/json", responseSchema: shape },
      }),
    }).catch(() => { throw new Stop(502, "ai"); });
    if (!a.ok) { await a.body?.cancel(); throw new Stop(502, "ai"); }
    try { return JSON.parse((await a.json()).candidates[0].content.parts.map((p: { text?: string }) => p.text ?? "").join("")); } catch { throw new Stop(502, "ai"); }
  };
};
