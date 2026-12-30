// 서버와 주고받고 이 휴대폰에 남긴다. 아이폰 앱의 Server.swift, Store.swift 와 같은 봉투를 같은 규칙으로 다룬다
import * as rules from "./rules.js";

export const uid = () => crypto.randomUUID();
export const isoDay = (t) => { const d = new Date(t); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`; };
export const dayOf = (iso) => new Date(iso + "T00:00:00").getTime();
/** 봉투 안의 때는 2001년부터 센 초다(Swift 의 Date 가 그렇게 적힌다) */
const ref = (ms) => ms / 1000 - 978307200, ms = (x) => (x + 978307200) * 1000;
const known = new Set(["not_found", "own", "too_many", "already_linked", "not_linked", "used_up", "age"]);
export class Fault extends Error {}

// ── 서버
async function post(url, key, bearer, args) {
  let a, text;
  try {
    a = await fetch(url, { method: "POST", headers: { apikey: key, "content-type": "application/json", ...(bearer && { authorization: `Bearer ${bearer}` }) }, body: JSON.stringify(args), signal: AbortSignal.timeout(15000) });
    text = await a.text();
  } catch { throw new Fault("offline"); }
  let body = null; try { body = text ? JSON.parse(text) : null; } catch {}
  if (a.ok) return body;
  if (known.has(body?.error)) throw new Fault(body.error);
  throw new Fault(a.status === 401 ? "signed_out" : a.status === 404 ? "not_found" : a.status === 408 || a.status === 429 || a.status >= 500 ? "offline" : "broken");
}
const base64 = (b) => btoa(String.fromCharCode(...b)).replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");

export class Server {
  constructor(url, key) { this.url = url; this.key = key; this.session = JSON.parse(localStorage.getItem("forus.session") || "null"); }
  enter(s) { this.session = s; this.renewing = null; s ? localStorage.setItem("forus.session", JSON.stringify(s)) : localStorage.removeItem("forus.session"); }

  /** 서버에 켜 둔 로그인 */
  async ways() {
    try { const a = await fetch(`${this.url}/auth/v1/settings`, { headers: { apikey: this.key }, signal: AbortSignal.timeout(15000) }); return (await a.json()).external ?? {}; } catch { throw new Fault("offline"); }
  }
  async go(way) {
    const secret = base64(crypto.getRandomValues(new Uint8Array(32))), sealed = base64(new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(secret))));
    localStorage.setItem("forus.secret", secret);
    location.href = `${this.url}/auth/v1/authorize?${new URLSearchParams({ provider: way, redirect_to: location.origin + location.pathname, code_challenge: sealed, code_challenge_method: "s256" })}`;
  }
  /** 로그인하고 돌아온 주소라면 들어온 사람. 아니면 null */
  async back() {
    const q = new URLSearchParams(location.search), code = q.get("code"), secret = localStorage.getItem("forus.secret");
    if (!code && !q.has("error")) return null;
    history.replaceState(null, "", location.pathname + location.hash);
    if (!code) { if (q.get("error") === "access_denied") return null; throw new Fault("broken"); }
    if (!secret) throw Object.assign(new Fault("elsewhere"), { code }); // 로그인을 시작한 곳과 돌아온 곳이 다르다. 이 글자만으로는 아무도 들어갈 수 없다
    return this.finish(code, secret);
  }
  async finish(code, secret = localStorage.getItem("forus.secret") ?? "") {
    await this.token("pkce", { auth_code: code, code_verifier: secret }); localStorage.removeItem("forus.secret");
    return this.session.user;
  }
  async token(grant, args) {
    let a;
    try { a = await post(`${this.url}/auth/v1/token?grant_type=${grant}`, this.key, null, args); } catch (e) { throw e.message === "broken" ? new Fault("signed_out") : e; }
    this.enter({ access: a.access_token, refresh: a.refresh_token, until: Date.now() + a.expires_in * 1000, user: a.user.id });
  }
  /** 곧 끝나는 표는 새로 받는다. 여럿이 함께 물어도 한 번만 받는다 */
  async current() {
    if (!this.session) throw new Fault("signed_out");
    if (this.session.until - Date.now() > 60000) return this.session;
    this.renewing ??= this.token("refresh_token", { refresh_token: this.session.refresh }).finally(() => (this.renewing = null));
    await this.renewing; return this.session;
  }
  async ask(path, args = {}) { return post(`${this.url}/${path}`, this.key, (await this.current()).access, args); }
  call(name, args) { return this.ask(`rest/v1/rpc/${name}`, args); }
  async sure(name, args) { const a = await this.call(name, args); if (a !== "ok") throw new Fault(known.has(a) ? a : "broken"); }
  async leave() { if (this.session) try { await post(`${this.url}/auth/v1/logout?scope=local`, this.key, this.session.access, {}); } catch {} this.enter(null); }

  /** 새것이 왔다는 종. ring(true) 는 이어졌거나 울렸다, ring(false) 는 끊겨서 다시 거는 중이다 */
  bell(ring) {
    let live = true, ws, beat, timer, wait = 1;
    const dial = async () => {
      if (!live) return;
      const from = Date.now(); let topic;
      const again = () => { clearInterval(beat); if (!live) return; ring(false); wait = Date.now() - from > 30000 ? 1 : Math.min(wait * 2, 30); timer = setTimeout(dial, wait * 1000); };
      try {
        const me = await this.current(); topic = `realtime:mail:${me.user.toLowerCase()}`;
        ws = new WebSocket(`${this.url.replace(/^http/, "ws")}/realtime/v1/websocket?${new URLSearchParams({ apikey: this.key, vsn: "1.0.0" })}`);
        ws.onopen = () => {
          ws.send(JSON.stringify({ topic, event: "phx_join", ref: "1", join_ref: "1", payload: { config: { private: true, broadcast: { ack: false, self: false }, presence: { enabled: false } }, access_token: me.access } }));
          beat = setInterval(() => ws.send('{"topic":"phoenix","event":"heartbeat","payload":{},"ref":"0"}'), 25000);
        };
      } catch { return again(); }
      ws.onmessage = ({ data }) => {
        let m; try { m = JSON.parse(data); } catch { return; }
        if (m.topic !== topic) return;
        if (m.event === "broadcast" || (m.event === "phx_reply" && m.payload?.status === "ok")) ring(true);
        else if (["phx_close", "phx_error", "phx_reply"].includes(m.event)) ws.close();
      };
      ws.onclose = again;
    };
    dial();
    return () => { live = false; clearTimeout(timer); clearInterval(beat); ws?.close(); };
  }
}

/** 몇 박자 쉬고 다시 물을지. 한 박자는 2초다(Relay.swift 의 Pace 와 같다) */
export const turns = (tied, online, quiet) => (tied ? 12 : online ? 1 << Math.min(Math.max(quiet - 14, 0), 3) : 1 << Math.min(quiet, 2));

// ── 이 휴대폰
const TABLES = { msgs: "id", mems: "id", out: "n", kv: null };
const open = () => new Promise((yes, no) => {
  const r = indexedDB.open("forus", 1);
  r.onupgradeneeded = () => { for (const [name, keyPath] of Object.entries(TABLES)) r.result.createObjectStore(name, keyPath ? { keyPath } : undefined); };
  r.onsuccess = () => yes(r.result); r.onerror = () => no(r.error);
});
const fresh = () => ({ signed: false, user: null, me: { name: "", tint: "apricot", line: "", birth: "" }, you: { name: "", tint: "lilac", line: "", birth: "" }, start: "", startChanged: 0, sent: null, nick: "", gone: {}, shut: null, saw: null, report: { add: [], first: null }, ended: false, ai: null, grown: null });
const rank = { wait: 0, sent: 1, delivered: 2, read: 3 };

export class Store {
  state = fresh(); prefs = { size: 0, shade: "phone" };
  msgs = []; mems = []; out = []; byId = new Map();
  online = true; tied = false; left = null; until = null;
  #dirty = { msgs: new Map(), mems: new Map(), out: new Map() }; #n = 0; #quiet = 0; #checked = false; #round = null; #again = false;
  constructor(server, changed, full) { this.server = server; this.changed = changed; this.full = full; }

  async load() {
    this.db = await open();
    this.db.onversionchange = () => this.db.close();
    const t = this.db.transaction(Object.keys(TABLES)), all = (n) => new Promise((yes, no) => { const r = t.objectStore(n).getAll(); r.onsuccess = () => yes(r.result); r.onerror = () => no(r.error); }), kv = (k) => new Promise((yes) => { t.objectStore("kv").get(k).onsuccess = (e) => yes(e.target.result); });
    const [msgs, mems, out, state, prefs] = await Promise.all([all("msgs"), all("mems"), all("out"), kv("state"), kv("prefs")]);
    this.msgs = msgs.sort((p, q) => p.at - q.at); this.byId = new Map(msgs.map((m) => [m.id, m])); this.mems = mems; this.out = out; this.#n = out.at(-1)?.n ?? 0;
    this.state = { ...fresh(), ...state }; this.prefs = { ...this.prefs, ...prefs };
  }
  /** 바뀐 것을 한 번에 적는다. 적지 못하면 다음에 함께 적는다. 다 적은 뒤에 끝난다 */
  async save() {
    const d = this.#dirty; this.#dirty = { msgs: new Map(), mems: new Map(), out: new Map() };
    try {
      await new Promise((yes, no) => {
        const t = this.db.transaction(Object.keys(TABLES), "readwrite", { durability: "strict" });
        t.oncomplete = yes; t.onabort = t.onerror = () => no(t.error);
        for (const [name, rows] of Object.entries(d)) for (const [k, v] of rows) v ? t.objectStore(name).put(v) : t.objectStore(name).delete(k);
        t.objectStore("kv").put(this.state, "state"); t.objectStore("kv").put(this.prefs, "prefs");
      });
    } catch (e) {
      for (const [name, rows] of Object.entries(d)) for (const [k, v] of rows) if (!this.#dirty[name].has(k)) this.#dirty[name].set(k, v);
      this.full?.(); throw e;
    }
  }
  /** 저장하고, 화면을 다시 그리고, 서버에 넘긴다 */
  async commit() { this.#quiet = 0; this.changed(); try { await this.save(); } catch { return; } this.sync(); }
  keep(m) { this.#dirty.msgs.set(m.id, m); }
  jot(x) { if (!this.mems.includes(x)) this.mems.push(x); this.#dirty.mems.set(x.id, x); }
  #scrap(x) { const i = this.mems.indexOf(x); if (i >= 0) this.mems.splice(i, 1); this.#dirty.mems.set(x.id, null); }
  #queue(body, id = uid()) { const e = { n: ++this.#n, id, body }; this.out.push(e); this.#dirty.out.set(e.n, e); }
  message(id) { return this.byId.get(id); }
  memory(id) { return this.mems.find((x) => x.id === id); }
  #add(m) { this.msgs.push(m); this.byId.set(m.id, m); this.keep(m); }
  #sort() { this.msgs.sort((p, q) => p.at - q.at); }

  // 가입과 연결
  async entered(user) {
    if (this.state.user && this.state.user !== user) await this.wipe(true);
    Object.assign(this.state, { user, signed: true }); this.#checked = false; await this.save(); this.changed(); await this.sync();
  }
  async logout() { await this.server.leave(); this.state.signed = false; await this.save(); this.changed(); }
  async unlink() { if (!this.state.ended) await this.server.call("leave"); await this.wipe(false); this.changed(); }
  async erase() { await this.server.call("erase"); this.server.enter(null); await this.wipe(true); this.changed(); }
  /** all 이 아니면 로그인과 내 모습은 남긴다 */
  async wipe(all) {
    const old = this.state; this.state = fresh(); if (!all) for (const k of ["signed", "me", "user", "ai", "grown"]) this.state[k] = old[k];
    this.msgs = []; this.mems = []; this.out = []; this.byId.clear(); this.#dirty = { msgs: new Map(), mems: new Map(), out: new Map() }; this.#checked = false;
    await new Promise((yes, no) => { const t = this.db.transaction(["msgs", "mems", "out", "kv"], "readwrite"); for (const n of ["msgs", "mems", "out"]) t.objectStore(n).clear(); t.objectStore("kv").put(this.state, "state"); t.oncomplete = yes; t.onerror = () => no(t.error); });
  }
  async accept(code) { await this.server.sure("accept", { code }); await this.sync(); }

  // 대화
  say(text) { const m = { id: uid(), from: "a", at: Date.now(), status: "wait", react: {}, text }; this.#add(m); this.#sort(); this.#queue({ kind: "text", text }, m.id); this.commit(); return m; }
  react(m, emoji) { const e = m.react.a === emoji ? null : emoji; m.react = { ...m.react, a: e }; this.keep(m); this.#queue({ kind: "react", refs: [m.id], ...(e && { emoji: e }) }); this.commit(); }
  /** 채팅이 보이는 동안 부른다. 새로 본 말이 있으면 읽었다고 알린다 */
  see() {
    const seen = []; for (let i = this.msgs.length - 1, old = 0; i >= 0 && old < 400; i--) { const m = this.msgs[i]; if (m.from === "b") m.seen ? old++ : seen.push(m); }
    if (!seen.length) return;
    for (const m of seen) { m.seen = true; this.keep(m); }
    for (let i = 0; i < seen.length; i += 200) this.#queue({ kind: "read", refs: seen.slice(i, i + 200).map((m) => m.id) }); // 봉투 하나에 담기는 만큼
    this.commit();
  }
  get unread() { let n = 0; for (let i = this.msgs.length - 1, old = 0; i >= 0 && old < 400; i--) { const m = this.msgs[i]; if (m.from === "b") m.seen ? old++ : n++; } return n; }

  // 기억함
  /** 고른 말 하나를 기억함에 넣는다. 약속이면 상대의 달력에도 들어간다 */
  remember(m, thought) {
    if (this.mems.some((x) => x.msgId === m.id)) return null;
    const day = isoDay(m.at), plain = rules.item(m.text, day), safe = rules.mask(m.text), got = thought ?? (plain.kind === "plan" ? rules.item(safe.text, day) : plain), x = { id: uid(), owner: "a", msgId: m.id, at: Date.now(), n: Date.now() };
    if (got.kind === "plan") Object.assign(x, { category: "plan", title: short(safe.text), label: thought ? got.title : undefined, date: { at: dayOf(got.date) + (got.time ? got.time.split(":").reduce((h, n) => h * 60 + +n, 0) * 6e4 : 0), hasTime: !!got.time }, place: got.place ?? null, changed: Date.now() });
    else Object.assign(x, { category: "taste", list: got.list, title: safe.found.length ? plain.title ?? short(m.text) : got.title, about: (got.about === "listener") !== (m.from === "a") ? "a" : "b" }); // AI 는 가린 글을 받아서, 메모 제목에 정작 적어 둘 번호가 빠져 있다
    this.jot(x); this.#share(x); this.commit();
    return { x, found: safe.found };
  }
  plan(name, date, place = null) { const x = { id: uid(), owner: "a", at: Date.now(), category: "plan", title: name, label: name, date, place, changed: Date.now() }; this.jot(x); this.#share(x); this.commit(); return x; }
  amend(x, label, date, place) { Object.assign(x, { label, date, place, changed: Math.max(Date.now(), (x.changed ?? 0) + 1) }); this.jot(x); this.#share(x); this.commit(); }
  /** 지우고, 되돌리는 방법을 돌려준다 */
  forget(x) {
    const at = Math.max(Date.now(), (x.changed ?? 0) + 1);
    if (x.date) { this.#queue({ kind: "unplan", refs: [x.id], changed: ref(at) }); this.#bury(x.id, at); }
    this.#scrap(x); this.commit();
    return () => { if (this.memory(x.id)) return; x.changed = Math.max(Date.now(), at + 1); this.jot(x); this.#share(x); this.commit(); };
  }
  scrap(x) { this.#scrap(x); }
  #share(x) {
    if (!x.date) return;
    const p = { id: x.id, title: x.title, when: { at: ref(x.date.at), hasTime: x.date.hasTime }, changed: ref(x.changed) };
    if (x.place) p.place = x.place; if (x.msgId) p.from = x.msgId; if (x.label) p.label = x.label; if (x.owner === "b") p.yours = true;
    this.#queue({ kind: "plan", plan: p });
  }
  #bury(id, at) { this.state.gone = Object.fromEntries([...Object.entries(this.state.gone).filter(([, t]) => t > Date.now() - 30 * 864e5), [id, at]]); }
  since(day) { const at = Math.max(Date.now(), this.state.startChanged + 1); Object.assign(this.state, { start: day, startChanged: at }); this.#queue({ kind: "start", start: ref(dayOf(day)), changed: ref(at) }); this.commit(); }

  // AI
  get adult() { return this.state.grown ? dayOf(this.state.grown) <= Date.now() : null; }
  get sends() { return this.state.ai === true && this.adult === true; }
  /** 고른 말 하나를 AI 로 정리한다. 꺼 두었거나 다 썼거나 닿지 않으면 null 이고 그때는 규칙으로 정리한다 */
  async think(m) {
    if (!this.sends) return null;
    const d = new Date(m.at), two = (n) => String(n).padStart(2, "0"), at = `${isoDay(m.at)} ${"일월화수목금토"[d.getDay()]}요일 ${two(d.getHours())}:${two(d.getMinutes())}`, safe = rules.mask(m.text).text;
    const ask = () => this.server.ask("functions/v1/remember", { text: [...safe].slice(0, 1000).join("").slice(0, 1000), at });
    try {
      let a; try { a = await ask(); } catch (e) { if (e.message !== "age") throw e; await this.server.call("grown"); a = await ask(); }
      this.left = a.left ?? null; return settle(a.item, safe, isoDay(m.at));
    } catch (e) { if (e.message === "used_up") this.left = 0; return null; }
  }
  async count() { try { const [left, until] = await Promise.all([this.server.call("quota"), this.server.call("pro")]); this.left = left; this.until = until; this.changed(); } catch {} }

  // 배달
  /** 화면이 보이는 동안 돈다. 종이 이어져 있으면 울릴 때 받고, 끊겨 있으면 물어본다 */
  run(beat = 2000) {
    if (this.stop) return;
    let timer, live = true; this.#checked = false; this.#quiet = 0;
    const hang = this.server.bell((up) => { if (this.tied !== up) this.#quiet = 0; this.tied = up; this.sync(); });
    const turn = async () => {
      const was = this.online; await this.sync(); if (!live) return;
      if (this.online && !was) this.#quiet = 0;
      let n = 0; const rest = () => { if (!live) return; if (++n >= turns(this.tied, this.online, this.#quiet)) { this.#quiet++; turn(); } else timer = setTimeout(rest, beat); };
      timer = setTimeout(rest, beat);
    };
    turn();
    this.stop = () => { live = false; clearTimeout(timer); hang(); this.tied = false; this.stop = null; };
  }
  sync() {
    if (this.#round) { this.#again = true; return this.#round; }
    return (this.#round = (async () => { do { this.#again = false; await this.#pass(); } while (this.#again); })().finally(() => (this.#round = null)));
  }
  async #pass() {
    const s = this.state; if (!s.signed || s.ended) return;
    const was = JSON.stringify([this.online, s.signed, s.ended, s.start]);
    try {
      if (!this.#checked || !s.start) {
        const day = await this.server.call("linked"); this.#checked = true; this.online = true;
        if (day == null) { if (s.start) { s.ended = true; await this.save(); } return; }
        if (!s.start) { s.start = isoDay(day); this.#queue({ kind: "hi" }); await this.save(); }
      }
      const me = JSON.stringify(s.me);
      if (!this.editing && s.me.name && s.sent !== me) { this.#queue({ kind: "card", card: { name: s.me.name, tint: s.me.tint, line: s.me.line, ...(s.me.birth && { birth: ref(dayOf(s.me.birth)) }) } }); s.sent = me; await this.save(); }
      while (this.out.length) { // 저장한 뒤에만 다음으로 넘어가므로 중간에 끊겨도 빠지지 않는다. 두 번 보내도 서버가 하나만 남긴다
        const e = this.out[0]; await this.server.sure("send", { id: e.id, body: e.body });
        const m = this.message(e.id); if (m?.status === "wait") { m.status = "sent"; this.keep(m); }
        this.out.shift(); this.#dirty.out.set(e.n, null); await this.save();
      }
      const mail = await this.server.call("pull"); this.online = true;
      if (!mail.length) return;
      this.#quiet = 0; for (const e of mail) this.#open(e);
      this.#sort(); await this.save(); // 다 적은 뒤에만 서버에서 지운다
      this.changed();
      const said = mail.filter((e) => ["text", "photo"].includes(e.body.kind)).map((e) => this.message(e.id.toLowerCase())).filter(Boolean);
      if (said.length) await this.server.sure("send", { id: uid(), body: { kind: "got", refs: said.map((m) => m.id), times: said.map((m) => ref(m.at)) } });
      await this.server.call("ack", { ids: mail.map((e) => e.id) });
      this.#again = true;
    } catch (e) {
      if (e.message === "signed_out") { s.signed = false; this.server.enter(null); await this.save().catch(() => {}); } // 다시 로그인하면 이어진다
      else if (e.message === "not_linked") { s.ended = true; await this.save().catch(() => {}); }
      else this.online = false;
    } finally { if (was !== JSON.stringify([this.online, s.signed, s.ended, s.start]) || this.#moved()) this.changed(); }
  }
  #last = ""; #moved() { const m = this.msgs.findLast((x) => x.from === "a"), k = m ? m.id + m.status : ""; const yes = k !== this.#last; this.#last = k; return yes; }

  #open({ id, at, body: b }) {
    id = id.toLowerCase(); const s = this.state, refs = (b.refs ?? []).map((x) => x.toLowerCase());
    if ((b.kind === "text" || b.kind === "photo") && !this.message(id)) this.#add({ id, from: "b", at, status: "delivered", react: {}, seen: false, ...(b.kind === "text" ? { text: String(b.text ?? "") } : { photo: true }) });
    else if (b.kind === "hi") {
      s.sent = null; if (s.start && s.startChanged) this.#queue({ kind: "start", start: ref(dayOf(s.start)), changed: ref(s.startChanged) });
      const today = new Date().setHours(0, 0, 0, 0); for (const x of this.mems) if (x.date && x.date.at >= today) this.#share(x);
    } else if (b.kind === "react") { const m = this.message(refs[0]); if (m) { m.react = { ...m.react, b: b.emoji ?? null }; this.keep(m); } }
    else if (b.kind === "got" || b.kind === "read") refs.forEach((r, i) => {
      const m = this.message(r); if (m?.from !== "a") return;
      const to = b.kind === "got" ? "delivered" : "read"; if (rank[m.status] < rank[to]) m.status = to;
      if (b.times?.[i] != null) m.at = Math.round(ms(b.times[i])); // 내 시계 대신 상대 휴대폰에 적힌 때로 맞춘다
      this.keep(m);
    });
    else if (b.kind === "card" && b.card) s.you = { name: String(b.card.name ?? ""), tint: b.card.tint, line: String(b.card.line ?? ""), birth: b.card.birth != null ? isoDay(ms(b.card.birth)) : "" };
    else if (b.kind === "plan" && b.plan) {
      const p = b.plan, pid = p.id.toLowerCase(), old = this.memory(pid), when = p.changed != null ? ms(p.changed) : at;
      if (when <= Math.max(old?.changed ?? 0, s.gone[pid] ?? 0)) return;
      const x = old ?? { id: pid, owner: p.yours ? "a" : "b", at, category: "plan", msgId: p.from?.toLowerCase(), title: p.title };
      Object.assign(x, { date: { at: Math.round(ms(p.when.at)), hasTime: !!p.when.hasTime }, place: p.place ?? null, label: p.label ?? undefined, changed: when }); this.jot(x); if (!old && x.owner === "b") this.news = true;
    } else if (b.kind === "unplan") {
      const when = b.changed != null ? ms(b.changed) : at, x = this.memory(refs[0]);
      if (x && (!x.date || when <= x.changed)) return;
      if (x) this.#scrap(x); if (refs[0]) this.#bury(refs[0], when);
    } else if (b.kind === "start" && b.start != null && b.changed != null && ms(b.changed) > s.startChanged) Object.assign(s, { start: isoDay(ms(b.start)), startChanged: ms(b.changed) });
  }
}
const short = (s) => { const l = s.split(/[\n\r]/).filter(Boolean).join(" "); return l.length > 60 ? l.slice(0, 59) + "…" : l; };
const LISTS = ["좋아하는 거", "싫어하는 거", "못 먹는 거", "먹고 싶은 거", "가고 싶은 곳", "갖고 싶은 거", "기억할 것"];
/** AI 의 답을 믿을 수 있는 만큼만 쓴다(Remember.swift 의 item(_:at:thought:)) */
function settle(t, safe, day) {
  const title = String(t?.title ?? "").trim().slice(0, 60), x = rules.item(safe, day); if (!title) return null;
  if (t.kind !== "plan") return { kind: "note", list: LISTS.includes(t.list) ? t.list : "기억할 것", title, about: t.about, place: t.place?.trim() || null };
  const date = /^\d{4}-\d{2}-\d{2}$/.test(t.date ?? "") && !Number.isNaN(dayOf(t.date)) ? t.date : null, time = date && /^([01]\d|2[0-3]):[0-5]\d$/.test(t.time ?? "") ? t.time : null, when = date ? { date, time } : rules.read(safe, day);
  return when ? { kind: "plan", title, ...when, place: t.place?.trim() || (x.kind === "plan" ? x.place : null) } : null;
}
