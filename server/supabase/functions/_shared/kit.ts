// 함수들이 함께 쓰는 것. Deno(서버)와 Node(검사)에서 모두 돈다.
// 어떤 함수도 받은 글을 기록(console)에 남기지 않는다.

type Env = { get(name: string): string | undefined };
const deno = (globalThis as { Deno?: { env: Env; serve(h: (r: Request) => Promise<Response>): void } }).Deno;
export const env = (name: string): string | undefined => deno ? deno.env.get(name) : (globalThis as any).process.env[name];
export const need = (name: string): string => { const v = env(name); if (!v) throw new Stop(503, "off"); return v; };

/** 정해 둔 말로 답하고 끝낸다 */
export class Stop extends Error {
  status: number;
  constructor(status: number, code: string) { super(code); this.status = status; }
}
/** 웹 버전은 다른 주소에서 부른다. 쿠키를 쓰지 않아서 로그인 표를 가진 사람만 답을 받는다 */
const open = { "access-control-allow-origin": "*", "access-control-allow-headers": "authorization, apikey, content-type", "access-control-max-age": "86400" };
export const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers: { ...open, "content-type": "application/json" } });

/** 오류의 내용에는 받은 글이 섞일 수 있어서 이름만 남긴다 */
export const serve = (work: (r: Request) => Promise<Response>) => {
  const safe = async (r: Request) => {
    if (r.method === "OPTIONS") return new Response(null, { status: 204, headers: open });
    try { return await work(r); } catch (e) {
      if (e instanceof Stop) return json({ error: e.message }, e.status);
      console.error("failed", (e as Error)?.name);
      return json({ error: "broken" }, 500);
    }
  };
  if (deno) deno.serve(safe);
  return safe;
};

/** 부른 사람의 이름으로 데이터베이스 함수를 부른다. 로그인했는지는 데이터베이스가 가린다 */
export async function rpc(r: Request, name: string, args: unknown = {}) {
  const bearer = r.headers.get("authorization");
  if (!bearer) throw new Stop(401, "signed_out");
  return await call(name, args, { apikey: r.headers.get("apikey") ?? env("SUPABASE_ANON_KEY") ?? "", authorization: bearer });
}
/** 서버만 부를 수 있는 함수 */
export async function admin(name: string, args: unknown) {
  // 새 열쇠(sb_secret_)는 apikey 로만, 옛 열쇠는 둘 다로 보낸다
  const fresh = env("SUPABASE_SECRET_KEYS"), key: string = env("SUPABASE_SERVICE_ROLE_KEY") ?? (fresh ? JSON.parse(fresh).default : "");
  return await call(name, args, key.startsWith("sb_") ? { apikey: key } : { apikey: key, authorization: `Bearer ${key}` });
}
async function call(name: string, args: unknown, headers: Record<string, string>) {
  const a = await fetch(`${need("SUPABASE_URL")}/rest/v1/rpc/${name}`, { method: "POST", headers: { "content-type": "application/json", ...headers }, body: JSON.stringify(args) });
  const text = await a.text();
  if (a.status === 401 || a.status === 403) throw new Stop(401, "signed_out");
  if (!a.ok) throw new Stop(502, "database");
  return text ? JSON.parse(text) : null;
}

const utf8 = (s: string) => new TextEncoder().encode(s);
const b64url = (b: Uint8Array) => btoa(String.fromCharCode(...b)).replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
export const hex = (b: ArrayBuffer) => [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join("");
export const sha256 = async (s: string) => hex(await crypto.subtle.digest("SHA-256", utf8(s)));

async function seal(head: Record<string, unknown>, claims: Record<string, unknown>, pem: string, kind: EcKeyImportParams | RsaHashedImportParams, mark: AlgorithmIdentifier | EcdsaParams) {
  const der = Uint8Array.from(atob(pem.replace(/-----[^-]+-----/g, "").replace(/\\n|\s/g, "")), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", der, kind, false, ["sign"]);
  const text = `${b64url(utf8(JSON.stringify(head)))}.${b64url(utf8(JSON.stringify(claims)))}`;
  return `${text}.${b64url(new Uint8Array(await crypto.subtle.sign(mark, key, utf8(text))))}`;
}
/** Apple 의 .p8 열쇠로 서명한 표. 알림을 보낼 때와 Apple 로그인을 끊을 때 쓴다 */
export const appleToken = (claims: Record<string, unknown>, keyId: string, p8: string) => seal({ alg: "ES256", kid: keyId }, claims, p8, { name: "ECDSA", namedCurve: "P-256" }, { name: "ECDSA", hash: "SHA-256" });
/** Google 의 서비스 계정 열쇠로 서명한 표. 안드로이드에 알림을 보낼 때 쓴다 */
export const googleToken = (claims: Record<string, unknown>, pem: string) => seal({ alg: "RS256", typ: "JWT" }, claims, pem, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, { name: "RSASSA-PKCS1-v1_5" });

/** 길이가 달라도, 어디서 틀려도 같은 시간이 걸리게 견준다 */
export async function same(a: string | null, b: string) {
  const [x, y] = [await sha256(a ?? ""), await sha256(b)];
  let d = 0;
  for (let i = 0; i < x.length; i++) d |= x.charCodeAt(i) ^ y.charCodeAt(i);
  return d === 0;
}
