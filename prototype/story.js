// 계절 리포트를 한 장씩 넘겨 본다. 두 사람의 색은 그대로 두고 계절마다 빛(배경), 움직임, 세는 것을 다르게 한다.
// 봄은 피어나고, 여름은 출렁이고, 가을은 떨어지고, 겨울은 쌓인다.
// 장면은 시각 t(밀리초)를 받아 같은 그림을 그리므로 화면과 공유 이미지가 같은 코드를 쓴다. 가로는 늘 1080, 세로 e.H 만 바뀐다.
(function () {
  const W = 1080, X = 84, IN = W - X * 2, INK = '#15161a', NIGHT = '#111216', C = W / 2, TAU = Math.PI * 2;
  const SANS = '"SUITE Variable", "Apple SD Gothic Neo", "Malgun Gothic", sans-serif', PEN = '"Ownglyph ParkDaHyun", "Malgun Gothic", cursive';
  const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), mix = (a, b, p) => a + (b - a) * p;
  const on = (t, at, ms) => clamp((t - at) / ms);
  const out = (p) => 1 - (1 - p) ** 4, both = (p) => (p < 0.5 ? 8 * p ** 4 : 1 - (2 - 2 * p) ** 4 / 2);
  const pop = (p) => (p <= 0 ? 0 : 1 + 2.7 * (p - 1) ** 3 + 1.7 * (p - 1) ** 2);
  const drop = (p) => (p < 0.7 ? (p / 0.7) ** 2 : 1 - 0.05 * Math.sin(((p - 0.7) / 0.3) * Math.PI)); // 떨어져서 한 번 살짝 튄다
  const rnd = (i, k = 1) => { const v = Math.sin(i * 127.1 + k * 311.7) * 43758.5453; return v - Math.floor(v); };
  const num = (n) => n.toLocaleString('ko-KR'), day = (t) => { const d = new Date(t); return `${d.getMonth() + 1}월 ${d.getDate()}일`; };
  const blend = (a, b, p) => '#' + [1, 3, 5].map((i) => Math.round(mix(parseInt(a.slice(i, i + 2), 16), parseInt(b.slice(i, i + 2), 16), p)).toString(16).padStart(2, '0')).join('');
  const kk = (d) => (/ㅎ/.test(d.giggle) ? (/ㅋ/.test(d.giggle) ? 'ㅋㅎ' : 'ㅎ') : 'ㅋ');
  let mood = 'spring';

  // 계절의 빛. 색은 모두 두 사람 색에서 나온다
  function dress(e) {
    const [L, R] = e.P, mid = blend(L.fill, R.fill, 0.5), dark = { ink: '#ffffff', sub: 'rgba(255,255,255,.72)', light: true }, pale = { ink: INK, sub: 'rgba(21,22,26,.62)', light: false };
    return { ...e, ...{ spring: { ...pale, bg: blend('#ffffff', mid, 0.22) }, summer: { ...pale, bg: '#ffffff' }, autumn: { ...dark, bg: blend(blend(L.deep, R.deep, 0.5), '#000000', 0.45) }, winter: { ...dark, bg: NIGHT } }[e.season] };
  }

  /* ── 글자 ── */
  const font = (g, size, weight = 850) => { g.font = `${weight} ${size}px ${SANS}`; g.letterSpacing = `${-size * (weight > 700 ? 0.055 : 0.035)}px`; };
  const size = (g, text, max, big, weight) => { font(g, big, weight); return Math.min(big, (big * max) / g.measureText(text).width); };
  const put = (g, text, x, y, s, color, { weight, align = 'left' } = {}) => { font(g, s, weight); g.textAlign = align; g.fillStyle = color; g.fillText(text, x, y); };
  // 글자가 나타나는 법도 계절을 따른다: 봄은 돋아나고, 여름은 튀어 오르고, 가을은 흔들리며 떨어지고, 겨울은 내려앉는다
  function rise(g, text, x, y, s, color, p, opt = {}) {
    if (p <= 0) return;
    if (p >= 1) return put(g, text, x, y, s, color, opt);
    if (mood === 'spring') { g.save(); g.beginPath(); g.rect(0, y - s * 1.05, W, s * 1.38); g.clip(); put(g, text, x, y + (1 - out(p)) * s * 1.35, s, color, opt); g.restore(); return; }
    font(g, s, opt.weight); const w = g.measureText(text).width, x0 = opt.align === 'right' ? x - w : opt.align === 'center' ? x - w / 2 : x, xs = [...text], lag = mood === 'winter' ? 1.4 : 0.9;
    g.textAlign = 'left'; g.fillStyle = color; let head = '';
    xs.forEach((ch, i) => {
      const q = clamp(p * (1 + lag) - (i / xs.length) * lag), left = x0 + g.measureText(head).width; head += ch; if (!q || ch === ' ') return;
      const [dy, turn] = mood === 'summer' ? [(1 - pop(q)) * s * 0.8, 0] : mood === 'autumn' ? [-(1 - out(q)) * s, (1 - out(q)) * (i % 2 ? 0.7 : -0.7)] : [-(1 - out(q)) * s * 0.4, 0];
      g.save(); g.globalAlpha *= clamp(q * (mood === 'winter' ? 1.2 : 3)); g.translate(left + s * 0.4, y + dy - s * 0.35); g.rotate(turn); g.fillText(ch, -s * 0.4, s * 0.35); g.restore();
    });
  }
  // 먼저 크게 묻고, 답이 나올 때 위로 올라가 작아진다
  function ask(g, e, t, lines, color, until = 1500, from = e.H * 0.4) {
    const p = both(on(t, until, 560)), s = mix(112, 56, p), y = mix(from, e.top + 44, p);
    lines.forEach((l, i) => rise(g, l, X, y + i * s * 1.24, s, color, on(t, 120 + i * 130, 800)));
  }
  function count(g, e, n, all, y, color, p, unit = '개') {
    const s = size(g, num(all) + unit, IN, 260); rise(g, num(n), X - 8, y, s, color, p); font(g, s); const w = g.measureText(num(n)).width; rise(g, unit, X + w + 6, y, s * 0.42, color, p);
  }
  function legend(g, e, y, color, alpha, tail = '') {
    let x = X; g.save(); g.globalAlpha = alpha;
    for (const q of e.P) { g.fillStyle = q.fill; g.fill(circle(x + 15, y - 14, 15)); put(g, q.name, x + 42, y, 40, color, { weight: 650 }); x += 42 + g.measureText(q.name).width + 40; }
    if (tail) put(g, tail, W - X, y, 34, e.sub, { weight: 600, align: 'right' });
    g.restore();
  }

  /* ── 모양 ── */
  const circle = (x, y, r) => { const p = new Path2D(); p.arc(x, y, r, 0, 7); return p; };
  const set = (unit, x, y, r, turn = 0) => { const p = new Path2D(); p.addPath(unit, new DOMMatrix().translate(x, y).rotate((turn * 180) / Math.PI).scale(r)); return p; };
  const PETAL = new Path2D('M0 -.82C.14 -1 .72 -.92 .7 -.2C.66 .4 .26 .8 0 1C-.26 .8 -.66 .4 -.7 -.2C-.72 -.92 -.14 -1 0 -.82Z');
  const LEAF = new Path2D('M0 -1C.5 -.66 .74 -.12 .56 .34C.42 .7 .16 .84 0 1C-.16 .84 -.42 .7 -.56 .34C-.74 -.12 -.5 -.66 0 -1Z');
  const BLOSSOM = new Path2D(); for (let i = 0; i < 5; i++) BLOSSOM.addPath(PETAL, new DOMMatrix().rotate(i * 72).translate(0, -0.52).scale(0.5)); BLOSSOM.addPath(circle(0, 0, 0.34));
  // 물결이나 눈 언덕처럼 위쪽만 굽은 면
  function hill(e, y, amp, len, phase, amp2 = 0) {
    const p = new Path2D(), a = e.wide ? -W : 0, b = e.wide ? W * 3 : W; p.moveTo(a, e.H + 50);
    for (let x = a; x <= b; x += 18) p.lineTo(x, y + Math.sin((x / len) * TAU + phase) * amp + Math.sin((x / len) * 14.3 + phase * 0.6) * amp2);
    p.lineTo(b, e.H + 50); p.closePath(); return p;
  }
  // 두 사람의 모양이 겹친 자리는 우리 색이거나, 우리 사진이다
  function overlap(g, e, a, b, img, box, show = 1) {
    g.fillStyle = e.P[0].fill; g.fill(a); g.fillStyle = e.P[1].fill; g.fill(b);
    g.save(); g.clip(a); g.clip(b); g.fillStyle = e.ours; g.fillRect(0, 0, W, e.H);
    if (img) { g.globalAlpha = show; Card.cover(g, img, ...box); }
    g.restore();
  }
  // 채팅과 같은 말풍선: 말한 쪽 위 모서리만 뾰족하다
  function bubble(g, x, y, w, h, fill, mine, r = h * 0.42) {
    g.fillStyle = fill; g.beginPath(); g.roundRect(x, y, w, h, mine ? [r, r * 0.25, r, r] : [r * 0.25, r, r, r]); g.fill();
  }
  const fill = (g, e, color) => { g.fillStyle = color; g.fillRect(e.wide ? -W : 0, 0, e.wide ? W * 4 : W, e.H); };

  // 공기: 봄은 꽃잎이 날리고, 여름은 물방울이 오르고, 가을은 잎이 구르고, 겨울은 눈이 내린다
  function air(g, e, t, n, tint) {
    const [L, R] = e.P, span = e.H + 300, long = { spring: 9500, summer: 7000, autumn: 6500, winter: 12000 }[e.season];
    for (let i = 0; i < n; i++) {
      const v = 0.65 + rnd(i, 3) * 0.7, life = (t / long * v + rnd(i)) % 1, base = rnd(i, 2) * W, sway = Math.sin(t / 900 * v + i * 2.1), col = [L.fill, R.fill, e.ours][i % 3];
      if (e.season === 'summer') { g.strokeStyle = tint || 'rgba(255,255,255,.75)'; g.lineWidth = 5; g.stroke(circle(base + sway * 26, e.H + 150 - life * span, 9 + rnd(i, 4) * 22)); }
      else if (e.season === 'winter') { g.fillStyle = tint || `rgba(255,255,255,${0.45 + rnd(i, 5) * 0.5})`; g.fill(circle(base + sway * 46, -150 + life * span, 5 + rnd(i, 4) * 11)); }
      else if (e.season === 'spring') { g.fillStyle = tint || col; g.fill(set(PETAL, ((base + life * 420 + sway * 50) % (W + 80)) - 40, -150 + life * span, 13 + rnd(i, 4) * 13, t / 1300 * v + i)); }
      else { g.fillStyle = tint || col; g.fill(set(LEAF, base + sway * 130, -150 + life * span, 26 + rnd(i, 4) * 26, sway * 1.1 + i)); }
    }
  }

  /* ── 계절의 그림: 표지, 한마디, 요약에 함께 쓴다 ── */
  function art(g, e, t, cy, r, img, show = 1) {
    const p = pop(on(t, 0, 1500)), [L, R] = e.P;
    if (e.season === 'spring') { // 두 송이가 자라 겹친다
      const far = mix(700, r * 0.575, p), turn = -Math.PI / 2 + (1 - p) * 2.2 + Math.sin(t / 2600) * 0.03, // 꽃잎 한 장씩이 마주 보고 겹친다
        k = r * (0.25 + 0.75 * clamp(p, 0, 1.1)) * (1 + Math.sin(t / 1100) * 0.012);
      overlap(g, e, set(BLOSSOM, C - far, cy, k, -turn), set(BLOSSOM, C + far, cy, k, turn), img, [C - r * 0.52, cy - r * 0.52, r * 1.04, r * 1.04], show);
    } else if (e.season === 'summer') { // 해가 두 사람 색의 수평선에 걸린다
      fill(g, e, L.fill); const sun = mix(cy - 900, cy - r * 0.18, p) + Math.sin(t / 1500) * 8;
      g.fillStyle = '#fff'; g.fill(circle(C, sun, r)); g.save(); g.clip(circle(C, sun, r * 0.94)); g.fillStyle = e.ours; g.fillRect(0, 0, W, e.H); if (img) { g.globalAlpha = show; Card.cover(g, img, C - r, sun - r, r * 2, r * 2); } g.restore();
      g.globalAlpha = 0.86; g.fillStyle = e.ours; g.fill(hill(e, cy + r * 0.3, 26, 620, t / 700)); g.globalAlpha = 1; g.fillStyle = R.fill; g.fill(hill(e, cy + r * 0.5, 30, 780, -t / 900 + 2));
    } else if (e.season === 'autumn') { // 잎 두 장이 흔들리며 내려와 포갠다
      const q = on(t, 0, 2100), fall = (s, late) => { const u = out(on(t, late, 1900)); return [C + s * r * 0.4 + Math.sin(u * 10) * 260 * (1 - u) * s, mix(-r * 1.4, cy, u), s * 0.5 + Math.sin(u * 8) * 1.4 * (1 - u) + Math.sin(t / 1400 + s) * 0.02 * q]; };
      const a = fall(-1, 0), b = fall(1, 220), k = r * 1.16;
      overlap(g, e, set(LEAF, a[0], a[1], k, a[2]), set(LEAF, b[0], b[1], k, b[2]), img, [C - r * 0.62, cy - r * 0.95, r * 1.24, r * 2.1], show);
      g.lineCap = 'round'; for (const [[x, y, turn], who] of [[a, L], [b, R]]) { g.save(); g.translate(x, y); g.rotate(turn); g.strokeStyle = who.fill; g.lineWidth = 20; g.beginPath(); g.moveTo(0, k * 0.96); g.lineTo(0, k * 1.16); g.stroke(); g.restore(); }
    } else { // 눈덩이 둘이 굴러와 붙고, 위에 눈이 쌓인다
      const far = mix(780, r * 0.47, p), a = circle(C - far, cy, r), b = circle(C + far, cy, r);
      overlap(g, e, a, b, img, [C - r * 0.56, cy - r, r * 1.12, r * 2], show);
      const cap = r * 0.3 * out(on(t, 1300, 5200)); if (cap > 2) for (const [one, x] of [[a, C - far], [b, C + far]]) {
        g.save(); g.clip(one); g.fillStyle = '#fff'; g.beginPath(); g.moveTo(x - r, cy - r - 10); for (let i = 0; i <= 40; i++) { const u = x - r + (i / 20) * r; g.lineTo(u, cy - r + cap + Math.sin(i * 0.9 + x) * cap * 0.16 + Math.sin(i * 0.37) * cap * 0.14); } g.lineTo(x + r, cy - r - 10); g.fill(); g.restore();
      }
    }
  }

  // 달력 위에 뜨는 가로 배너. 왼쪽에 그 계절의 모양이 움직이고, 오른쪽은 글자 자리로 비워 둔다
  function banner(g, e0, t) {
    const e = dress(e0), k = 0.36, z = 0.4; mood = e.season; fill(g, e, e.bg);
    g.save(); g.translate(215 - C * k, 0); g.scale(k, k);
    art(g, { ...e, H: e.H / k, wide: 1 }, t - 150, (e.H / k) * 0.5, { spring: 390, summer: 360, autumn: 400, winter: 360 }[e.season], e.img[0], out(on(t, 1300, 700)));
    g.restore(); g.save(); g.scale(z, z); air(g, { ...e, H: e.H / z }, t, { spring: 9, summer: 6, autumn: 5, winter: 16 }[e.season]); g.restore();
  }

  /* ── 말풍선 더미: 오래된 말이 맨 아래에 깔린다 ── */
  function pack(g, e, msgs, room) {
    const list = msgs.length > 64 ? Array.from({ length: 64 }, (_, i) => msgs[Math.floor((i * msgs.length) / 64)]) : msgs; // 많으면 고르게 덜어 글자가 읽히게 한다
    for (let s = 1.5; ; s *= 0.94) {
      const h = 92 * s, gap = 11 * s, full = W - 48, rows = [[]]; let x = 0;
      font(g, 40 * s, 600);
      for (const m of list) {
        const w = m.img ? h * 1.5 : clamp(g.measureText(m.text).width + 62 * s, h * 1.15, full * 0.72);
        if (x + w > full && rows.at(-1).length) { rows.push([]); x = 0; }
        rows.at(-1).push({ m, w }); x += w + gap;
      }
      if (rows.length * (h + gap) > room && s > 0.3) continue;
      const items = [];
      rows.forEach((row, r) => {
        const used = row.reduce((n, q) => n + q.w + gap, -gap), extra = r < rows.length - 1 ? (full - used) / row.length : 0; let at = 24;
        for (const q of row) { items.push({ m: q.m, x: at, y: e.H - 24 - (r + 1) * (h + gap) + gap, w: q.w + extra, h, s }); at += q.w + extra + gap; }
      });
      return items;
    }
  }
  // 열매가 떨어져 서로 밀어내며 자리 잡는 움직임을 미리 계산해 둔다
  function tumble(balls, floor, frames = 330) {
    const all = [];
    for (let f = 0; f < frames; f++) {
      for (let k = 0; k < 3; k++) {
        const live = balls.filter((b) => f >= b.at);
        for (const b of live) { b.vy += 5200 / 180 / 180; b.vx *= 0.996; b.x += b.vx; b.y += b.vy; b.turn += b.vx / b.r; if (b.y > floor - b.r) { b.y = floor - b.r; b.vy *= -0.28; b.vx *= 0.97; } if (b.x < b.r + 20) { b.x = b.r + 20; b.vx = Math.abs(b.vx) * 0.4; } if (b.x > W - 20 - b.r) { b.x = W - 20 - b.r; b.vx = -Math.abs(b.vx) * 0.4; } }
        for (let i = 0; i < live.length; i++) for (let j = i + 1; j < live.length; j++) {
          const a = live[i], b = live[j], dx = b.x - a.x, dy = b.y - a.y, len = Math.hypot(dx, dy) || 1, over = a.r + b.r + 6 - len; if (over <= 0) continue;
          const nx = dx / len, ny = dy / len, ma = b.r ** 2 / (a.r ** 2 + b.r ** 2), mb = 1 - ma, v = (b.vx - a.vx) * nx + (b.vy - a.vy) * ny;
          a.x -= nx * over * ma; a.y -= ny * over * ma; b.x += nx * over * mb; b.y += ny * over * mb;
          if (v < 0) { a.vx += v * nx * ma * 1.25; a.vy += v * ny * ma * 1.25; b.vx -= v * nx * mb * 1.25; b.vy -= v * ny * mb * 1.25; }
        }
      }
      all.push(balls.map((b) => [b.x, Math.min(b.y, floor - b.r), b.turn]));
    }
    return all;
  }

  /* ── 장면 ── */
  function scenes(d, e0) {
    const e1 = dress(e0), [L, R] = e1.P, total = d.by[L.id] + d.by[R.id], list = [], word = e1.word, year = new Date(e1.from).getFullYear();
    const add = (s) => { const draw = s.draw; list.push({ ms: 5400, share: true, light: e1.light, ...s, draw: (g, t, e, st) => { mood = e.season; draw(g, t, dress(e), st); } }); };
    const max = (xs) => Math.max(1, ...xs.map((x) => x.a + x.b));

    /* 표지 */
    const cover = () => add({ id: 'cover', ms: 4200, share: false, say: `${word}의 우리. ${e1.range}`, draw(g, t, e) {
      const s = 250, y1 = e.top + s * 0.95, y2 = y1 + s * 1.1, cy = mix(y2, e.bottom, 0.53), r = Math.min(400, (e.bottom - y2) * 0.44);
      fill(g, e, e.bg); if (e.season === 'autumn') air(g, e, t, 9);
      art(g, e, t - 200, cy, r, e.img[0], out(on(t, 1700, 700)));
      if (e.season !== 'autumn') air(g, e, t, { spring: 20, summer: 9, winter: 46 }[e.season]);
      rise(g, word, X - 10, y1, s, e.ink, on(t, 250, 1000)); rise(g, '우리', X - 10, y2, s, e.ink, on(t, 420, 1000));
      rise(g, `${year}년 ${e.range}`, X, e.bottom, 48, e.ink, on(t, 1200, 700), { weight: 650 });
    } });

    /* 퀴즈: 계절마다 묻는 것과 경계의 움직임이 다르다. less 는 작은 쪽이 이긴다 */
    const quiz = ({ q: lines, val, unit, less, tell, same }) => {
      const a = val[L.id], b = val[R.id]; if (!(a > 0 && b > 0)) return;
      const f = clamp(less ? a / (a + b) : b / (a + b), 0.3, 0.7), win = a === b ? null : (a > b) !== !!less ? L : R, deep = e1.season === 'autumn', ink = deep ? '#ffffff' : INK, shade = (p) => (deep ? p.deep : p.fill);
      add({ id: 'quiz', ms: 3800, quiz: true, light: deep, ask: lines.join(' '), say: `${lines.join(' ')} ${L.name} ${num(a)}${unit}, ${R.name} ${num(b)}${unit}`, draw(g, t, e, st) {
        const known = st.pick || e.safe, q = e.safe ? 9e3 : st.pick ? t - st.at : 0, go = known ? pop(on(q, 250, 1200)) : 0, mid = e.H * 0.54, edge = mix(mid, e.H * mix(0.75, 0.33, (f - 0.3) / 0.4), go);
        fill(g, e, shade(L)); g.fillStyle = shade(R);
        if (e.season === 'spring') g.fill(circle(C, edge + 1700 + Math.sin(t / 700) * 10, 1700));
        else if (e.season === 'summer') { const wild = known ? 1 + 2.2 * (1 - on(q, 300, 1500)) : 1; g.fill(hill(e, edge + 24, 24 * wild, 700, t / 420)); }
        else if (e.season === 'autumn') { const tilt = known ? (win === L ? 1 : win ? -1 : 0) * 90 * Math.exp(-q / 900) * Math.cos(q / 170) : Math.sin(t / 800) * 26; const p = new Path2D(); p.moveTo(0, edge + 20 - tilt); p.lineTo(W, edge + 20 + tilt); p.lineTo(W, e.H + 60); p.lineTo(0, e.H + 60); g.fill(p); }
        else g.fill(hill(e, edge + 20, 20, 900, 1.2, 12));
        if (e.season !== 'summer') air(g, e, t, e.season === 'winter' ? 34 : 7, e.season === 'winter' ? 'rgba(255,255,255,.85)' : e.season === 'autumn' ? 'rgba(255,255,255,.16)' : 'rgba(255,255,255,.4)');
        ask(g, e, known ? q + 1500 : Math.min(t, 1400), lines, ink, 1500, e.top + 100);
        const p = known ? out(on(q, 0, 400)) : 0, up = Math.max(edge - 80, e.top + 330);
        const side = (who, n, y, at) => {
          rise(g, who.name, X, y, size(g, who.name, 400, mix(150, 96, p)), ink, on(t, at, 700));
          if (known) { const c = Math.round(n * out(on(q, 350, 1000))), s = size(g, num(n) + unit, 500, 210), uw = s * 0.42; put(g, unit, W - X, y, uw, ink, { align: 'right' }); const w = g.measureText(unit).width; put(g, num(c), W - X - w - 8, y, s, ink, { align: 'right' }); }
        };
        side(L, a, up, 500); side(R, b, Math.min(edge + 290, e.bottom - (known ? 200 : 110)), 620);
        if (!known) rise(g, '누구일지 눌러 보세요', X, e.bottom, 46, ink, on(t, 1000, 700), { weight: 600 });
        else {
          const one = win ? tell(win, Math.abs(a - b)) : '둘이 똑같아요', two = !win ? same : Math.abs(a - b) <= (a + b) * 0.06 ? '거의 무승부예요' : e.safe ? '' : st.pick === win.id ? '바로 맞혔어요' : '생각이랑 달랐죠?';
          rise(g, one, X, e.bottom - (two ? 74 : 0), size(g, one, IN, 62), ink, on(q, 1300, 700)); if (two) rise(g, two, X, e.bottom, 46, ink, on(q, 1450, 700), { weight: 600 });
        }
      } });
    };
    const ga = (who) => Logic.josa(who.name, '이', '가');

    /* 사진: 봄은 꽃 모양으로 열리고, 여름은 물결이 걷히고, 가을은 한 장씩 쌓이고, 겨울은 김 서린 창을 닦는다 */
    const photo = () => e1.img[0] && add({ id: 'photo', light: true, ms: 6000, say: `${word}에 남긴 사진 ${e1.img.length}장`, draw(g, t, e, st) {
      const pics = e.img, best = e.best, full = (i, z = 0) => Card.cover(g, i, (-W * z) / 2, (-e.H * z) / 2, W * (1 + z), e.H * (1 + z)), title = [`${word}에`, '남긴 장면'];
      const shade = (a = 1) => { const s = g.createLinearGradient(0, 0, 0, e.H); s.addColorStop(0, `rgba(10,11,14,${0.5 * a})`); s.addColorStop(0.3, 'rgba(10,11,14,0)'); s.addColorStop(0.6, 'rgba(10,11,14,0)'); s.addColorStop(1, `rgba(10,11,14,${0.76 * a})`); g.fillStyle = s; g.fillRect(0, 0, W, e.H); };
      const step = 900, last = 1500 + (pics.length - 1) * step, order = [...pics.slice(1), pics[0]]; let ink = '#ffffff';
      if (e.season === 'spring' || e.season === 'summer') {
        fill(g, e, e.season === 'spring' ? L.fill : R.fill);
        order.forEach((im, i) => {
          const p = on(t, 1500 + i * step, 1100); if (!p || on(t, 1500 + (i + 1) * step, 1100) === 1 && i < order.length - 1) return; g.save(); // 다음 사진에 다 가린 것은 그리지 않는다
          if (e.season === 'spring') g.clip(set(BLOSSOM, C, e.H * 0.52, both(p) * 3400, (1 - p) * 2)); else g.clip(hill(e, mix(e.H + 90, -120, both(p)), 60, 760, t / 260));
          full(im, 0.12 * (1 - out(p))); g.restore();
        });
        ink = t > 1900 ? '#ffffff' : INK; const s = on(t, 1700, 700); if (s) shade(s);
      } else if (e.season === 'autumn') {
        fill(g, e, e.bg); air(g, e, t, 6); const w = 800, hh = Math.min(1000, e.bottom - e.top - 480), cy = e.top + 190 + hh / 2;
        order.forEach((im, i) => { const u = out(on(t, 1500 + i * step, 1000)); if (!u) return; const tilt = (i === order.length - 1 ? -0.02 : (rnd(i, 8) - 0.5) * 0.26);
          const card = ((st.cards ||= {})[i + '/' + hh] ||= (() => { const c = document.createElement('canvas'), q = c.getContext('2d'); c.width = w + 120; c.height = hh + 120; q.translate(60, 60); q.beginPath(); q.roundRect(0, 0, w, hh, 44); q.save(); q.shadowColor = 'rgba(0,0,0,.35)'; q.shadowBlur = 40; q.shadowOffsetY = 16; q.fillStyle = '#fff'; q.fill(); q.restore(); q.clip(); Card.cover(q, im, 0, 0, w, hh); return c; })()); // 그림자는 무거워 한 번만 그려 둔다
          g.save(); g.translate(C + Math.sin(u * 7) * 190 * (1 - u), mix(-hh, cy, u)); g.rotate(tilt + Math.sin(u * 6) * 0.7 * (1 - u)); g.drawImage(card, -w / 2 - 60, -hh / 2 - 60); g.restore(); });
      } else {
        const im = pics[0], clear = on(t, 4100, 900);
        if (!st.fog) { // 김 서린 창은 한 번만 그려 둔다
          const tiny = document.createElement('canvas'), c = (st.fog = document.createElement('canvas')), q = c.getContext('2d'); tiny.width = 36; tiny.height = 78; Card.cover(tiny.getContext('2d'), im, 0, 0, 36, 78);
          c.width = 270; c.height = Math.round((270 * e.H) / W); q.imageSmoothingQuality = 'high'; q.drawImage(tiny, 0, 0, c.width, c.height); q.fillStyle = 'rgba(226,232,240,.44)'; q.fillRect(0, 0, c.width, c.height);
        }
        if (clear < 1) {
          g.drawImage(st.fog, 0, 0, W, e.H); const q = both(on(t, 1700, 2300)), wipe = new Path2D(); // 손으로 닦은 자리
          for (let i = 0; i <= 70 * q; i++) { const u = i / 70, x = C + Math.sin(u * 15.7) * 400, y = mix(e.H * 0.27, e.H * 0.72, u); wipe.moveTo(x + 190, y); wipe.arc(x, y, 150 + rnd(i, 6) * 40, 0, 7); }
          if (q) { g.save(); g.clip(wipe); full(im); g.restore(); }
        }
        if (clear) { g.globalAlpha = clear; full(im); g.globalAlpha = 1; } shade(0.35 + 0.65 * clear); air(g, e, t, 26);
      }
      ask(g, e, t, title, ink, 1400);
      const at = e.season === 'winter' ? 3600 : last + 700; rise(g, best.title, X - 4, e.bottom - 76, size(g, best.title, IN, 150), '#ffffff', on(t, at, 900)); rise(g, best.sub, X, e.bottom, 46, '#ffffff', on(t, at + 250, 700), { weight: 600 });
    } });

    /* 한마디와 요약 */
    const close = () => {
      add({ id: 'type', ms: 6200, say: `${word}의 우리는 ${d.type.name}. ${d.type.line}`, draw(g, t, e) {
        fill(g, e, e.bg); const cy = e.top + (e.bottom - e.top) * 0.42;
        if (e.season === 'summer') { if (t < 1400) fill(g, e, L.fill); else art(g, e, t - 1400, cy, 330); } else if (t > 1400) art(g, e, t - 1400, cy, 360);
        air(g, e, t, { spring: 16, summer: 8, autumn: 7, winter: 40 }[e.season]);
        ask(g, e, t, [`${word}의 우리를`, '한마디로 하면'], e.ink);
        rise(g, d.type.name, X - 4, e.bottom - 96, size(g, d.type.name, IN, 168), e.ink, on(t, 2900, 1000)); rise(g, d.type.line, X, e.bottom, size(g, d.type.line, IN, 50, 600), e.ink, on(t, 3300, 800), { weight: 600 });
      } });
      add({ id: 'end', ms: 0, last: true, say: `${word} 요약`, draw(g, t, e) { poster(g, d, e.safe ? e : { ...e, bottom: e.bottom - 50 }, t); } });
    };

    const story = {
      /* 봄, 시작하는 계절: 자란 대화, 먼저 말 건 사람, 첫마디, 함께 간 곳 */
      spring() {
        const ws = d.weeks.slice(d.weeks.findIndex((w) => w.a + w.b)), best = ws.reduce((p, w) => (w.a + w.b > p.a + p.b ? w : p), ws[0]);
        add({ id: 'garden', ms: 7000, say: `주고받은 말 ${num(total)}개. ${day(best.at)}부터 한 주가 제일 많았다`, draw(g, t, e) {
          fill(g, e, e.bg); const base = e.bottom - 150, room = base - e.top - 620, gap = IN / Math.max(6, ws.length), top = max(ws); let grown = 0;
          ws.forEach((w, i) => {
            const n = w.a + w.b, x = X + gap * (i + 0.5), q = both(on(t, 1500 + i * 130, 1200)), tall = (70 + (room * n) / top) * q, x1 = x + Math.sin(t / 900 + i * 1.3) * 16 * (tall / room), y1 = base - tall; grown += n * q; if (!n || !q) return;
            g.strokeStyle = INK; g.lineWidth = 7; g.lineCap = 'round'; g.beginPath(); g.moveTo(x, base); g.quadraticCurveTo(x, base - tall * 0.5, x1, y1); g.stroke();
            if (tall > 130) { g.fillStyle = INK; g.fill(set(PETAL, x + (i % 2 ? 20 : -20), base - tall * 0.42, 19 * q, i % 2 ? 0.9 : -0.9)); }
            const r = Math.min(gap * 0.74, 78) * pop(on(t, 2450 + i * 130, 560)); if (r > 0) { g.fillStyle = w.a === w.b ? e.ours : (w[L.id] > w[R.id] ? L : R).fill; g.fill(set(BLOSSOM, x1, y1, r, i + t / 6000)); g.fillStyle = '#fff'; g.fill(circle(x1, y1, r * 0.2)); }
          });
          g.fillStyle = INK; g.fillRect(X - 20, base, (IN + 40) * out(on(t, 1300, 700)), 7);
          let was = -1; ws.forEach((w, i) => { const m = new Date(w.at).getMonth() + 1; if (m !== was && (was < 0 ? new Date(w.at).getDate() < 25 : true)) rise(g, `${m}월`, X + gap * (i + 0.5), base + 56, 36, e.sub, on(t, 1700 + i * 130, 600), { weight: 600, align: 'center' }); was = m; });
          air(g, e, t, 9); ask(g, e, t, ['봄 내내', '자라난 말'], e.ink); if (grown) count(g, e, Math.round(grown), total, e.top + 370, e.ink, on(t, 1700, 700));
          legend(g, e, e.top + 460, e.ink, on(t, 3000, 600), '그 주에 더 말한 사람의 색'); rise(g, `${day(best.at)}부터 한 주가 제일 활짝 폈어요`, X, e.bottom, 46, e.ink, on(t, 4300, 800), { weight: 650 });
        } });
        quiz({ q: ['누가 먼저', '말을 걸었을까?'], val: d.opener, unit: '번', tell: (w, n) => `${ga(w)} ${n}번 더 먼저 불렀어요`, same: '번갈아 불렀나 봐요' });
        if (d.hello) add({ id: 'hello', share: false, say: `봄의 첫마디: ${d.hello.text}`, draw(g, t, e) {
          const who = e.P.find((p) => p.id === d.hello.from), mine = who === R; fill(g, e, blend('#ffffff', who.fill, 0.5));
          const f = d.hello.n < 9 ? 124 : 96, lh = f * 1.3; font(g, f, 750); const lines = Card.wrap(g, d.hello.text, IN - 150, 4), w = Math.max(...lines.map((l) => g.measureText(l).width)) + f * 1.4, bh = lines.length * lh + f * 1.05, x = mine ? W - X - w : X, y = e.top + (e.bottom - e.top) * 0.44 - bh / 2;
          const root = x + w / 2, q = both(on(t, 1400, 1100)), y0 = e.H + 20, y1 = mix(y0, y + bh - 30, q); // 땅에서 줄기가 올라와 말풍선이 핀다
          if (q) { g.strokeStyle = INK; g.lineWidth = 12; g.lineCap = 'round'; g.beginPath(); g.moveTo(root, y0); g.quadraticCurveTo(root + 70, (y0 + y1) / 2, root, y1); g.stroke(); for (const [k, s] of [[0.36, 1], [0.6, -1]]) { const u = pop(on(q, k, 0.3)); if (u > 0) { g.fillStyle = INK; g.fill(set(PETAL, root + 34 + s * 52, mix(y0, y + bh, k), 58 * u, s * 0.95)); } } }
          const p = pop(on(t, 2350, 620)); if (p) { g.save(); g.translate(root, y + bh); g.scale(p, p); g.translate(-root, -y - bh); bubble(g, x, y, w, bh, who.fill, mine, 72); lines.forEach((l, i) => put(g, l, x + f * 0.7, y + f * 1.41 + i * lh, f, INK, { weight: 750 })); g.restore(); }
          air(g, e, t, 12, '#ffffff'); ask(g, e, t, ['우리 봄의', '첫마디'], INK); rise(g, `${day(d.hello.at)}, ${ga(who)} 먼저`, mine ? W - X : X, y - 44, 50, INK, on(t, 3000, 700), { weight: 650, align: mine ? 'right' : 'left' });
        } });
        const stops = d.walks.slice(0, 6);
        if (stops.length > 1) add({ id: 'walk', ms: 3200 + stops.length * 750, say: `봄에 함께한 날: ${stops.map((s) => `${day(s.at)} ${s.label}`).join(', ')}`, draw(g, t, e) {
          fill(g, e, e.bg); const y0 = e.top + 270, dy = (e.bottom - 40 - y0) / (stops.length - 0.4), pts = stops.map((s, i) => [i % 2 ? W * 0.68 : W * 0.2, y0 + dy * (i + 0.35)]), walk = on(t, 1500, stops.length * 750) * (stops.length - 1);
          g.fillStyle = INK; for (let i = 0; i < stops.length - 1; i++) for (let k = 1; k < 13; k++) { const u = k / 13; if (i + u > walk) break; const [ax, ay] = pts[i], [bx, by] = pts[i + 1], s = u * u * (3 - 2 * u), x = mix(ax, bx, s) + (k % 2 ? 9 : -9), y = mix(ay, by, u); g.fill(set(circle(0, 0, 1), x, y, 7)); }
          stops.forEach((s, i) => { const p = walk >= i ? pop(on(t, 1500 + i * 750, 520)) : 0; if (!p) return; const [x, y] = pts[i], right = i % 2; g.fillStyle = [L.fill, R.fill][i % 2]; g.fill(set(BLOSSOM, x, y, 84 * p, t / 5000 + i)); g.fillStyle = '#fff'; g.fill(circle(x, y, 17 * p));
            const q = on(t, 1650 + i * 750, 600), o = { align: right ? 'right' : 'left' }, tx = right ? x - 112 : x + 112; rise(g, s.label, tx, y + 8, size(g, s.label, 560, 68), e.ink, q, o); rise(g, day(s.at), tx, y + 60, 36, e.sub, q, { ...o, weight: 600 }); });
          air(g, e, t, 9); ask(g, e, t, ['봄에 함께', '걸은 길'], e.ink, 1200);
        } });
        photo();
      },
      /* 여름, 뜨거운 계절: 제일 뜨거웠던 날, 답장 속도, ㅋ, 자정을 넘긴 밤 */
      summer() {
        const hot = d.hot.a + d.hot.b;
        if (total > 9) add({ id: 'rays', ms: 6400, say: `제일 뜨거웠던 날은 ${day(d.hot.at)}, 하루에 ${hot}개. 여름 내내 주고받은 말 ${num(total)}개`, draw(g, t, e) {
          fill(g, e, e.bg); const cy = e.top + (e.bottom - e.top) * 0.45, r0 = 214, r1 = 456, n = d.daily.length, slot = TAU / Math.max(60, n), sweep = both(on(t, 1500, 2300)) * n, heat = 1 + Math.sin(t / 420) * 0.012;
          d.daily.forEach((x, i) => {
            const grow = pop(clamp(sweep - i)), a = i * slot - Math.PI / 2, w = slot * 0.37; let r = r0 * heat; g.globalAlpha = t > 3900 && x !== d.hot ? mix(1, 0.5, on(t, 3900, 500)) : 1;
            const both2 = x.a + x.b, tall = (r1 - r0) * Math.sqrt(both2 / hot) * grow; // 하루가 유난히 많아도 다른 날이 묻히지 않게 제곱근으로 줄인다
            for (const p of e.P) { const len = both2 && (tall * x[p.id]) / both2; if (len < 1) continue; g.fillStyle = p.fill; g.beginPath(); g.arc(C, cy, r + len, a - w, a + w); g.arc(C, cy, r, a + w, a - w, true); g.fill(); r += len + 3; }
            if (new Date(x.at).getDate() === 1) { g.globalAlpha = on(t, 1800, 500); put(g, `${new Date(x.at).getMonth() + 1}월`, C + Math.cos(a) * (r1 + 50), cy + Math.sin(a) * (r1 + 44) + 12, 34, e.sub, { weight: 650, align: 'center' }); }
          });
          g.globalAlpha = 1; g.fillStyle = e.ours; g.fill(circle(C, cy, (r0 - 14) * heat * pop(on(t, 1300, 600)))); const all = Math.round(total * clamp(sweep / n)), p = on(t, 1500, 500);
          if (p) { rise(g, '여름 내내', C, cy - 42, 42, INK, p, { weight: 700, align: 'center' }); put(g, `${num(all)}개`, C, cy + 54, size(g, `${num(total)}개`, 330, 112), INK, { align: 'center' }); }
          ask(g, e, t, ['여름에 제일', '뜨거웠던 날'], INK); rise(g, day(d.hot.at), X - 6, e.bottom - 80, 156, INK, on(t, 4000, 900)); legend(g, e, e.top + 170, INK, on(t, 2200, 500)); rise(g, `하루에 ${hot}개를 주고받았어요`, X, e.bottom, 46, INK, on(t, 4300, 700), { weight: 650 });
        } });
        if (d.reply.a && d.reply.b) quiz({ q: ['누가 답장이', '더 빨랐을까?'], val: d.reply, unit: '분', less: true, tell: (w, n) => `${ga(w)} 보통 ${n}분 더 빨라요`, same: '속도까지 똑같네요' });
        if (d.giggle.length > 2) add({ id: 'laugh', light: false, say: `${kk(d)} ${num(d.giggle.length)}개`, draw(g, t, e) {
          const who = d.funny ? e.P.find((p) => p.id !== d.funny) : R; fill(g, e, who.fill); air(g, e, t, 8);
          const all = [...d.giggle].slice(0, 220), top = e.top + 190, room = e.bottom - 430 - top; let c = 4; while (Math.ceil(all.length / c) * (IN / c) * 1.02 > room) c++;
          const cell = IN / c, step = Math.min(120, 1900 / all.length); // 탄산처럼 아래에서 솟아 물 위에 떠 있는다
          all.forEach((ch, i) => { const q = on(t, 1500 + i * step, 620); if (!q) return; const x = X + ((i % c) + 0.5) * cell, y = top + (Math.floor(i / c) + 0.5) * cell * 1.02, bob = Math.sin(t / 380 + (i % c) * 0.8 + Math.floor(i / c) * 0.5) * cell * 0.09; g.save(); g.translate(x, mix(e.H + 90, y, pop(q)) + bob); g.rotate(bob * 0.012); put(g, ch, 0, cell * 0.36, cell * 1.02, INK, { align: 'center' }); g.restore(); });
          ask(g, e, t, ['여름에 친', `${kk(d)}만 모으면`], INK); const n = clamp(Math.floor((t - 1500) / step) + 1, 0, all.length), y = e.bottom - (d.funny ? 150 : 20), txt = `${num(d.giggle.length)}개`;
          if (n) put(g, `${num(Math.round((n / all.length) * d.giggle.length))}개`, X - 6, y, size(g, txt, IN, 230), INK);
          if (d.funny) { const f = e.P.find((p) => p.id === d.funny); rise(g, `${ga(f)} 웃기면`, X, e.bottom - 56, 50, INK, on(t, 3700, 600), { weight: 650 }); rise(g, `${Logic.josa(who.name, '은', '는')} 못 참아요`, X, e.bottom + 8, 50, INK, on(t, 3820, 600), { weight: 650 }); }
        } });
        if (d.nights > 1) add({ id: 'nights', light: true, ms: 6600, say: `자정을 넘긴 밤 ${d.nights}번`, draw(g, t, e) {
          fill(g, e, NIGHT); const n = Math.min(26, d.nights), gap = Math.min(260, 3000 / n), y0 = e.top + 470, y1 = e.bottom - 240; let seen = 0; g.lineCap = 'round';
          for (let i = 0; i < n; i++) { // 밤 하나가 불꽃 하나
            const at = 1500 + i * gap, x = 130 + ((0.5 + i * 0.7549) % 1) * (W - 260), y = mix(y0, y1, (0.3 + i * 0.5698) % 1), up = on(t, at, 420), b = on(t, at + 420, 900), r = 74 + rnd(i, 4) * 96, col = e.P[i % 2].fill, two = i % 3 ? col : e.ours;
            if (up && !b) { const u = out(up); g.strokeStyle = col; g.lineWidth = 7; g.beginPath(); g.moveTo(x, mix(e.H, y, u) + 90 * (1 - up)); g.lineTo(x, mix(e.H, y, u)); g.stroke(); }
            if (!b) continue; seen++; const k = out(b), rays = 12 + (i % 3) * 3; g.globalAlpha = 0.55 + 0.45 * (1 - on(t, at + 1300, 900)) + 0.12 * Math.sin(t / 240 + i);
            for (let j = 0; j < rays; j++) { const a = (j / rays) * TAU + i, r2 = r * k * (j % 2 ? 0.74 : 1), ra = r2 * mix(0.05, 0.62, b); g.strokeStyle = j % 2 ? two : col; g.lineWidth = mix(11, 7, b); g.beginPath(); g.moveTo(x + Math.cos(a) * ra, y + Math.sin(a) * ra + 22 * b); g.lineTo(x + Math.cos(a) * r2, y + Math.sin(a) * r2 + 22 * b); g.stroke(); }
            g.globalAlpha = 1;
          }
          ask(g, e, t, ['잠들기 아까워', '자정을 넘긴 밤'], '#ffffff'); if (seen) count(g, e, Math.round((seen / n) * d.nights), d.nights, e.top + 370, '#ffffff', on(t, 1900, 600), '번');
          if (d.latest) { const [h, m] = d.latest.split(':').map(Number); rise(g, `제일 늦은 말은 ${h < 5 ? '새벽' : '밤'} ${h % 12 || 12}시 ${m}분`, X, e.bottom, 46, '#ffffff', on(t, 4700, 700), { weight: 650 }); }
        } });
        photo();
      },
      /* 가을, 거두는 계절: 쌓인 말, 많이 거둔 얘기, 글자 수, 제일 긴 말 */
      autumn() {
        add({ id: 'pile', ms: 6400, say: `쌓인 말 ${num(total)}개`, draw(g, t, e, st) {
          fill(g, e, e.bg); const key = e.H + (e.safe ? 's' : ''), items = (st[key] ||= pack(g, e, e.msgs, (e.H - e.top) * 0.54)), span = Math.min(3000, items.length * 90); let landed = 0;
          items.forEach((q, i) => {
            const p = on(t, 1500 + (i / items.length) * span, 1050); if (p > 0.8) landed++; if (!p) return;
            const u = 1 - (1 - p) ** 2, loose = 1 - u, mine = q.m.from === R.id, pic = q.m.img && e.shots[q.m.img]; // 낙엽처럼 좌우로 흔들리며 내려앉는다
            g.save(); g.translate(q.x + q.w / 2 + Math.sin(p * 9 + i) * 190 * loose, mix(-q.h, q.y, u) + q.h / 2); g.rotate(Math.sin(p * 8 + i * 2) * 0.85 * loose); g.translate(-q.w / 2, -q.h / 2); bubble(g, 0, 0, q.w, q.h, mine ? R.fill : L.fill, mine);
            if (pic) { g.beginPath(); g.roundRect(0, 0, q.w, q.h, q.h * 0.42); g.clip(); Card.cover(g, pic, 0, 0, q.w, q.h); }
            else if (!e.safe && q.m.text) { font(g, 40 * q.s, 600); g.fillStyle = INK; g.textAlign = 'center'; g.fillText(Card.fit(g, q.m.text.replace(/\n/g, ' '), q.w - 40 * q.s), q.w / 2, q.h / 2 + 14 * q.s); }
            g.restore();
          });
          ask(g, e, t, ['낙엽처럼', '쌓인 말'], e.ink); if (landed) count(g, e, Math.round((landed / items.length) * total), total, e.top + 370, e.ink, on(t, 1900, 700));
        } });
        if (d.topics[0]) add({ id: 'fruits', ms: 7600, say: `제일 많이 거둔 얘기: ${d.topics.map((x) => `${x.label} ${x.n}번`).join(', ')}`, draw(g, t, e, st) {
          fill(g, e, e.bg); const floor = e.bottom - 20, key = 'k' + floor; if (!st[key]) {
            const big = d.topics[0].n, words = d.words.slice(0, 7), balls = [...d.topics].reverse().map((q, i, all) => ({ q, r: mix(104, 252, Math.sqrt(q.n / big)), at: 14 + i * 26 + (i === all.length - 1 ? 22 : 0), x: [300, 800, 420, 700, 540][(i + 5 - all.length) % 5] }));
            words.forEach((w, i) => balls.push({ w, r: 74, at: 150 + i * 13, x: 200 + rnd(i, 9) * 680 })); balls.forEach((b) => Object.assign(b, { y: -b.r - 60, vx: (rnd(b.r, 3) - 0.5) * 2, vy: 0, turn: 0 })); st[key] = { balls, path: tumble(balls, floor) };
          }
          const { balls, path } = st[key], f = clamp((t - 1300) / 16.67, 0, path.length - 1), a = path[Math.floor(f)], b = path[Math.ceil(f)], k = f % 1;
          g.fillStyle = 'rgba(255,255,255,.2)'; g.fillRect(20, floor + 6, W - 40, 6);
          balls.forEach((ball, i) => {
            if (f < ball.at) return; const x = mix(a[i][0], b[i][0], k), y = mix(a[i][1], b[i][1], k), r = ball.r, rank = ball.q && d.topics.indexOf(ball.q);
            g.fillStyle = ball.w ? '#ffffff' : [e.ours, L.fill, R.fill, blend(L.fill, '#ffffff', 0.4), blend(R.fill, '#ffffff', 0.4)][rank]; g.fill(circle(x, y, r));
            g.strokeStyle = g.fillStyle; g.lineWidth = r * 0.09; g.lineCap = 'round'; g.beginPath(); g.moveTo(x, y - r * 0.94); g.quadraticCurveTo(x + r * 0.05, y - r * 1.12, x + r * 0.2, y - r * 1.17); g.stroke();
            if (ball.w) put(g, ball.w, x, y + 16, size(g, ball.w, r * 1.55, 46), INK, { weight: 750, align: 'center' });
            else { put(g, ball.q.label, x, y + r * 0.02, size(g, ball.q.label, r * 1.62, r * 0.42), INK, { align: 'center' }); put(g, `${ball.q.n}번`, x, y + r * 0.36, r * 0.24, INK, { weight: 700, align: 'center' }); }
          });
          ask(g, e, t, ['가을에 제일 많이', '거둔 얘기'], e.ink, 1200); const win = d.topics[0]; rise(g, win.label, X - 6, e.top + 330, size(g, win.label, IN, 200), e.ink, on(t, 4300, 1000)); rise(g, `${num(win.n)}번이나 나왔어요`, X, e.top + 410, 48, e.ink, on(t, 4700, 700), { weight: 650 });
        } });
        quiz({ q: ['누가 더', '길게 썼을까?'], val: d.chars, unit: '자', tell: (w, n) => `${ga(w)} ${num(n)}자 더 썼어요`, same: '글자 수까지 맞췄네요' });
        if (d.long?.n > 11) add({ id: 'letter', share: false, ms: 5200 + d.long.n * 45, say: `제일 길게 써 준 말: ${d.long.text}`, draw(g, t, e) {
          const who = e.P.find((p) => p.id === d.long.from); fill(g, e, e.bg); air(g, e, t, 6);
          const top = e.top + 200, w = IN + 40, room = e.bottom - 130 - top, u = out(on(t, 1400, 1300)); if (!u) return ask(g, e, t, ['제일 길게', '써 준 말'], e.ink);
          let f = 104, lines; do { g.font = `400 ${f}px ${PEN}`; g.letterSpacing = '0px'; lines = Card.wrap(g, d.long.text, w - 130, 30); f -= 3; } while (f > 48 && lines.length * f * 1.42 > room - 170); f += 3;
          const lh = f * 1.42, hh = Math.max(420, lines.length * lh + 170), typed = Math.floor((t - 2600) / 45); let left = typed; // 편지지 한 장이 내려앉고 글씨가 적힌다
          g.save(); g.translate(C + Math.sin(u * 7) * 200 * (1 - u), mix(-hh, top + hh / 2, u)); g.rotate(-0.018 + Math.sin(u * 6) * 0.5 * (1 - u)); g.translate(-w / 2, -hh / 2); g.fillStyle = '#fdfdfb'; g.beginPath(); g.roundRect(0, 0, w, hh, 36); g.fill();
          g.fillStyle = 'rgba(21,22,26,.1)'; for (let y = 84 + lh; y < hh - 40; y += lh) g.fillRect(56, y + 6, w - 112, 3); g.fillStyle = who.fill; g.fill(circle(w - 74, 62, 22));
          g.font = `400 ${f}px ${PEN}`; g.letterSpacing = '0px'; g.fillStyle = INK; g.textAlign = 'left'; lines.forEach((l, i) => { if (left > 0) g.fillText([...l].slice(0, left).join(''), 65, 84 + lh * (i + 1) - f * 0.16); left -= [...l].length; }); g.restore();
          ask(g, e, t, ['제일 길게', '써 준 말'], e.ink); rise(g, `${day(d.long.at)}, ${ga(who)} 쓴 ${d.long.n}자`, X, e.bottom, 50, e.ink, on(t, 2700, 800), { weight: 650 });
        } });
        photo();
      },
      /* 겨울, 붙어 있는 계절: 쌓인 말, 챙긴 말, 더 챙긴 사람, 마음 받은 말, 오래 깨어 있던 시간 */
      winter() {
        add({ id: 'snow', ms: 6800, say: `눈처럼 쌓인 말 ${num(total)}개`, draw(g, t, e, st) {
          fill(g, e, e.bg); const key = 'd' + e.H, per = Math.ceil(total / 640); if (!st[key]) {
            const seq = e.msgs.filter((_, i) => i % per === 0), room = (e.H - e.top) * 0.46, s = Math.min(104, Math.sqrt((W * room) / (seq.length * 0.87))), cols = Math.floor(W / s), step = W / cols, dots = [];
            let k = 0; for (let row = 0; k < seq.length; row++) { const spots = Array.from({ length: cols - (row % 2) }, (_, i) => i).sort((p, q) => rnd(p + row * 31, 5) - rnd(q + row * 31, 5)); for (const c of spots) if (k < seq.length) dots.push({ x: (c + 0.5 + (row % 2) / 2) * step, y: e.H - step * 0.5 - row * step * 0.87, who: seq[k++].from }); }
            st[key] = { dots, r: step * 0.47 };
          }
          const { dots, r } = st[key], span = Math.min(3200, dots.length * 60); let n = 0; air(g, e, t, 30, 'rgba(255,255,255,.35)');
          dots.forEach((q, i) => { const p = on(t, 1500 + (i / dots.length) * span, 1300); if (!p) return; if (p > 0.95) n++; const u = p * (2 - p); g.fillStyle = (q.who === L.id ? L : R).fill; g.fill(circle(q.x + Math.sin(p * 7 + i) * 60 * (1 - u), mix(-r * 2, q.y, u), r)); });
          ask(g, e, t, ['눈처럼', '쌓인 말'], e.ink); if (n) count(g, e, Math.round((n / dots.length) * total), total, e.top + 370, e.ink, on(t, 2300, 800)); legend(g, e, e.top + 460, e.ink, on(t, 2800, 600), per > 1 ? `눈송이 하나에 ${per}마디` : '눈송이 하나에 한마디');
        } });
        const warm = d.care.a + d.care.b;
        if (warm > 2) add({ id: 'warm', ms: 6200, say: `서로 챙긴 말 ${warm}번: ${d.warm.join(', ')}`, draw(g, t, e) {
          fill(g, e, e.bg); const heat = on(t, 2700, 2000), glow = g.createRadialGradient(C, e.bottom - 200, 60, C, e.bottom - 200, 1100); glow.addColorStop(0, R.fill); glow.addColorStop(1, 'rgba(0,0,0,0)'); g.globalAlpha = 0.34 * heat; g.fillStyle = glow; g.fillRect(0, 0, W, e.H); g.globalAlpha = 1;
          air(g, e, t, Math.round(34 * (1 - heat * 0.7))); let x = X, y = e.top + 500, s = 92; // 얼어 있던 말이 아래에서부터 두 사람 색으로 녹는다
          d.warm.slice(0, 11).forEach((w, i) => {
            font(g, s, 750); const bw = g.measureText(w).width + 100, bh = s * 1.92; if (x + bw > W - X) { x = X; y += bh + 20; } if (y + bh > e.bottom - 90) return;
            const p = out(on(t, 1500 + i * 110, 800)); if (p) { const melt = on(t, 2700 + (1 - (y - e.top) / (e.bottom - e.top)) * 1500, 700), who = i % 2 ? R : L; g.globalAlpha = p; bubble(g, x, y - (1 - p) * 60, bw, bh, blend('#3b3f4a', who.fill, melt), i % 2); put(g, w, x + bw / 2, y - (1 - p) * 60 + bh * 0.62, s, blend('#b9c0cc', INK, melt), { weight: 750, align: 'center' }); g.globalAlpha = 1; }
            x += bw + 18;
          });
          ask(g, e, t, ['추울 때 건넨', '따뜻한 말'], e.ink); count(g, e, Math.round(warm * out(on(t, 1700, 1400))), warm, e.top + 370, e.ink, on(t, 1700, 700), '번'); rise(g, '한마디씩 온도가 올라갔어요', X, e.bottom, 50, e.ink, on(t, 4300, 800), { weight: 650 });
        } });
        quiz({ q: ['누가 더 많이', '챙겨 줬을까?'], val: d.care, unit: '번', tell: (w, n) => `${ga(w)} ${n}번 더 챙겼어요`, same: '서로 똑같이 챙겼어요' });
        if (d.quote) add({ id: 'heart', share: false, say: `반응을 제일 많이 받은 말: ${d.quote}`, draw(g, t, e) {
          const who = e.P.find((p) => p.id === d.quoteBy), mine = who === R, f = d.quote.length < 11 ? 124 : d.quote.length < 24 ? 100 : 82, lh = f * 1.3, pad = f * 0.72; fill(g, e, e.bg); font(g, f, 750);
          const lines = Card.wrap(g, d.quote, IN - pad * 2, 5), w = Math.max(...lines.map((l) => g.measureText(l).width)) + pad * 2, bh = lines.length * lh + f * 1.05, x = mine ? W - X - w : X, y = e.top + (e.bottom - e.top) * 0.5 - bh / 2, p = out(on(t, 1600, 1000)), k = pop(on(t, 2700, 460));
          if (k) { const s = g.createRadialGradient(x + w / 2, y + bh / 2, 20, x + w / 2, y + bh / 2, 900); s.addColorStop(0, who.fill); s.addColorStop(1, 'rgba(0,0,0,0)'); g.globalAlpha = clamp(k) * (0.42 + 0.07 * Math.sin(t / 500)); g.fillStyle = s; g.fillRect(0, 0, W, e.H); g.globalAlpha = 1; }
          air(g, e, t, 30); if (p) { g.save(); g.globalAlpha = p; g.translate(0, -(1 - p) * 90); bubble(g, x, y, w, bh, who.fill, mine, 72); lines.forEach((l, i) => put(g, l, x + pad, y + f * 1.41 + i * lh, f, INK, { weight: 750 })); g.restore(); }
          if (k) { g.save(); g.translate(mine ? x + 30 : x + w - 30, y + bh + 6); g.scale(k, k); g.fillStyle = '#fff'; g.fill(circle(0, 0, 78)); font(g, 84, 400); g.textAlign = 'center'; g.fillText(e.emoji, 0, 31); g.restore(); }
          ask(g, e, t, ['마음을 제일', '많이 받은 말'], e.ink); rise(g, `${ga(who)} 한 말`, X, e.bottom, 50, e.ink, on(t, 2900, 700), { weight: 650 });
        } });
        if (total > 4) add({ id: 'clock', ms: 6000, say: `제일 많이 얘기한 시간 ${d.peak}. ${L.name} 색과 ${R.name} 색으로 시간마다 주고받은 말을 쌓았다`, draw(g, t, e) {
          fill(g, e, NIGHT); air(g, e, t, 18, 'rgba(255,255,255,.3)'); const cy = e.top + (e.bottom - e.top) * 0.53, r0 = 232, r1 = 446, top = max(d.hours), slot = TAU / 24, sweep = both(on(t, 1500, 2100)) * 24, seen = on(t, 1400, 500);
          ask(g, e, t, ['긴 겨울밤', '제일 잘 통하는 시간'], '#ffffff'); g.globalAlpha = seen; g.strokeStyle = 'rgba(255,255,255,.16)'; g.lineWidth = 3; g.stroke(circle(C, cy, r0 - 14));
          for (const [h, name] of [[0, '자정'], [6, '6시'], [12, '정오'], [18, '18시']]) { const a = h * slot - Math.PI / 2; put(g, name, C + Math.cos(a) * 172, cy + Math.sin(a) * 180 + 12, 33, e.sub, { weight: 600, align: 'center' }); }
          d.hours.forEach((h, i) => { let r = r0; const n = h.a + h.b, tall = (r1 - r0) * Math.sqrt(n / top), grow = pop(clamp(sweep - i)), a = i * slot - Math.PI / 2, w = slot * 0.36; g.globalAlpha = t > 3700 && i !== d.peakHour ? mix(1, 0.42, on(t, 3700, 400)) : 1; for (const p of e.P) { const len = n && (tall * h[p.id] * grow) / n; if (len < 1) continue; g.fillStyle = p.fill; g.beginPath(); g.arc(C, cy, r + len, a - w, a + w); g.arc(C, cy, r, a + w, a - w, true); g.fill(); r += len + 5; } });
          g.globalAlpha = 1; const [part, hour] = d.peak.split(' '), p = on(t, 3700, 700); rise(g, part, C, cy - 40, 46, '#ffffff', p, { weight: 700, align: 'center' }); rise(g, hour, C, cy + 72, 112, '#ffffff', p, { align: 'center' }); legend(g, e, e.bottom, '#ffffff', seen);
        } });
        photo();
      },
    };
    cover(); if (total) story[e1.season](); close();
    return list;
  }

  /* ── 마지막 장: 한 장 요약. 그대로 공유 이미지가 된다 ── */
  function poster(g, d, e0, t = 9e3) {
    const e = dress(e0), show = e.show || {}, [L, R] = e.P, n = (v, u) => num(v) + u, first = d.opener.a === d.opener.b ? '똑같이' : e.P.find((p) => d.opener[p.id] === Math.max(d.opener.a, d.opener.b)).name; mood = e.season;
    const base = { count: ['stats', '주고받은 말', n(d.count, '개')], top: d.topics[0] && ['topics', '제일 많이 한 얘기', d.topics[0].label], days: d.days > 0 && ['moments', '함께 보낸 날', n(d.days, '일')], peak: d.count > 4 && ['stats', '잘 통하는 시간', d.peak] };
    const own = e.today ? [] : { spring: [['stats', '먼저 말 건 사람', first], base.days], summer: [['stats', '제일 뜨거웠던 날', day(d.hot.at)], d.nights > 0 && ['stats', '자정을 넘긴 밤', n(d.nights, '번')], d.giggle.length > 2 && ['stats', `같이 친 ${kk(d)}`, n(d.giggle.length, '개')]],
      autumn: [d.topics[0] && ['topics', '많이 거둔 얘기', d.topics[0].label], ['stats', '함께 쓴 글자', n(d.chars.a + d.chars.b, '자')], base.days], winter: [d.care.a + d.care.b > 0 && ['stats', '따뜻한 말', n(d.care.a + d.care.b, '번')], base.peak] }[e.season];
    const facts = [...own, base.count, !own.some((f) => f && f[0] === 'topics') && base.top, base.days, base.peak].filter((f, i, all) => f && show[f[0]] !== false && all.findIndex((q) => q && q[1] === f[1]) === i).slice(0, 4);
    const line = e.line || (show.quote && d.quote ? `“${d.quote}”` : ''), rows = Math.ceil(facts.length / 2), low = e.bottom - 96 - rows * 158, y0 = e.top + 262 + (line ? 70 : 0), cy = (y0 + low) / 2, r = Math.min(352, (low - y0) / 2 - 34), sea = e.season === 'summer';
    fill(g, e, e.bg); if (e.season === 'autumn') { g.globalAlpha = 0.28; air(g, e, t, 6); g.globalAlpha = 1; }
    art(g, e, t - 150, sea ? cy - r * 0.06 : cy, sea ? r * 0.92 : r, e.img[0], out(on(t, 1300, 700))); if (e.season !== 'autumn') { g.globalAlpha = 0.6; air(g, e, t, { spring: 10, summer: 6, winter: 34 }[e.season]); g.globalAlpha = 1; }
    rise(g, e.today ? '오늘 우리는' : `${e.word}의 우리는`, X, e.top + 40, 48, e.ink, on(t, 80, 600), { weight: 650 }); rise(g, d.type.name, X - 4, e.top + 196, size(g, d.type.name, IN, 150), e.ink, on(t, 180, 900));
    if (line) { font(g, 46, 600); rise(g, Card.fit(g, line, IN), X, e.top + 278, 46, e.ink, on(t, 400, 600), { weight: 600 }); }
    const k = on(t, 1200, 500), tag = (p, x, y, align) => put(g, p.name, x, y, size(g, p.name, r * 0.72, 54), INK, { align });
    if (k) { g.globalAlpha = k; if (sea) { tag(L, X, cy + r * 0.12, 'left'); tag(R, W - X, cy + r * 0.66, 'right'); } else { const far = e.season === 'autumn' ? 0.72 : 0.98, dy = e.season === 'autumn' ? -r * 0.12 : 18; tag(L, C - r * far, cy + dy, 'center'); tag(R, C + r * far, cy + dy, 'center'); } g.globalAlpha = 1; }
    const ink = sea ? INK : e.ink, sub = sea ? 'rgba(21,22,26,.7)' : e.sub;
    facts.forEach(([, k2, v], i) => { const x = X + (i % 2) * (IN / 2 + 10), y = low + 62 + Math.floor(i / 2) * 158, p = on(t, 900 + i * 130, 700); rise(g, k2, x, y, 36, sub, p, { weight: 600 }); rise(g, v, x - 2, y + 74, size(g, v, IN / 2 - 20, 66), ink, p); });
    put(g, `${L.name} & ${R.name}, ${e.dplus}`, X, e.bottom, 36, sub, { weight: 650 }); put(g, 'ForUS', W - X, e.bottom, 36, sub, { weight: 750, align: 'right' });
  }

  /* ── 장면 사이: 꽃이 열리고, 물이 차고, 낙엽처럼 떨어지고, 눈이 덮는다 ── */
  function cross(g, e, p, side, old, next) {
    if (e.season === 'autumn') { next(); const u = p * p; g.save(); g.translate(C + Math.sin(p * 5) * 160 * side, e.H / 2 + u * e.H * 1.3); g.rotate(p * 0.55 * side); g.translate(-C, -e.H / 2); old(); g.restore(); return; }
    old(); g.save(); // 앞서 지나가는 테두리가 있어야 바탕색이 같은 두 장면 사이에서도 움직임이 보인다
    if (e.season === 'spring') { const k = both(p) * 3400, turn = (1 - p) * 1.6 * side; g.fillStyle = e.ours; g.fill(set(BLOSSOM, C, e.H * 0.54, k * 1.16, turn)); g.clip(set(BLOSSOM, C, e.H * 0.54, k, turn)); }
    else if (e.season === 'summer') { const y = mix(e.H + 230, -140, both(p)); g.fillStyle = e.ours; g.fill(hill(e, y - 110, 50, 860, p * 7 * side + 1)); g.clip(hill(e, y, 58, 720, p * 9 * side)); }
    else {
      const snow = (late) => { const all = new Path2D(), s = W / 6; for (let y = 0, r = 0; y < e.H + s; y += s * 0.86, r++) for (let x = 0; x <= 6; x++) { const q = out(clamp(p * 2.4 - late - (y / e.H) * 0.8 - rnd(x + r * 9, 4) * 0.28)); if (q > 0) { const cx = (x + (r % 2) / 2) * s, k = q * s * 0.78; all.moveTo(cx + k, y); all.arc(cx, y, k, 0, TAU); } } return all; };
      g.fillStyle = '#ffffff'; g.fill(snow(0)); g.clip(snow(0.3));
    }
    next(); g.restore();
  }

  window.Story = { W, scenes, poster, cross, banner };
})();
