const $ = (s, r = document) => r.querySelector(s);
const stage = $('.stage');
const COLORS = Logic.COLORS;
const P = (w) => S.prof[w]; // 프로필: 이름, 색, 사진, 한마디, 생일, 내가 부르는 이름
const realName = (w) => P(w).name || (w === 'a' ? '첫 번째' : '두 번째');
const couple = () => `${realName('a')} & ${realName('b')}`;
const other = (w) => (w === 'a' ? 'b' : 'a');
const PLACES = { plan: ['달력', '약속, 기념일, 그날 사진'], memo: ['메모장', '좋아하는 거, 가고 싶은 곳'] }; // 기억함의 두 곳. 날짜가 있으면 달력, 없으면 메모장
const CHIP = { taste: '메모장에 적기', wish: '메모장에 적기', plan: '약속으로 기억하기' };
const EMOJI = ['❤️', '👍', '😂', '😮', '😢'];
const FREE_LIMIT = 30;
const uid = () => Math.random().toString(36).slice(2, 10);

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
const SIGNAL = '<svg viewBox="0 0 66 14" aria-hidden="true"><rect y="9" width="3" height="4.500" rx="1"/><rect x="4.700" y="6.500" width="3" height="7" rx="1"/><rect x="9.400" y="3.700" width="3" height="9.800" rx="1"/><rect x="14.100" y=".8" width="3" height="12.700" rx="1"/><path d="M29 2.800c2.600 0 5 1 6.800 2.700l-1.500 1.600A7.700 7.700 0 0 0 29 5a7.700 7.700 0 0 0-5.300 2.100l-1.500-1.600A9.900 9.900 0 0 1 29 2.800zm0 4.100c1.500 0 2.900.6 3.900 1.500l-1.500 1.600a3.500 3.500 0 0 0-4.800 0l-1.500-1.600c1-.9 2.400-1.500 3.900-1.500zm0 4c.5 0 1 .2 1.400.5L29 13l-1.400-1.600c.4-.3.9-.5 1.400-.5z"/><rect x="41.500" y="1.500" width="20.500" height="11" rx="3.400" fill="none" stroke="currentColor" opacity=".45"/><rect x="43" y="3" width="15" height="8" rx="2.100"/><path d="M63.200 5.200v3.600c.9-.3 1.400-1 1.400-1.800s-.5-1.500-1.400-1.800z" opacity=".5"/></svg>';
// 예시용 사진(Unsplash). 얼굴이 보이지 않는 뒷모습과 풍경만 골랐다.
const FACE = {
  a: Card.shot('1658133775436-38e66b036da0', 480, 480, '&crop=focalpoint&fp-x=.5&fp-y=.74&fp-z=1.8'),
  b: Card.shot('1796319326309-936736ccf6a8', 480, 480, '&crop=focalpoint&fp-x=.32&fp-y=.36&fp-z=1.9'),
};
const WALL = {
  lock: Card.shot('1723036806683-b87b420fba14', 800, 1700),
  home: Card.shot('1558418294-9da149757efe', 800, 1700),
};
function pic(src, alt = '', props = {}) {
  return h('img', { crossOrigin: 'anonymous', draggable: false, alt, ...props, src, onerror: (e) => {
    const f = !e.target._late && Card.fallback(src); e.target._late = true;
    if (f) e.target.src = f; else if (!alt) e.target.remove(); // 장식 사진은 없으면 뒤의 색만 보인다
  } });
}
const avatar = (w) => h('span', { class: 'av', style: `background:${COLORS[P(w).color][1]}` }, P(w).name[0] || '', P(w).photo && pic(P(w).photo));
// 두 사람의 색이 겹치면 우리 색이 된다. 로고, 가입 화면, 우리 화면에서 같은 그림을 쓴다.
const rings = (cls = '') => h('div', { class: 'rings ' + cls, 'aria-hidden': 'true', html: '<svg viewBox="0 0 160 100"><circle class="r1" cx="50" cy="50" r="50"/><circle class="r2" cx="110" cy="50" r="50"/><path class="r3" d="M80 10A50 50 0 0 1 80 90A50 50 0 0 1 80 10"/></svg>' });

/* ── 상태 ───────────────────────────────────────── */
const KEY = 'forus-prototype-5', TUNE_KEY = 'forus-prototype-1-tune';
const isoDay = (t) => { const d = new Date(t); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };
const person = (name, color, photo = '', line = '', birth = '', login = '') => ({ name, color, photo, line, birth, login, nick: '', peek: true });
function blank() {
  return { prof: { a: person('', 'apricot'), b: person('', 'lilac') }, linked: false, code: null, signed: { a: false, b: false }, start: isoDay(Date.now()), msgs: [], mems: [], ai: { a: null, b: null }, used: { a: 0, b: 0 } };
}
function seeded() {
  const now = Date.now(), s = blank();
  s.prof = { a: person('지우', 'apricot', FACE.a, '붕어빵 먹고 싶다', '1998-04-09', 'Apple'), b: person('민호', 'lilac', FACE.b, '오늘은 칼퇴', '1997-01-23', '카카오') };
  s.linked = true; s.signed = { a: true, b: true }; s.start = isoDay(now - 284 * 864e5); s.ai = { a: true, b: true }; s.used = { a: 3, b: 3 };
  const at = (ago, hm) => { const d = new Date(now); d.setDate(d.getDate() - ago); d.setHours(...hm.split(':').map(Number), 0, 0); return d.getTime(); };
  const say = (from, t, text, react, img) => { const m = { id: uid(), from, at: t, status: 'read', react: react || {}, ...(img || { text }) }; s.msgs.push(m); return m; };
  const love = (w) => ({ [w]: '❤️' });
  say('b', at(6, '18:10'), '오늘 야근 확정'); say('a', at(6, '18:12'), '헐 저녁은 먹고 해'); say('b', at(6, '18:20'), '회사 밑에서 김밥 먹었어'); say('a', at(6, '18:21'), 'ㅋㅋㅋ 또 김밥');
  say('a', at(5, '21:30'), '그 드라마 새 시즌 나왔어'); say('b', at(5, '21:33'), '치킨 시켜 놓고 같이 보자'); say('a', at(5, '21:34'), 'ㅋㅋㅋㅋ 당연하지');
  const river = say('a', at(5, '22:40'), '내일 5시에 한강 야경 보러 갈까?'); say('b', at(5, '22:41'), '좋아 따뜻하게 입고 와');
  say('b', at(4, '16:20'), '나 출발했어'); say('a', at(4, '16:21'), '나도 지하철 탔어'); say('a', at(4, '17:12'), '', love('b'), Card.PHOTOS.dusk); say('b', at(4, '18:40'), '', { a: '❤️', b: '❤️' }, Card.PHOTOS.river);
  say('b', at(4, '18:52'), '라면 먹으러 가자'); say('a', at(4, '22:31'), '집 도착! 오늘 진짜 좋았어', love('b')); say('b', at(4, '22:33'), '나도. 벌써 보고 싶다');
  say('a', at(3, '15:10'), '회의가 끝나질 않아'); say('b', at(3, '15:14'), '퇴근하고 커피 사 줄게'); say('a', at(3, '15:15'), 'ㅋㅋㅋ 딱 기다려');
  const udon = say('b', at(2, '13:00'), '내일 저녁 7시에 우동 먹으러 가자'); say('a', at(2, '13:04'), '우동 좋지');
  say('a', at(1, '00:48'), '잠이 안 와'); say('b', at(1, '00:52'), '나도 영화 보다가 이 시간이네');
  say('a', at(1, '19:24'), '', love('b'), Card.PHOTOS.udon); say('b', at(1, '19:30'), '국물 미쳤다'); say('a', at(1, '19:31'), '여기 맛집 인정');
  const cafe = say('b', at(1, '21:50'), '다음엔 성수에 새로 생긴 카페 가보고 싶다'); say('a', at(1, '21:52'), '고생했어 푹 자', love('b'));
  const ago = (min) => now - min * 6e4;
  say('a', ago(95), '점심에 후식으로 복숭아 나왔는데 못 먹었어'); const peach = say('a', ago(94), '나 복숭아 알레르기 있잖아'); say('b', ago(90), '아 맞다 기억할게');
  say('b', ago(22), '토요일 7시에 성수역에서 볼까?'); say('a', ago(20), '좋아');
  Sample(s, now, s.msgs[0].at, uid); s.msgs.sort((p, q) => p.at - q.at);
  for (const m of [river, udon]) s.mems.push({ id: uid(), owner: m.from, msgId: m.id, at: m.at, ...Logic.extract(m.text, m.at) });
  const jot = (owner, about, lists) => Object.entries(lists).forEach(([list, xs]) => xs.forEach((x) => s.mems.push({ id: uid(), owner, about, list, category: 'taste', at: now, n: s.mems.length, ...(x.text ? { msgId: x.id, title: Logic.note(x.text).title } : { title: x }) })));
  jot('a', 'b', { '좋아하는 거': ['산미 없는 커피', '참치김밥', '밤에 드라이브'], '못 먹는 거': ['고수', '매운 거 (불닭부터)'], '가고 싶은 곳': [cafe, '강릉 겨울 바다'] });
  jot('a', 'a', { '갖고 싶은 거': ['필름 카메라'] });
  jot('b', 'a', { '좋아하는 거': ['붕어빵은 슈크림', '비 오는 날 영화', '야경'], '못 먹는 거': [peach, '번데기'], '갖고 싶은 거': ['필름 카메라'] });
  return s;
}
let S;
try { S = JSON.parse(localStorage.getItem(KEY)) || seeded(); } catch { S = seeded(); }
S.msgs.forEach((m) => { if (m.status === 'sent') m.status = 'delivered'; });
{ const old = S.msgs.find((m) => m.text === '오늘 야근 확정'); if (old && !S.msgs.some((m) => m.at < old.at - 40 * 864e5)) Sample(S, Date.now(), Math.min(old.at, S.msgs[0].at), uid); } // 예전에 저장된 예시 대화에도 지난 계절을 붙인다
S.mems = S.mems.filter((x) => x.title); // 적다 만 빈 줄은 남기지 않는다
// 약속은 둘이 함께 본다. 예전에 각자 기억해 둔 같은 말은 하나로 합친다.
S.mems = S.mems.filter((x, i, all) => x.category !== 'plan' || !x.msgId || all.findIndex((y) => y.category === 'plan' && y.msgId === x.msgId) === i);
let saveFailed = false;
function save() {
  try { localStorage.setItem(KEY, JSON.stringify(S)); saveFailed = false; }
  catch { if (!saveFailed) phones.a.toast('브라우저 저장 공간이 차서 새로고침하면 최근 내용이 사라져요'); saveFailed = true; }
}
const tune = { theme: 'light', speed: 1, response: 0.32, damping: 0.78 };
try { Object.assign(tune, JSON.parse(localStorage.getItem(TUNE_KEY))); } catch {}
tune.news ||= Logic.seasons(Date.now())[2].key; // 계절 중간에도 배너를 볼 수 있게, 막 끝난 계절로 맞춰 둔다. 실제 앱은 'date' 만 쓴다

/* ── 모션 ───────────────────────────────────────── */
const calm = matchMedia('(prefers-reduced-motion: reduce)');
function move(el, frames, opt = {}) {
  if (calm.matches) return Promise.resolve();
  const sp = Logic.spring(tune.response, tune.damping);
  return el.animate(frames, { duration: (opt.ms || sp.duration) / tune.speed, easing: opt.easing || sp.easing, fill: opt.fill || 'none' }).finished.catch(() => {});
}
const wait = (ms) => new Promise((r) => setTimeout(r, ms / tune.speed));

const clock = (t) => new Date(t).toLocaleTimeString('ko-KR', { hour: 'numeric', minute: '2-digit' });
const dayName = (t) => new Date(t).toLocaleDateString('ko-KR', { month: 'long', day: 'numeric', weekday: 'long' });
const dayNo = (t = Date.now()) => Logic.dday(S.start, t);
const soon = (n) => (n ? `${n}일 남음` : '오늘');
const stamp = (t) => {
  const days = Math.round((new Date().setHours(0, 0, 0, 0) - new Date(t).setHours(0, 0, 0, 0)) / 864e5);
  return days === 0 ? '오늘' : days === 1 ? '어제' : days < 7 ? new Date(t).toLocaleDateString('ko-KR', { weekday: 'long' }) : dayName(t);
};
const dayTitle = (t) => { const d = stamp(t); return (d === '오늘' || d === '어제' ? d + ', ' : '') + dayName(t); };
const shortDay = (t) => new Date(t).toLocaleDateString('ko-KR', { month: 'long', day: 'numeric' });
const sameDay = (p, q) => new Date(p).toDateString() === new Date(q).toDateString();
const whenText = (d) => new Date(d.at).toLocaleDateString('ko-KR', { month: 'long', day: 'numeric', weekday: 'short' }) + (d.hasTime ? ' ' + clock(d.at) : '');
const dplus = () => 'D+' + Logic.dday(S.start, Date.now()).toLocaleString('ko-KR');

/* ── 휴대폰 한 대 ───────────────────────────────── */
class Phone {
  constructor(who) {
    this.who = who; this.root = $('#phone-' + who);
    this.screen = 'app'; this.tab = 'chat'; this.filter = 'plan'; this.unseen = false; this.picked = this.look = null; // 달력에서 고른 날, 보고 있는 달
    this.rows = new Map(); this.seen = null;
    this.build();
  }
  rect(el) { const r = el.getBoundingClientRect(), p = this.root.getBoundingClientRect(), k = p.width / this.root.offsetWidth || 1; return { x: (r.left - p.left) / k, y: (r.top - p.top) / k, w: r.width / k, h: r.height / k }; }
  nm(w) { return (w !== this.who && P(this.who).nick) || realName(w); } // 상대는 내가 정한 이름으로 부른다

  build() {
    this.input = h('input', { 'aria-label': '메시지 입력', autocomplete: 'off', enterKeyHint: 'send',
      oninput: () => (this.sendBtn.disabled = !this.input.value.trim()),
      onkeydown: (e) => { if (e.key === 'Enter' && !e.isComposing) { e.preventDefault(); this.send(); } } });
    this.sendBtn = h('button', { class: 'send', disabled: true, onpointerdown: (e) => e.preventDefault(), onclick: () => this.send() }, '보내기');
    this.file = h('input', { type: 'file', accept: 'image/*', hidden: true, onchange: () => { this.photo(this.file.files[0]); this.file.value = ''; } });
    this.list = h('div', { class: 'scroll chatlist', role: 'log', 'aria-label': '대화' });
    this.chatPage = h('div', { class: 'page' }, this.list, h('div', { class: 'dock' },
      h('div', { class: 'field' }, h('button', { class: 'icon', 'aria-label': '사진 보내기', html: ICON.photo, onclick: () => this.file.click() }), this.file, this.input, this.sendBtn)));
    this.memPage = h('div', { class: 'page' });
    const tab = (id, label) => h('button', { role: 'tab', onclick: () => this.go(id) }, label);
    this.tabChat = tab('chat', '채팅'); this.tabMem = tab('mem', '기억함');
    this.dot = h('i', { class: 'dot', role: 'img', 'aria-label': '새 소식 있음' }); this.tabMem.append(this.dot);
    this.meBtn = h('button', { class: 'mebtn', 'aria-label': '내 프로필', onclick: () => this.me() });
    this.band = h('div', { class: 'band' });
    this.app = h('div', { class: 'view' }, this.chatPage, this.memPage, h('header', { class: 'head' },
      h('div', { class: 'headrow' }, h('div', { class: 'tabs', role: 'tablist' }, this.tabChat, this.tabMem), this.meBtn), this.band));
    this.alt = h('div');
    this.clock = h('b');
    this.root.append(this.app, this.alt, h('div', { class: 'status', 'aria-hidden': 'true' }, this.clock, h('span', { html: SIGNAL })));
    this.press();
  }

  go(tab) { this.root.querySelectorAll('.push').forEach((e) => e.remove()); this.tab = tab; if (tab === 'mem') this.unseen = false; render(); if (tab === 'chat') this.bottom(); }
  // 가려져 있던 채팅은 크기를 잴 수 없다. 다시 보이거나 글꼴이 늦게 오면 시간 자리를 새로 잡는다
  watch() {
    let was = 0;
    this.list.addEventListener('scroll', () => { if (this.more && this.list.scrollTop < 240) { this.room += 90; this.renderChat(true); } }, { passive: true });
    new ResizeObserver(() => { const now = this.list.clientHeight; if (now) { this.place(); if (!was) this.bottom(); } was = now; }).observe(this.list);
    document.fonts.addEventListener('loadingdone', () => this.place());
  }
  bottom() { this.list.scrollTop = this.list.scrollHeight; }

  render() {
    const w = this.who, o = other(w), joined = S.linked && S.signed[w];
    for (const [k, who] of [['mine', w], ['yours', o]]) { const [, fill, deep] = COLORS[P(who).color]; this.root.style.setProperty('--' + k, fill); this.root.style.setProperty(`--${k}-deep`, deep); }
    this.root.setAttribute('aria-label', P(w).name ? `${P(w).name}의 휴대폰` : '휴대폰');
    const showApp = joined && this.screen === 'app';
    this.app.hidden = !showApp;
    this.root.classList.toggle('photo', joined && !showApp);
    const d = new Date(); this.clock.textContent = joined && this.screen === 'lock' ? '' : `${d.getHours()}:${String(d.getMinutes()).padStart(2, '0')}`;
    // 내용이 그대로면 다시 만들지 않는다. 입력하던 글자가 지워지거나 사진이 깜빡이지 않게 한다.
    const altKey = showApp ? '' : !joined ? JSON.stringify(['join', S.signed[w], S.code, this.named()]) : JSON.stringify([this.screen, S.prof, S.start, this.lastFrom(), this.nextPlan(), S.msgs.filter((m) => m.img).length, d.toTimeString().slice(0, 5)]);
    if (altKey !== this.altKey) this.alt.replaceChildren(...(showApp ? [] : [!joined ? this.join() : this.screen === 'home' ? this.homeView() : this.lockView()]));
    this.altKey = altKey;
    if (!showApp) return;
    this.renderHead();
    this.chatPage.hidden = this.tab !== 'chat'; this.memPage.hidden = this.tab !== 'mem';
    this.tabChat.setAttribute('aria-selected', this.tab === 'chat'); this.tabMem.setAttribute('aria-selected', this.tab === 'mem');
    const x = this.news(), fresh = x && S.saw?.[this.who] !== x.id;
    if (fresh && this.tab === 'mem') { (S.saw ||= {})[this.who] = x.id; save(); } // 배너를 봤으면 점은 다시 켜지 않는다
    this.dot.hidden = this.tab === 'mem' || !(this.unseen || fresh);
    if (this.tab === 'chat') this.renderChat(); else this.renderMem();
  }
  births() { return ['a', 'b'].map((w) => ({ label: (w === this.who ? '내' : this.nm(w)) + ' 생일', date: P(w).birth })); }
  // 위쪽 띠: 왼쪽은 상대, 오른쪽은 우리. 두 색이 겹친 자리가 우리 색이다.
  renderHead() {
    const w = this.who, o = other(w), plan = this.nextPlan(), next = Logic.milestones(S.start, Date.now(), this.births())[0];
    const key = JSON.stringify([S.prof, S.start, plan, next]);
    if (key === this.headKey) return;
    this.headKey = key;
    this.input.placeholder = `${this.nm(o)}에게`;
    this.meBtn.replaceChildren(avatar(w));
    this.band.replaceChildren(
      h('button', { class: 'you', 'aria-label': `${this.nm(o)} 프로필`, onclick: () => this.partner() }, avatar(o), h('span', {}, h('b', {}, this.nm(o)), P(o).line && h('small', {}, P(o).line))),
      h('button', { class: 'we', 'aria-label': `우리, ${dayNo()}일째`, onclick: () => this.us() }, h('b', {}, `${dayNo()}일째`),
        h('small', {}, plan ? `${plan.date.at - new Date().setHours(0, 0, 0, 0) < 7 * 864e5 ? new Date(plan.date.at).toLocaleDateString('ko-KR', { weekday: 'long' }) : shortDay(plan.date.at)} ${Logic.planName(plan)}` : next.left ? `${next.label}까지 ${next.left}일` : `오늘 ${next.label}`)),
      h('i', { class: 'lens', 'aria-hidden': 'true', html: '<svg viewBox="0 0 26 58"><path d="M13 4.800A29 29 0 0 1 13 53.200A29 29 0 0 1 13 4.800"/></svg>' }));
  }

  renderChat(older) {
    const all = S.msgs.filter((m) => m.from === this.who || m.status !== 'sent'), msgs = all.slice(-(this.room ||= 90)); // 최근 것만 그리고, 위로 올리면 더 불러온다
    this.more = all.length > msgs.length;
    const first = this.seen === null, fresh = [];
    const nodes = [], ids = new Set();
    // 제안은 가장 최근 것 하나만 보여 준다. 나머지는 꾹 눌러서 기억한다.
    const kept = (m) => this.mems().some((x) => x.msgId === m.id);
    const hint = S.ai[this.who] === false ? null : msgs.slice(-12).filter((m) => { const k = m.text && Logic.detect(m.text, m.at); return k && !kept(m) && (m.from !== this.who || k === 'plan'); }).at(-1);
    const lastMine = msgs.filter((m) => m.from === this.who).at(-1);
    msgs.forEach((m, i) => {
      const prev = msgs[i - 1], next = msgs[i + 1];
      const newDay = !prev || !sameDay(prev.at, m.at);
      if (newDay) nodes.push(h('div', { class: 'stamp' }, dayNo(m.at) > 0 && h('b', {}, `${dayNo(m.at)}일째`), h('span', {}, dayTitle(m.at))));
      let row = this.rows.get(m.id);
      if (!row) { row = this.makeRow(m); this.rows.set(m.id, row); if (!first && !older) fresh.push(m); }
      const up = !newDay && prev.from === m.from && m.at - prev.at < 3e5, last = !next || next.from !== m.from || clock(next.at) !== clock(m.at) || !sameDay(next.at, m.at);
      const reacts = Object.entries(m.react || {}).filter(([, e]) => e), saved = kept(m);
      row.className = `row${m.from === this.who ? ' mine' : ''}${up ? '' : ' first'}${!newDay && m.at - prev.at > 72e5 ? ' far' : ''}${m.img ? ' shot' : ''}${reacts.length ? ' reacted' : ''}`;
      const bubble = row.firstChild, extra = [];
      if (saved || last) extra.push(h('span', { class: 'side' }, saved && h('i', { role: 'img', 'aria-label': '기억함에 있음', title: '기억함에 있음' }, '✦'), last && clock(m.at)));
      if (reacts.length) extra.push(h('span', { class: 'react' }, reacts.map(([w, e]) => h('i', { role: 'img', 'aria-label': `${this.nm(w)} 반응 ${e}`, style: `background:${COLORS[P(w).color][1]}` }, e))));
      if (m === hint) extra.push(h('button', { class: 'chip', onclick: () => this.remember(m, bubble) }, h('i', {}, '✦'), CHIP[Logic.detect(m.text, m.at)]));
      if (m === lastMine && m.status !== 'sent') extra.push(h('div', { class: 'meta' }, m.status === 'read' && avatar(other(this.who)), m.status === 'read' ? '읽음' : '전달됨'));
      row.replaceChildren(bubble, ...extra);
      nodes.push(row); ids.add(m.id);
    });
    for (const id of this.rows.keys()) if (!ids.has(id)) this.rows.delete(id);
    const atEnd = this.list.scrollHeight - this.list.scrollTop - this.list.clientHeight < 80;
    const top = this.list.scrollTop, tall = this.list.scrollHeight;
    this.list.replaceChildren(...(nodes.length ? nodes : [h('div', { class: 'hello' }, rings(), h('b', {}, `${Logic.josa(this.nm(other(this.who)), '과', '와')} 연결됐어요`), h('p', {}, '첫 메시지를 보내 보세요.'))]));
    this.place();
    if (older) this.list.scrollTop = top + this.list.scrollHeight - tall; else if (first || atEnd || fresh.length) this.bottom(); else this.list.scrollTop = top;
    this.seen = true;
    for (const m of fresh) if (m.from !== this.who) move(this.rows.get(m.id), [{ transform: 'translateY(24px)', opacity: 0 }, { transform: 'none', opacity: 1 }]);
  }

  place() {
    for (const m of S.msgs) { // 시간은 말풍선 옆에, 반응은 말풍선 아래쪽 안쪽 모서리에 놓는다
      const r = this.rows.get(m.id), b = r?.firstChild; if (!b?.offsetWidth) continue;
      const edge = m.from === this.who ? 'right' : 'left';
      const side = $('.side', r), tag = $('.react', r);
      if (side && !m.img) { side.style[edge] = b.offsetWidth + 7 + 'px'; side.style.top = b.offsetHeight - 21 + 'px'; }
      if (side && m.img) { side.style[edge] = '14px'; side.style.top = b.offsetHeight - 32 + 'px'; }
      if (tag) { tag.style[edge] = Math.max(8, b.offsetWidth - tag.offsetWidth - 12) + 'px'; tag.style.top = b.offsetHeight - 9 + 'px'; }
    }
  }

  makeRow(m) {
    const b = h('div', { class: 'bubble' + (m.img ? ' photo' : ''), tabIndex: 0 }, m.img ? pic(m.img, '주고받은 사진', { style: `aspect-ratio:${m.w || 1}/${m.h || 1}` }) : m.text);
    b.dataset.id = m.id;
    return h('div', {}, b);
  }

  /* 전송: 입력창의 글자가 그대로 말풍선이 되어 솟아오른다 */
  send() {
    const text = this.input.value.trim();
    if (!text) return;
    const from = this.rect(this.input);
    this.input.value = ''; this.sendBtn.disabled = true;
    this.launch({ text }, from);
  }
  async shrink(file) { // 긴 쪽 1280px WebP
    const bmp = await createImageBitmap(file), k = Math.min(1, 1280 / Math.max(bmp.width, bmp.height)), c = h('canvas', { width: Math.round(bmp.width * k), height: Math.round(bmp.height * k) });
    c.getContext('2d').drawImage(bmp, 0, 0, c.width, c.height);
    return { img: c.toDataURL('image/webp', 0.75), w: c.width, h: c.height };
  }
  async photo(file) {
    if (!file) return;
    try {
      const p = await this.shrink(file), pre = new Image(); pre.src = p.img; await pre.decode();
      this.launch(p, this.rect(this.input));
    } catch { this.toast('이 파일은 사진으로 열 수 없어요'); }
  }
  launch(body, from) {
    const m = { id: uid(), from: this.who, at: Date.now(), status: 'sent', react: {}, ...body };
    const before = new Map([...this.rows].map(([id, r]) => [id, r.offsetTop - this.list.scrollTop]));
    S.msgs.push(m); save(); render();
    navigator.vibrate?.(8);
    const row = this.rows.get(m.id), bubble = row.firstChild, to = this.rect(bubble);
    if (!calm.matches) {
      const clone = bubble.cloneNode(true);
      clone.className += ' fly own'; clone.removeAttribute('tabindex'); clone.style.borderRadius = getComputedStyle(bubble).borderRadius;
      Object.assign(clone.style, { left: to.x + 'px', top: to.y + 'px', width: to.w + 0.5 + 'px' });
      this.root.append(clone); bubble.style.visibility = 'hidden';
      const late = [...row.children].slice(1); late.forEach((e) => (e.style.visibility = 'hidden')); // 제안·읽음은 말풍선이 도착한 뒤에
      const css = getComputedStyle(this.root), dx = from.x - to.x, dy = from.y + from.h / 2 - (to.y + to.h / 2);
      if (!m.img) clone.animate([{ background: css.getPropertyValue('--field'), color: css.getPropertyValue('--ink') }, { background: css.getPropertyValue('--mine'), color: css.getPropertyValue('--on') }], { duration: 70 / tune.speed });
      move(clone, m.img
        ? [{ transform: `translate(${dx * 0.3}px, ${to.h * 0.6}px) scale(.6)`, opacity: 0 }, { transform: 'none', opacity: 1 }]
        : [{ transform: `translate(${dx}px, ${dy}px)` }, { transform: 'none' }])
        .then(() => { clone.remove(); bubble.style.visibility = ''; late.forEach((e) => (e.style.visibility = '')); });
      for (const el of this.list.children) { // 날짜 줄은 바로 아래 말풍선과 함께 움직인다
        const r = el.classList.contains('stamp') ? el.nextElementSibling : el, y = before.get(r?.firstChild?.dataset?.id);
        const d = y === undefined ? 0 : y - r.offsetTop + this.list.scrollTop;
        if (Math.abs(d) > 1 && Math.abs(d) < 500) move(el, [{ transform: `translateY(${d}px)` }, { transform: 'none' }]);
      }
    }
    setTimeout(() => { if (!S.msgs.includes(m)) return; m.status = 'delivered'; save(); render(); }, 380);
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
    const m = S.msgs.find((q) => q.id === bubble.dataset.id);
    if (!m || $('.focus', this.root)) return;
    navigator.vibrate?.(16);
    const r = this.rect(bubble), mine = m.from === this.who, H = this.root.clientHeight, W = this.root.clientWidth;
    const saved = this.mems().find((q) => q.msgId === m.id);
    const clone = bubble.cloneNode(true);
    clone.removeAttribute('tabindex'); clone.classList.toggle('own', mine && !m.img); clone.style.borderRadius = getComputedStyle(bubble).borderRadius;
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
    const menuH = items.length * 46 + 43, topMin = 130, bottomMax = H - 30;
    const y = Math.max(topMin, Math.min(r.y, bottomMax - menuH - 12 - r.h));
    const shift = y - r.y;
    const bar = h('div', { class: 'bar' }, EMOJI.map((e) => h('button', { 'aria-label': e + ' 반응', 'aria-pressed': String(m.react?.[this.who] === e), onclick: () => {
      m.react = { ...m.react, [this.who]: m.react?.[this.who] === e ? null : e }; save(); this.close().then(render);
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
    [...bar.children].forEach((b, i) => move(b, [{ transform: `translateY(${10 + i * 5}px)` }, { transform: 'none' }]));
    (items.length ? menu : bar).querySelector('button').focus({ preventScroll: true, focusVisible: false });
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

  /* 기억하기: 동의 → 가리기 → 1건 분석 → 빛 → 저장 */
  async remember(m, bubble) {
    const w = this.who;
    if (!S.ai[w]) return this.consent(() => this.remember(m, bubble));
    if (S.used[w] >= FREE_LIMIT) return this.toast(`이번 달 무료 ${FREE_LIMIT}회를 다 썼어요`);
    if (this.mems().some((x) => x.msgId === m.id)) return;
    const sent = Logic.mask(m.text), out = Logic.extract(sent.text, m.at);
    $('#log').textContent = `보냄 (${realName(w)})\n${JSON.stringify({ text: sent.text }, null, 1)}\n\n받음\n${JSON.stringify({ ...out, date: out.date && whenText(out.date) }, null, 1)}`;
    if (out.list) out.about = out.about === 'partner' ? other(m.from) : m.from; // 메모는 그 말의 주인공 메모장에 적힌다
    S.mems.push({ id: uid(), owner: w, msgId: m.id, at: Date.now(), n: Date.now(), ...out }); S.used[w]++; if (out.date) this.tell(); save();
    if (bubble?.isConnected) {
      bubble.style.setProperty('--sweep', 300 / tune.speed + 'ms');
      bubble.classList.add('shimmer'); await wait(320); bubble.classList.remove('shimmer');
      const a = this.rect(bubble), t = this.rect(this.tabMem);
      if (a.w && !calm.matches) {
        const s = h('i', { class: 'spark' }); s.style.left = a.x + a.w / 2 + 'px'; s.style.top = a.y + a.h / 2 + 'px'; this.root.append(s);
        await move(s, [{ transform: 'none' }, { transform: `translate(${t.x + t.w / 2 + 14 - a.x - a.w / 2}px, ${t.y + 11 - a.y - a.h / 2}px) scale(.7)` }]);
        s.remove();
      }
    }
    if (this.tab !== 'mem') this.unseen = true;
    render();
    this.toast((out.list ? `${this.nm(out.about)} 메모 ‘${out.list}’에 적었어요` : '두 사람 달력에 넣었어요') + (sent.found.length ? ` (${[...new Set(sent.found)].join(', ')} 가림)` : ''), out.date ? ['캘린더에 추가', () => this.ics(this.mems().find((x) => x.msgId === m.id))] : ['보기', () => this.find(out)]);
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
      if (!plans.length) body.push(h('p', { class: 'empty' }, '채팅에서 “토요일 7시에 볼까?” 같은 말을 꾹 누르고 ‘기억하기’를 누르면 달력에 들어와요.'));
    } else body.push(this.pad(other(this.who)), this.pad(this.who));
    const scroll = h('div', { class: 'scroll memlist' },
      h('div', { class: 'places' }, Object.entries(PLACES).map(([k, [name, what]]) => h('button', { 'aria-pressed': String(this.filter === k), onclick: () => { this.filter = k; render(); $('.scroll', this.memPage).scrollTop = 0; } }, name, h('small', {}, what)))),
      body.filter(Boolean));
    this.memPage.replaceChildren(scroll);
    scroll.scrollTop = keep;
  }
  // 기억한 것이 있는 곳을 연다: 날짜가 있으면 달력의 그날, 없으면 메모장
  find(x) {
    this.filter = x.date ? 'plan' : 'memo';
    if (x.date) { const d = new Date(x.date.at); this.picked = new Date(d).setHours(0, 0, 0, 0); this.look = [d.getFullYear(), d.getMonth()]; }
    this.go('mem'); const list = $('.scroll', this.memPage), day = x.date && $('.titled.day', list); // 휴대폰 틀 밖의 화면은 그대로 두고 이 목록만 움직인다
    list.scrollTop = 0; if (day) list.scrollTop = day.getBoundingClientRect().top - list.getBoundingClientRect().top - list.clientHeight * 0.6;
  }
  /* 이 폰에서 보이는 것: 약속은 둘이 함께, 메모는 각자 */
  mems() { return S.mems.filter((x) => x.owner === this.who || x.category === 'plan'); }
  tell() { const p = phones[other(this.who)]; if (p.tab !== 'mem') p.unseen = true; } // 상대 폰 기억함에 새 약속 점을 켠다
  /* 달력: 약속, 그날 주고받은 사진, 기념일이 날짜 칸에 들어간다 */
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
  addPlan(day) {
    const title = h('input', { class: 'line', maxLength: 30, placeholder: '영화 보기', oninput: () => (ok.disabled = !title.value.trim()), onkeydown: (e) => e.key === 'Enter' && !e.isComposing && !ok.disabled && add() });
    const date = h('input', { type: 'date', value: isoDay(day) }), time = h('input', { type: 'time' });
    const add = () => {
      const at = new Date(`${date.value || isoDay(day)}T${time.value || '00:00'}`).getTime(), x = { id: uid(), owner: this.who, own: true, at: Date.now(), category: 'plan', title: title.value.trim(), date: { at, hasTime: !!time.value }, place: null };
      S.mems.push(x); this.tell(); save(); close();
      const d = new Date(at); this.picked = d.setHours(0, 0, 0, 0); this.look = [d.getFullYear(), d.getMonth()]; render();
      this.toast('두 사람 달력에 넣었어요', at >= new Date().setHours(0, 0, 0, 0) && ['캘린더에 추가', () => this.ics(x)]);
    };
    const ok = h('button', { class: 'btn main', disabled: true, onclick: add }, '적기');
    const close = this.sheet(h('h2', {}, '약속 적기'), h('div', { class: 'group' }, this.row('무엇을', title), this.row('날짜', date), this.row('시간', time, '정해지지 않았으면 비워 두세요')), h('p', { class: 'sub note' }, `${this.nm(other(this.who))}의 달력에도 함께 보여요.`), ok);
    title.focus({ preventScroll: true });
  }
  /* 계절 리포트 배너. 계절이 바뀌고 두 주 동안만 뜨고, X 로 지우면 그 폰에는 다시 뜨지 않는다 */
  news() {
    const all = Logic.seasons(Date.now(), S.msgs), x = tune.news === 'date' ? all.fresh : all.find((s) => s.key === tune.news && s.n);
    if (x) x.id = x.key + x.year;
    return x && S.shut?.[this.who] !== x.id ? x : null;
  }
  banner(x) {
    const key = JSON.stringify([x.id, x.n, S.prof, this.report()]);
    if (this.newsBox?.key !== key) { // 새 메시지로 목록을 다시 그려도 배너는 그대로 이어서 움직인다
      const box = this.newsBox = this.seasonCard(x, [`${x.name} 리포트가`, h('br'), '나왔어요']); box.key = key;
      box.append(h('button', { class: 'off', 'aria-label': `${x.name} 리포트 배너 지우기`, onclick: () => this.dismiss(x, box) }, h('i', { html: ICON.close })));
    }
    this.newsBox.play?.(); return this.newsBox;
  }
  /* 누르면 그 계절의 리포트가 열리는 카드. 배너와 지난 리포트가 함께 쓴다 */
  seasonCard(x, title, when) {
    const c = h('canvas', { width: Story.W, height: 384, 'aria-hidden': 'true' }), shots = S.msgs.filter((m) => m.img && m.at >= x.from && m.at <= x.to).length;
    const box = h('div', { class: 'news' }, c, h('button', { class: 'open', onclick: () => { this.season = x; this.story(); } }, h('b', {}, title), when && h('span', {}, when), h('span', {}, `메시지 ${x.n.toLocaleString('ko-KR')}개` + (shots ? `, 사진 ${shots}장` : ''))));
    box.dataset.season = x.key; this.sway(box, c, x); return box;
  }
  /* 지난 리포트: 내 프로필에서 연다 */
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
    this.newsBox = null; (S.shut ||= {})[this.who] = x.id; save(); render();
    $('.places [aria-pressed="true"]', this.memPage)?.focus({ preventScroll: true, focusVisible: false });
    this.toast(x.to < Logic.seasons(Date.now())[3].from ? `${x.name} 리포트는 내 프로필에 있어요` : `${x.name} 리포트 배너를 지웠어요`, ['되돌리기', () => { delete S.shut[this.who]; save(); render(); }]);
  }
  planItem(x) {
    const d = new Date(x.date.at), name = Logic.planName(x), left = Math.round((new Date(d).setHours(0, 0, 0, 0) - new Date().setHours(0, 0, 0, 0)) / 864e5);
    return h('div', { class: 'item' }, h('button', { class: 'open', onclick: () => this.detail(x) }, h('span', { class: 'lead' }, d.toLocaleDateString('ko-KR', { weekday: 'short' }), h('b', {}, d.getDate())),
      h('span', {}, name, h('small', {}, [left >= 0 && soon(left), x.date.hasTime && clock(x.date.at), !name.includes(x.place) && x.place].filter(Boolean).join(', ')))),
      left >= 0 && h('button', { class: 'cal', 'aria-label': `${name} 캘린더에 추가`, onclick: () => this.ics(x) }, h('i', { html: ICON.cal }), '캘린더에 추가'));
  }
  // 리포트 그림에 필요한 것: 왼쪽은 상대, 오른쪽은 나. 공유할 때(safe)는 본명을 쓰고 대화 내용은 뺀다
  async scene(d, { key, name, from, to, today, safe, few = 5, H = 1920, top = 130, bottom = H - 130, ...more }) {
    const w = this.who, o = other(w), dot = (t) => `${new Date(t).getMonth() + 1}.${new Date(t).getDate()}`;
    const load = (p) => Card.load(p.img), wait4 = (job, ms) => Promise.race([job, new Promise((r) => setTimeout(r, ms))]), pics = d.photos.slice(0, few), shots = {};
    await wait4(Promise.all(pics.map(async (p) => { shots[p.img] = await load(p); })), 4000);
    await wait4(Promise.all([600, 700, 850].map((x) => document.fonts.load(`${x} 40px "SUITE Variable"`, '우리').catch(() => {})).concat(key === 'autumn' ? document.fonts.load('400 40px "Ownglyph ParkDaHyun"', '우리').catch(() => {}) : [])), 1500);
    const p = d.photos[0], m = p && !p.own && d.moments.find((x) => sameDay(x.at, p.at)), hearts = p ? Object.values(p.react || {}).filter(Boolean).length : 0;
    return { P: [o, w].map((id) => ({ id, name: safe ? realName(id) : id === w ? P(w).name : this.nm(o), fill: COLORS[P(id).color][1], deep: COLORS[P(id).color][2] })), ours: getComputedStyle(this.dot).backgroundColor,
      season: key, word: today ? '오늘' : name, today, from, safe, H, top, bottom, range: today ? dot(to) : `${dot(from)} - ${dot(to)}`, dplus: `${dayNo()}일째`, img: pics.map((x) => shots[x.img]).filter(Boolean), shots, msgs: S.msgs.filter((x) => x.at >= from && x.at <= to), emoji: d.quoteEmoji,
      best: p && { title: m?.named ? m.label : p.own ? '직접 고른 장면' : '이 장면', sub: [p.own ? '' : shortDay(p.at), hearts > 0 && `반응 ${hearts}개`].filter(Boolean).join(', ') }, ...more };
  }
  /* 계절 리포트: 연말 결산처럼 한 장씩 넘겨 본다. 그림은 story.js 가 그린다 */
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
      await this.send(work, `forus-${when.key}-${list[i].id}.png`, list[i].id === 'pile' ? '대화 내용은 빼고 저장했어요' : '이미지로 저장했어요'); held = false;
    };
    this.root.append(box); box.focus({ preventScroll: true });
    const H = Math.round((1080 * (box.clientHeight || 852)) / (box.clientWidth || 393)); e = await this.scene(d, { ...when, H, top: 330, bottom: H - 250 });
    if (!box.isConnected) return;
    list = Story.scenes(d, e); st = list.map(() => ({})); bars.append(...list.map(() => h('i')));
    quiz.append(...e.P.map((p) => h('button', { 'aria-label': `${p.name}일 것 같아요`, onclick: () => pick(p.id) }, h('span', {}, p.name))));
    this.reel = { go, pick, seek: (n, ms) => { cancelAnimationFrame(tick); if (n !== i) go(n); wipe = 1; t = ms; paint(); }, list }; // 확인용: 원하는 장면의 원하는 순간을 그린다
    go(0); tick = requestAnimationFrame(run);
  }
  async send(canvas, name, saved = '이미지로 저장했어요') {
    const blob = await new Promise((r) => canvas.toBlob(r)), file = new File([blob], name, { type: 'image/png' });
    if (navigator.canShare?.({ files: [file] }) && matchMedia('(pointer: coarse)').matches) { try { await navigator.share({ files: [file] }); } catch {} }
    else { download(blob, name); this.toast(saved); }
  }
  report() { return ((S.report ||= {})[this.who] ||= { add: [], first: null }); } // 리포트에 직접 올린 사진과 맨 앞에 쓸 사진
  gather(from, to) { // 메모장은 상대가 볼 수 있어 리포트에 넣지 않는다
    const d = Logic.recap(S.msgs, this.mems().filter((x) => x.category === 'plan'), this.who, from, to), r = this.report();
    d.sent = d.photos.length;
    Object.assign(d, Logic.story(S.msgs, from, to)); d.type = Logic.persona(d, Logic.seasons(from, [])[3].key);
    d.photos = [...r.add.filter((p) => p.at >= from && p.at <= to), ...d.photos].sort((p, q) => (q.id === r.first) - (p.id === r.first));
    return d;
  }
  /* 메모장: 한 사람에 한 장. 제목 아래 번호를 매겨 적는다. 나에게만 보인다 */
  notes(about) {
    const xs = S.mems.filter((x) => x.owner === this.who && x.about === about && x.title).sort((p, q) => p.n - q.n);
    return [...new Set([...Logic.LISTS, ...xs.map((x) => x.list)])].map((list) => [list, xs.filter((x) => x.list === list)]).filter(([, v]) => v.length);
  }
  pad(about, { after } = {}) {
    const all = this.notes(about), title = about === this.who ? '내 메모' : `${this.nm(about)} 메모`;
    return h('div', { class: `pad${about === this.who ? ' mine' : ''}` }, h('div', { class: 'sheet-lines' }, h('h4', {}, title),
      all.length ? all.map(([list, xs]) => h('section', {}, h('b', {}, list), h('ol', {}, xs.map((x) => h('li', {}, x.title))))) : h('p', {}, '좋아하는 거, 못 먹는 거, 가고 싶은 곳을 적어 보세요')),
      h('button', { class: 'cover', 'aria-label': `${title} 열어서 고치기`, onclick: () => this.memo(about, after) }));
  }
  memo(about, after) {
    const w = this.who, title = about === w ? '내 메모' : `${this.nm(about)} 메모`;
    this.push('메모장', (draw) => {
      const paper = h('div', { class: 'sheet-lines' }, h('h4', {}, title)), more = h('div', { class: 'more' });
      const put = (el, end) => { el.focus(); const s = getSelection(), r = document.createRange(); r.selectNodeContents(el); r.collapse(!end); s.removeAllRanges(); s.addRange(r); };
      const tidy = () => { paper.querySelectorAll('li').forEach((li, i) => { if (li.mem) { li.mem.n = i; li.mem.list = li.closest('section').name(); } }); save(); offer(); };
      const pen = (text, props) => h('span', { class: 'ink', contenteditable: 'plaintext-only', spellcheck: 'false', role: 'textbox', ...props }, text);
      // 한 줄: 엔터는 다음 번호, 빈 줄에서 지우면 앞줄로
      const line = (x) => {
        const drop = () => { const i = S.mems.indexOf(x); if (i >= 0) S.mems.splice(i, 1); const sec = li.closest('section'); li.remove(); if (sec && !sec.querySelector('li')) sec.remove(); tidy(); };
        const ink = pen(x.title, { 'aria-label': '메모 한 줄', oninput: () => { x.title = ink.textContent.trim(); if (x.title && !S.mems.includes(x)) S.mems.push(x); tidy(); },
          onbeforeinput: (e) => { if (e.inputType === 'insertParagraph' || e.inputType === 'insertLineBreak') { e.preventDefault(); if (ink.textContent.trim()) { const n = line(blankLine()); li.after(n); put(n.firstChild); } else ink.blur(); } },
          onkeydown: (e) => { if (e.key === 'Escape') { e.stopPropagation(); ink.blur(); } if (e.key === 'Backspace' && !ink.textContent) { e.preventDefault(); const prev = li.previousElementSibling; prev ? put(prev.firstChild, true) : ink.blur(); } },
          onblur: () => { if (!ink.textContent.trim()) drop(); else if (/\n/.test(ink.textContent)) ink.textContent = x.title = ink.textContent.trim().replace(/\s*\n\s*/g, ' '); save(); render(); } });
        const li = h('li', {}, ink, x.msgId && h('button', { class: 'from', 'aria-label': `${x.title}, 어느 대화에서 나온 말인지 보기`, onclick: () => this.detail(x, draw) }, '✦')); li.mem = x; return li;
      };
      const blankLine = () => ({ id: uid(), owner: w, about, category: 'taste', at: Date.now(), n: 0, title: '' });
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
    const src = S.msgs.find((m) => m.id === x.msgId), ps = x.date ? S.msgs.filter((m) => m.img && sameDay(m.at, x.date.at)) : [];
    const act = (icon, text, fn) => h('button', { class: 'act', onclick: () => { close(); fn(); } }, h('i', { html: ICON[icon] }), text);
    const close = this.sheet(
      ps.length > 0 && h('div', { class: 'shots' }, ps.slice(0, 3).map((m) => pic(m.img, '그날 주고받은 사진'))),
      h('h2', {}, x.date ? Logic.planName(x) : x.title),
      x.date && h('p', { class: 'sub' }, [whenText(x.date), !Logic.planName(x).includes(x.place) && x.place].filter(Boolean).join(', ')),
      x.date && h('p', { class: 'sub' }, `${x.owner === this.who ? '내가' : Logic.josa(this.nm(x.owner), '이', '가')} 넣은 약속이에요. 둘 다 볼 수 있어요.`),
      src && h('div', { class: `quote${src.from === this.who ? ' mine' : ''}` }, h('div', { class: 'bubble' }, src.text), h('p', {}, `${this.nm(src.from)}, ${stamp(src.at)} ${clock(src.at)}`)),
      h('div', { class: 'group' }, src && act('chat', '대화에서 보기', () => this.jump(x.msgId)), x.date && x.date.at >= Date.now() - 864e5 && act('cal', '캘린더에 추가', () => this.ics(x)),
        act('trash', x.date ? '두 사람 달력에서 지우기' : '지우기', () => { const i = S.mems.indexOf(x), done = () => { save(); render(); after?.(); }; S.mems.splice(i, 1); done(); this.toast('지웠어요', ['되돌리기', () => { S.mems.splice(i, 0, x); done(); }]); })));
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
    const body = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//ForUS//prototype//KO', 'BEGIN:VEVENT', `UID:${x.id}@forus`, `DTSTAMP:${new Date().toISOString().replace(/[-:]|\.\d+/g, '')}`,
      `DTSTART${type}:${f(x.date.at)}`, `DTEND${type}:${f(end)}`, 'SUMMARY:' + x.title.replace(/[\\;,]/g, '\\$&').replace(/\n/g, '\\n'), 'END:VEVENT', 'END:VCALENDAR'].join('\r\n');
    download(new Blob([body], { type: 'text/calendar' }), 'forus.ics');
  }

  /* 시트 */
  sheet(...kids) {
    const last = document.activeElement;
    this.root.querySelector('.toast')?.remove();
    const close = () => { wrap.remove(); if (last?.isConnected) last.focus({ preventScroll: true, focusVisible: false }); };
    const box = h('div', { class: 'sheet', role: 'dialog', 'aria-modal': 'true', tabIndex: -1 }, kids);
    const wrap = h('div', { class: 'sheetwrap', onclick: (e) => e.target === wrap && close(), onkeydown: (e) => e.key === 'Escape' && close() }, box);
    this.root.append(wrap); box.focus({ preventScroll: true, focusVisible: false });
    move(box, [{ transform: 'translateY(100%)' }, { transform: 'none' }], { ms: 320, easing: 'cubic-bezier(.2,.8,.2,1)' });
    return close;
  }
  consent(then) {
    const close = this.sheet(
      h('h2', {}, '고른 메시지 한 건만 AI가 정리해요'),
      h('p', {}, '선택한 메시지만 일회성으로 분석되며, 서버 저장과 AI 학습에 사용되지 않아요.'),
      h('p', {}, '전화번호, 계좌·카드번호, 주민등록번호, 상세 주소는 보내기 전에 이 기기에서 가려요.'),
      h('p', { class: 'sub' }, '분석은 Google LLC(미국)의 AI API가 처리하고, 처리 즉시 파기해요. 내 프로필에서 언제든 끌 수 있어요.'),
      h('button', { class: 'btn main', onclick: () => { S.ai[this.who] = true; save(); close(); render(); then?.(); } }, '동의하고 기억하기'),
      h('button', { class: 'btn', onclick: () => { S.ai[this.who] = false; save(); close(); render(); } }, '사용하지 않기'));
  }
  /* 옆에서 밀려 들어오는 화면: 내 프로필 · 상대 프로필 · 우리 */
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
  named() { return !!P(this.who).name; }
  swatches(after) {
    const p = P(this.who);
    return h('div', { class: 'swatches', role: 'radiogroup', 'aria-label': '내 색' }, Object.entries(COLORS).map(([k, [name, fill]]) =>
      h('button', { role: 'radio', 'aria-checked': String(p.color === k), style: `--c:${fill}`, onclick: () => { p.color = k; save(); render(); after(); } }, h('i'), name)));
  }
  row(label, control, note) { return h('label', { class: 'set' }, h('span', {}, label, note && h('small', {}, note)), control); }
  text(get, set, { after, ...props }) { return h('input', { class: 'line', autocomplete: 'off', value: get(), ...props, oninput: (e) => { set(e.target.value.trim()); save(); render(); after?.(); } }); }
  day(value, set, { after } = {}) { return h('input', { type: 'date', value, max: isoDay(Date.now()), onchange: (e) => { set(e.target.value); save(); render(); after?.(); } }); }
  async square(file) {
    try {
      const bmp = await createImageBitmap(file), s = Math.min(bmp.width, bmp.height), c = h('canvas', { width: 480, height: 480 });
      c.getContext('2d').drawImage(bmp, (bmp.width - s) / 2, (bmp.height - s) / 2, s, s, 0, 0, 480, 480);
      return c.toDataURL('image/webp', 0.8);
    } catch { this.toast('이 파일은 사진으로 열 수 없어요'); }
  }
  me() {
    const w = this.who, o = other(w), p = P(w);
    this.push('내 프로필', (draw) => {
      const file = h('input', { type: 'file', accept: 'image/*', hidden: true, onchange: async () => { const img = file.files[0] && await this.square(file.files[0]); if (img) { p.photo = img; save(); render(); draw(); } } });
      const seen = h('div', { class: 'pill' }), show = () => seen.replaceChildren(avatar(w), h('span', {}, h('b', {}, realName(w)), p.line && h('small', {}, p.line)));
      const name = this.text(() => p.name, (v) => { if (v) p.name = v; }, { maxLength: 10, after: show, onblur: (e) => (e.target.value = p.name) });
      const ai = h('input', { type: 'checkbox', class: 'switch', role: 'switch', checked: S.ai[w] === true, onchange: () => { if (ai.checked) { ai.checked = false; this.consent(draw); } else { S.ai[w] = false; save(); render(); } } });
      show();
      return [
        h('div', { class: 'mug' }, h('button', { 'aria-label': '프로필 사진 바꾸기', onclick: () => file.click() }, avatar(w), h('i', { html: ICON.photo })), file,
          p.photo && h('button', { class: 'link', onclick: () => { p.photo = ''; save(); render(); draw(); } }, '사진 지우기')),
        h('div', { class: 'group' }, this.row('이름', name), this.row('한마디', this.text(() => p.line, (v) => (p.line = v), { maxLength: 16, placeholder: '지금 뭐 해?', after: show })), this.row('생일', this.day(p.birth, (v) => (p.birth = v)))),
        h('div', { class: 'group' }, h('button', { class: 'act leads', onclick: () => this.past() }, '지난 리포트', h('b', {}, Logic.past(Date.now(), S.msgs).slice(0, 3).map((x) => x.name).join(', ') || '아직 없어요'), h('i', { html: ICON.next }))),
        h('h3', {}, '내 색'), this.swatches(draw),
        h('div', { class: 'mix' }, rings(), h('p', {}, `${this.nm(o)}의 ${Logic.josa(COLORS[P(o).color][0], '과', '와')} 겹친 가운데가 우리 색이에요.`)),
        h('h3', {}, `${this.nm(o)} 화면에는 이렇게 보여요`), seen,
        h('h3', {}, '설정'), h('div', { class: 'group' },
          this.row('잠금화면에 내용 보이기', h('input', { type: 'checkbox', class: 'switch', role: 'switch', checked: p.peek, onchange: (e) => { p.peek = e.target.checked; save(); render(); } }), '끄면 위젯에 메시지 내용이 나오지 않아요'),
          this.row('AI로 기억하기', ai, '고른 메시지 한 건만 보내요'),
          h('div', { class: 'set' }, '이번 달 기억하기', h('b', {}, `${S.used[w]} / ${FREE_LIMIT}회`))),
        h('div', { class: 'group' }, h('div', { class: 'set' }, '로그인', h('b', {}, p.login)),
          h('button', { class: 'act out', onclick: () => { S.signed[w] = false; this.root.querySelectorAll('.push').forEach((e) => e.remove()); this.seen = null; save(); render(); } }, '로그아웃'))];
    });
  }
  partner() {
    const w = this.who, o = other(w), p = P(o);
    this.push('', (draw) => {
      const title = h('h1'), slot = h('div'), call = () => { title.textContent = this.nm(o); slot.replaceChildren(this.pad(o, { after: draw })); };
      call();
      const birth = p.birth && Logic.milestones(S.start, Date.now(), [{ label: 'b', date: p.birth }]).find((x) => x.label === 'b');
      return [
        h('div', { class: 'portrait' }, p.photo ? pic(p.photo.replace('w=480&h=480', 'w=900&h=960').replace(/&fp-z=[\d.]+/, '&fp-z=1.15'), `${this.nm(o)} 프로필 사진`) : h('span', {}, realName(o)[0]), h('div', {}, title, p.line && h('p', {}, p.line))),
        h('div', { class: 'group' }, this.row('내가 부르는 이름', this.text(() => P(w).nick, (v) => (P(w).nick = v), { after: call, maxLength: 10, placeholder: realName(o) }), '나에게만 이렇게 보여요'),
          h('div', { class: 'set' }, '생일', h('b', {}, birth ? `${shortDay(birth.at)}, ${soon(birth.left)}` : '아직 적지 않았어요'))),
        slot];
    });
  }
  us() {
    const w = this.who, o = other(w);
    this.push('우리', (draw) => [
      h('div', { class: 'together' }, avatar(o), avatar(w)),
      h('h1', { class: 'count' }, `${dayNo().toLocaleString('ko-KR')}일째`), h('p', { class: 'under' }, `${this.nm(o)} & ${this.nm(w)}`),
      h('div', { class: 'group' }, this.row('사귄 날', this.day(S.start, (v) => { if (v) S.start = v; }, { after: draw }))),
      h('h3', {}, '다가오는 날'),
      h('div', { class: 'group' }, Logic.milestones(S.start, Date.now(), this.births()).map((x) => h('div', { class: 'set' }, h('span', {}, x.label, h('small', {}, dayName(x.at))), h('b', {}, soon(x.left)))))]);
  }

  /* 계절 리포트: 모양(한 장 요약 · 티켓 · 폴라로이드)과 사진을 골라 공유한다 */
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
        back: tune.theme === 'dark' ? '#1b1c20' : '#e9e9e6', ink: tune.theme === 'dark' ? '#f5f5f7' : '#15161a', sub: tune.theme === 'dark' ? '#a4a8b0' : '#5c616b', colors: [COLORS[P(o).color][1], COLORS[P(w).color][1]], ours: getComputedStyle(this.dot).backgroundColor }, () => mine === turn && paint());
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
    const share = () => this.send(c, 'forus-report.png');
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
  join() {
    const w = this.who, p = P(w);
    if (!S.signed[w]) {
      const go = (by) => { S.signed[w] = true; p.login = by; S.code ||= String(Math.floor(1e5 + Math.random() * 9e5)); save(); render(); };
      return h('div', { class: 'view join hi' }, rings('huge'), h('div', {}, h('p', { class: 'brand' }, 'ForUS'), h('h1', {}, '둘만의', h('br'), '메신저'), h('p', { class: 'lead' }, '얘기만 하세요.', h('br'), '취향과 약속은 알아서 모아 둘게요.'),
        [['Apple', 'apple'], ['카카오', 'kakao'], ['Google', '']].map(([t, c]) => h('button', { class: 'btn ' + c, onclick: () => go(t) }, t + '로 계속하기'))));
    }
    if (!p.name) {
      const name = h('input', { class: 'text', maxLength: 10, 'aria-label': '이름', placeholder: '이름', autocomplete: 'off', oninput: () => (next.disabled = !name.value.trim()), onkeydown: (e) => e.key === 'Enter' && !e.isComposing && next.click() });
      const next = h('button', { class: 'btn main', disabled: true, onclick: () => { p.name = name.value.trim(); save(); render(); } }, '다음');
      const pick = () => this.swatches(() => { const s = pick(); $('.swatches', this.alt).replaceWith(s); $('[aria-checked="true"]', s).focus(); });
      return h('div', { class: 'view join' }, h('div', {}, h('h1', {}, '이름과 색을', h('br'), '정해 주세요'), h('p', { class: 'lead' }, '고른 색이 내 말풍선이 돼요.'), name, pick(), next));
    }
    const err = h('p', { class: 'err', role: 'alert' });
    const cells = Array.from({ length: 6 }, () => h('span'));
    const field = h('input', { inputMode: 'numeric', maxLength: 6, autocomplete: 'one-time-code', 'aria-label': '받은 코드 6자리', oninput: () => {
      field.value = field.value.replace(/\D/g, ''); err.textContent = ''; mark();
      if (field.value.length < 6) return;
      if (field.value !== S.code) return (err.textContent = '코드가 맞지 않아요. 상대 화면의 숫자를 다시 확인해 주세요.');
      if (!S.signed[other(w)] || !P(other(w)).name) return (err.textContent = '내 코드예요. 상대에게 받은 코드를 넣어 주세요.');
      S.linked = true; save(); render();
    } });
    const mark = () => cells.forEach((c, i) => { c.textContent = field.value[i] || ''; c.classList.toggle('on', i === Math.min(5, field.value.length)); });
    mark();
    return h('div', { class: 'view join' }, h('div', {}, rings('wait'), h('h1', {}, '연인에게', h('br'), '이 코드를 보내세요'),
      h('div', { class: 'mycode', 'aria-label': '내 초대 코드 ' + S.code }, [...S.code].map((n) => h('span', {}, n))),
      h('button', { class: 'mini', onclick: async () => { try { await navigator.clipboard.writeText(S.code); this.toast('코드를 복사했어요'); } catch { this.toast('이 브라우저에서는 복사할 수 없어요'); } } }, '코드 복사'),
      h('p', { class: 'ask' }, '코드를 받았다면'), h('div', { class: 'cells' }, cells, field), err));
  }

  /* 위젯 */
  enter(e) {
    const r = this.rect(e.currentTarget), H = this.root.clientHeight, W = this.root.clientWidth;
    this.screen = 'app'; this.tab = 'chat'; this.seen = null; syncPanel(); render();
    this.root.style.background = '#2a4160';
    move(this.app, [{ clipPath: `inset(${r.y}px ${W - r.x - r.w}px ${H - r.y - r.h}px ${r.x}px round 27px)` }, { clipPath: 'inset(0 0 0 0 round 55px)' }], { ms: 200, easing: 'cubic-bezier(.2,.8,.2,1)' }).then(() => (this.root.style.background = ''));
  }
  lastFrom() { const m = S.msgs.filter((q) => q.from !== this.who && q.status !== 'sent').at(-1); return m ? (m.img ? '사진을 보냈어요' : m.text) : '아직 메시지가 없어요'; }
  nextPlan() { return this.mems().filter((x) => x.date && x.date.at >= new Date().setHours(0, 0, 0, 0)).sort((p, q) => p.date.at - q.date.at)[0]; }
  lockView() {
    const d = new Date();
    return h('div', { class: 'view lock' }, pic(WALL.lock, '', { class: 'wall' }), h('div', {}, h('div', { class: 'date' }, dayName(d)), h('time', {}, `${d.getHours()}:${String(d.getMinutes()).padStart(2, '0')}`),
      h('button', { class: 'w-lock', onclick: (e) => this.enter(e) }, avatar(other(this.who)), h('span', {}, h('b', {}, `${this.nm(other(this.who))} ${dplus()}`), h('span', {}, P(this.who).peek ? this.lastFrom() : '메시지 내용 숨김')))));
  }
  homeView() {
    const plan = this.nextPlan(), go = (e) => this.enter(e), shot = S.msgs.filter((m) => m.img && m.status !== 'sent').at(-1);
    const slot = (n) => Array.from({ length: n }, () => h('span', { class: 'slot', 'aria-hidden': 'true' }));
    return h('div', { class: 'view home' }, pic(WALL.home, '', { class: 'wall' }), h('div', {},
      h('button', { class: 'w small', onclick: go }, shot && pic(shot.img), h('span', {}, h('b', {}, dplus()), couple())),
      h('button', { class: 'slot us-app', onclick: go }, 'ForUS'), slot(3),
      h('button', { class: 'w medium', onclick: go },
        h('span', {}, avatar(other(this.who)), h('span', { class: 'say' }, h('small', {}, this.nm(other(this.who))), h('span', {}, this.lastFrom()))),
        h('span', { class: 'next' }, plan ? h('b', {}, Logic.planName(plan)) : '기억한 약속이 없어요', plan && h('span', {}, whenText(plan.date)))),
      slot(8)), h('div', { class: 'trays' }, slot(4)));
  }
}

function download(blob, name) {
  const a = h('a', { href: URL.createObjectURL(blob), download: name }); a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 2000);
}

/* ── 전체 ───────────────────────────────────────── */
const phones = { a: new Phone('a'), b: new Phone('b') };
phones.a.watch(); phones.b.watch();
const reading = new Set();
function render() {
  phones.a.render(); phones.b.render();
  for (const b of $('.who').children) b.textContent = `${realName(b.dataset.who)} 폰`;
  for (const p of Object.values(phones)) {
    if (!S.linked || p.screen !== 'app' || p.tab !== 'chat') continue;
    for (const m of S.msgs) if (m.from !== p.who && m.status === 'delivered' && !reading.has(m.id)) {
      reading.add(m.id);
      setTimeout(() => { reading.delete(m.id); if (p.screen === 'app' && p.tab === 'chat' && S.msgs.includes(m)) { m.status = 'read'; save(); render(); } }, 900);
    }
  }
}
function reset(next) {
  S = next; $('#log').textContent = '아직 없음';
  for (const p of Object.values(phones)) {
    p.rows.clear(); p.seen = null; p.screen = 'app'; p.tab = 'chat'; p.unseen = false; p.focused = null; p.filter = 'plan'; p.picked = p.look = null; p.memKey = p.altKey = p.headKey = null; // '' 는 ‘앱 화면’ 의 열쇠라 가입 화면이 지워지지 않는다
    p.root.querySelectorAll('.push,.sheetwrap,.focus,.toast,.fly,.spark').forEach((e) => e.remove());
  }
  save(); syncPanel(); render();
}
function syncPanel() {
  stage.dataset.theme = tune.theme;
  const screen = phones.a.screen === phones.b.screen ? phones.a.screen : '';
  document.querySelectorAll('.seg').forEach((s) => { const cur = s.dataset.set === 'screen' ? screen : String(tune[s.dataset.set]); for (const b of s.children) b.setAttribute('aria-pressed', b.dataset.v === cur); });
  for (const k of ['response', 'damping']) { $('#' + k).value = tune[k]; $('#o-' + k).textContent = tune[k].toFixed(2); }
  try { localStorage.setItem(TUNE_KEY, JSON.stringify(tune)); } catch {}
}
document.querySelectorAll('.seg').forEach((s) => s.addEventListener('click', (e) => {
  const v = e.target.dataset?.v; if (!v) return;
  if (s.dataset.set === 'screen') { for (const p of Object.values(phones)) { p.screen = v; p.seen = null; } render(); }
  else tune[s.dataset.set] = s.dataset.set === 'speed' ? +v : v;
  if (s.dataset.set === 'news') { S.shut = {}; S.saw = {}; save(); render(); } // 지웠던 배너도 다시 보인다
  syncPanel();
}));
for (const k of ['response', 'damping']) $('#' + k).addEventListener('input', (e) => { tune[k] = +e.target.value; syncPanel(); });
$('#spring-reset').onclick = () => { tune.response = 0.32; tune.damping = 0.78; syncPanel(); };
$('#seed').onclick = () => reset(seeded());
$('#fresh').onclick = () => reset(blank());
$('.who').addEventListener('click', (e) => {
  const w = e.target.dataset?.who; if (!w) return;
  stage.dataset.who = w; phones[w].seen = null; render();
  for (const b of $('.who').children) b.setAttribute('aria-pressed', b.dataset.who === w);
});
// 휴대폰은 언제나 393×852 비율로 그리고, 창에 맞춰 통째로 줄인다
function fit() {
  const vw = document.documentElement.clientWidth, vh = innerHeight, real = matchMedia('(pointer: coarse)').matches && vw < 500;
  const mode = real ? 'real' : vw >= 1060 ? 'wide' : vw >= 700 ? 'pair' : 'one';
  const room = { wide: (vw - 392) / 2, pair: (vw - 68) / 2, one: vw - 24, real: 413 }[mode], tall = vh - (mode === 'one' ? 66 : 48);
  stage.dataset.mode = mode;
  stage.style.setProperty('--k', real ? 1 : Math.min(1, room / 413, Math.max(0.6, tall / 872)).toFixed(4));
}
addEventListener('resize', () => { fit(); setTimeout(fit, 200); }); // 창 크기가 뒤늦게 확정되는 경우가 있어 한 번 더 맞춘다
fit(); syncPanel(); render();
document.fonts?.ready.then(() => { render(); Object.values(phones).forEach((p) => p.bottom()); }); // 글꼴이 바뀌면 말풍선 폭도 바뀐다
