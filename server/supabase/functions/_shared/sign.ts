import { hex, sha256 } from "./kit.ts";

export type Bucket = { endpoint: string; region: string; key: string; secret: string };

const hmac = async (key: ArrayBuffer | Uint8Array, text: string) => {
  const k = await crypto.subtle.importKey("raw", key as BufferSource, { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  return await crypto.subtle.sign("HMAC", k, new TextEncoder().encode(text));
};
const safe = (s: string) => encodeURIComponent(s).replace(/[!'()*]/g, (c) => `%${c.charCodeAt(0).toString(16).toUpperCase()}`);

/** 잠깐만 쓸 수 있는 주소(S3 서명 V4). R2 를 비롯해 S3 와 같은 규격이면 어디서나 통한다. 여기서 저장소를 부르지는 않는다 */
export async function sign(b: Bucket, method: string, path: string, seconds: number, headers: Record<string, string> = {}, now = new Date()) {
  const url = new URL(`${b.endpoint}/${path.split("/").map(safe).join("/")}`);
  const time = now.toISOString().replace(/[-:]|\.\d{3}/g, ""), day = time.slice(0, 8), scope = `${day}/${b.region}/s3/aws4_request`;
  const all: Record<string, string> = { host: url.host, ...headers }, names = Object.keys(all).sort();
  const query = Object.entries({
    "X-Amz-Algorithm": "AWS4-HMAC-SHA256", "X-Amz-Credential": `${b.key}/${scope}`, "X-Amz-Date": time, "X-Amz-Expires": `${seconds}`, "X-Amz-SignedHeaders": names.join(";"),
  }).map(([k, v]) => `${safe(k)}=${safe(v)}`).sort().join("&");
  const plain = [method, url.pathname, query, ...names.map((n) => `${n}:${all[n]}`), "", names.join(";"), "UNSIGNED-PAYLOAD"].join("\n");
  let key: ArrayBuffer | Uint8Array = new TextEncoder().encode(`AWS4${b.secret}`);
  for (const part of [day, b.region, "s3", "aws4_request"]) key = await hmac(key, part);
  const mark = hex(await hmac(key, ["AWS4-HMAC-SHA256", time, scope, await sha256(plain)].join("\n")));
  return `${url.origin}${url.pathname}?${query}&X-Amz-Signature=${mark}`;
}
