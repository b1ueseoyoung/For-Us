// 사진을 올리고, 받고, 지울 주소를 내준다. 사진은 이 함수를 지나가지 않는다.
import { json, need, rpc, serve, Stop } from "../_shared/kit.ts";
import { sign } from "../_shared/sign.ts";

const most = 3_000_000;

export default serve(async (r) => {
  const { do: what, id, size } = await r.json();
  if (!/^[0-9a-f-]{36}$/i.test(id ?? "") || !["put", "get", "drop"].includes(what)) throw new Stop(400, "bad");
  if (what === "put" && !(Number.isInteger(size) && size > 0 && size <= most)) throw new Stop(413, "too_big");
  const room = await rpc(r, "room"); // 남의 방 사진에는 주소를 주지 않는다
  if (!room) throw new Stop(409, "not_linked");
  const bucket = { endpoint: need("S3_ENDPOINT").replace(/\/$/, ""), region: need("S3_REGION"), key: need("S3_KEY"), secret: need("S3_SECRET") };
  const path = `${need("S3_BUCKET")}/${room}/${String(id).toLowerCase()}`;
  const url = what === "put" ? await sign(bucket, "PUT", path, 300, { "content-length": `${size}` }) : await sign(bucket, what === "get" ? "GET" : "DELETE", path, 300);
  return json({ url });
});
