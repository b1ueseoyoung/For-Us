// 한 번 열어 본 ForUS 는 인터넷이 약해도 바로 열린다. 화면 파일만 담고, 대화는 담지 않는다. 아래 두 값은 build.mjs 가 채운다
const NAME = "forus-{{VERSION}}", FILES = {{FILES}};
self.addEventListener("install", (e) => e.waitUntil(caches.open(NAME).then((c) => c.addAll(FILES.map((f) => new Request(f, { cache: "reload" })))).then(() => self.skipWaiting())));
self.addEventListener("activate", (e) => e.waitUntil(caches.keys().then((all) => Promise.all(all.filter((n) => n.startsWith("forus-") && n !== NAME && n !== "forus-fonts").map((n) => caches.delete(n)))).then(() => self.clients.claim())));
const home = new URL("./", location).pathname;
self.addEventListener("fetch", (e) => {
  const q = e.request, u = new URL(q.url), f = u.pathname.slice(home.length); if (q.method !== "GET") return;
  if (u.origin === location.origin && u.pathname.startsWith(home) && (FILES.includes(f || "./") || f === "index.html")) return e.respondWith(caches.match(f && f !== "index.html" ? f : "./", { cacheName: NAME }).then((a) => a ?? fetch(q))); // 우리 파일만 맡는다. 로그인하고 돌아온 주소(?code=)도 같은 화면이다
  if (u.hostname === "cdn.jsdelivr.net") e.respondWith(caches.open("forus-fonts").then(async (c) => (await c.match(u.href)) ?? fetch(u.href, { mode: "cors", credentials: "omit" }).then((a) => { if (a.ok) c.put(u.href, a.clone()); return a; }))); // 글꼴
});
