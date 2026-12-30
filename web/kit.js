// 색과 계절 별명. 아이폰 앱의 Tint.swift, Season.swift 와 같은 답을 내야 한다

// ── 색: [이름, 말풍선, 흰 바탕 위의 글자, 어두운 글자를 얹는 넓은 바탕, 어두운 바탕]
export const TINTS = {
  apricot: ["살구", "#ffba90", "#ad4a14"], lilac: ["라일락", "#cdb7ff", "#6f45c6"], sky: ["하늘", "#8cc6ff", "#1767c2"], lime: ["연두", "#c3e66a", "#526e08"],
  mint: ["민트", "#84e2c7", "#0c7460"], lemon: ["레몬", "#ffdf57", "#7a6200"], navy: ["딥 블루", "#2a4a9e", "#1f3a85", "#93a9e0", "#556eb1"], charcoal: ["차콜", "#474b55", "#343840", "#c6c9d0", "#6c6f77"],
};
const rgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255), hex = (c) => "#" + c.map((v) => Math.round(Math.min(Math.max(v, 0), 1) * 255).toString(16).padStart(2, "0")).join("");
const linear = (v) => (v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4), toward = (a, b, p) => hex(rgb(a).map((v, i) => v + (rgb(b)[i] - v) * p));
function lch(h) {
  const [r, g, b] = rgb(h).map(linear), l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b), m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b), s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  const a = 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s, b2 = 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s;
  return [0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s, Math.hypot(a, b2), (Math.atan2(b2, a) * 180) / Math.PI];
}
function paint(l, c, h) {
  const a = c * Math.cos((h * Math.PI) / 180), b = c * Math.sin((h * Math.PI) / 180), L = (l + 0.3963377774 * a + 0.2158037573 * b) ** 3, M = (l - 0.1055613458 * a - 0.0638541728 * b) ** 3, S = (l - 0.0894841775 * a - 1.291485548 * b) ** 3;
  return hex([4.0767416621 * L - 3.3077115913 * M + 0.2309699292 * S, -1.2684380046 * L + 2.6097574011 * M - 0.3413193965 * S, -0.0041960863 * L - 0.7034186147 * M + 1.707614701 * S].map((v) => { v = Math.min(Math.max(v, 0), 1); return v <= 0.0031308 ? 12.92 * v : 1.055 * v ** (1 / 2.4) - 0.055; }));
}
const light = (h) => { const [r, g, b] = rgb(h).map(linear); return 0.2126 * r + 0.7152 * g + 0.0722 * b + 0.05; };
/** 이 색 위에 얹을 글자색 */
export const inkOn = (h) => (light(h) / light("#15161a") >= 4.5 ? "#15161a" : "#ffffff");
const tint = (t) => (Object.hasOwn(TINTS, t) ? t : "lilac"), dark = (t) => t === "navy" || t === "charcoal";
export function look(t, beside) {
  t = tint(t); const [name, fill, deep, wash = fill, lit = fill] = TINTS[t];
  if (beside === undefined || t !== tint(beside)) return { name, fill, deep, wash, lit };
  const pale = dark(t) ? wash : toward(fill, "#ffffff", 0.55); // 둘이 같은 색이면 상대 쪽을 옅게 풀어서 누구 것인지 보이게 한다
  return { name, fill: pale, deep: toward(deep, "#000000", 0.4), wash: dark(t) ? toward(wash, "#ffffff", 0.55) : pale, lit: pale };
}
/** 두 사람의 색이 만난 "우리 색" */
export function ours(a, b) {
  a = tint(a); b = tint(b); const p = lch(TINTS[a][1]), q = lch(TINTS[b][1]);
  if (a === "charcoal") p[2] = q[2]; if (b === "charcoal") q[2] = p[2];
  let turn = q[2] - p[2]; if (turn > 180) turn -= 360; else if (turn < -180) turn += 360;
  const calm = 1 - (0.5 * Math.max(0, Math.abs(turn) - 115)) / 65, l = dark(a) || dark(b) ? 0.66 : (p[0] + q[0]) / 2 - 0.07, c = ((p[1] + q[1]) / 2 + 0.02) * calm, h = p[2] + turn / 2;
  return { fill: paint(l, c, h), deep: paint(0.47, c, h) };
}

// ── 둘의 별명: 보통 커플이 할 만큼보다 제일 유난히 많이 한 것으로 고른다
const FOOD = "먹는 얘기", LONGING = "보고 싶다는 말", SPORT = "운동 얘기";
const KINDS = [
  [FOOD, /밥|먹|맛집|배고|배불|커피|카페|우동|라면|치킨|피자|고기|김밥|떡볶이|초밥|짜장면|짬뽕|마라탕|파스타|붕어빵|디저트|점심은|저녁은|국물|안주|맥주/, "맛집 탐사대", "다음에 뭐 먹을지가 제일 중요한 사이", 0.06],
  ["만날 약속", /만나|만날|볼까|보자|갈까|가자|데이트|출발|도착|\d시에/, "번개 모임 회장단", "볼까? 하면 벌써 신발 신는 사이", 0.04],
  ["일 얘기", /회의|회사|출근|퇴근|야근|팀장|업무|과제|시험|학교|수업/, "퇴근 응원단", "서로의 퇴근을 제일 기다리는 사이", 0.03],
  [LONGING, /(?<![가-힣])보고\s?싶|사랑해|좋아해|안아 ?[줘주]/, "자석 한 쌍", "떨어져 있으면 티가 나는 사이", 0.03],
  ["드라마·영화 얘기", /드라마|영화|넷플릭스|시즌|유튜브/, "정주행 메이트", "다음 화는 꼭 같이 보는 사이", 0.01],
  ["여행 얘기", /여행|비행기|숙소|호텔|제주|바다|기차/, "벌써 떠난 둘", "마음은 이미 공항에 있는 사이", 0.008],
  ["잠 얘기", /잠이|잠들|졸려|졸리|낮잠|늦잠|일어났|푹 자|잘 자/, "새벽 보초병", "잘 자라고 하고 30분 더 얘기하는 사이", 0.03],
  ["게임 얘기", /게임|한 판|롤 /, "한 판만 더 클럽", "마지막 판이 늘 마지막이 아닌 사이", 0.005],
  [SPORT, /운동|헬스|러닝|산책|필라테스/, "운동 메이트", "한다면 어쨌든 하는 사이", 0.005],
  ["쇼핑 얘기", /쇼핑|택배|샀어|살까|세일/, "장바구니 공동체", "살까 말까를 같이 고민하는 사이", 0.008],
  ["음악 얘기", /노래|음악|콘서트|플레이리스트/, "이어폰 한 쪽씩", "노래 한 곡이면 하루가 통하는 사이", 0.004],
];
export function nickname(msgs, d, season, from, to) {
  const talks = msgs.filter((m) => m.at >= from && m.at <= to), texts = talks.filter((m) => m.text), lines = texts.length, count = (f) => texts.filter(f).length, letters = (s) => [...s.replace(/\s/g, "")].length;
  const early = (t) => new Date(t - 5 * 36e5).setHours(0, 0, 0, 0), span = Math.max(Math.floor((new Date(to - 1).setHours(0, 0, 0, 0) - new Date(from).setHours(0, 0, 0, 0)) / 864e5 + 0.5), 0) + 1;
  const extra = (n, usual, all) => n / (all * usual + 3), gaps = { a: [], b: [] }; let morning = 0;
  talks.forEach((m, i) => {
    const prev = talks[i - 1], h = new Date(m.at).getHours();
    if ((!prev || early(prev.at) !== early(m.at)) && h >= 5 && h < 9) morning++;
    if (prev && prev.from !== m.from && m.at - prev.at < 6 * 36e5) gaps[m.from].push(m.at - prev.at);
  });
  const quick = (xs) => extra(xs.filter((x) => x <= 6e4).length, 0.35, xs.length);
  let best = 0, name = "조용한 단짝", line = "말은 적어도 매일 찾는 사이";
  const run = (n, l, score, home, only) => { if (only && home !== season) return; const s = home === season ? score * 1.4 : score; if (s > best) { best = s; name = n; line = l; } };
  const strolls = count((m) => m.text.includes("산책")), ranked = KINDS.map(([label, rx, n, l, usual]) => ({ label, rx, n, l, usual, k: count((m) => rx.test(m.text)) })).filter((x) => x.k).sort((p, q) => q.k - p.k);
  for (const x of ranked) if (x.label !== FOOD || season !== "autumn") run(x.n, x.l, extra(x.label === SPORT ? Math.max(0, x.k - strolls) : x.k, x.usual, lines), x.label === LONGING ? "winter" : null);
  const food = ranked.find((x) => x.label === FOOD);
  if (food) {
    run("천고마비 클럽", "하늘은 높고 우리는 배부른 사이", extra(food.k, food.usual, lines), "autumn", true);
    run("야식 원정대", "밤이 되면 입맛이 통하는 사이", extra(count((m) => food.rx.test(m.text) && (new Date(m.at).getHours() + 5) % 24 < 10), food.usual / 2, lines));
  }
  run("웃음 버튼 한 쌍", "말끝마다 ㅋ가 붙는 사이", extra(count((m) => /ㅋㅋ|ㅎㅎ/.test(m.text)), 0.25, lines), "summer");
  run("봄볕 산책단", "날이 풀리면 신발부터 신는 사이", Math.max(extra(d.walks.length, 0.1, span), extra(strolls, 0.008, lines)), "spring", true);
  run("아침 인사 당번", "눈뜨면 서로부터 찾는 사이", extra(morning, 0.35, span), "spring", true);
  run("열대야 수다파", "자정이 지나야 진짜 얘기가 나오는 사이", extra(d.nights, 0.2, span), "summer", true);
  run("번개 답장 듀오", "읽자마자 답이 오는 사이", Math.min(quick(gaps.a), quick(gaps.b)), "summer", true);
  run("가을 편지 동호회", "할 말이 있으면 길게 쓰는 사이", extra(count((m) => letters(m.text) > 49), 0.006, lines), "autumn", true);
  run("인간 핫팩 한 쌍", "서로를 챙기느라 바쁜 사이", extra(d.care.a + d.care.b, 0.02, lines), "winter", true);
  return { name, line };
}
