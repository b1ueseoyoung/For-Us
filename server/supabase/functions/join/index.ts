// 초대 링크. 앱이 있으면 앱이 열리면서 코드가 채워진다.
import { env, serve } from "../_shared/kit.ts";

export default serve(async (r) => {
  const code = new URL(r.url).searchParams.get("c") ?? "", ok = /^\d{6}$/.test(code), store = env("STORE_URL");
  const phone = /iPhone|iPad|iPod/.test(r.headers.get("user-agent") ?? "");
  if (ok && phone) return new Response(null, { status: 302, headers: { location: `forus://join/${code}` } });
  if (store) return new Response(null, { status: 302, headers: { location: store } });
  return new Response(ok ? `ForUS 초대 코드 ${code}\n아이폰에 ForUS 를 깔고 이 코드를 넣으면 연결돼요.` : "잘못된 초대 링크예요.", { status: ok ? 200 : 404, headers: { "content-type": "text/plain; charset=utf-8" } });
});
