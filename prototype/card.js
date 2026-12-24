// 공유 카드(1080×1920)와 예시 사진을 캔버스에 그린다. 집계는 logic.js 의 recap 이 한다.
(function () {
  const W = 1080, H = 1920;
  const INK = '#17191e', FAINT = '#6d727c', PAPER = '#fdfdfc';
  const PEN = '"Ownglyph ParkDaHyun", "Malgun Gothic", cursive';
  const SANS = '"SUITE Variable", "Apple SD Gothic Neo", "Malgun Gothic", sans-serif';
  const p2 = (n) => String(n).padStart(2, '0');
  const md = (t) => { const d = new Date(t); return `${p2(d.getMonth() + 1)}.${p2(d.getDate())} ${'일월화수목금토'[d.getDay()]}`; };

  // 예시 사진은 Unsplash 원본 주소를 그대로 불러 쓴다. 못 불러오면 캔버스로 그린 그림으로 대신한다.
  const shot = (id, w, h, more = '') => `https://images.unsplash.com/photo-${id}?w=${w}&h=${h}&fit=crop&q=75&fm=webp${more}`;
  const PHOTOS = {
    dusk: { img: shot('1768006273763-85c9ff25e5fa', 960, 720), w: 960, h: 720 },
    river: { img: shot('1733479626222-571bf29b25fe', 900, 1125), w: 900, h: 1125 },
    udon: { img: shot('1618841557871-b4664fbf0cb3', 900, 1125), w: 900, h: 1125 },
    blossom: { img: shot('1712978354896-3e1e4600d276', 900, 1125), w: 900, h: 1125 }, picnic: { img: shot('1731186622228-38f68d3f64ad', 900, 1125), w: 900, h: 1125 }, lamp: { img: shot('1745465727552-964fa8631945', 900, 1125), w: 900, h: 1125 },
    wave: { img: shot('1500375592092-40eb2168fd21', 900, 1125), w: 900, h: 1125 }, fire: { img: shot('1557862534-78d9e21e86ad', 900, 1125), w: 900, h: 1125 }, bingsu: { img: shot('1771209802058-3b40ce534905', 900, 1125), w: 900, h: 1125 },
    wall: { img: shot('1716330057070-b3476ee6841f', 900, 1125), w: 900, h: 1125 }, ginkgo: { img: shot('1776870475309-892114f5c3ae', 900, 1125), w: 900, h: 1125 }, snow: { img: shot('1705978594179-eec60b0839a1', 900, 1125), w: 900, h: 1125 },
  };
  const fallback = (src) => { const k = Object.keys(PHOTOS).find((n) => PHOTOS[n].img === src); return k ? sample(k) : null; };
  // decode() 는 창이 가려져 있으면 끝나지 않을 수 있어 load 이벤트를 쓴다
  const load = (src) => new Promise((ok) => {
    const get = (s, last) => { const i = new Image(); i.crossOrigin = 'anonymous'; i.onload = () => ok(i); i.onerror = () => { const f = !last && fallback(src); if (f) get(f, true); else ok(null); }; i.src = s; };
    get(src);
  });
  function cover(g, i, x, y, w, h) {
    const k = Math.max(w / i.width, h / i.height), sw = w / k, sh = h / k;
    g.drawImage(i, (i.width - sw) / 2, (i.height - sh) / 2, sw, sh, x, y, w, h);
  }
  // 그 주의 사진을 흐려서 배경으로 깐다
  function backdrop(g, i) {
    const t = document.createElement('canvas'); t.width = 54; t.height = 96; cover(t.getContext('2d'), i, 0, 0, 54, 96);
    g.save(); g.filter = 'blur(44px) saturate(1.3)'; g.imageSmoothingQuality = 'high'; g.drawImage(t, -90, -90, W + 180, H + 180); g.restore();
    const s = g.createLinearGradient(0, 0, 0, H); s.addColorStop(0, 'rgba(8,10,18,.12)'); s.addColorStop(0.6, 'rgba(8,10,18,.2)'); s.addColorStop(1, 'rgba(8,10,18,.62)');
    g.fillStyle = s; g.fillRect(0, 0, W, H);
  }

  function fit(g, text, max) {
    if (g.measureText(text).width <= max) return text;
    while (text && g.measureText(text + '…').width > max) text = text.slice(0, -1);
    return text.trimEnd() + '…';
  }
  function wrap(g, text, max, limit) {
    const lines = []; let row = '';
    for (const word of text.split(/(?<=\s)/)) {
      if (row && g.measureText(row + word).width > max) { lines.push(row.trim()); row = word; } else row += word;
    }
    lines.push(row.trim());
    if (lines.length > limit) lines.splice(limit - 1, lines.length, lines.slice(limit - 1).join(' '));
    return lines.map((l) => fit(g, l, max));
  }

  function fonts(d, o) {
    const text = JSON.stringify(d.topics) + JSON.stringify(d.moments) + (d.quote || '') + o.line + o.names.join('') + o.dplus +
      '0123456789.-+& …“”이번주오늘제일많이했다한얘기엔우리날짜메시지사진개장일째함께보낸또반응받은말웃보관용ForUS를을했다엔월화수목금토요';
    return Promise.all([`400 40px ${PEN}`, `500 40px ${SANS}`, `850 40px ${SANS}`].map((f) => document.fonts.load(f, text).catch(() => {})));
  }

  /* ── 티켓 ───────────────────────────────────────
     아래쪽은 두 사람의 색으로 나뉜 보관용 반쪽이다. 가운데 도장은 두 반쪽에 걸쳐 찍힌다. */
  async function ticket(g, d, o) {
    const TW = 880, TH = 1640, X = (W - TW) / 2, Y = 118, PAD = 62, IN = TW - PAD * 2, STUB = 250, S = TH - STUB, R = 46, N = 30;
    const ops = [], top = o.show.topics && d.topics[0]; let y = 0;
    const add = (h, fn) => { const at = y; if (fn) ops.push((oy) => fn(oy + at)); y += h; };
    const write = (text, x, at, size, weight, color = INK, align = 'left') => { g.font = `${weight} ${size}px ${SANS}`; g.fillStyle = color; g.textAlign = align; g.fillText(text, x, at); };
    const title = top ? top.label : `${o.word || '오늘'} 우리`;
    const label = top ? `${o.word ? `${o.word}에` : '오늘'} 제일 많이 한 얘기` : '';

    add(54);
    if (label) add(50, (at) => write(label, PAD, at + 34, 34, 600, FAINT));
    g.font = `850 104px ${SANS}`; const big = g.measureText(title).width <= IN ? 104 : 78;
    g.font = `850 ${big}px ${SANS}`;
    for (const l of wrap(g, title, IN, 2)) add(big * 1.16, (at) => write(l, PAD - 4, at + big * 0.92, big, 850));
    if (o.line) { add(8); g.font = `600 40px ${SANS}`; for (const l of wrap(g, o.line, IN, 2)) add(54, (at) => write(l, PAD, at + 40, 40, 600)); }
    add(38);
    const facts = [o.word ? ['날짜', `${md(o.from).slice(0, 5)} - ${md(o.now).slice(0, 5)}`] : ['날짜', md(o.now)], ['우리', o.dplus],
      o.show.stats && ['메시지', `${d.count}개`], o.show.stats && d.sent && ['사진', `${d.sent}장`]].filter(Boolean).slice(0, 4);
    const widths = facts.map(([, v]) => { g.font = `750 40px ${SANS}`; return g.measureText(v).width; }), space = Math.min(64, (IN - widths.reduce((a, b) => a + b, 0)) / Math.max(1, facts.length - 1));
    add(88, (at) => { let x = PAD; facts.forEach(([k, v], i) => { write(k, x, at + 26, 28, 600, FAINT); write(v, x, at + 74, 40, 750); x += widths[i] + space; }); });
    g.font = `650 32px ${SANS}`; // 다 들어가는 만큼만 적고 중간에서 자르지 않는다
    const list = (xs) => { let out = xs[0] || ''; for (const x of xs.slice(1)) if (g.measureText(`${out}, ${x}`).width <= IN - 240) out += ', ' + x; else break; return out; };
    const rows = [
      o.show.topics && d.topics.length > 1 && ['또 많이 한 얘기', list(d.topics.slice(1, 4).map((t) => `${t.label} ${t.n}`))],
      o.show.moments && d.moments.length && ['함께 보낸 날', list(d.moments.map((m) => m.label))],
      o.show.quote && d.quote && ['반응 받은 말', `“${d.quote}”`],
    ].filter(Boolean);
    if (rows.length) add(26);
    for (const [k, v] of rows) add(72, (at) => { g.fillStyle = 'rgba(23,25,30,.12)'; g.fillRect(PAD, at, IN, 2); write(k, PAD, at + 48, 30, 600, FAINT); g.font = `650 32px ${SANS}`; write(fit(g, v, IN - 240), TW - PAD, at + 48, 32, 650, INK, 'right'); });
    add(44);

    const PH = S - y, pic = d.photos[0] && await load(d.photos[0].img);
    g.save(); g.translate(X, Y);
    g.beginPath(); g.moveTo(R, 0); g.arcTo(TW, 0, TW, R, R); g.lineTo(TW, S - N); g.arc(TW, S, N, -Math.PI / 2, Math.PI / 2, true); g.arcTo(TW, TH, TW - R, TH, R);
    g.arcTo(0, TH, 0, TH - R, R); g.lineTo(0, S + N); g.arc(0, S, N, Math.PI / 2, -Math.PI / 2, true); g.arcTo(0, 0, R, 0, R); g.closePath();
    g.shadowColor = 'rgba(12,13,16,.34)'; g.shadowBlur = 70; g.shadowOffsetY = 30; g.fillStyle = PAPER; g.fill(); g.shadowColor = 'transparent';
    g.save(); g.clip();
    const [left, right] = o.colors;
    if (pic) cover(g, pic, 0, 0, TW, PH);
    else { // 사진이 없으면 두 색이 겹친 그림을 놓는다
      const r = Math.min(PH * 0.44, 270), c = PH / 2 + 14;
      const disc = (x, f) => { g.fillStyle = f; g.beginPath(); g.arc(x, c, r, 0, 7); g.fill(); };
      disc(TW / 2 - r * 0.6, left); disc(TW / 2 + r * 0.6, right);
      g.save(); g.beginPath(); g.arc(TW / 2 - r * 0.6, c, r, 0, 7); g.clip(); disc(TW / 2 + r * 0.6, o.ours); g.restore();
    }
    ops.forEach((f) => f(PH));
    g.fillStyle = left; g.fillRect(0, S, TW / 2, STUB); g.fillStyle = right; g.fillRect(TW / 2, S, TW / 2, STUB);
    g.strokeStyle = 'rgba(23,25,30,.5)'; g.lineWidth = 7; g.lineCap = 'round'; g.setLineDash([0, 20]);
    g.beginPath(); g.moveTo(N + 24, S); g.lineTo(TW - N - 20, S); g.moveTo(TW / 2, S + 24); g.lineTo(TW / 2, TH - 14); g.stroke(); g.setLineDash([]);
    g.fillStyle = o.ours; g.beginPath(); g.arc(TW / 2, S + STUB / 2 + 4, 82, 0, 7); g.fill();
    write(o.dplus, TW / 2, S + STUB / 2 + 18, 38, 850, INK, 'center');
    g.font = `850 60px ${SANS}`;
    const half = TW / 2 - PAD - 100;
    write('보관용', PAD, S + 96, 28, 600); write('보관용', TW - PAD, S + 96, 28, 600, INK, 'right');
    g.font = `850 60px ${SANS}`; const [a, b] = o.names.map((n) => fit(g, n, half));
    write(a, PAD, S + 170, 60, 850); write(b, TW - PAD, S + 170, 60, 850, INK, 'right');
    g.restore(); g.restore();
    write('ForUS', W / 2, Y + TH + 76, 36, 700, o.sub, 'center');
  }

  /* ── 폴라로이드 ───────────────────────────────
     메모장 한 장에 즉석사진을 붙이고 손으로 적은 모양. 가로 사진은 와이드, 세로 사진은 미니 필름에 넣는다(실제 필름 치수, mm). */
  const FILM = { mini: { w: 54, h: 86, x: 4, y: 7, iw: 46, ih: 62 }, wide: { w: 108, h: 86, x: 4.5, y: 7, iw: 99, ih: 62 } };
  const RULE = 96; // 메모장 줄 간격
  let grain;
  function paperGrain(g) { // 종이 결. 작은 무늬를 한 번 만들어 반복해 깐다
    if (!grain) {
      grain = document.createElement('canvas'); grain.width = grain.height = 160;
      const n = grain.getContext('2d'), d = n.createImageData(160, 160);
      for (let i = 0; i < d.data.length; i += 4) { const v = Math.random() * 255; d.data[i] = d.data[i + 1] = d.data[i + 2] = v; d.data[i + 3] = 13; }
      n.putImageData(d, 0, 0);
    }
    return g.createPattern(grain, 'repeat');
  }
  // 창으로 들어온 빛. 아주 작게 그린 뒤 키워서 부드럽게 번지게 한다
  function daylight(g, alpha) {
    let t = document.createElement('canvas'); t.width = 54; t.height = 96;
    const n = t.getContext('2d'); n.fillStyle = '#6b5a52'; n.fillRect(0, 0, 54, 96); n.globalCompositeOperation = 'destination-out';
    for (const [x, y] of [[6, 2], [27, -3], [1, 37], [22, 32], [-4, 72], [17, 67]]) { n.beginPath(); n.moveTo(x, y + 5); n.lineTo(x + 18, y); n.lineTo(x + 14, y + 30); n.lineTo(x - 4, y + 35); n.fill(); }
    for (const k of [3, 3]) { const u = document.createElement('canvas'); u.width = t.width * k; u.height = t.height * k; const c = u.getContext('2d'); c.imageSmoothingQuality = 'high'; c.drawImage(t, 0, 0, u.width, u.height); t = u; }
    g.save(); g.globalAlpha = alpha; g.globalCompositeOperation = 'multiply'; g.imageSmoothingQuality = 'high'; g.drawImage(t, -40, -40, W + 80, H + 80); g.restore();
  }
  function tape(g, x, y, w, rot, color) {
    const h = 58; g.save(); g.translate(x, y); g.rotate(rot);
    g.beginPath(); g.moveTo(-w / 2, -h / 2); g.lineTo(w / 2, -h / 2);
    for (let i = 1; i <= 8; i++) g.lineTo(w / 2 - (i % 2 ? 7 : 0), -h / 2 + (h * i) / 8);
    g.lineTo(-w / 2, h / 2); for (let i = 7; i >= 0; i--) g.lineTo(-w / 2 + (i % 2 ? 7 : 0), -h / 2 + (h * i) / 8);
    g.closePath(); g.globalAlpha = 0.84; g.shadowColor = 'rgba(40,32,24,.22)'; g.shadowBlur = 8; g.shadowOffsetY = 3; g.fillStyle = color; g.fill();
    g.shadowColor = 'transparent'; g.globalAlpha = 0.3; g.fillStyle = '#fff'; g.fillRect(-w / 2 + 8, -h / 2, w - 16, 9); g.restore();
  }
  // 가운데(cx, cy)에 maxW × maxH 안에 들어가게 한 장을 놓는다
  function film(g, i, { cx, cy, maxW, maxH, rot, color, label, date }) {
    const f = FILM[i.width > i.height * 1.12 ? 'wide' : 'mini'], k = Math.min(maxW / f.w, maxH / f.h), w = f.w * k, h = f.h * k, [x, y, iw, ih] = [f.x * k, f.y * k, f.iw * k, f.ih * k];
    g.save(); g.translate(cx, cy); g.rotate(rot); g.translate(-w / 2, -h / 2);
    const card = () => { g.beginPath(); g.roundRect(0, 0, w, h, k * 1.1); g.fill(); };
    g.fillStyle = '#f6f4ee'; g.shadowColor = 'rgba(48,36,28,.34)'; g.shadowBlur = 64; g.shadowOffsetX = 20; g.shadowOffsetY = 38; card();
    g.shadowColor = 'rgba(48,36,28,.3)'; g.shadowBlur = 9; g.shadowOffsetX = 2; g.shadowOffsetY = 4; card(); g.shadowColor = 'transparent'; g.shadowOffsetX = 0;
    const sheen = g.createLinearGradient(0, 0, w, h); sheen.addColorStop(0, '#fffefb'); sheen.addColorStop(1, '#f1eee6'); g.fillStyle = sheen; card(); g.fillStyle = paperGrain(g); card();
    // 사진: 검정이 살짝 뜨고 밝은 곳이 따뜻한 즉석필름의 색
    g.save(); g.beginPath(); g.roundRect(x, y, iw, ih, k * 0.5); g.clip(); cover(g, i, x, y, iw, ih);
    const wash = (mode, fill) => { g.globalCompositeOperation = mode; g.fillStyle = fill; g.fillRect(x, y, iw, ih); };
    wash('lighten', '#222a3a'); wash('multiply', '#fff5e6');
    const glow = g.createRadialGradient(x + iw * 0.45, y + ih * 0.4, 0, x + iw / 2, y + ih / 2, Math.hypot(iw, ih) * 0.56); glow.addColorStop(0, 'rgba(255,250,240,.2)'); glow.addColorStop(0.6, 'rgba(255,250,240,0)'); wash('screen', glow);
    const edge = g.createRadialGradient(x + iw / 2, y + ih / 2, Math.min(iw, ih) * 0.4, x + iw / 2, y + ih / 2, Math.hypot(iw, ih) * 0.55); edge.addColorStop(0, 'rgba(40,30,50,0)'); edge.addColorStop(1, 'rgba(40,30,50,.36)'); wash('multiply', edge);
    g.globalCompositeOperation = 'source-over'; g.strokeStyle = 'rgba(20,18,26,.36)'; g.lineWidth = 3; g.beginPath(); g.roundRect(x, y, iw, ih, k * 0.5); g.stroke(); g.restore();
    const size = Math.min(k * 6.4, 78), base = y + ih + (h - y - ih) * 0.62;
    g.fillStyle = '#23262e'; g.textAlign = 'right'; g.font = `400 ${size * 0.74}px ${PEN}`; const dw = g.measureText(date).width; g.fillText(date, x + iw - 6, base);
    if (label) { g.textAlign = 'left'; g.font = `400 ${size}px ${PEN}`; g.fillText(fit(g, label, iw - dw - 30), x + 6, base); }
    g.restore();
    tape(g, cx + Math.sin(rot) * (h / 2 - 8), cy - Math.cos(rot) * (h / 2 - 8), Math.max(150, Math.min(w * 0.34, 230)), rot - 0.07, color);
  }
  // 반응 받은 말: 그 사람 색의 말풍선 스티커
  function sticker(g, text, color, mine) {
    g.save(); g.translate(mine ? 1000 : 80, 1130); g.rotate(mine ? 0.05 : -0.05); g.font = `650 46px ${SANS}`;
    const lines = wrap(g, text, 520, 2), w = Math.max(...lines.map((l) => g.measureText(l).width)) + 72, h = lines.length * 62 + 44, x = mine ? -w : 0;
    const r = mine ? [38, 12, 38, 38] : [12, 38, 38, 38];
    g.shadowColor = 'rgba(48,36,28,.36)'; g.shadowBlur = 20; g.shadowOffsetY = 8; g.fillStyle = '#fff'; g.beginPath(); g.roundRect(x - 11, -11, w + 22, h + 22, r.map((v) => v + 10)); g.fill();
    g.shadowColor = 'transparent'; g.fillStyle = color; g.beginPath(); g.roundRect(x, 0, w, h, r); g.fill();
    g.fillStyle = INK; g.textAlign = 'left'; lines.forEach((l, n) => g.fillText(l, x + 36, 68 + n * 62)); g.restore();
  }
  async function polaroid(g, d, o) {
    const pics = (await Promise.all(d.photos.slice(0, 3).map(async (m) => ({ m, i: await load(m.img) })))).filter((p) => p.i);
    if (!pics.length) return;
    g.fillStyle = '#fbfaf5'; g.fillRect(0, 0, W, H); g.fillStyle = 'rgba(58,72,120,.15)';
    for (let y = RULE; y < H; y += RULE) g.fillRect(0, y, W, 2.5);
    g.fillStyle = paperGrain(g); g.fillRect(0, 0, W, H); daylight(g, 0.24);

    const [left, right] = o.colors, big = { cx: 548, cy: 912, maxW: 930, maxH: 1080, rot: -0.035, color: o.ours };
    const spots = [[{ ...big, cx: 540, cy: 836, maxW: 940, maxH: 1230, rot: -0.025 }],
      [{ cx: 720, cy: 440, maxW: 640, maxH: 700, rot: 0.085, color: right }, { ...big, cx: 470 }],
      [{ cx: 290, cy: 416, maxW: 560, maxH: 640, rot: -0.1, color: left }, { cx: 778, cy: 400, maxW: 580, maxH: 640, rot: 0.07, color: right }, big]][pics.length - 1];
    // 반응이 많은 사진이 마지막(맨 위)에 온다
    [...pics].reverse().forEach(({ m, i }, n) => {
      const hit = o.show.moments && !m.own && d.moments.find((x) => x.named && new Date(x.at).toDateString() === new Date(m.at).toDateString());
      film(g, i, { ...spots[n], label: hit ? hit.label : '', date: m.own ? '' : md(m.at).slice(0, 5) });
    });

    if (o.show.quote && d.quote) sticker(g, d.quote, d.quoteBy === o.who ? right : left, d.quoteBy === o.who);

    // 사진 아래 줄에 손으로 적는다. 글자는 메모장 줄 위에 앉힌다
    const top = o.show.topics && d.topics[0], X = 72, IN = W - X * 2;
    const said = o.line || (top ? `${o.word ? `${o.word}엔` : '오늘은'} ${Logic.josa(top.label)} 제일 많이 했다` : `${o.word || '오늘'} 우리`);
    const rows = [];
    let size = 90; do g.font = `400 ${size}px ${PEN}`; while (g.measureText(said).width > IN && (size -= 2) > 70); // 되도록 한 줄에 담는다
    if (size <= 70) { size = 84; g.font = `400 84px ${PEN}`; }
    for (const text of wrap(g, said, IN, 2)) rows.push({ text, size: size, lead: true });
    const facts = [o.word && `${md(o.from).slice(0, 5)} - ${md(o.now).slice(0, 5)}`, o.show.stats && `메시지 ${d.count}개`, o.show.stats && d.sent && `사진 ${d.sent}장`].filter(Boolean).join(', ');
    if (facts) rows.push({ text: facts, size: 58 });
    g.textAlign = 'left';
    let y = RULE * (rows.length > 2 ? 16 : 17);
    for (const r of rows) {
      g.font = `400 ${r.size}px ${PEN}`; const text = fit(g, r.text, IN), at = top && !o.line ? text.indexOf(top.label) : -1;
      if (at >= 0 && r.lead) { // 제일 많이 한 얘기에 형광펜
        const x0 = X + g.measureText(text.slice(0, at)).width, w = g.measureText(top.label).width;
        g.save(); g.globalCompositeOperation = 'multiply'; g.globalAlpha = 0.75; g.fillStyle = o.ours; g.beginPath(); g.moveTo(x0 - 12, y - 58); g.lineTo(x0 + w + 14, y - 64); g.lineTo(x0 + w + 8, y - 6); g.lineTo(x0 - 6, y - 2); g.fill(); g.restore();
      }
      g.fillStyle = '#23262e'; g.fillText(text, X, y - 14); y += RULE;
    }
    g.font = `700 34px ${SANS}`; g.fillStyle = '#6a6b74'; g.fillText(`${o.names.join(' & ')}, ${o.dplus}`, X, H - 62); g.textAlign = 'right'; g.fillText('ForUS', W - X, H - 62);
    daylight(g, 0.08); // 사진과 글씨 위에도 같은 빛이 옅게 걸린다
  }

  async function draw(canvas, kind, d, o, onLate) {
    // 글꼴이 늦으면 기본 글꼴로 먼저 그리고, 도착하면 onLate 로 다시 그리게 한다
    const ready = fonts(d, o).then(() => true);
    const inTime = await Promise.race([ready, new Promise((r) => setTimeout(r, 700))]);
    if (!inTime && onLate) ready.then(onLate);
    canvas.width = W; canvas.height = H;
    const g = canvas.getContext('2d');
    if (kind === 'recap') return Story.poster(g, d, o.env);
    if (o.back && kind !== 'polaroid') { // 폴라로이드는 메모장 종이가 바탕이다
      g.fillStyle = o.back; g.fillRect(0, 0, W, H);
      const pic = d.photos[0] && await load(d.photos[0].img);
      if (pic) { backdrop(g, pic); o = { ...o, ink: '#fff', sub: 'rgba(255,255,255,.82)' }; }
    }
    if (kind === 'polaroid') await polaroid(g, d, o); else await ticket(g, d, o);
  }

  /* ── 예시 사진 ──────────────────────────────── */
  function sample(kind) {
    const c = document.createElement('canvas'); c.width = c.height = 800;
    const g = c.getContext('2d');
    let seed = kind.length * 97; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
    const grad = (stops, y0 = 0, y1 = 800) => { const s = g.createLinearGradient(0, y0, 0, y1); stops.forEach(([p, col]) => s.addColorStop(p, col)); return s; };
    if (kind === 'udon') {
      g.fillStyle = grad([[0, '#8a6347'], [1, '#6d4a33']]); g.fillRect(0, 0, 800, 800);
      g.strokeStyle = 'rgba(40,22,12,.22)'; for (let i = 0; i < 26; i++) { g.lineWidth = 1 + rnd() * 2; g.beginPath(); const y = i * 32 + rnd() * 14; g.moveTo(0, y); g.bezierCurveTo(260, y + rnd() * 16, 520, y - rnd() * 16, 800, y + 6); g.stroke(); }
      const disc = (r, f, x = 410, y = 420) => { g.beginPath(); g.arc(x, y, r, 0, 7); g.fillStyle = f; g.fill(); };
      g.shadowColor = 'rgba(0,0,0,.5)'; g.shadowBlur = 50; g.shadowOffsetY = 24; disc(318, '#1f2c3d'); g.shadowColor = 'transparent';
      disc(300, '#eceae4'); disc(276, '#c98f49');
      g.save(); g.beginPath(); g.arc(410, 420, 274, 0, 7); g.clip(); g.lineCap = 'round';
      for (let i = 0; i < 46; i++) { const a = rnd() * 6.3, r = rnd() * 190, x = 390 + Math.cos(a) * r, y = 450 + Math.sin(a) * r; for (const [col, w] of [['#c9a873', 21], ['#f6e9cd', 16]]) { g.strokeStyle = col; g.lineWidth = w; g.beginPath(); g.moveTo(x - 110, y); g.bezierCurveTo(x - 40, y - 80, x + 50, y + 80, x + 120, y - 20); g.stroke(); } }
      g.restore();
      disc(74, '#fffaf0', 510, 330); disc(38, '#f2a427', 510, 330);
      g.fillStyle = '#d9953a'; g.beginPath(); g.moveTo(230, 330); g.lineTo(385, 270); g.lineTo(365, 425); g.closePath(); g.fill();
      for (let i = 0; i < 26; i++) { g.strokeStyle = i % 2 ? '#5f9a4a' : '#8dbf6a'; g.lineWidth = 6; g.beginPath(); g.arc(360 + rnd() * 210, 460 + rnd() * 130, 9, 0, 7); g.stroke(); }
      g.strokeStyle = '#2b1a12'; g.lineWidth = 13; g.lineCap = 'round'; for (const k of [0, 30]) { g.beginPath(); g.moveTo(700 + k, 90); g.lineTo(735 + k * 0.6, 770); g.stroke(); }
    } else {
      const night = kind === 'river', hz = 460;
      g.fillStyle = grad(night ? [[0, '#0c1428'], [0.7, '#283256'], [1, '#6d5470']] : [[0, '#3f5f93'], [0.55, '#d08d86'], [1, '#f8c68a']], 0, hz); g.fillRect(0, 0, 800, hz);
      if (!night) { const s = g.createRadialGradient(540, 400, 10, 540, 400, 230); s.addColorStop(0, '#fff3cf'); s.addColorStop(0.18, 'rgba(255,226,160,.9)'); s.addColorStop(1, 'rgba(255,200,130,0)'); g.fillStyle = s; g.fillRect(0, 0, 800, hz); }
      g.fillStyle = grad(night ? [[0, '#3a3a5c'], [1, '#0a1020']] : [[0, '#e3a583'], [1, '#33496f']], hz, 800); g.fillRect(0, hz, 800, 340);
      for (let x = -10; x < 800;) { const w = 26 + rnd() * 52, h = 30 + rnd() * (night ? 130 : 80); g.fillStyle = night ? '#0b1122' : '#4d4a68'; g.fillRect(x, hz - h, w, h); if (night) for (let k = 0; k < 9; k++) if (rnd() > 0.35) { g.fillStyle = `rgba(255,${205 + rnd() * 40 | 0},150,${0.5 + rnd() * 0.5})`; g.fillRect(x + 4 + rnd() * (w - 10), hz - h + 6 + rnd() * (h - 12), 4, 5); } x += w + rnd() * 6; }
      for (let i = 0; i < 230; i++) { const near = rnd(), y = hz + near * near * 340; g.fillStyle = night ? `rgba(255,${190 + rnd() * 50 | 0},140,${0.34 * (1 - near)})` : `rgba(255,232,190,${0.5 * (1 - near * 0.7)})`; g.fillRect(night ? rnd() * 800 : 540 + (rnd() - 0.5) * (90 + near * 520), y, 14 + near * 60, 2 + near * 3); }
      if (night) for (let i = 0; i < 9; i++) { const x = 40 + i * 92; g.fillStyle = 'rgba(255,214,150,.16)'; g.beginPath(); g.arc(x, hz - 4, 22, 0, 7); g.fill(); g.fillStyle = '#ffe2ac'; g.beginPath(); g.arc(x, hz - 4, 6, 0, 7); g.fill(); g.fillStyle = 'rgba(255,205,140,.3)'; g.fillRect(x - 4, hz, 8, 150); }
    }
    const v = g.createRadialGradient(400, 400, 300, 400, 400, 620); v.addColorStop(0, 'rgba(0,0,0,0)'); v.addColorStop(1, 'rgba(0,0,0,.34)'); g.fillStyle = v; g.fillRect(0, 0, 800, 800);
    return c.toDataURL('image/webp', 0.8);
  }

  window.Card = { draw, PHOTOS, shot, fallback, load, cover, fit, wrap };
})();
