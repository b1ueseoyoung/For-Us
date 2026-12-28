// 계정을 지운다. Apple 로 가입했으면 Apple 쪽 연결도 끊는다(심사 규정).
import { appleToken, env, json, need, rpc, serve } from "../_shared/kit.ts";

export default serve(async (r) => {
  const { apple } = await r.json();
  let revoked: boolean | null = null;
  if (typeof apple === "string" && apple) { // 지우기 직전에 다시 확인하며 받은 코드
    revoked = false;
    try {
      const site = env("APPLE_URL") ?? "https://appleid.apple.com", now = Math.floor(Date.now() / 1000), id = need("APPLE_BUNDLE");
      const secret = await appleToken({ iss: need("APPLE_TEAM"), iat: now, exp: now + 300, aud: "https://appleid.apple.com", sub: id }, need("APPLE_KEY_ID"), need("APPLE_KEY"));
      const post = (path: string, more: Record<string, string>) => fetch(`${site}/auth/${path}`, { method: "POST", body: new URLSearchParams({ client_id: id, client_secret: secret, ...more }) });
      const got = await (await post("token", { grant_type: "authorization_code", code: apple })).json();
      if (got.refresh_token) revoked = (await post("revoke", { token: got.refresh_token, token_type_hint: "refresh_token" })).ok;
    } catch { /* Apple 이 답하지 않아도 계정은 지운다 */ }
  }
  await rpc(r, "erase");
  return json({ revoked });
});
