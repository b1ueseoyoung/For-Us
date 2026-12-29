// 새 봉투가 왔다고 휴대폰에 알린다. 데이터베이스가 봉투 번호만 들고 부른다.
import { admin, appleToken, env, json, need, same, serve, Stop } from "../_shared/kit.ts";

let badge: { token: string; at: number } | null = null; // Apple 은 한 시간 안에 같은 표를 다시 쓰라고 한다
const pass = async () => {
  if (badge && Date.now() - badge.at < 40 * 60_000) return badge.token;
  badge = { token: await appleToken({ iss: need("APPLE_TEAM"), iat: Math.floor(Date.now() / 1000) }, need("APPLE_KEY_ID"), need("APPLE_KEY")), at: Date.now() };
  return badge.token;
};

export default serve(async (r) => {
  if (!(await same(r.headers.get("x-forus-key"), need("PUSH_SECRET")))) throw new Stop(401, "signed_out");
  const { id, to } = await r.json();
  const m = await admin("letter", { id, recipient: to });
  if (!m || !m.devices.length) return json({ sent: 0 }); // 그새 앱이 받아 갔다
  const body = m.kind === "photo" ? "사진을 보냈어요" : m.kind === "plan" ? `약속을 적었어요: ${m.text ?? ""}` : m.text ?? "";
  // 이름과 별명은 서버가 모른다. 휴대폰의 확장이 받아서 바꿔 적는다
  const load = (shows: boolean) => JSON.stringify({ aps: { alert: { title: "ForUS", body: shows ? body : m.kind === "plan" ? "약속을 적었어요" : "메시지를 보냈어요" }, sound: "default", badge: m.badge, "mutable-content": 1, "thread-id": "chat" }, kind: m.kind, id });
  const token = await pass();
  const sent = await Promise.all(m.devices.map(async (d: { token: string; sandbox: boolean; shows?: boolean }) => {
    const host = env("APNS_URL") ?? (d.sandbox ? "https://api.sandbox.push.apple.com" : "https://api.push.apple.com");
    const a = await fetch(`${host}/3/device/${d.token}`, {
      method: "POST", body: load(d.shows !== false),
      headers: { authorization: `bearer ${token}`, "apns-topic": need("APPLE_BUNDLE"), "apns-push-type": "alert", "apns-priority": "10", "apns-collapse-id": id, "apns-expiration": `${Math.floor(Date.now() / 1000) + 7 * 86400}` },
    });
    const why = a.ok ? null : (await a.json().catch(() => ({}))).reason;
    if (a.status === 410 || why === "BadDeviceToken") await admin("deafen", { token: d.token });
    else if (!a.ok) console.error("apns", a.status, why);
    return a.ok;
  }));
  return json({ sent: sent.filter(Boolean).length });
});
