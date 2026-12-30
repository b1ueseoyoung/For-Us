// 초대 링크. 앱이 있으면 앱이 열리면서 코드가 채워진다.
import { env, serve } from "../_shared/kit.ts";

export default serve(async (r) => {
  const asked = new URL(r.url).searchParams, code = asked.get("c") ?? "", ok = /^\d{6}$/.test(code), agent = r.headers.get("user-agent") ?? "";
  const apple = /iPhone|iPad|iPod/.test(agent), android = /Android/.test(agent), store = env(android ? "PLAY_URL" : "STORE_URL");
  const go = (location: string) => new Response(null, { status: 302, headers: { location } });
  if (ok && apple) return go(`forus://join/${code}`);
  // 안드로이드는 앱이 없을 때 갈 곳을 함께 적는다. 스토어 주소가 아직 없으면 아래의 안내로 돌아온다
  if (ok && android && !asked.has("web")) return go(`intent://join/${code}#Intent;scheme=forus;package=com.b1ueseoyoung.forus;S.browser_fallback_url=${encodeURIComponent(store ?? `${env("SUPABASE_URL")}/functions/v1/join?c=${code}&web=1`)};end`);
  if (store) return go(store);
  return new Response(ok ? `ForUS 초대 코드 ${code}\n휴대폰에 ForUS 를 깔고 이 코드를 넣으면 연결돼요.` : "잘못된 초대 링크예요.", { status: ok ? 200 : 404, headers: { "content-type": "text/plain; charset=utf-8" } });
});
