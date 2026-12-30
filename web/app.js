// ForUS 웹. 화면은 prototype 의 것이고, 대화와 기억함은 post.js 가 서버와 이 휴대폰에서 가져온다.
// Logic, Card, Story 는 먼저 읽어 온 prototype 의 logic.js, card.js, story.js 가 만든다
import { Server, Store, dayOf, isoDay, uid } from './post.js';
import { TINTS, inkOn, look, nickname, ours } from './kit.js';
import { asks, brief, detect, mask } from './rules.js';
import { key, url } from './config.js';

const $ = (s, r = document) => r.querySelector(s);
const server = new Server(url, key), store = new Store(server, () => render(), () => app.toast('저장 공간이 차서 새 대화를 담지 못했어요'));
const save = () => store.save().catch(() => {});
/** 화면이 읽는 것. a 는 나, b 는 상대다 */
const S = {
  get msgs() { return store.msgs; }, get mems() { return store.mems; }, get start() { return store.state.start; }, get report() { return store.state.report; },
  get prof() { return { a: { ...store.state.me, nick: store.state.nick }, b: store.state.you }; },
  get shut() { return store.state.shut; }, set shut(v) { store.state.shut = v; }, get saw() { return store.state.saw; }, set saw(v) { store.state.saw = v; },
};
const P = (w) => (w === 'a' ? store.state.me : store.state.you);
const realName = (w) => P(w).name || (w === 'a' ? '나' : '상대');
const other = (w) => (w === 'a' ? 'b' : 'a');
const tone = (w) => (w === 'a' ? look(P('a').tint) : look(P('b').tint, P('a').tint)), us_ = () => ours(P('a').tint, P('b').tint);
const dim = matchMedia('(prefers-color-scheme: dark)'), night = () => store.prefs.shade === 'dark' || (store.prefs.shade !== 'light' && dim.matches);
const PLACES = { plan: ['달력', '약속, 기념일'], memo: ['메모장', '좋아하는 거, 가고 싶은 곳'] };
const CHIP = { taste: '메모장에 적기', wish: '메모장에 적기', plan: '약속으로 기억하기' };
const EMOJI = ['❤️', '👍', '😂', '😮', '😢'];
const SIZES = ['가장 작게', '작게', '보통', '조금 크게', '크게', '더 크게', '가장 크게'];
const WAYS = { apple: 'Apple', kakao: '카카오', google: 'Google' };
const WHY = { threat: '협박하거나 괴롭혀요', sexual: '원하지 않는 성적인 말이나 사진을 보내요', scam: '돈이나 개인정보를 요구해요', other: '다른 이유예요' };
Logic.planName = (x) => x.label ?? brief(x.title);
Logic.mask = mask;

function h(tag, props = {}, ...kids) {
  const el = document.createElement(tag);
  for (const [k, v] of Object.entries(props)) {
    if (v == null || v === false) continue;
    if (k.startsWith('on')) el.addEventListener(k.slice(2), v);
    else if (k === 'class') el.className = v;
    else if (k === 'html') el.innerHTML = v; // 고정된 아이콘에만 쓴다
    else if (k in el && k !== 'list') el[k] = v;
    else el.setAttribute(k, v === true ? '' : v);
  }
  el.append(...kids.flat().filter((x) => x != null && x !== false));
  return el;
}
const svg = (d) => `<svg class="i" viewBox="0 0 24 24" aria-hidden="true">${d}</svg>`;
const ICON = {
  chat: svg('<path d="M12 4c5 0 8.500 3.100 8.500 7.200S17 18.400 12 18.400c-.9 0-1.800-.1-2.600-.3L5.300 20l.6-3.500c-1.500-1.300-2.400-3.200-2.400-5.300C3.500 7.100 7 4 12 4z"/>'),
  mem: svg('<path d="M7.500 3.800h9A1.700 1.700 0 0 1 18.200 5.500v14.700L12 16l-6.200 4.200V5.500a1.700 1.700 0 0 1 1.700-1.700z"/>'),
  photo: svg('<rect x="3.500" y="5" width="17" height="14" rx="3.500"/><circle cx="9" cy="10" r="1.500"/><path d="m5 17.200 4.500-4.200 3 2.500L16 12l4.200 4.200"/>'),
  send: svg('<path d="M12 19V5M6 11l6-6 6 6"/>'),
  spark: svg('<path d="M12 3c.7 5 3.700 8.200 9 9-5.300.8-8.300 4-9 9-.7-5-3.700-8.200-9-9 5.300-.8 8.300-4 9-9z"/>'),
  copy: svg('<rect x="8.500" y="8.500" width="11.500" height="11.500" rx="3"/><path d="M15.500 8.500V7a3 3 0 0 0-3-3H7a3 3 0 0 0-3 3v5.500a3 3 0 0 0 3 3h1.500"/>'),
  cal: svg('<rect x="4" y="5.500" width="16" height="14.500" rx="3.500"/><path d="M4 10.500h16M8.500 3.500v4M15.500 3.500v4"/>'),
  trash: svg('<path d="M4.500 7h15M9.500 7V4.500h5V7M6.500 7l.9 12.500h9.200L17.500 7"/>'),
  pin: svg('<path d="M12 21c4.500-4.700 6.800-8.200 6.800-11.200a6.800 6.800 0 0 0-13.600 0C5.200 12.800 7.500 16.300 12 21z"/><circle cx="12" cy="9.800" r="2.300"/>'),
  close: svg('<path d="M6 6l12 12M18 6 6 18"/>'),
  next: svg('<path d="m9 5 7 7-7 7"/>'),
  back: svg('<path d="m15 4.500-7.500 7.500 7.500 7.500"/>'),
};
Object.assign(ICON, {
  flag: svg('<path d="M6 21V4.500M6 5c4-2.500 7.500 2 12 0v9c-4.500 2-8-2.500-12 0"/>'),
  pen: svg('<path d="m4.500 19.500 1-4L16 5l3 3L8.500 18.500z"/>'),
  share: svg('<path d="M12 15V3.500M7.500 7.500 12 3.500l4.500 4M7 11H5.500v9h13v-9H17"/>'),
  check: svg('<path d="m5 12.500 4.500 4.500L19 7.500"/>'),
});
const pic = (src, alt = '', props = {}) => h('img', { draggable: false, alt, ...props, src });
const avatar = (w) => { const t = tone(w); return h('span', { class: 'av', style: `background:${t.fill};color:${inkOn(t.fill)}` }, [...P(w).name][0] || ''); };
// 두 사람의 색이 겹치면 우리 색이 된다. 로고, 가입 화면, 우리 화면에서 같은 그림을 쓴다.
const rings = (cls = '') => h('div', { class: 'rings ' + cls, 'aria-hidden': 'true', html: '<svg viewBox="0 0 160 100"><circle class="r1" cx="50" cy="50" r="50"/><circle class="r2" cx="110" cy="50" r="50"/><path class="r3" d="M80 10A50 50 0 0 1 80 90A50 50 0 0 1 80 10"/></svg>' });

/* ── 모션 ───────────────────────────────────────── */
const tune = { speed: 1, response: 0.32, damping: 0.78 };
const calm = matchMedia('(prefers-reduced-motion: reduce)');
function move(el, frames, opt = {}) {
  if (calm.matches || !el) return Promise.resolve();
  const sp = Logic.spring(tune.response, tune.damping);
  return el.animate(frames, { duration: (opt.ms || sp.duration) / tune.speed, easing: opt.easing || sp.easing, fill: opt.fill || 'none' }).finished.catch(() => {});
}
const wait = (ms) => new Promise((r) => setTimeout(r, ms / tune.speed));

const hours = new Intl.DateTimeFormat('ko-KR', { hour: 'numeric', minute: '2-digit' }), clock = (t) => hours.format(t);
const dayName = (t) => new Date(t).toLocaleDateString('ko-KR', { month: 'long', day: 'numeric', weekday: 'long' });
const dayNo = (t = Date.now()) => (S.start ? Logic.dday(S.start, t) : 1);
const soon = (n) => (n ? `${n}일 남음` : '오늘');
const stamp = (t) => {
  const days = Math.round((new Date().setHours(0, 0, 0, 0) - new Date(t).setHours(0, 0, 0, 0)) / 864e5);
  return days === 0 ? '오늘' : days === 1 ? '어제' : days < 7 ? new Date(t).toLocaleDateString('ko-KR', { weekday: 'long' }) : dayName(t);
};
const dayTitle = (t) => { const d = stamp(t); return (d === '오늘' || d === '어제' ? d + ', ' : '') + dayName(t); };
const shortDay = (t) => new Date(t).toLocaleDateString('ko-KR', { month: 'long', day: 'numeric' });
const sameDay = (p, q) => new Date(p).toDateString() === new Date(q).toDateString();
const whenText = (d) => new Date(d.at).toLocaleDateString('ko-KR', { month: 'long', day: 'numeric', weekday: 'short' }) + (d.hasTime ? ' ' + clock(d.at) : '');
const touch = matchMedia('(pointer: coarse)');
const copy = async (text, done) => { try { await navigator.clipboard.writeText(text); app.toast(done); } catch { app.toast('이 브라우저에서는 복사할 수 없어요'); } };

class App {
  constructor() {
    this.who = 'a'; this.root = $('.phone');
    this.tab = 'chat'; this.filter = 'plan'; this.unseen = false; this.picked = this.look = null; // 달력에서 고른 날, 보고 있는 달
    this.rows = new Map(); this.seen = null; this.stick = true;
    this.build();
  }
  rect(el) { const r = el.getBoundingClientRect(), p = this.root.getBoundingClientRect(), k = p.width / this.root.offsetWidth || 1; return { x: (r.left - p.left) / k, y: (r.top - p.top) / k, w: r.width / k, h: r.height / k }; }
  nm(w) { return (w === 'b' && store.state.nick) || realName(w); } // 상대는 내가 정한 이름으로 부른다
  get ready() { return store.state.signed && !!store.state.start && !!P('a').name; }

  build() {
    this.input = h('textarea', { rows: 1, maxLength: 4000, 'aria-label': '메시지 입력', autocomplete: 'off', enterKeyHint: touch.matches ? 'enter' : 'send', oninput: () => this.grow(),
      onkeydown: (e) => { if (e.key === 'Enter' && !e.shiftKey && !e.isComposing && !touch.matches) { e.preventDefault(); this.send(); } }, // 휴대폰에서는 줄을 바꾸고, 자판이 따로 있으면 보낸다
      onfocus: () => this.root.classList.toggle('typing', touch.matches), onblur: () => this.root.classList.remove('typing') });
    this.sendBtn = h('button', { class: 'send', disabled: true, onpointerdown: (e) => e.preventDefault(), onclick: () => this.send() }, '보내기');
    this.list = h('div', { class: 'scroll chatlist', role: 'log', 'aria-label': '대화' });
    this.dock = h('div', { class: 'dock' });
    this.field = h('div', { class: 'field' }, this.input, this.sendBtn);
    this.chatPage = h('div', { class: 'page' }, this.list, this.dock);
    this.memPage = h('div', { class: 'page' });
    const tab = (id, label) => h('button', { role: 'tab', onclick: () => this.go(id) }, label);
    this.tabChat = tab('chat', '채팅'); this.tabMem = tab('mem', '기억함');
    this.dot = h('i', { class: 'dot', role: 'img', 'aria-label': '새 소식 있음' }); this.tabMem.append(this.dot);
    this.meBtn = h('button', { class: 'mebtn', 'aria-label': '내 프로필', onclick: () => this.me() });
    this.band = h('div', { class: 'band' });
    this.app = h('div', { class: 'view', hidden: true }, this.chatPage, this.memPage, h('header', { class: 'head' },
      h('div', { class: 'headrow' }, h('div', { class: 'tabs', role: 'tablist' }, this.tabChat, this.tabMem), this.meBtn), this.band));
    this.alt = h('div');
    this.root.append(this.app, this.alt);
    this.press();
  }
  grow() { this.sendBtn.disabled = !this.input.value.trim(); this.input.style.height = 'auto'; this.input.style.height = Math.min(this.input.scrollHeight, 132) + 'px'; }

  go(tab) { this.root.querySelectorAll('.push').forEach((e) => e.remove()); store.editing = false; this.tab = tab; if (tab === 'mem') this.unseen = false; render(); if (tab === 'chat') this.bottom(); }
  // 가려져 있던 채팅은 크기를 잴 수 없다. 다시 보이거나 글꼴이 늦게 오면 시간 자리를 새로 잡는다
  watch() {
    let was = 0;
    this.list.addEventListener('scroll', () => {
      this.stick = this.list.scrollHeight - this.list.scrollTop - this.list.clientHeight < 80;
      if (this.more && this.list.scrollTop < 240) { this.room += 90; this.renderChat(true); }
    }, { passive: true });
    new ResizeObserver(() => { const now = this.list.clientHeight; if (now) { this.place(); if (!was || this.stick) this.bottom(); } was = now; }).observe(this.list); // 자판이 올라와도 마지막 말이 보인다
    document.fonts.addEventListener('loadingdone', () => this.place());
  }
  bottom() { this.list.scrollTop = this.list.scrollHeight; }

  render() {
    const root = this.root, a = tone('a'), b = tone('b'), o = us_(), dark = night();
    $('.stage').dataset.theme = dark ? 'dark' : 'light';
    for (const [k, t] of [['mine', a], ['yours', b]]) { const s = root.style; s.setProperty(`--${k}`, t.fill); s.setProperty(`--${k}-deep`, dark ? t.lit : t.deep, 'important'); s.setProperty(`--${k}-wash`, t.wash); s.setProperty(`--on-${k}`, inkOn(t.fill)); }
    root.style.setProperty('--ours', o.fill); root.style.setProperty('--ours-deep', dark ? o.fill : o.deep, 'important'); root.style.setProperty('--on-ours', inkOn(o.fill));
    root.style.setProperty('--say', [14.5, 15.5, 16.5, 18, 20, 22.5, 25][store.prefs.size + 2] + 'px');
    const stage = this.ready ? '' : this.step();
    this.app.hidden = !!stage;
    // 내용이 그대로면 다시 만들지 않는다. 입력하던 글자가 지워지지 않게 한다.
    if (stage !== this.altKey) { this.altKey = stage; root.querySelectorAll('.push, .sheetwrap, .story, .focus').forEach((e) => e.remove()); this.alt.replaceChildren(...(stage ? [this.join(stage.split('/')[0])] : [])); if (!stage) { this.seen = null; this.rows.clear(); this.memKey = this.headKey = null; } }
    if (stage) return;
    this.renderHead();
    this.chatPage.hidden = this.tab !== 'chat'; this.memPage.hidden = this.tab !== 'mem';
    this.tabChat.setAttribute('aria-selected', this.tab === 'chat'); this.tabMem.setAttribute('aria-selected', this.tab === 'mem');
    if (store.news) { store.news = false; if (this.tab !== 'mem') this.unseen = true; }
    const x = this.news(), fresh = x && S.saw !== x.id;
    if (fresh && this.tab === 'mem') { S.saw = x.id; save(); } // 배너를 봤으면 점은 다시 켜지 않는다
    this.dot.hidden = this.tab === 'mem' || !(this.unseen || fresh);
    if (this.tab === 'chat') this.renderChat(); else this.renderMem();
    if (this.tab === 'chat' && document.visibilityState === 'visible') setTimeout(() => { if (this.ready && this.tab === 'chat' && document.visibilityState === 'visible') store.see(); }, 300);
    document.title = store.unread ? `(${store.unread}) ForUS` : 'ForUS';
  }
  births() { return ['a', 'b'].map((w) => ({ label: (w === this.who ? '내' : this.nm(w)) + ' 생일', date: P(w).birth })); }
  mems() { return S.mems; }
  nextPlan() { return S.mems.filter((x) => x.date && x.date.at >= new Date().setHours(0, 0, 0, 0)).sort((p, q) => p.date.at - q.date.at)[0]; }

  renderHead() {
    const o = 'b', plan = this.nextPlan(), next = Logic.milestones(S.start, Date.now(), this.births())[0], over = store.state.ended;
    const key = JSON.stringify([S.prof, S.start, plan, next, over]);
    if (key === this.headKey) return;
    this.headKey = key;
    this.input.placeholder = `${this.nm(o)}에게`;
    this.meBtn.replaceChildren(avatar('a'));
    this.dock.replaceChildren(over
      ? h('div', { class: 'over' }, h('p', {}, `${this.nm(o)}님이 연결을 끊었어요. 지금까지의 대화는 이 기기에 그대로 있어요.`), h('button', { class: 'btn', onclick: () => this.sure('새로 연결할까요?', '지금 대화와 기억함이 이 기기에서 지워지고 되돌릴 수 없어요.', '지우고 연결하기', () => store.unlink()) }, '새로 연결하기'))
      : this.field);
    this.band.replaceChildren(
      h('button', { class: 'you', 'aria-label': `${this.nm(o)} 프로필`, onclick: () => this.partner() }, avatar(o), h('span', {}, h('b', {}, this.nm(o)), P(o).line && h('small', {}, P(o).line))),
      h('button', { class: 'we', 'aria-label': `우리, ${dayNo()}일째`, onclick: () => this.us() }, h('b', {}, `${dayNo().toLocaleString('ko-KR')}일째`),
        h('small', {}, plan ? `${plan.date.at - new Date().setHours(0, 0, 0, 0) < 7 * 864e5 ? new Date(plan.date.at).toLocaleDateString('ko-KR', { weekday: 'long' }) : shortDay(plan.date.at)} ${Logic.planName(plan)}` : next.left ? `${next.label}까지 ${next.left}일` : `오늘 ${next.label}`)),
      h('i', { class: 'lens', 'aria-hidden': 'true', html: '<svg viewBox="0 0 26 58"><path d="M13 4.800A29 29 0 0 1 13 53.200A29 29 0 0 1 13 4.800"/></svg>' }));
  }

  renderChat(older) {
    const all = S.msgs, msgs = all.slice(-(this.room ||= 90)); // 최근 것만 그리고, 위로 올리면 더 불러온다
    this.more = all.length > msgs.length;
    const first = this.seen === null, fresh = [], nodes = [], ids = new Set(), kinds = new Map(), saved_ = new Set(S.mems.map((x) => x.msgId));
    const kept = (m) => saved_.has(m.id);
    // 제안은 가장 최근 것 하나만 보여 준다. 나머지는 꾹 눌러서 기억한다.
    const hint = store.state.ended ? null : msgs.slice(-12).findLast((m) => { const k = m.text && !asks(m.text) && !kept(m) && detect(m.text, isoDay(m.at)); if (k) kinds.set(m.id, k); return k && (m.from !== 'a' || k === 'plan'); });
    const lastMine = msgs.findLast((m) => m.from === 'a');
    msgs.forEach((m, i) => {
      const prev = msgs[i - 1], next = msgs[i + 1];
      const newDay = !prev || !sameDay(prev.at, m.at);
      if (newDay) nodes.push(h('div', { class: 'stamp' }, dayNo(m.at) > 0 && h('b', {}, `${dayNo(m.at).toLocaleString('ko-KR')}일째`), h('span', {}, dayTitle(m.at))));
      let row = this.rows.get(m.id);
      if (!row) { row = this.makeRow(m); this.rows.set(m.id, row); if (!first && !older) fresh.push(m); }
      const up = !newDay && prev.from === m.from && m.at - prev.at < 3e5, last = !next || next.from !== m.from || clock(next.at) !== clock(m.at) || !sameDay(next.at, m.at);
      const reacts = Object.entries(m.react || {}).filter(([, e]) => e), saved = kept(m);
      row.className = `row${m.from === 'a' ? ' mine' : ''}${up ? '' : ' first'}${!newDay && m.at - prev.at > 72e5 ? ' far' : ''}${reacts.length ? ' reacted' : ''}`;
      const bubble = row.firstChild, extra = [];
      if (saved || last) extra.push(h('span', { class: 'side' }, saved && h('i', { role: 'img', 'aria-label': '기억함에 있음', title: '기억함에 있음' }, '✦'), last && clock(m.at)));
      if (reacts.length) extra.push(h('span', { class: 'react' }, reacts.map(([w, e]) => h('i', { role: 'img', 'aria-label': `${this.nm(w)} 반응 ${e}`, style: `background:${tone(w).fill}` }, e))));
      if (m === hint) extra.push(h('button', { class: 'chip', onclick: () => this.remember(m, bubble) }, h('i', {}, '✦'), CHIP[kinds.get(m.id)]));
      const note = m === lastMine && { read: '읽음', delivered: '전달됨', wait: store.online ? '' : '연결되면 보낼게요' }[m.status];
      if (note) extra.push(h('div', { class: 'meta' }, m.status === 'read' && avatar('b'), note));
      row.replaceChildren(bubble, ...extra);
      nodes.push(row); ids.add(m.id);
    });
    for (const id of this.rows.keys()) if (!ids.has(id)) this.rows.delete(id);
    const atEnd = this.list.scrollHeight - this.list.scrollTop - this.list.clientHeight < 80;
    const top = this.list.scrollTop, tall = this.list.scrollHeight;
    this.list.replaceChildren(...(nodes.length ? nodes : [h('div', { class: 'hello' }, rings(), h('b', {}, `${Logic.josa(this.nm('b'), '과', '와')} 연결됐어요`), h('p', {}, '첫 메시지를 보내 볼까요?'))]));
    this.place();
    if (older) this.list.scrollTop = top + this.list.scrollHeight - tall; else if (first || atEnd || fresh.some((m) => m.from === 'a')) this.bottom(); else this.list.scrollTop = top; // 지난 말을 보고 있을 때는 새 말이 와도 끌어내리지 않는다
    this.seen = true;
    for (const m of fresh) if (m.from !== 'a') move(this.rows.get(m.id), [{ transform: 'translateY(24px)', opacity: 0 }, { transform: 'none', opacity: 1 }]);
  }

  place() { // 시간은 말풍선 옆에, 반응은 말풍선 아래쪽 안쪽 모서리에 놓는다. 먼저 다 재고 한꺼번에 옮긴다
    const all = [];
    for (const [id, r] of this.rows) { const b = r.firstChild, m = store.message(id), w = b.offsetWidth; if (w && m) { const tag = $('.react', r); all.push([m, w, b.offsetHeight, $('.side', r), tag, tag?.offsetWidth]); } }
    for (const [m, w, tall, side, tag, wide] of all) {
      const edge = m.from === 'a' ? 'right' : 'left';
      if (side) { side.style[edge] = w + 7 + 'px'; side.style.top = tall - 21 + 'px'; }
      if (tag) { tag.style[edge] = Math.max(8, w - wide - 12) + 'px'; tag.style.top = tall - 9 + 'px'; }
    }
  }

  makeRow(m) {
    const b = h('div', { class: 'bubble' + (m.photo ? ' gone' : ''), tabIndex: 0 }, m.photo ? '사진을 보냈어요. 웹에서는 아직 볼 수 없어요' : m.text);
    b.dataset.id = m.id;
    return h('div', {}, b);
  }

  /* 전송: 입력창의 글자가 그대로 말풍선이 되어 솟아오른다 */
  send() {
    const text = this.input.value.trim();
    if (!text) return;
    const from = this.rect(this.input), before = new Map([...this.rows].map(([id, r]) => [id, r.offsetTop - this.list.scrollTop]));
    this.input.value = ''; this.grow();
    const m = store.say(text); navigator.vibrate?.(8);
    const row = this.rows.get(m.id); if (!row || calm.matches) return;
    const bubble = row.firstChild, to = this.rect(bubble), clone = bubble.cloneNode(true);
    clone.className += ' fly own'; clone.removeAttribute('tabindex'); clone.style.borderRadius = getComputedStyle(bubble).borderRadius;
    Object.assign(clone.style, { left: to.x + 'px', top: to.y + 'px', width: to.w + 0.5 + 'px' });
    this.root.append(clone); bubble.style.visibility = 'hidden';
    const late = [...row.children].slice(1); late.forEach((e) => (e.style.visibility = 'hidden')); // 제안·읽음은 말풍선이 도착한 뒤에
    const css = getComputedStyle(this.root), dx = from.x - to.x, dy = from.y + from.h / 2 - (to.y + to.h / 2);
    clone.animate([{ background: css.getPropertyValue('--field'), color: css.getPropertyValue('--ink') }, { background: css.getPropertyValue('--mine'), color: css.getPropertyValue('--on-mine') }], { duration: 70 / tune.speed });
    move(clone, [{ transform: `translate(${dx}px, ${dy}px)` }, { transform: 'none' }]).then(() => { clone.remove(); bubble.style.visibility = ''; late.forEach((e) => (e.style.visibility = '')); });
    for (const el of this.list.children) { // 날짜 줄은 바로 아래 말풍선과 함께 움직인다
      const r = el.classList.contains('stamp') ? el.nextElementSibling : el, y = before.get(r?.firstChild?.dataset?.id);
      const d = y === undefined ? 0 : y - r.offsetTop + this.list.scrollTop;
      if (Math.abs(d) > 1 && Math.abs(d) < 500) move(el, [{ transform: `translateY(${d}px)` }, { transform: 'none' }]);
    }
  }

  /* 꾹 누르기 */
  press() {
    let timer, hold, x, y;
    const cancel = () => { clearTimeout(timer); hold?.cancel(); hold = null; };
    const target = (e) => e.target.closest?.('.bubble');
    this.list.addEventListener('pointerdown', (e) => {
      const b = target(e); if (!b || e.button) return;
      x = e.clientX; y = e.clientY;
      if (!calm.matches) hold = b.animate([{ transform: 'none' }, { transform: 'scale(.97)' }], { duration: 320, fill: 'forwards', easing: 'ease-out' });
      timer = setTimeout(() => { cancel(); this.open(b); }, 320);
    });
    this.list.addEventListener('pointermove', (e) => { if (Math.hypot(e.clientX - x, e.clientY - y) > 8) cancel(); });
    for (const t of ['pointerup', 'pointercancel', 'pointerleave', 'scroll']) this.list.addEventListener(t, cancel);
    this.list.addEventListener('contextmenu', (e) => { const b = target(e); if (b) { e.preventDefault(); cancel(); this.open(b); } });
    this.list.addEventListener('keydown', (e) => { if (e.key === 'Enter' && target(e)) { e.preventDefault(); this.open(target(e)); } });
  }
  open(bubble) {
    const m = store.message(bubble.dataset.id);
    if (!m || $('.focus', this.root)) return;
    navigator.vibrate?.(16);
    const r = this.rect(bubble), mine = m.from === this.who, H = this.root.clientHeight, W = this.root.clientWidth;
    const saved = this.mems().find((q) => q.msgId === m.id);
    const clone = bubble.cloneNode(true);
    clone.removeAttribute('tabindex'); clone.classList.toggle('own', mine); clone.style.borderRadius = getComputedStyle(bubble).borderRadius;
    Object.assign(clone.style, { left: r.x + 'px', top: r.y + 'px', width: r.w + 0.5 + 'px' });
    const items = [];
    if (m.text) {
      items.push(saved
        ? h('button', { onclick: () => { this.close(); this.find(saved); } }, h('i', { html: ICON.mem }), saved.date ? '달력에서 보기' : '메모장에서 보기')
        : h('button', { class: 'key', onclick: async () => { await this.close(); this.remember(m, this.rows.get(m.id)?.firstChild); } }, h('i', { html: ICON.spark }), '기억하기'));
      items.push(h('button', { onclick: async () => {
        this.close();
        try { await navigator.clipboard.writeText(m.text); this.toast('복사했어요'); } catch { this.toast('이 브라우저에서는 복사할 수 없어요'); }
      } }, h('i', { html: ICON.copy }), '복사'));
    }
    if (!mine && !store.state.ended) items.push(h('button', { onclick: async () => { await this.close(); this.flag(m); } }, h('i', { html: ICON.flag }), '신고하기'));
    const menuH = items.length * 46 + 43, topMin = 90, bottomMax = H - 30;
    const y = Math.max(topMin, Math.min(r.y, bottomMax - menuH - 12 - r.h));
    const shift = y - r.y;
    const bar = h('div', { class: 'bar' }, EMOJI.map((e) => h('button', { 'aria-label': e + ' 반응', 'aria-pressed': String(m.react?.[this.who] === e), onclick: () => {
      this.close(); store.react(m, e);
    } }, e)));
    const menu = h('div', { class: 'menu' }, items, h('p', {}, `${stamp(m.at)} ${clock(m.at)}`));
    const veil = h('div', { class: 'veil', onclick: () => this.close() });
    const box = h('div', { class: 'focus', role: 'dialog', 'aria-label': '메시지 동작', onkeydown: (e) => e.key === 'Escape' && this.close() }, veil, clone, bar, menu);
    const side = mine ? { right: Math.max(10, W - r.x - r.w) + 'px' } : { left: Math.max(10, r.x) + 'px' };
    Object.assign(bar.style, side, { top: y - 70 + 'px', transformOrigin: mine ? '90% 100%' : '10% 100%' });
    Object.assign(menu.style, side, { top: Math.min(y + r.h + 12, bottomMax - menuH) + 'px', transformOrigin: mine ? '90% 0' : '10% 0' });
    this.root.append(box); bubble.style.visibility = 'hidden';
    const end = `translateY(${shift}px) scale(1.03)`;
    clone.style.transformOrigin = mine ? '100% 50%' : '0 50%'; clone.style.transform = end;
    veil.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 180 / tune.speed });
    move(clone, [{ transform: 'scale(.97)' }, { transform: end }]);
    for (const el of [bar, menu]) if (el) move(el, [{ transform: 'scale(.5)', opacity: 0 }, { opacity: 1, offset: 0.4 }, { transform: 'none', opacity: 1 }]);
    if (store.state.ended) bar.remove();
    [...bar.children].forEach((b, i) => move(b, [{ transform: `translateY(${10 + i * 5}px)` }, { transform: 'none' }]));
    (menu.querySelector('button') ?? box).focus({ preventScroll: true, focusVisible: false });
    this.focused = { box, veil, clone, bar, menu, bubble };
  }
  async close() {
    const f = this.focused; if (!f) return;
    this.focused = null;
    f.box.style.pointerEvents = 'none';
    const fade = { ms: 150, easing: 'ease-out', fill: 'forwards' };
    for (const el of [f.veil, f.bar, f.menu]) if (el) move(el, [{ opacity: 1 }, { opacity: 0 }], fade);
    await move(f.clone, [{ transform: f.clone.style.transform }, { transform: 'none' }], { ms: 180, easing: 'ease-out', fill: 'forwards' });
    f.bubble.style.visibility = ''; f.box.remove();
    f.bubble.focus({ preventScroll: true, focusVisible: false });
  }

  /* 기억하기: 처음이면 AI 를 쓸지 묻고, 가려서 한 건만 보내고, 빛이 나고, 담는다 */
  async remember(m, bubble) {
    if (store.state.ai === null) return this.consent(() => this.remember(m, this.rows.get(m.id)?.firstChild));
    if (S.mems.some((x) => x.msgId === m.id) || this.working) return;
    this.working = true;
    const chip = bubble?.parentNode?.querySelector('.chip'); if (chip && store.sends) chip.lastChild.textContent = '정리하고 있어요';
    if (bubble?.isConnected) { bubble.style.setProperty('--sweep', '300ms'); bubble.classList.add('shimmer'); if (store.sends) bubble.classList.add('again'); }
    let kept; try { const [thought] = await Promise.all([store.think(m), wait(320)]); kept = store.remember(m, thought); } finally { this.working = false; bubble?.classList.remove('shimmer', 'again'); }
    if (!kept) return;
    if (bubble?.isConnected && !calm.matches) {
      const a = this.rect(bubble), t = this.rect(this.tabMem), s = h('i', { class: 'spark' });
      if (a.w) { s.style.left = a.x + a.w / 2 + 'px'; s.style.top = a.y + a.h / 2 + 'px'; this.root.append(s); await move(s, [{ transform: 'none' }, { transform: `translate(${t.x + t.w / 2 + 14 - a.x - a.w / 2}px, ${t.y + 11 - a.y - a.h / 2}px) scale(.7)` }]); s.remove(); }
    }
    const { x, found } = kept; if (this.tab !== 'mem') this.unseen = true; render();
    this.toast((x.date ? '두 사람 달력에 넣었어요' : `${this.nm(x.about)} 메모 ‘${x.list}’에 적었어요`) + (found.length ? ` (${[...new Set(found)].join(', ')} 가림)` : ''), ['보기', () => this.find(x)]);
  }
  renderMem() {
    const mine = this.mems(), today = new Date().setHours(0, 0, 0, 0);
    // 새 메시지가 올 때마다 사진이 깜빡이지 않도록, 바뀐 것이 없으면 그대로 둔다
    const news = this.news(), key = JSON.stringify([news?.id, this.filter, mine, S.msgs.length, S.start, S.prof, this.report(), today, this.picked, this.look]);
    if (key === this.memKey) return;
    this.memKey = key;
    const keep = $('.scroll', this.memPage)?.scrollTop || 0, body = [];
    if (this.filter === 'plan') {
      const photosOn = (t) => S.msgs.filter((m) => m.img && sameDay(m.at, t)), group = (xs) => h('div', { class: 'group' }, xs.map((x) => this.planItem(x)));
      const plans = mine.filter((x) => x.category === 'plan').sort((p, q) => p.date.at - q.date.at), coming = plans.filter((x) => x.date.at >= today && !sameDay(x.date.at, this.picked ?? today)); // 고른 날의 약속은 바로 위에 이미 보인다
      body.push(news && this.banner(news), ...this.calendar(plans, photosOn, group));
      if (coming.length) body.push(h('div', { class: 'titled' }, h('h3', {}, '다가오는 약속')), group(coming));
      if (!plans.length) body.push(h('p', { class: 'empty' }, '채팅에서 “토요일 7시에 볼까?” 같은 말을 꾹 누르면 ‘기억하기’가 나와요. 기억한 약속은 두 사람 달력에 들어가요.'));
    } else body.push(this.pad(other(this.who)), this.pad(this.who));
    const scroll = h('div', { class: 'scroll memlist' },
      h('div', { class: 'places' }, Object.entries(PLACES).map(([k, [name, what]]) => h('button', { 'aria-pressed': String(this.filter === k), onclick: () => { this.filter = k; render(); $('.scroll', this.memPage).scrollTop = 0; } }, name, h('small', {}, what)))),
      body.filter(Boolean));
    this.memPage.replaceChildren(scroll);
    scroll.scrollTop = keep;
  }
  find(x) {
    this.filter = x.date ? 'plan' : 'memo';
    if (x.date) { const d = new Date(x.date.at); this.picked = new Date(d).setHours(0, 0, 0, 0); this.look = [d.getFullYear(), d.getMonth()]; }
    this.go('mem'); const list = $('.scroll', this.memPage), day = x.date && $('.titled.day', list); // 휴대폰 틀 밖의 화면은 그대로 두고 이 목록만 움직인다
    list.scrollTop = 0; if (day) list.scrollTop = day.getBoundingClientRect().top - list.getBoundingClientRect().top - list.clientHeight * 0.6;
  }

  calendar(plans, photosOn, group) {
    const now = new Date(), today = new Date().setHours(0, 0, 0, 0), [y, m] = this.look || [now.getFullYear(), now.getMonth()], picked = this.picked ?? today;
    const { blanks, days } = Logic.month(y, m, S.start, this.births()), on = (t) => plans.filter((x) => sameDay(x.date.at, t));
    const turn = (n) => { const d = new Date(y, m + n, 1); this.look = [d.getFullYear(), d.getMonth()]; this.picked = sameDay(d, new Date(today).setDate(1)) ? today : d.getTime(); render(); move($('.dates', this.memPage), [{ transform: `translateX(${n * 28}px)`, opacity: 0.2 }, { transform: 'none', opacity: 1 }], { ms: 260, easing: 'cubic-bezier(.2,.8,.2,1)' }); };
    const cell = (d) => {
      const xs = on(d.at), ps = photosOn(d.at), label = xs[0] ? Logic.planName(xs[0]) : d.marks[0];
      return h('button', { class: `date${xs.length ? ' plan' : ''}${ps[0] ? ' pic' : ''}${d.at === today ? ' today' : ''}`, 'aria-pressed': String(d.at === picked), 'aria-label': [dayName(d.at), ...xs.map(Logic.planName), ...d.marks, ps.length > 0 && `사진 ${ps.length}장`].filter(Boolean).join(', '),
        onclick: () => { this.picked = d.at; render(); } }, ps[0] && pic(ps[0].img), h('b', {}, new Date(d.at).getDate()), label && h('small', {}, label));
    };
    const here = new Date(picked), info = Logic.month(here.getFullYear(), here.getMonth(), S.start, this.births()).days[here.getDate() - 1], xs = on(picked), ps = photosOn(picked);
    return [h('div', { class: 'month' },
      h('div', { class: 'monthbar' }, h('h3', {}, `${y === now.getFullYear() ? '' : y + '년 '}${m + 1}월`), (y !== now.getFullYear() || m !== now.getMonth()) && h('button', { class: 'now', onclick: () => { this.look = this.picked = null; render(); } }, '오늘'),
        h('button', { class: 'turn', 'aria-label': '지난달', html: ICON.back, onclick: () => turn(-1) }), h('button', { class: 'turn', 'aria-label': '다음 달', html: ICON.next, onclick: () => turn(1) })),
      h('div', { class: 'dow', 'aria-hidden': 'true' }, [...'일월화수목금토'].map((d) => h('span', {}, d))),
      h('div', { class: 'dates' }, Array.from({ length: blanks }, () => h('span')), days.map(cell))),
    h('div', { class: 'titled day' }, h('div', {}, h('h3', {}, dayName(picked)), h('p', {}, [picked === today && '오늘', info.no > 0 && `${info.no}일째`, ...info.marks.filter((t) => t !== `${info.no}일`)].filter(Boolean).join(', '))), h('button', { onclick: () => this.addPlan(picked) }, '약속 적기')),
    xs.length > 0 && group(xs),
    ps.length > 0 && h('div', { class: 'dayshots' }, ps.map((p) => h('button', { 'aria-label': '대화에서 이 사진 보기', onclick: () => this.jump(p.id) }, pic(p.img))))];
  }
  form(title, note, was, done) {
    const field = (value, placeholder) => h('input', { class: 'line', maxLength: 30, placeholder, value, oninput: () => (ok.disabled = !name.value.trim()) });
    const ok = h('button', { class: 'btn main', disabled: !was.name, onclick: () => {
      const day = date.value || isoDay(was.day), at = dayOf(day) + (time.value ? time.value.split(':').reduce((n, x) => n * 60 + +x, 0) * 6e4 : 0); close(); done(name.value.trim(), { at, hasTime: !!time.value }, place.value.trim() || null);
    } }, was.name ? '저장' : '적기');
    const name = field(was.name ?? '', '영화 보기'), place = field(was.place ?? '', '적어 두기'), date = h('input', { type: 'date', value: isoDay(was.day) }), time = h('input', { type: 'time', value: was.time ?? '' });
    const close = this.sheet(h('h2', {}, title), h('div', { class: 'group' }, this.row('이름', name), this.row('장소', place), this.row('날짜', date), this.row('시간', time, '정하지 않았으면 비워 두면 돼요')), h('p', { class: 'sub note' }, note), ok);
    if (!was.name) name.focus({ preventScroll: true });
  }
  addPlan(day) {
    this.form('약속 적기', `${this.nm('b')}의 달력에도 함께 보여요.`, { day }, (name, date, place) => {
      const x = store.plan(name, date, place), d = new Date(date.at); this.picked = d.setHours(0, 0, 0, 0); this.look = [d.getFullYear(), d.getMonth()]; render();
      this.toast('두 사람 달력에 넣었어요', date.at >= new Date().setHours(0, 0, 0, 0) && ['캘린더에 추가', () => this.ics(x)]);
    });
  }
  /* 계절 리포트 배너. 계절이 바뀌고 두 주 동안만 뜨고, X 로 지우면 다시 뜨지 않는다 */
  news() {
    const all = S.msgs, today = new Date().setHours(0, 0, 0, 0), was = this.season; // 오늘 온 말은 지난 계절의 셈을 바꾸지 않는다. 처음 한 번만 전체를 훑는다
    if (!was || was.today !== today || !(was.last?.at >= today) || all[was.n - 1] !== was.last) { const x = Logic.seasons(Date.now(), all).fresh; if (x) x.id = x.key + x.year; this.season = { today, n: all.length, last: all.at(-1), x }; }
    const x = this.season.x;
    return x && S.shut !== x.id ? x : null;
  }
  banner(x) {
    const key = JSON.stringify([x.id, x.n, S.prof, this.report()]);
    if (this.newsBox?.key !== key) { // 새 메시지로 목록을 다시 그려도 배너는 그대로 이어서 움직인다
      const box = this.newsBox = this.seasonCard(x, [`${x.name} 리포트가`, h('br'), '나왔어요']); box.key = key;
      box.append(h('button', { class: 'off', 'aria-label': `${x.name} 리포트 배너 지우기`, onclick: () => this.dismiss(x, box) }, h('i', { html: ICON.close })));
    }
    this.newsBox.play?.(); return this.newsBox;
  }
  seasonCard(x, title, when) {
    const c = h('canvas', { width: Story.W, height: 384, 'aria-hidden': 'true' }), shots = S.msgs.filter((m) => m.img && m.at >= x.from && m.at <= x.to).length;
    const box = h('div', { class: 'news' }, c, h('button', { class: 'open', onclick: () => { this.season = x; this.story(); } }, h('b', {}, title), when && h('span', {}, when), h('span', {}, `메시지 ${x.n.toLocaleString('ko-KR')}개` + (shots ? `, 사진 ${shots}장` : ''))));
    box.dataset.season = x.key; this.sway(box, c, x); return box;
  }
  past() {
    this.push('지난 리포트', (draw) => {
      this.repast = draw; // 리포트 사진을 바꾸면 카드 그림도 다시 그린다
      const all = Logic.past(Date.now(), S.msgs), four = Logic.seasons(Date.now()), month = (t) => new Date(t).getMonth() + 1;
      return [...[...new Set(all.map((x) => x.year))].flatMap((y) => [h('h3', {}, `${y}년`), ...all.filter((x) => x.year === y).map((x) => this.seasonCard(x, x.name, `${month(x.from)}월부터 ${month(x.to)}월까지`))]),
        h('p', { class: 'under' }, `${all.length ? '' : '아직 끝난 계절이 없어요. '}이번 ${four[3].name} 리포트는 ${shortDay(four.next)}에 나와요.`)];
    }, () => (this.repast = null));
  }
  async sway(box, c, x) {
    const g = c.getContext('2d'), e = await this.scene(this.gather(x.from, x.to), { ...x, H: 384, few: 1 }), from = performance.now();
    if (calm.matches) return Story.banner(g, e, 2e4);
    let on = false, seen = true; new IntersectionObserver(([y]) => (seen = y.isIntersecting)).observe(c);
    const run = () => { if (!(on = c.isConnected)) return; if (seen && !$('.story', this.root)) Story.banner(g, e, (performance.now() - from) * tune.speed); requestAnimationFrame(run); };
    (box.play = () => { if (!on) { on = true; requestAnimationFrame(run); } })();
  }
  async dismiss(x, box) {
    box.inert = true;
    await move(box, [{ height: box.offsetHeight + 'px', marginBottom: getComputedStyle(box).marginBottom, opacity: 1 }, { opacity: 0, offset: 0.55 }, { height: 0, marginBottom: 0, opacity: 0 }], { ms: 280, easing: 'cubic-bezier(.3,.7,.2,1)', fill: 'forwards' });
    this.newsBox = null; S.shut = x.id; save(); render();
    $('.places [aria-pressed="true"]', this.memPage)?.focus({ preventScroll: true, focusVisible: false });
    this.toast(x.to < Logic.seasons(Date.now())[3].from ? `${x.name} 리포트는 내 프로필에 있어요` : `${x.name} 리포트 배너를 지웠어요`, ['되돌리기', () => { S.shut = null; save(); render(); }]);
  }
  planItem(x) {
    const d = new Date(x.date.at), name = Logic.planName(x), left = Math.round((new Date(d).setHours(0, 0, 0, 0) - new Date().setHours(0, 0, 0, 0)) / 864e5);
    return h('div', { class: 'item' }, h('button', { class: 'open', onclick: () => this.detail(x) }, h('span', { class: 'lead' }, d.toLocaleDateString('ko-KR', { weekday: 'short' }), h('b', {}, d.getDate())),
      h('span', {}, name, h('small', {}, [left >= 0 && soon(left), x.date.hasTime && clock(x.date.at), !name.includes(x.place) && x.place].filter(Boolean).join(', ')))),
      left >= 0 && h('button', { class: 'cal', 'aria-label': `${name} 캘린더에 추가`, onclick: () => this.ics(x) }, h('i', { html: ICON.cal }), '캘린더에 추가'));
  }

  async scene(d, { key, name, from, to, today, safe, few = 5, H = 1920, top = 130, bottom = H - 130, ...more }) {
    const w = this.who, o = other(w), dot = (t) => `${new Date(t).getMonth() + 1}.${new Date(t).getDate()}`;
    const load = (p) => Card.load(p.img), wait4 = (job, ms) => Promise.race([job, new Promise((r) => setTimeout(r, ms))]), pics = d.photos.slice(0, few), shots = {};
    await wait4(Promise.all(pics.map(async (p) => { shots[p.img] = await load(p); })), 4000);
    await wait4(Promise.all([600, 700, 850].map((x) => document.fonts.load(`${x} 40px "SUITE Variable"`, '우리').catch(() => {}))), 1500);
    const p = d.photos[0], m = p && !p.own && d.moments.find((x) => sameDay(x.at, p.at)), hearts = p ? Object.values(p.react || {}).filter(Boolean).length : 0;
    return { P: [o, w].map((id) => ({ id, name: safe ? realName(id) : id === w ? P(w).name : this.nm(o), fill: tone(id).wash, deep: tone(id).deep })), ours: us_().fill,
      season: key, word: today ? '오늘' : name, today, from, safe, H, top, bottom, range: today ? dot(to) : `${dot(from)} - ${dot(to)}`, dplus: `${dayNo()}일째`, img: pics.map((x) => shots[x.img]).filter(Boolean), shots, msgs: S.msgs.filter((x) => x.at >= from && x.at <= to), emoji: d.quoteEmoji,
      best: p && { title: m?.named ? m.label : p.own ? '직접 고른 장면' : '이 장면', sub: [p.own ? '' : shortDay(p.at), hearts > 0 && `반응 ${hearts}개`].filter(Boolean).join(', ') }, ...more };
  }
  async story() {
    if ($('.story', this.root)) return;
    const when = this.season, d = this.gather(when.from, when.to), last = document.activeElement;
    const c = h('canvas', { 'aria-hidden': 'true' }), old = h('canvas'), live = h('p', { class: 'sr', 'aria-live': 'polite' }), bars = h('div', { class: 'bars', 'aria-hidden': 'true' });
    let e, list = [], st = [], i = -1, t = 0, held = false, downAt = 0, tick = 0, before = 0, wipe = 1, side = 1;
    const nav = (n, label) => h('button', { class: n < 0 ? 'prev' : 'forth', 'aria-label': label, onpointerdown: () => { downAt = performance.now(); held = true; }, onpointerup: () => (held = false), onpointercancel: () => (held = false), onpointerleave: () => (held = false),
      onclick: (ev) => { if (!ev.detail || performance.now() - downAt < 280) go(i + n); } }); // 꾹 누르고 있으면 멈춘다
    const quiz = h('div', { class: 'quiz' }), end = h('div', { class: 'ending' }, h('button', { class: 'btn main', onclick: () => studio() }, '사진 고르고 공유'), h('button', { class: 'btn', onclick: () => go(0) }, '처음부터 다시'));
    const share = h('button', { class: 'scene', onclick: () => still() }, h('i', { html: ICON.send }), '이 장면 공유'), swap = h('button', { class: 'scene', onclick: () => studio() }, h('i', { html: ICON.photo }), '사진 바꾸기');
    const studio = () => { close(); this.card(); };
    const box = h('div', { class: 'story', tabIndex: -1, role: 'dialog', 'aria-label': `${when.name} 리포트`, onkeydown: (ev) => { const k = { ArrowLeft: () => go(i - 1), ArrowRight: () => go(i + 1), Escape: () => close() }[ev.key]; if (k) { ev.preventDefault(); k(); } } },
      c, nav(-1, '이전 장면'), nav(1, '다음 장면'), quiz, bars, h('button', { class: 'shut', 'aria-label': '닫기', html: ICON.close, onclick: () => close() }), h('div', { class: 'tools' }, share, swap), end, live);
    const close = () => { cancelAnimationFrame(tick); box.remove(); last?.focus?.({ preventScroll: true }); };
    const go = (n) => {
      if (n < 0 || n >= list.length || !e) return;
      old.width = c.width; old.height = c.height; if (i >= 0 && c.width) old.getContext('2d').drawImage(c, 0, 0);
      side = n < i ? 0 : 1; wipe = i < 0 || calm.matches ? 1 : 0; i = n; t = calm.matches ? 2e4 : 0; if (list[i].quiz) st[i] = {};
      const s = list[i]; box.dataset.tone = s.light ? 'light' : 'dark'; quiz.hidden = !s.quiz; share.hidden = !s.share || s.quiz || s.last; swap.hidden = s.id !== 'photo'; end.hidden = !s.last; live.textContent = s.quiz ? s.ask : s.say;
      paint();
    };
    const pick = (id) => { if (st[i].pick) return; st[i].pick = id; st[i].at = calm.matches ? t - 2e4 : t; navigator.vibrate?.(12); quiz.hidden = true; share.hidden = false; live.textContent = list[i].say; paint(); };
    const paint = () => {
      const s = list[i], px = Math.min(1080, Math.round(box.getBoundingClientRect().width * devicePixelRatio)) || 393, ph = Math.round((px * e.H) / 1080); if (c.width !== px || c.height !== ph) { c.width = px; c.height = ph; }
      const g = c.getContext('2d'); g.setTransform(1, 0, 0, 1, 0, 0);
      g.scale(px / 1080, px / 1080); g.save(); const next = () => s.draw(g, t, e, st[i]);
      if (wipe < 1) Story.cross(g, e, wipe, side ? 1 : -1, () => g.drawImage(old, 0, 0, 1080, e.H), next); else next();
      g.restore();
      const part = !s.ms ? 1 : s.quiz ? (st[i].pick ? 0.4 + (0.6 * (t - st[i].at)) / s.ms : Math.min(0.4, t / 9e3)) : t / s.ms;
      [...bars.children].forEach((b, k) => b.style.setProperty('--p', k < i ? 1 : k > i ? 0 : Math.min(1, part)));
      return part;
    };
    const run = (ts) => {
      if (!box.isConnected) return;
      const dt = Math.min(60, ts - (before || ts)) * tune.speed; before = ts;
      if (!calm.matches && !held) { t += dt; wipe = Math.min(1, wipe + dt / 900); if (paint() >= 1 && list[i].ms) go(i + 1); }
      tick = requestAnimationFrame(run);
    };
    const still = async () => {
      held = true; const work = h('canvas', { width: 1080, height: 1920 });
      const safe = await this.scene(d, { ...when, safe: true }); Story.scenes(d, safe)[i].draw(work.getContext('2d'), 2e4, safe, {}); // 공유할 그림은 본명으로 다시 만든다
      await this.hand(work, `forus-${when.key}-${list[i].id}.png`, list[i].id === 'pile' ? '대화 내용은 빼고 저장했어요' : '이미지로 저장했어요'); held = false;
    };
    this.root.append(box); box.focus({ preventScroll: true });
    const H = Math.round((1080 * (box.clientHeight || 852)) / (box.clientWidth || 393)); e = await this.scene(d, { ...when, H, top: 330, bottom: H - 250 });
    if (!box.isConnected) return;
    list = Story.scenes(d, e); st = list.map(() => ({})); bars.append(...list.map(() => h('i')));
    quiz.append(...e.P.map((p) => h('button', { 'aria-label': `${p.name}일 것 같아요`, onclick: () => pick(p.id) }, h('span', {}, p.name))));
    this.reel = { go, pick, seek: (n, ms) => { cancelAnimationFrame(tick); if (n !== i) go(n); wipe = 1; t = ms; paint(); }, list }; // 확인용: 원하는 장면의 원하는 순간을 그린다
    go(0); tick = requestAnimationFrame(run);
  }
  async hand(canvas, name, saved = '이미지로 저장했어요') {
    const blob = await new Promise((r) => canvas.toBlob(r)), file = new File([blob], name, { type: 'image/png' });
    if (navigator.canShare?.({ files: [file] }) && touch.matches) { try { await navigator.share({ files: [file] }); } catch {} }
    else { download(blob, name); this.toast(saved); }
  }
  report() { return S.report; } // 리포트에 직접 올린 사진과 맨 앞에 쓸 사진
  gather(from, to) { // 메모장은 상대가 볼 수 있어 리포트에 넣지 않는다
    const d = Logic.recap(S.msgs, S.mems.filter((x) => x.date).map((x) => ({ ...x, own: true, title: Logic.planName(x) })), this.who, from, to), r = this.report();
    d.sent = d.photos.length;
    Object.assign(d, Logic.story(S.msgs, from, to)); d.type = { ...d.type, ...nickname(S.msgs, d, Logic.seasons(from, [])[3].key, from, to) };
    if (d.quote) d.quote = mask(d.quote).text; for (const q of [d.long, d.hello]) if (q) q.text = mask(q.text).text; // 가리는 규칙은 시제품보다 앱의 것이 촘촘하다
    d.photos = [...r.add.filter((p) => p.at >= from && p.at <= to), ...d.photos].sort((p, q) => (q.id === r.first) - (p.id === r.first));
    return d;
  }

  /* 메모장 */
  notes(about) {
    const xs = S.mems.filter((x) => !x.date && x.about === about && x.title).sort((p, q) => p.n - q.n);
    return [...new Set([...Logic.LISTS, ...xs.map((x) => x.list)])].map((list) => [list, xs.filter((x) => x.list === list)]).filter(([, v]) => v.length);
  }
  pad(about, { after } = {}) {
    const all = this.notes(about), title = about === this.who ? '내 메모' : `${this.nm(about)} 메모`;
    return h('div', { class: `pad${about === this.who ? ' mine' : ''}` }, h('div', { class: 'sheet-lines' }, h('h4', {}, title),
      all.length ? all.map(([list, xs]) => h('section', {}, h('b', {}, list), h('ol', {}, xs.map((x) => h('li', {}, x.title))))) : h('p', {}, '좋아하는 거, 못 먹는 거, 가고 싶은 곳을 적어 둘 수 있어요')),
      h('button', { class: 'cover', 'aria-label': `${title} 열어서 고치기`, onclick: () => this.memo(about, after) }));
  }
  memo(about, after) {
    const w = this.who, title = about === w ? '내 메모' : `${this.nm(about)} 메모`;
    this.push('메모장', (draw) => {
      const paper = h('div', { class: 'sheet-lines' }, h('h4', {}, title)), more = h('div', { class: 'more' });
      const put = (el, end) => { el.focus(); const s = getSelection(), r = document.createRange(); r.selectNodeContents(el); r.collapse(!end); s.removeAllRanges(); s.addRange(r); };
      const tidy = () => { paper.querySelectorAll('li').forEach((li, i) => { if (li.mem) { li.mem.n = i; li.mem.list = li.closest('section').name(); if (li.mem.title) store.jot(li.mem); } }); save(); offer(); };
      const pen = (text, props) => h('span', { class: 'ink', contenteditable: 'plaintext-only', spellcheck: 'false', role: 'textbox', ...props }, text);
      // 한 줄: 엔터는 다음 번호, 빈 줄에서 지우면 앞줄로
      const line = (x) => {
        const drop = () => { store.scrap(x); const sec = li.closest('section'); li.remove(); if (sec && !sec.querySelector('li')) sec.remove(); tidy(); };
        const ink = pen(x.title, { 'aria-label': '메모 한 줄', oninput: () => { x.title = ink.textContent.trim(); tidy(); },
          onbeforeinput: (e) => { if (e.inputType === 'insertParagraph' || e.inputType === 'insertLineBreak') { e.preventDefault(); if (ink.textContent.trim()) { const n = line(blankLine()); li.after(n); put(n.firstChild); } else ink.blur(); } },
          onkeydown: (e) => { if (e.key === 'Escape') { e.stopPropagation(); ink.blur(); } if (e.key === 'Backspace' && !ink.textContent) { e.preventDefault(); const prev = li.previousElementSibling; prev ? put(prev.firstChild, true) : ink.blur(); } },
          onblur: () => { if (!ink.textContent.trim()) drop(); else if (/\n/.test(ink.textContent)) ink.textContent = x.title = ink.textContent.trim().replace(/\s*\n\s*/g, ' '); tidy(); render(); } });
        const li = h('li', {}, ink, x.msgId && h('button', { class: 'from', 'aria-label': `${x.title}, 어느 대화에서 나온 말인지 보기`, onclick: () => this.detail(x, draw) }, '✦')); li.mem = x; return li;
      };
      const blankLine = () => ({ id: uid(), owner: 'a', about, category: 'taste', at: Date.now(), n: 0, title: '' });
      const block = (list, xs) => {
        const ol = h('ol', {}, xs.map(line)), add = () => { const n = line(blankLine()); ol.append(n); put(n.firstChild); };
        const head = pen(list, { class: 'ink topic', 'aria-label': '제목', 'data-hint': '제목', oninput: tidy, onbeforeinput: (e) => { if (e.inputType === 'insertParagraph' || e.inputType === 'insertLineBreak') { e.preventDefault(); ol.firstChild ? put(ol.firstChild.firstChild, true) : add(); } },
          onblur: () => { if (!ol.firstChild && !head.textContent.trim()) return sec.remove(); if (!head.textContent.trim()) head.textContent = '기억할 것'; tidy(); render(); } });
        const sec = h('section', {}, head, ol, h('button', { class: 'next', onclick: add }, '이어서 적기')); sec.name = () => head.textContent.trim() || '기억할 것'; sec.add = add; sec.head = head; return sec;
      };
      const start = (list) => { const sec = block(list, []); paper.append(sec); list ? sec.add() : put(sec.head); offer(); };
      const offer = () => { const has = [...paper.querySelectorAll('section')].map((s) => s.name()); more.replaceChildren(...Logic.LISTS.filter((l) => !has.includes(l)).map((l) => h('button', { onclick: () => start(l) }, l)), h('button', { onclick: () => start('') }, '제목 직접 쓰기')); };
      paper.append(...this.notes(about).map(([list, xs]) => block(list, xs))); offer();
      return [h('div', { class: `pad open${about === w ? ' mine' : ''}` }, paper), h('p', { class: 'none' }, '새 제목'), more, h('p', { class: 'none foot' }, `${this.nm(other(w))}에게는 보이지 않아요. ✦ 표시는 대화에서 가져온 말이에요.`)];
    }, () => { render(); after?.(); });
  }
  detail(x, after) {
    const src = store.message(x.msgId), act = (icon, text, fn) => h('button', { class: 'act', onclick: () => { close(); fn(); } }, h('i', { html: ICON[icon] }), text);
    const close = this.sheet(
      h('h2', {}, x.date ? Logic.planName(x) : x.title),
      x.date && h('p', { class: 'sub' }, [whenText(x.date), !Logic.planName(x).includes(x.place) && x.place].filter(Boolean).join(', ')),
      x.date && h('p', { class: 'sub' }, `${x.owner === 'a' ? '내가' : Logic.josa(this.nm(x.owner), '이', '가')} 넣은 약속이에요. 둘 다 볼 수 있어요.`),
      src?.text && h('div', { class: `quote${src.from === 'a' ? ' mine' : ''}` }, h('div', { class: 'bubble' }, src.text), h('p', {}, `${this.nm(src.from)}, ${stamp(src.at)} ${clock(src.at)}`)),
      h('div', { class: 'group' }, src && act('chat', '대화에서 보기', () => this.jump(x.msgId)),
        x.date && act('pen', '고치기', () => { const d = new Date(x.date.at), two = (n) => String(n).padStart(2, '0'); this.form('약속 고치기', `${this.nm('b')} 달력도 함께 바뀌어요.`, { name: Logic.planName(x), place: x.place, day: x.date.at, time: x.date.hasTime ? `${two(d.getHours())}:${two(d.getMinutes())}` : '' }, (name, date, place) => { store.amend(x, name, date, place); render(); }); }),
        x.date && x.date.at >= new Date().setHours(0, 0, 0, 0) && act('cal', '캘린더에 추가', () => this.ics(x)),
        act('trash', x.date ? '두 사람 달력에서 지우기' : '지우기', () => { const undo = store.forget(x); after?.(); this.toast('지웠어요', ['되돌리기', () => { undo(); after?.(); }]); })));
  }
  jump(id) {
    const back = S.msgs.length - S.msgs.findIndex((m) => m.id === id); if (back <= S.msgs.length && back + 20 > (this.room || 90)) { this.room = back + 40; this.seen = null; }
    this.go('chat');
    const row = this.rows.get(id); if (!row) return this.toast('원래 메시지를 찾을 수 없어요');
    row.scrollIntoView({ block: 'center' });
    move(row.firstChild, [{ transform: 'scale(1.06)' }, { transform: 'none' }]);
  }

  ics(x) {
    const p = (n) => String(n).padStart(2, '0');
    const f = (t) => { const d = new Date(t); return `${d.getFullYear()}${p(d.getMonth() + 1)}${p(d.getDate())}` + (x.date.hasTime ? `T${p(d.getHours())}${p(d.getMinutes())}00` : ''); };
    const type = x.date.hasTime ? '' : ';VALUE=DATE';
    const end = x.date.at + (x.date.hasTime ? 36e5 : 864e5);
    const body = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//ForUS//web//KO', 'BEGIN:VEVENT', `UID:${x.id}@forus`, `DTSTAMP:${new Date().toISOString().replace(/[-:]|\.\d+/g, '')}`,
      `DTSTART${type}:${f(x.date.at)}`, `DTEND${type}:${f(end)}`, 'SUMMARY:' + Logic.planName(x).replace(/[\\;,]/g, '\\$&').replace(/\n/g, '\\n'), 'END:VEVENT', 'END:VCALENDAR'].join('\r\n');
    download(new Blob([body], { type: 'text/calendar' }), 'forus.ics');
  }

  sheet(...kids) {
    const last = document.activeElement;
    this.root.querySelector('.toast')?.remove();
    const close = () => { wrap.remove(); if (last?.isConnected) last.focus({ preventScroll: true, focusVisible: false }); };
    const box = h('div', { class: 'sheet', role: 'dialog', 'aria-modal': 'true', tabIndex: -1 }, kids);
    const wrap = h('div', { class: 'sheetwrap', onclick: (e) => e.target === wrap && close(), onkeydown: (e) => e.key === 'Escape' && close() }, box);
    this.root.append(wrap); box.focus({ preventScroll: true, focusVisible: false });
    move(box, [{ transform: 'translateY(100%)' }, { transform: 'none' }], { ms: 320, easing: 'cubic-bezier(.2,.8,.2,1)' });
    close.box = box; return close;
  }
  /** 되돌릴 수 없는 일은 한 번 더 묻는다 */
  sure(title, text, yes, run) {
    const go = h('button', { class: 'btn main', onclick: async () => { go.disabled = true; try { await run(); close(); } catch { close(); this.toast('지금은 할 수 없어요. 인터넷이 끊겼을 수 있어요.'); } } }, yes);
    const close = this.sheet(h('h2', {}, title), h('p', {}, text), go, h('button', { class: 'btn', onclick: () => close() }, '취소'));
  }
  /** AI 로 보내도 되는지 묻고, 동의하면 쓸 수 있는 나이인지 확인한다 */
  consent(then) {
    const s = store.state, set = (v) => { s.ai = v; save(); };
    const end = () => { close(); render(); then?.(); }, show = (...kids) => close.box.replaceChildren(...kids);
    const young = () => { set(false); show(h('h2', {}, '만 18세부터 쓸 수 있어요'), h('p', {}, '그때까지는 AI 없이 이 기기 안에서 정리해 드려요. 다른 기능은 그대로 쓸 수 있어요.'), h('button', { class: 'btn main', onclick: end }, '확인')); };
    const age = () => {
      const ok = h('button', { class: 'btn main', disabled: true, onclick: () => {
        const d = new Date(born.value + 'T00:00:00'); d.setFullYear(d.getFullYear() + 18); s.grown = isoDay(d);
        if (!store.adult) return young(); server.call('grown').catch(() => {}); set(true); end(); // 서버가 못 들었으면 처음 쓸 때 다시 알린다
      } }, '확인'), born = h('input', { type: 'date', max: isoDay(Date.now()), oninput: () => { ok.disabled = !born.value || born.value > isoDay(Date.now()) || born.value < '1900-01-01'; } });
      show(h('h2', {}, '언제 태어났어요?'), h('p', {}, 'AI로 정리하기를 쓸 수 있는 나이인지 확인할게요. 여기에 적은 날짜는 이 기기에만 남아요.'), h('div', { class: 'group' }, this.row('태어난 날', born)), ok);
    };
    const close = this.sheet(
      h('h2', {}, 'AI로 정리할까요?'),
      h('p', {}, '선택한 메시지와 장소만 일회성 분석되며 서버 저장 및 AI 학습에 사용되지 않습니다.'),
      h('ul', { class: 'points' }, ['‘기억하기’로 고른 메시지 하나만 Google LLC(미국)의 AI로 보내요. 나머지 대화는 보내지 않아요.', '전화번호, 이메일, 비밀번호, 계좌번호, 카드번호, 주민등록번호, 상세 주소는 가리고 보내요.',
        'Google은 부정 사용을 막으려고 보낸 내용을 최대 55일 동안 보관할 수 있어요.', '동의하지 않아도 이 기기 안에서 정리해 드려요. 설정에서 언제든 바꿀 수 있어요.'].map((t) => h('li', {}, t))),
      h('button', { class: 'btn main', onclick: () => (store.adult ? (set(true), end()) : store.adult === false ? young() : age()) }, '동의하고 AI로 정리하기'),
      h('button', { class: 'btn', onclick: () => { set(false); end(); } }, 'AI 없이 정리하기'));
  }
  /** 신고. 고른 메시지가 있으면 그것 하나만 함께 보낸다 */
  flag(m) {
    let why; const ok = h('button', { class: 'btn main', disabled: true, onclick: async () => {
      ok.disabled = true;
      try { await server.sure('flag', { why, ...(m && { kind: m.photo ? 'photo' : 'text', said: m.text ?? null, said_ms: Math.round(m.at) }) }); } catch { ok.disabled = false; return this.toast('지금은 보낼 수 없어요. 잠시 뒤에 다시 해 볼까요?'); }
      close.box.replaceChildren(h('h2', {}, '신고를 받았어요'), h('p', {}, '더 얘기하고 싶지 않으면 연결을 끊을 수 있어요. 끊으면 서로 메시지를 보낼 수 없어요.'),
        ...(why === 'threat' || why === 'sexual' ? [h('p', {}, '급할 때는 경찰 112나 여성긴급전화 1366에서 도와줘요.')] : []),
        h('button', { class: 'btn main', onclick: () => close() }, '확인'), h('button', { class: 'btn', onclick: () => { close(); this.part(); } }, '연결 끊기'));
    } }, '신고하기');
    const what = !m ? '고른 이유를 운영자에게 보내요. 대화는 보내지 않아요.' : m.photo ? '고른 이유와 사진을 받은 때를 운영자에게 보내요. 사진은 보내지 않아요.' : '고른 이유와 이 메시지 하나를 운영자에게 보내요. 나머지 대화는 보내지 않아요.';
    const close = this.sheet(h('h2', {}, '어떤 점이 불편했어요?'), h('p', {}, `${what} ${this.nm('b')}에게는 알리지 않고, 90일 뒤에 지워요.`),
      h('div', { class: 'group' }, Object.entries(WHY).map(([k, t]) => this.row(t, h('input', { type: 'radio', name: 'why', onchange: () => { why = k; ok.disabled = false; } })))), ok);
  }
  part() { this.sure('연결 끊기', `${this.nm('b')}님과 주고받은 대화와 기억함이 이 기기에서 지워지고 되돌릴 수 없어요. ${this.nm('b')}님 쪽 대화는 그대로 남아요.`, '연결 끊기', () => store.unlink()); }

  /* 옆에서 밀려 들어오는 화면: 내 프로필 · 설정 · 상대 프로필 · 우리 */
  push(title, make, onclose) {
    const last = document.activeElement;
    $('.toast', this.root)?.remove();
    const body = h('div', { class: 'scroll' });
    const draw = () => { const y = body.scrollTop; body.replaceChildren(...make(draw).filter(Boolean)); body.scrollTop = y; };
    const close = async () => {
      document.activeElement?.blur?.(); onclose?.();
      if (!calm.matches) await Promise.race([move(box, [{ transform: 'none' }, { transform: 'translateX(100%)' }], { ms: 220, easing: 'cubic-bezier(.3,0,.8,.4)', fill: 'forwards' }), wait(260)]);
      box.remove(); if (last?.isConnected) last.focus({ preventScroll: true, focusVisible: false });
    };
    const box = h('div', { class: 'push', role: 'dialog', 'aria-label': title, tabIndex: -1, onkeydown: (e) => e.key === 'Escape' && close() },
      body, h('header', {}, h('button', { class: 'back', 'aria-label': '뒤로', html: ICON.back, onclick: close }), h('h2', {}, title)));
    this.root.append(box); draw(); box.focus({ preventScroll: true, focusVisible: false });
    move(box, [{ transform: 'translateX(100%)' }, { transform: 'none' }], { ms: 320, easing: 'cubic-bezier(.2,.8,.2,1)' });
  }
  swatches(after) {
    const me = P('a');
    return h('div', { class: 'swatches', role: 'radiogroup', 'aria-label': '내 색' }, Object.entries(TINTS).map(([k, [name, fill]]) =>
      h('button', { role: 'radio', 'aria-checked': String(me.tint === k), style: `--c:${fill}`, onclick: () => { me.tint = k; save(); render(); after(); } }, h('i'), name)));
  }
  row(label, control, note) { return h('label', { class: 'set' }, h('span', {}, label, note && h('small', {}, note)), control); }
  text(get, set, { after, ...props }) { return h('input', { class: 'line', autocomplete: 'off', value: get(), ...props, oninput: (e) => { set(e.target.value.trim()); save(); render(); after?.(); } }); }
  day(value, set, { after } = {}) { return h('input', { type: 'date', value, max: isoDay(Date.now()), onchange: (e) => { set(e.target.value); save(); render(); after?.(); } }); }
  me() {
    const p = P('a'); store.editing = true; // 적는 동안에는 보내지 않고, 닫을 때 한 번에 보낸다
    this.push('내 프로필', (draw) => {
      const seen = h('div', { class: 'pill' }), show = () => seen.replaceChildren(avatar('a'), h('span', {}, h('b', {}, realName('a')), p.line && h('small', {}, p.line)));
      const name = this.text(() => p.name, (v) => { if (v) p.name = v; }, { maxLength: 10, after: show, onblur: (e) => (e.target.value = p.name) });
      const next = (title, side, go) => h('button', { class: 'act leads', onclick: go }, title, h('b', {}, side), h('i', { html: ICON.next }));
      show();
      return [
        h('div', { class: 'mug' }, avatar('a')),
        h('div', { class: 'group' }, this.row('이름', name), this.row('한마디', this.text(() => p.line, (v) => (p.line = v), { maxLength: 16, placeholder: '지금 뭐 해?', after: show })), this.row('생일', this.day(p.birth, (v) => (p.birth = v)))),
        h('div', { class: 'group' }, next('지난 리포트', Logic.past(Date.now(), S.msgs).slice(0, 3).map((x) => x.name).join(', ') || '아직 없어요', () => this.past()), next('설정', '', () => this.settings(draw))),
        h('h3', {}, '내 색'), this.swatches(draw),
        h('div', { class: 'mix' }, rings(), h('p', {}, `${this.nm('b')}의 ${Logic.josa(tone('b').name, '과', '와')} 겹친 가운데가 우리 색이에요.`)),
        h('h3', {}, `${this.nm('b')} 화면에는 이렇게 보여요`), seen];
    }, () => { store.editing = false; store.commit(); });
  }
  settings(back) {
    if (store.sends) store.count();
    this.push('설정', (draw) => {
      const next = (title, side, go) => h('button', { class: 'act leads', onclick: go }, title, h('b', {}, side), h('i', { html: ICON.next })), plain = (title, go) => h('button', { class: 'act out', onclick: go }, title);
      const note = store.adult === false ? '만 18세부터 쓸 수 있어요. 지금은 이 기기 안에서 정리해요' : !store.sends ? '꺼 두면 이 기기 안에서만 정리해요' : store.left == null ? '고른 메시지만 Google AI로 보내요' : `이번 달 ${store.left}번 남았어요`;
      const ai = h('input', { type: 'checkbox', class: 'switch', role: 'switch', checked: store.sends, disabled: store.adult === false, onchange: () => { if (ai.checked) { ai.checked = false; this.consent(draw); } else { store.state.ai = false; save(); draw(); } } });
      return [
        h('div', { class: 'group' }, next('화면과 글자', SIZES[store.prefs.size + 2], () => this.looks(draw))),
        h('div', { class: 'group' }, this.row('AI로 정리하기', ai, note)),
        h('div', { class: 'group' }, !store.state.ended && plain('신고하기', () => this.flag()), h('a', { class: 'act out', href: '../terms.html', target: '_blank' }, '이용약관'), h('a', { class: 'act out', href: '../privacy.html', target: '_blank' }, '개인정보 처리방침')),
        h('div', { class: 'group' }, plain('로그아웃', () => this.sure('로그아웃', '대화는 이 기기에 남아 있어요. 다시 로그인하면 이어져요.', '로그아웃', () => store.logout())), plain('연결 끊기', () => this.part()),
          plain('계정 삭제', () => this.sure('계정 삭제', '계정과 이 기기의 대화, 기억함이 모두 지워지고 되돌릴 수 없어요.', '계정 삭제', () => store.erase()))),
        h('p', { class: 'none foot' }, navigator.standalone === false ? '사파리는 오래 열지 않은 웹의 대화를 지울 수 있어요. 홈 화면에 추가한 ForUS는 그렇게 지우지 않아요.' : '대화는 이 기기에만 있어요. 홈 화면에서 ForUS를 지우면 대화도 함께 지워져요.')];
    }, back);
  }
  looks(back) {
    this.push('화면과 글자', (draw) => {
      const name = h('b', {}, SIZES[store.prefs.size + 2]), say = (text, mine) => h('div', { class: `row first${mine ? ' mine' : ''}` }, h('div', { class: 'bubble' }, text));
      return [
        h('div', { class: 'sample', 'aria-hidden': 'true' }, say('토요일에 뭐 할까?'), say('우동 먹으러 가자', true)),
        h('div', { class: 'group' }, h('label', { class: 'set' }, h('span', {}, '대화 글자 크기', h('small', {}, '대화와 입력칸에만 적용돼요')), name),
          h('div', { class: 'slide' }, h('span', { style: 'font-size:14px' }, '가'), h('input', { type: 'range', min: -2, max: 4, step: 1, value: store.prefs.size, 'aria-label': '대화 글자 크기', oninput: (e) => { store.prefs.size = +e.target.value; name.textContent = SIZES[store.prefs.size + 2]; save(); render(); this.place(); } }), h('span', { style: 'font-size:25px' }, '가'))),
        h('div', { class: 'group' }, [['phone', '기기 설정대로'], ['light', '밝게'], ['dark', '어둡게']].map(([k, t]) => h('button', { class: 'act leads', 'aria-pressed': String(store.prefs.shade === k), onclick: () => { store.prefs.shade = k; save(); render(); draw(); } }, t, h('b', {}, ''), store.prefs.shade === k && h('i', { html: ICON.check }))))];
    }, back);
  }
  partner() {
    const p = P('b');
    this.push('', (draw) => {
      const title = h('h1'), slot = h('div'), call = () => { title.textContent = this.nm('b'); slot.replaceChildren(this.pad('b', { after: draw })); };
      call();
      const birth = p.birth && Logic.milestones(S.start, Date.now(), [{ label: 'b', date: p.birth }]).find((x) => x.label === 'b');
      return [
        h('div', { class: 'portrait' }, h('span', {}, [...realName('b')][0]), h('div', {}, title, p.line && h('p', {}, p.line))),
        h('div', { class: 'group' }, this.row('내가 부르는 이름', this.text(() => store.state.nick, (v) => (store.state.nick = v), { after: call, maxLength: 10, placeholder: realName('b') }), '나에게만 이렇게 보여요'),
          h('div', { class: 'set' }, '생일', h('b', {}, birth ? `${shortDay(birth.at)}, ${soon(birth.left)}` : '아직 적지 않았어요'))),
        slot];
    });
  }
  us() {
    this.push('우리', (draw) => [
      h('div', { class: 'together' }, avatar('b'), avatar('a')),
      h('h1', { class: 'count' }, `${dayNo().toLocaleString('ko-KR')}일째`), h('p', { class: 'under' }, `${this.nm('b')} & ${realName('a')}`),
      h('div', { class: 'group' }, this.row('사귄 날', h('input', { type: 'date', value: S.start, max: isoDay(Date.now()), onchange: (e) => { if (e.target.value && e.target.value <= isoDay(Date.now())) { store.since(e.target.value); draw(); } } }), '두 사람 화면이 함께 바뀌어요')),
      h('h3', {}, '다가오는 날'),
      h('div', { class: 'group' }, Logic.milestones(S.start, Date.now(), this.births()).map((x) => h('div', { class: 'set' }, h('span', {}, x.label, h('small', {}, dayName(x.at))), h('b', {}, soon(x.left)))))]);
  }

  /* 계절 리포트: 모양(한 장 요약 · 티켓 · 폴라로이드)과 사진을 골라 공유한다 */
  async shrink(file) { // 긴 쪽 1280px WebP
    const bmp = await createImageBitmap(file), k = Math.min(1, 1280 / Math.max(bmp.width, bmp.height)), c = h('canvas', { width: Math.round(bmp.width * k), height: Math.round(bmp.height * k) });
    c.getContext('2d').drawImage(bmp, 0, 0, c.width, c.height);
    return { img: c.toDataURL('image/webp', 0.75), w: c.width, h: c.height };
  }
  card() {
    const w = this.who, o = other(w), whole = this.season;
    let word, from, to, d, kind = 'recap', turn = 0;
    const range = (all) => { word = all ? whole.name : ''; from = all ? whole.from : new Date().setHours(0, 0, 0, 0); to = all ? whole.to : Date.now(); d = this.gather(from, to); };
    range(true);
    const show = (this.cardShow ||= { topics: true, moments: true, stats: true, quote: false });
    const c = h('canvas'), img = h('img', { alt: '' });
    const line = h('input', { class: 'text', maxLength: 40, 'aria-label': '리포트에 넣을 한 줄', placeholder: '한 줄 남기기 (선택)', oninput: () => { clearTimeout(this.lineTimer); this.lineTimer = setTimeout(paint, 250); } });
    const paint = async (reveal) => {
      const mine = ++turn, work = h('canvas'), env = kind === 'recap' && await this.scene(d, { ...whole, from, to, today: !word, safe: true, show, line: line.value.trim() });
      await Card.draw(work, kind, d, { env, word, from, now: to, show, line: line.value.trim(), names: [realName(o), realName(w)], dplus: `${dayNo()}일째`, who: w,
        back: night() ? '#1b1c20' : '#e9e9e6', ink: night() ? '#f5f5f7' : '#15161a', sub: night() ? '#a4a8b0' : '#5c616b', colors: [tone(o).wash, tone(w).wash], ours: us_().fill }, () => mine === turn && paint());
      if (mine !== turn) return;
      c.width = work.width; c.height = work.height; c.getContext('2d').drawImage(work, 0, 0);
      img.src = work.toDataURL('image/webp', 0.9); // toBlob 은 브라우저가 한가할 때까지 밀려 미리보기가 늦다
      img.alt = [d.topics.length && '많이 한 얘기: ' + d.topics.map((t) => `${t.label} ${t.n}번`).join(', '), `메시지 ${d.count}개`].filter(Boolean).join('. ');
      if (reveal !== true) return;
      if (kind !== 'polaroid') move(img, [{ clipPath: 'inset(0 0 100% 0 round 24px)', transform: 'translateY(-14px)' }, { clipPath: 'inset(0 round 24px)', transform: 'none' }], { ms: 620, easing: 'cubic-bezier(.3,.7,.2,1)' });
      else move(img, [{ filter: 'brightness(1.7) saturate(0) contrast(.5)' }, { filter: 'none' }], { ms: 1100, easing: 'ease-out' });
    };
    const kinds = [['recap', '한 장 요약'], ['ticket', '티켓'], ['polaroid', '폴라로이드']].map(([k, t]) => h('button', { onclick: () => { kind = k; sync(); paint(true); } }, t));
    const title = h('h2'), strip = h('div', { class: 'strip' }), file = h('input', { type: 'file', accept: 'image/*', hidden: true, onchange: async () => {
      if (!file.files[0]) return;
      try { const p = { id: uid(), at: to, own: true, ...(await this.shrink(file.files[0])) }, r = this.report(); r.add.unshift(p); r.first = p.id; swap(); } catch { this.toast('이 파일은 사진으로 열 수 없어요'); }
      file.value = '';
    } });
    const swap = () => { save(); render(); this.repast?.(); d = this.gather(from, to); sync(); paint(); };
    const thumbs = () => strip.replaceChildren(h('button', { class: 'plus', onclick: () => file.click() }, h('i', { html: ICON.photo }), '사진 올리기'), ...d.photos.map((p, i) => h('span', {},
      h('button', { 'aria-label': `${i + 1}번째 사진을 맨 앞에 쓰기`, 'aria-pressed': String(i === 0), onclick: () => { this.report().first = p.id; swap(); } }, pic(p.img)),
      p.own && i === 0 && h('button', { class: 'x', 'aria-label': '올린 사진 빼기', html: ICON.close, onclick: () => { const r = this.report(); r.add = r.add.filter((q) => q !== p && q.id !== p.id); r.first = null; swap(); } }))));
    const sync = () => { title.textContent = `${word || '오늘'} 리포트`; thumbs(); kinds[2].disabled = !d.photos.length; if (!d.photos.length && kind === 'polaroid') kind = 'recap'; kinds.forEach((b, i) => b.setAttribute('aria-pressed', String(kind === ['recap', 'ticket', 'polaroid'][i]))); };
    sync();
    const check = (text, checked, onchange) => h('label', {}, h('input', { type: 'checkbox', checked, onchange }), text);
    const checks = h('div', { class: 'checks' },
      check('오늘만', false, (e) => {
        range(!e.target.checked);
        if (!d.count) { e.target.checked = false; range(true); this.toast('오늘 주고받은 메시지가 없어요'); }
        sync(); paint();
      }),
      Object.entries({ topics: '많이 한 얘기', moments: '함께 보낸 날', stats: '메시지·사진 수', quote: '반응 받은 말' }).map(([k, t]) => check(t, show[k], (e) => { show[k] = e.target.checked; paint(); })));
    const share = () => this.hand(c, 'forus-report.png');
    const preview = h('button', { class: 'preview', 'aria-label': '카드 크게 보기', onclick: () => preview.parentNode.classList.toggle('big2') }, img);
    const close = this.sheet(
      h('div', { class: 'bar2' }, h('button', { class: 'round', 'aria-label': '닫기', html: ICON.close, onclick: () => close() }), title, h('span', { style: 'width:42px' })),
      preview, h('div', { class: 'looks' }, h('div', { class: 'pick', role: 'group', 'aria-label': '모양' }, kinds), strip, file), checks, line, h('button', { class: 'btn', onclick: share }, '이미지로 공유'));
    preview.parentNode.classList.add('studio');
    paint(true);
  }
  toast(text, action) {
    this.root.querySelector('.toast')?.remove();
    const t = h('div', { class: 'toast', role: 'status' }, text, action && h('button', { onclick: () => { t.remove(); action[1](); } }, action[0]));
    this.root.append(t); move(t, [{ transform: 'translateY(16px)', opacity: 0 }, { transform: 'none', opacity: 1 }]);
    setTimeout(() => t.remove(), action ? 4500 : 2600);
  }

  /* 가입 · 연결 */
  step() {
    const s = store.state;
    if (this.code) return 'outside';
    if (!s.signed) return /KAKAOTALK/i.test(navigator.userAgent) ? 'kakao' : navigator.standalone === false && !s.user && !sessionStorage.getItem('forus.here') ? 'home' : 'hello' + (localStorage.getItem('forus.secret') ? '/late' : '');
    return !P('a').name ? 'name' : 'code';
  }
  join(step) {
    const page = (...kids) => h('div', { class: 'view join' }, h('div', {}, ...kids)), title = (a, b) => h('h1', {}, a, h('br'), b), main = (text, onclick, more = '') => h('button', { class: 'btn main ' + more, onclick }, text);
    if (step === 'kakao') return page(title(/iPhone|iPad/.test(navigator.userAgent) ? '사파리로' : '브라우저로', '열어 볼까요?'), h('p', { class: 'lead' }, '카카오톡 안에서는 Google 로그인이 막혀 있어요.'), main('밖에서 열기', () => (location.href = 'kakaotalk://web/openExternal?url=' + encodeURIComponent(location.href))), h('button', { class: 'btn', onclick: () => copy(location.href, '주소를 복사했어요') }, '주소 복사'));
    if (step === 'home') return page(title('홈 화면에 두면', '앱처럼 열려요'), h('ol', { class: 'steps' }, h('li', {}, h('i', { html: ICON.share }), h('span', {}, '사파리의 공유 버튼을 눌러요', h('small', {}, '안 보이면 ··· 안에 있어요'))), h('li', {}, h('i', { html: ICON.photo.replace(/<circle.*\/>/, '<path d="M12 9v6M9 12h6"/>') }), h('span', {}, '‘홈 화면에 추가’를 골라요')), h('li', {}, rings(), h('span', {}, '홈 화면에 생긴 ForUS를 열어요'))),
      h('p', { class: 'lead' }, '사파리와 홈 화면의 ForUS는 대화를 따로 보관해요. 로그인은 홈 화면에서 연 뒤에 하면 돼요.'), h('button', { class: 'btn last', onclick: () => { sessionStorage.setItem('forus.here', '1'); render(); } }, '사파리에서 그냥 쓰기'));
    if (step === 'outside') return page(title('로그인이', '거의 끝났어요'), h('p', { class: 'lead' }, '홈 화면의 ForUS가 아닌 곳에서 열렸어요. 아래 글자를 복사해서 ForUS에 붙여 넣으면 돼요. 5분 안에 쓸 수 있어요.'), h('p', { class: 'pass' }, this.code), main('복사', () => copy(this.code, '복사했어요. 홈 화면의 ForUS를 열면 돼요')));
    if (step === 'hello') {
      const box = h('div', { class: 'ways' }), go = async (w) => { try { await server.go(w); } catch { this.toast('로그인하지 못했어요. 잠시 뒤에 다시 해 볼까요?'); } };
      const fill = (on) => box.replaceChildren(...Object.entries(WAYS).filter(([w]) => on[w]).map(([w, t]) => h('button', { class: 'btn ' + w, onclick: () => go(w) }, t + '로 계속하기')));
      fill({ google: true }); server.ways().then((on) => { if (Object.keys(WAYS).some((w) => on[w])) fill(on); }, () => {});
      const late = localStorage.getItem('forus.secret') && h('button', { class: 'link', onclick: () => this.paste() }, '로그인 창이 따로 열렸다면');
      return h('div', { class: 'view join hi' }, rings('huge'), h('div', {}, h('p', { class: 'brand' }, 'ForUS'), title('둘만의', '메신저'), h('p', { class: 'lead' }, '얘기만 하면 돼요.', h('br'), '취향과 약속은 알아서 모아 둘게요.'), box, late,
        h('p', { class: 'fine' }, '계속하면 ', h('a', { href: '../terms.html', target: '_blank' }, '이용약관'), '에 동의하는 것으로 봐요')));
    }
    if (step === 'name') {
      const me = P('a'), name = h('input', { class: 'text', maxLength: 10, 'aria-label': '이름', placeholder: '이름', autocomplete: 'off', oninput: () => (next.disabled = !name.value.trim()), onkeydown: (e) => e.key === 'Enter' && !e.isComposing && next.click() });
      const next = h('button', { class: 'btn main', disabled: true, onclick: () => { if (name.value.trim()) { me.name = name.value.trim(); store.commit(); } } }, '다음');
      const pick = () => this.swatches(() => { const s = pick(); $('.swatches', this.alt).replaceWith(s); $('[aria-checked="true"]', s).focus(); });
      return page(title('이름과 색을', '정해 볼까요?'), h('p', { class: 'lead' }, '고른 색이 내 말풍선이 돼요.'), name, pick(), next);
    }
    const err = h('p', { class: 'err', role: 'alert' }), cells = Array.from({ length: 6 }, () => h('span')), mine = h('div', { class: 'mycode' }), acts = h('div', { class: 'acts' });
    const SAY = { not_found: '코드가 맞지 않아요. 상대 화면에 있는 숫자 6개를 넣으면 돼요.', own: '내 코드예요. 상대에게 받은 코드를 넣으면 돼요.', too_many: '여러 번 틀렸어요. 한 시간 뒤에 다시 넣을 수 있어요.', already_linked: '이미 연결됐어요. 곧 대화가 열려요.' };
    const field = h('input', { inputMode: 'numeric', maxLength: 6, autocomplete: 'one-time-code', 'aria-label': '받은 코드 6자리', oninput: async () => {
      field.value = field.value.replace(/\D/g, ''); err.textContent = ''; mark(); if (field.value.length < 6) return;
      field.disabled = true; try { await store.accept(field.value); } catch (e) { err.textContent = SAY[e.message] ?? '연결하지 못했어요. 인터넷이 끊겼을 수 있어요.'; field.value = ''; mark(); } field.disabled = false;
    } });
    const mark = () => cells.forEach((c, i) => { c.textContent = field.value[i] || ''; c.classList.toggle('on', i === Math.min(5, field.value.length)); });
    const show = (code) => {
      mine.setAttribute('aria-label', code ? '내 초대 코드 ' + code : '코드를 만드는 중'); mine.replaceChildren(...[...(code ?? '······')].map((n) => h('span', {}, n))); if (!code) return;
      const link = `${location.origin}${location.pathname}#${code}`, text = `ForUS에서 둘만의 대화를 시작해요. 초대 코드는 ${code}`;
      acts.replaceChildren(navigator.share ? h('button', { class: 'mini', onclick: () => navigator.share({ text, url: link }).catch(() => {}) }, '초대 링크 보내기') : '', h('button', { class: 'mini soft', onclick: () => copy(navigator.share ? code : `${text}\n${link}`, navigator.share ? '코드를 복사했어요' : '초대 글을 복사했어요') }, navigator.share ? '코드 복사' : '초대 글 복사'));
    };
    const ask = async () => { try { show(await server.call('invite')); } catch { if (mine.isConnected) setTimeout(ask, 4000); } };
    show(); mark(); setTimeout(ask);
    const got = localStorage.getItem('forus.invite');
    if (got) setTimeout(() => { localStorage.removeItem('forus.invite'); const close = this.sheet(h('h2', {}, '받은 코드로 연결할까요?'), h('p', {}, `초대 코드 ${got}`), h('button', { class: 'btn main', onclick: () => { close(); field.value = got; field.dispatchEvent(new Event('input')); } }, '연결하기'), h('button', { class: 'btn', onclick: () => close() }, '취소')); }, 400);
    return page(title('연인에게 보낼', '초대 코드예요'), mine, acts, h('p', { class: 'ask' }, '코드를 받았다면'), h('div', { class: 'cells' }, cells, field), err);
  }
  /** 밖에서 열린 로그인 창에 적힌 글자를 받아서 로그인을 마친다 */
  paste() {
    const box = h('input', { class: 'line', autocomplete: 'off', placeholder: '붙여넣기' });
    const close = this.sheet(h('h2', {}, '로그인 창에서 복사한 글자를 넣어 볼까요?'), h('div', { class: 'group' }, this.row('글자', box)), h('button', { class: 'btn main', onclick: async () => {
      const code = box.value.trim(); if (!code) return;
      try { const user = await server.finish(code); close(); await store.entered(user); } catch { this.toast('로그인하지 못했어요. 처음부터 다시 해 볼까요?'); }
    } }, '로그인'));
  }
}

function download(blob, name) {
  const a = h('a', { href: URL.createObjectURL(blob), download: name }); a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 2000);
}

/* ── 전체 ───────────────────────────────────────── */
const app = new App();
function render() { app.render(); }
app.watch();

// 자판이 올라오면 보이는 만큼만 쓴다. 사파리는 자판이 떠도 화면 크기를 그대로 알려 준다
const eye = window.visualViewport, whole = $('.stage');
const fit = () => { if (!eye || eye.scale > 1.01) return; whole.style.setProperty('--vh', eye.height + 'px'); whole.style.setProperty('--vt', eye.offsetTop + 'px'); whole.classList.toggle('keys', touch.matches && innerHeight - eye.height > 120); };
eye?.addEventListener('resize', fit); eye?.addEventListener('scroll', fit); fit();
dim.addEventListener('change', render);

// 화면이 보이는 동안 주고받는다. 돌아왔을 때는 처음부터 다시 이어서, 잠든 사이에 끊긴 줄을 붙들고 있지 않는다
let rest;
const wake = () => { clearTimeout(rest); if (document.visibilityState === 'visible') { store.stop?.(); store.run(); render(); } else rest = setTimeout(() => store.stop?.(), 3e5); };

// 두 창에서 함께 쓰면 한쪽이 받은 말을 다른 쪽이 모른다. 나중에 연 창만 쓴다
const alone = () => new Promise((yes) => {
  if (!navigator.locks) return yes();
  navigator.locks.request('forus', { steal: true }, () => { yes(); return new Promise(() => {}); }).catch(() => {
    store.stop?.(); document.removeEventListener('visibilitychange', wake);
    whole.replaceChildren(h('div', { class: 'away' }, h('p', {}, '다른 창에서 ForUS를 열었어요'), h('button', { class: 'btn main', onclick: () => location.reload() }, '이 창에서 보기')));
  });
});

(async () => {
  const invited = /^#(\d{6})$/.exec(location.hash)?.[1]; if (invited) localStorage.setItem('forus.invite', invited); // 로그인을 다녀오면 주소의 코드가 사라진다
  await alone();
  try { await store.load(); } catch { $('.phone').replaceChildren(h('p', { class: 'none', style: 'padding:120px 24px' }, '이 브라우저에서는 대화를 저장할 수 없어요. 사생활 보호 창이라면 보통 창에서 열어 볼까요?')); return; }
  navigator.storage?.persist?.().catch?.(() => {});
  let user = null, bad;
  try { user = await server.back(); } catch (e) { if (e.code) app.code = e.code; else bad = true; }
  if (!server.session && store.state.signed) { store.state.signed = false; await save(); }
  render(); document.addEventListener('visibilitychange', wake); wake();
  if (user) await store.entered(user).catch(() => {});
  if (bad) app.toast('로그인하지 못했어요. 잠시 뒤에 다시 해 볼까요?');
  whole.dataset.on = '1';
  if ('serviceWorker' in navigator && !document.documentElement.dataset.bare) navigator.serviceWorker.register('sw.js').catch(() => {});
})();
