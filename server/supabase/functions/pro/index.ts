// RevenueCat 이 알려 주는 결제 소식. 구독이 끝나는 때만 적는다.
import { admin, json, need, same, serve, Stop } from "../_shared/kit.ts";

const uuid = /^[0-9a-f-]{36}$/i;

export default serve(async (r) => {
  if (!(await same(r.headers.get("authorization"), need("PRO_SECRET")))) throw new Stop(401, "signed_out");
  const e = (await r.json()).event ?? {}, heard = e.event_timestamp_ms;
  if (!Number.isFinite(heard)) return json({ ok: true }); // 시험 신호
  if (e.type === "TRANSFER") { // 구독이 다른 계정으로 옮겨 갔다. 새 계정의 기간은 뒤따르는 소식이나 앱의 되살리기가 알려 준다
    for (const who of e.transferred_from ?? []) if (uuid.test(who)) await admin("paid", { who, until_ms: heard, heard_ms: heard });
    return json({ ok: true });
  }
  if (Number.isFinite(e.expiration_at_ms) && (e.entitlement_ids ?? []).includes("pro")) {
    const who = [e.app_user_id, e.original_app_user_id, ...(e.aliases ?? [])].find((x) => uuid.test(x ?? ""));
    if (who) await admin("paid", { who, until_ms: e.expiration_at_ms, heard_ms: heard });
  }
  return json({ ok: true });
});
