// 새 봉투가 왔다고 휴대폰에 알린다. 데이터베이스가 봉투 번호만 들고 부른다.
import { admin, appleToken, env, googleToken, json, need, same, serve, Stop } from "../_shared/kit.ts";

type Device = { token: string; sandbox: boolean; shows?: boolean; android?: boolean };
type Letter = { id: string; kind: string; body: string; badge: number };

/** 표는 한 시간쯤 쓸 수 있고, Apple 은 그 안에 같은 표를 다시 쓰라고 한다 */
const keep = (make: () => Promise<string>) => {
  let kept: { token: string; at: number } | null = null;
  return async () => (kept && Date.now() - kept.at < 40 * 60_000 ? kept : (kept = { token: await make(), at: Date.now() })).token;
};
const now = () => Math.floor(Date.now() / 1000);

const applePass = keep(() => appleToken({ iss: need("APPLE_TEAM"), iat: now() }, need("APPLE_KEY_ID"), need("APPLE_KEY")));
// 이름과 별명은 서버가 모른다. 휴대폰의 확장이 받아서 바꿔 적는다
async function apple(d: Device, m: Letter): Promise<boolean | "gone"> {
  const host = env("APNS_URL") ?? (d.sandbox ? "https://api.sandbox.push.apple.com" : "https://api.push.apple.com");
  const a = await fetch(`${host}/3/device/${d.token}`, {
    method: "POST", body: JSON.stringify({ aps: { alert: { title: "ForUS", body: m.body }, sound: "default", badge: m.badge, "mutable-content": 1, "thread-id": "chat" }, kind: m.kind, id: m.id }),
    headers: { authorization: `bearer ${await applePass()}`, "apns-topic": need("APPLE_BUNDLE"), "apns-push-type": "alert", "apns-priority": "10", "apns-collapse-id": m.id, "apns-expiration": `${now() + 7 * 86400}` },
  });
  if (a.ok) return true;
  const why = (await a.json().catch(() => ({}))).reason;
  if (a.status === 410 || why === "BadDeviceToken") return "gone";
  console.error("apns", a.status, why);
  return false;
}

const googlePass = keep(async () => {
  const me = JSON.parse(need("FIREBASE")), at = now();
  const a = await fetch(me.token_uri, {
    method: "POST", headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: await googleToken({ iss: me.client_email, scope: "https://www.googleapis.com/auth/firebase.messaging", aud: me.token_uri, iat: at, exp: at + 3600 }, me.private_key) }),
  });
  if (!a.ok) { console.error("google", a.status); throw new Stop(502, "google"); }
  return (await a.json()).access_token;
});
// 안드로이드에는 알림이 아니라 내용만 보낸다. 앱이 받아서 상대의 이름으로 알림을 띄운다
async function google(d: Device, m: Letter): Promise<boolean | "gone"> {
  const me = JSON.parse(need("FIREBASE"));
  const a = await fetch(`${env("FCM_URL") ?? "https://fcm.googleapis.com"}/v1/projects/${me.project_id}/messages:send`, {
    method: "POST", headers: { authorization: `Bearer ${await googlePass()}`, "content-type": "application/json" },
    body: JSON.stringify({ message: { token: d.token, data: { kind: m.kind, id: m.id, body: m.body }, android: { priority: "HIGH", ttl: "604800s" } } }),
  });
  if (a.ok) return true;
  if (a.status === 404) return "gone"; // 앱을 지웠다
  console.error("fcm", a.status);
  return false;
}

export default serve(async (r) => {
  if (!(await same(r.headers.get("x-forus-key"), need("PUSH_SECRET")))) throw new Stop(401, "signed_out");
  const { id, to } = await r.json();
  const m = await admin("letter", { id, recipient: to });
  if (!m || !m.devices.length) return json({ sent: 0 }); // 그새 앱이 받아 갔다
  const whole = m.kind === "photo" ? "사진을 보냈어요" : m.kind === "plan" ? `약속을 적었어요: ${m.text ?? ""}` : m.text ?? "";
  const brief = m.kind === "plan" ? "약속을 적었어요" : "메시지를 보냈어요";
  const sent = await Promise.all(m.devices.map(async (d: Device) => {
    try {
      const ok = await (d.android ? google : apple)(d, { id, kind: m.kind, badge: m.badge, body: d.shows === false ? brief : whole });
      if (ok === "gone") await admin("deafen", { token: d.token });
      return ok === true;
    } catch (e) { // 한쪽 열쇠가 없거나 답이 없어도 다른 휴대폰에는 보낸다
      console.error(d.android ? "fcm" : "apns", e instanceof Stop ? e.message : (e as Error)?.name);
      return false;
    }
  }));
  return json({ sent: sent.filter(Boolean).length });
});
