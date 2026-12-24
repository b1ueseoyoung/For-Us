// 화면과 무관한 규칙: 스프링, 개인정보 가리기, 로컬 감지, AI 응답 흉내.
// SwiftUI 단계에서 같은 규칙을 옮길 수 있게 순수 함수로만 둔다.
(function (root) {
  // SwiftUI .spring(response:dampingFraction:) 과 같은 감쇠 진동식
  function spring(response, zeta) {
    const w = (2 * Math.PI) / response;
    const duration = Math.min(3, 7.5 / (Math.min(zeta, 0.999) * w));
    const at = (t) => {
      if (zeta >= 0.999) return 1 - Math.exp(-w * t) * (1 + w * t);
      const wd = w * Math.sqrt(1 - zeta * zeta);
      return 1 - Math.exp(-zeta * w * t) * (Math.cos(wd * t) + ((zeta * w) / wd) * Math.sin(wd * t));
    };
    const pts = [];
    for (let i = 0; i <= 60; i++) pts.push(i === 60 ? 1 : +at((duration * i) / 60).toFixed(4));
    return { duration: duration * 1000, easing: `linear(${pts.join(',')})` };
  }

  // 순서가 중요하다: 긴 패턴(주민번호·카드)을 먼저 지운다.
  const PII = [
    ['주민등록번호', /(?<!\d)\d{6}[- ]?[1-8]\d{6}(?!\d)/g],
    ['카드번호', /(?<!\d)\d{4}[- ]?\d{4}[- ]?\d{4}[- ]?\d{4}(?!\d)/g],
    ['전화번호', /(?<!\d)(?:01[016-9]|02|0[3-6]\d|070)[- .]?\d{3,4}[- .]?\d{4}(?!\d)/g],
    // 2026-12-25 같은 날짜는 계좌번호로 보지 않는다
    ['계좌번호', /(?<![\d-])(?!\d{4}-\d{1,2}-\d{1,2}(?![\d-]))\d{2,6}-\d{2,6}-\d{2,8}(?:-\d{1,4})?(?![\d-])/g],
    ['계좌번호', /(?<!\d)\d{10,14}(?!\d)/g],
    ['상세 주소', /[가-힣0-9]+(?:로|길)\s?\d+(?:-\d+)?(?![\d-])(?!\s?(?:시|분|명|개|번|일|월))(?:\s?\d+동)?(?:\s?\d+호)?/g],
    ['상세 주소', /\d+동\s?\d+호/g],
  ];
  function mask(text) {
    const found = [];
    for (const [name, re] of PII) text = text.replace(re, () => (found.push(name), `[${name} 가림]`));
    return { text, found };
  }

  const DAYS = '일월화수목금토';
  function parseDate(text, base) {
    const d = new Date(base);
    d.setHours(0, 0, 0, 0);
    let hit = false;
    let m;
    if ((m = text.match(/(?:(\d{4})[-.](\d{1,2})[-.](\d{1,2}))/))) {
      d.setFullYear(+m[1], +m[2] - 1, +m[3]); hit = true;
    } else if ((m = text.match(/(\d{1,2})월\s?(\d{1,2})일/))) {
      d.setMonth(+m[1] - 1, +m[2]);
      if (d < new Date(base).setHours(0, 0, 0, 0)) d.setFullYear(d.getFullYear() + 1);
      hit = true;
    } else if (/모레/.test(text)) { d.setDate(d.getDate() + 2); hit = true;
    } else if (/내일/.test(text)) { d.setDate(d.getDate() + 1); hit = true;
    } else if (/오늘/.test(text)) { hit = true;
    } else if ((m = text.match(/(이번\s?주|다음\s?주)?\s?([일월화수목금토])요일/))) {
      const target = DAYS.indexOf(m[2]);
      if (m[1]) { // 한 주는 월요일에 시작한다
        const monday = (d.getDay() + 6) % 7;
        d.setDate(d.getDate() - monday + ((target + 6) % 7) + (/다음/.test(m[1]) ? 7 : 0));
      } else d.setDate(d.getDate() + ((target - d.getDay() + 7) % 7));
      hit = true;
    }
    const t = text.match(/(오전|오후|아침|점심|저녁|밤)?\s?(\d{1,2})시(?!간)\s?(?:(\d{1,2})분|(반))?/);
    let hasTime = false;
    if (t && +t[2] <= 24) {
      let h = +t[2];
      const pm = /오후|점심|저녁|밤/.test(t[1] || '');
      if (h < 12 && (pm || (!t[1] && h >= 1 && h <= 7))) h += 12;
      d.setHours(h, t[4] ? 30 : +(t[3] || 0));
      hasTime = hit = true;
    }
    return hit ? { at: d.getTime(), hasTime } : null;
  }

  const TASTE = /알레르기|알러지|좋아하|좋아해|좋더라|싫어|[못안]\s?먹(?!었|을래|고 )|최애|취향/;
  const WISH = /고\s?싶|가\s?보자|가볼|먹어\s?보자|맛집|예쁘더라|갖고파/;
  const MISS = /^(?:(?:나도|나|너|네가|자기|너무|진짜|벌써|많이|또)[\s.,!~]+)*(?:보고|집에?\s?가고)\s?싶/;
  // 무엇인지 없는 말("싫어", "좋아해")은 적을 것이 없으니 제안하지 않는다. "여기"처럼 앞의 사진·링크를 가리키는 말은 둔다
  const bare = (text) => { const n = note(text); return n.list !== '기억할 것' && n.title === text && !/여기|거기|저기|[이저그](?:거|건)/.test(text); };
  function detect(text, base) {
    if (!text) return null;
    if (/알레르기|알러지/.test(text)) return 'taste';
    if (WISH.test(text) && !MISS.test(text) && !bare(text)) return 'wish';
    if (parseDate(text, base) && !/오늘(?!.*\d시)/.test(text)) return 'plan';
    if (TASTE.test(text) && !bare(text)) return 'taste';
    return null;
  }

  // 메모장의 제목들. 앞에 있는 규칙이 먼저 걸린다. 화면에는 LISTS 순서로 놓는다.
  const NOTE = [
    ['못 먹는 거', /\s*(?:진짜|아예|잘|절대)?\s*(?:알레르기|알러지|[못안]\s?먹(?!었|을래|고 ))/],
    ['싫어하는 거', /\s*(?:진짜|너무|제일|완전)?\s*(?:싫어|별로야)/],
    ['먹고 싶은 거', /\s*(?:꼭|진짜|너무|한번)?\s*먹(?:고\s?싶|어\s?보)/],
    ['가고 싶은 곳', /\s*(?:꼭|진짜|너무|한번|같이)?\s*(?:놀러\s*)?(?:가\s?보|가고\s?싶|가볼|가\s?보자)/],
    ['갖고 싶은 거', /\s*(?:진짜|너무|완전)?\s*(?:갖고|사고\s?싶|예쁘더라)/],
    ['좋아하는 거', /\s*(?:진짜|너무|제일|완전|정말)?\s*(?:좋아하|좋아해|좋더라)/],
  ];
  const LISTS = ['좋아하는 거', '싫어하는 거', '못 먹는 거', '먹고 싶은 거', '가고 싶은 곳', '갖고 싶은 거', '기억할 것'];
  // "나 복숭아 알레르기 있잖아" → { list: '못 먹는 거', title: '복숭아 (알레르기)', about: 'self' }
  function note(text) {
    const hit = NOTE.map(([list, re]) => ({ list, m: text.match(re) })).find((x) => x.m);
    const about = /^(?:너|넌|네가|자기)(?=[는도]?\s)/.test(text) && hit ? 'partner' : 'self';
    if (!hit) return { list: '기억할 것', title: text, about };
    let t = text.slice(0, hit.m.index).split(/[.!?~]\s*/).at(-1).trim()
      .replace(/^(?:(?:나는|나도|난|나|저는|저|너는|너도|넌|너|자기는|자기|우리|사실|근데|다음엔|다음에는|다음에|나중에|언젠가|언제|꼭|진짜|같이)\s+)+/, '').trim();
    // 조사 은·을·는·를 은 앞 글자의 받침이 맞을 때만 뗀다("노을", "가을" 은 그대로)
    const last = t.at(-1), batchim = t.length > 1 && (t.charCodeAt(t.length - 2) - 0xac00) % 28 > 0;
    if (t.length > 1 && ((/[은을]/.test(last) && batchim) || (/[는를]/.test(last) && !batchim))) t = t.slice(0, -1);
    if (hit.list === '가고 싶은 곳') t = t.replace(/(?<=\S)에$/, '');
    if (!t || /^(?:여기|거기|저기|이거|저거|그거|이건|그건|내|네)$/.test(t)) return { list: hit.list, title: text, about };
    return { list: hit.list, title: /알레르기|알러지/.test(hit.m[0]) ? `${t} (알레르기)` : t, about };
  }

  const PLACE = /(성수|연남|한남|망원|을지로|여의도|서울숲|석촌호수|덕수궁|경복궁|강릉|부산|제주|속초|경주|여수|홍대|이태원|[가-힣]{1,5}역(?=\s|에|앞|$))/;
  const short = (t) => (t.length > 60 ? t.slice(0, 59) + '…' : t);
  function extract(masked, base) {
    const cat = detect(masked, base) || 'taste';
    const place = (masked.match(PLACE) || [])[1] || null;
    if (cat === 'plan') return { category: cat, title: short(masked), date: parseDate(masked, base), place };
    const n = note(masked);
    return { category: cat, list: n.list, title: short(n.title), about: n.about, date: null, place };
  }

  // 공유 카드 집계. 대화 전체를 밖으로 보내지 않도록 기기 안에서 낱말만 센다.
  // 카드는 남에게 보이므로 건강 얘기처럼 민감한 주제는 일부러 넣지 않았다.
  const TOPICS = [
    ['먹는 얘기', /밥|먹|맛집|배고|배불|커피|카페|우동|라면|치킨|피자|고기|김밥|떡볶이|초밥|짜장면|짬뽕|마라탕|파스타|붕어빵|디저트|점심은|저녁은|국물|안주|맥주/],
    ['만날 약속', /만나|만날|볼까|보자|갈까|가자|데이트|출발|도착|\d시에/],
    ['일 얘기', /회의|회사|출근|퇴근|야근|팀장|업무|과제|시험|학교|수업/],
    ['보고 싶다는 말', /(?<![가-힣])보고\s?싶|사랑해|좋아해|안아 ?[줘주]/],
    ['드라마·영화 얘기', /드라마|영화|넷플릭스|시즌|유튜브/],
    ['여행 얘기', /여행|비행기|숙소|호텔|제주|바다|기차/],
    ['잠 얘기', /잠이|잠들|졸려|졸리|낮잠|늦잠|일어났|푹 자|잘 자/],
    ['게임 얘기', /게임|한 판|롤 /],
    ['운동 얘기', /운동|헬스|러닝|산책|필라테스/],
    ['쇼핑 얘기', /쇼핑|택배|샀어|살까|세일/],
    ['음악 얘기', /노래|음악|콘서트|플레이리스트/],
  ];
  const josa = (w, a = '을', b = '를') => { const c = w.charCodeAt(w.length - 1) - 0xac00; return w + (c >= 0 && c < 11172 && c % 28 ? a : b); };
  // "내일 5시에 한강 야경 보러 갈까?" → "한강 야경"
  function brief(t) {
    return t.replace(/\[[^\]]+\]/g, ' ')
      .replace(/(?:(?:이번|다음)\s?주\s?)?[일월화수목금토]요일(?:에|날)?|오늘|내일|모레|\d{4}[-.]\d{1,2}[-.]\d{1,2}|\d{1,2}월\s?\d{1,2}일(?:에)?/g, ' ')
      .replace(/(?:오전|오후|아침|점심|저녁|밤)?\s?\d{1,2}시(?!간)\s?(?:\d{1,2}분|반)?(?:쯤)?(?:에)?/g, ' ')
      .replace(/\s*(?:에서|으로|로|에)?\s*(?:(?:보|먹으|하|마시|놀)러)?\s*(?:갈까|가자|볼까|보자|봐|만날까|만나자|만나|어때|할까|하자|먹을까|먹자)?\s*[?!.~]*\s*$/, '')
      .trim().replace(/\s+/g, ' ') || '만난 날';
  }
  const planName = (p) => (p.own ? p.title : brief(p.title)); // 직접 적은 약속은 적은 그대로 부른다
  const dayStart = (t) => new Date(t).setHours(0, 0, 0, 0);
  function recap(msgs, plans, who, from, now) {
    msgs = msgs.filter((m) => m.at >= from && m.at <= now);
    const texts = msgs.filter((m) => m.text);
    const topics = TOPICS.map(([label, re]) => ({ label, n: texts.filter((m) => re.test(m.text)).length })).filter((t) => t.n).sort((a, b) => b.n - a.n).slice(0, 5);
    const stars = (m) => Object.values(m.react || {}).filter(Boolean).length;
    const photos = msgs.filter((m) => m.img).sort((a, b) => stars(b) - stars(a) || b.at - a.at);

    const days = new Map();
    const day = (t) => { const k = dayStart(t); if (!days.has(k)) days.set(k, { at: k, label: '', photos: 0, named: true }); return days.get(k); };
    for (const p of plans) if (p.date.at >= from && p.date.at <= now) { const d = day(p.date.at); d.label = d.label || planName(p); }
    for (const m of photos) day(m.at).photos++;
    for (const d of days.values()) if (!d.label) {
      const place = texts.filter((m) => dayStart(m.at) === d.at).map((m) => (m.text.match(PLACE) || [])[1]).find(Boolean);
      d.label = place || '사진 남긴 날'; d.named = !!place;
    }

    const per = new Map(); for (const m of msgs) per.set(dayStart(m.at), (per.get(dayStart(m.at)) || 0) + 1);
    const most = [...per].sort((a, b) => b[1] - a[1])[0];
    const late = msgs.filter((m) => { const h = new Date(m.at).getHours(); return h >= 22 || h < 5; })
      .sort((a, b) => { const k = (m) => { const d = new Date(m.at); return ((d.getHours() + 19) % 24) * 60 + d.getMinutes(); }; return k(b) - k(a); })[0];
    const loved = texts.filter(stars).sort((a, b) => stars(b) - stars(a) || b.at - a.at)[0];
    return {
      count: msgs.length, topics, photos,
      moments: [...days.values()].sort((a, b) => a.at - b.at).slice(-6),
      days: days.size, walks: [...days.values()].filter((x) => x.named).sort((a, b) => a.at - b.at), laughs: texts.filter((m) => /ㅋㅋ|ㅎㅎ|😂/.test(m.text)).length,
      busiest: per.size > 1 ? DAYS[new Date(most[0]).getDay()] + '요일' : null,
      latest: late ? new Date(late.at).toTimeString().slice(0, 5) : null,
      quote: loved ? mask(loved.text).text : null, quoteBy: loved ? loved.from : null, quoteEmoji: loved ? Object.values(loved.react).find(Boolean) : null,
    };
  }

  function dday(start, now) {
    const a = new Date(start + 'T00:00:00'), b = new Date(now);
    b.setHours(0, 0, 0, 0);
    return Math.round((b - a) / 864e5) + 1; // 사귄 날이 1일
  }

  // 사람마다 고르는 색: [이름, 말풍선 색, 흰 바탕 위 글자·아이콘 색]
  const COLORS = {
    apricot: ['살구', '#ffba90', '#ad4a14'],
    lilac: ['라일락', '#cdb7ff', '#6f45c6'],
    sky: ['하늘', '#8cc6ff', '#1767c2'],
    lime: ['연두', '#c3e66a', '#526e08'],
    mint: ['민트', '#84e2c7', '#0c7460'],
    lemon: ['레몬', '#ffdf57', '#7a6200'],
  };

  // 다가오는 기념일: 100일 단위, 주년, 생일
  function milestones(start, now, births = []) {
    const today = dayStart(now), n = dday(start, now), out = [], s = new Date(start + 'T00:00:00');
    const hundred = Math.ceil(Math.max(n, 1) / 100) * 100, h = new Date(s); h.setDate(h.getDate() + hundred - 1);
    out.push({ label: hundred + '일', at: h.getTime() });
    const yearly = (d, label) => { const t = new Date(d); t.setFullYear(new Date(today).getFullYear()); if (t < today) t.setFullYear(t.getFullYear() + 1); return { label: label(t.getFullYear() - d.getFullYear()), at: t.getTime() }; };
    const y = yearly(s, (k) => k + '주년'); if (new Date(y.at).getFullYear() > s.getFullYear()) out.push(y); else { const t = new Date(s); t.setFullYear(t.getFullYear() + 1); out.push({ label: '1주년', at: t.getTime() }); }
    for (const b of births) if (b.date) out.push(yearly(new Date(b.date + 'T00:00:00'), () => b.label));
    return out.map((x) => ({ ...x, left: Math.round((x.at - today) / 864e5) })).sort((p, q) => p.at - q.at);
  }

  // 계절 리포트가 모을 기간. 겨울(12~2월), 봄(3~5월), 여름(6~8월), 가을(9~11월) 가운데 최근 네 계절을 오래된 것부터 준다.
  const SEASONS = [['winter', '겨울', 11], ['spring', '봄', 2], ['summer', '여름', 5], ['autumn', '가을', 8]];
  function seasons(now, msgs = [], count = 4) {
    const d = new Date(now), q = Math.floor(((d.getMonth() + 1) % 12) / 3), year = d.getFullYear() - (q === 0 && d.getMonth() < 2 ? 1 : 0);
    const start = (back) => new Date(year, SEASONS[q][2] - back * 3, 1).getTime();
    const list = Array.from({ length: count }, (_, i) => count - 1 - i).map((back) => {
      const [key, name] = SEASONS[(((q - back) % 4) + 4) % 4], from = start(back), to = Math.min(+d, start(back - 1) - 1);
      return { key, name, from, to, year: new Date(from).getFullYear(), n: msgs.filter((m) => m.at >= from && m.at <= to).length };
    });
    const [last, cur] = list.slice(-2);
    list.next = start(-1); list.fresh = last.n && now - cur.from < 14 * 864e5 ? last : null; // 계절이 바뀌고 두 주 동안만 지난 계절의 리포트를 알린다
    return list;
  }
  // 이야기를 나눈 지난 계절 전부, 가까운 계절부터. 아직 끝나지 않은 이번 계절은 뺀다
  function past(now, msgs) {
    const first = msgs.reduce((t, m) => Math.min(t, m.at), now);
    return seasons(now, msgs, Math.ceil((now - first) / (89 * 864e5)) + 2).slice(0, -1).filter((x) => x.n).reverse();
  }
  // 넘겨 보는 계절 리포트에 쓸 이야기. 모두 기기 안에서 센다.
  const PLAIN = /^(?:먹|밥|배고|배불|만나|만날|볼까|보자|갈까|가자|출발|도착|점심은|저녁은|\d시에|잠이|잠들|일어났|푹 자|잘 자|샀어|살까|한 판|롤 )$/;
  const TYPES = {
    '먹는 얘기': ['맛집 탐사대', '다음에 뭐 먹을지가 제일 중요한 사이', 8], '만날 약속': ['번개 모임 회장단', '볼까? 하면 벌써 신발 신는 사이', 6],
    '일 얘기': ['퇴근 응원단', '서로의 퇴근을 제일 기다리는 사이', 5], '보고 싶다는 말': ['자석 한 쌍', '떨어져 있으면 티가 나는 사이', 2],
    '드라마·영화 얘기': ['정주행 메이트', '다음 화는 꼭 같이 보는 사이', 12], '여행 얘기': ['벌써 떠난 둘', '마음은 이미 공항에 있는 사이', 7],
    '잠 얘기': ['새벽 보초병', '잘 자라고 하고 30분 더 얘기하는 사이', 9], '게임 얘기': ['한 판만 더 클럽', '마지막 판이 늘 마지막이 아닌 사이', 4],
    '운동 얘기': ['운동 메이트', '한다면 어쨌든 하는 사이', 10], '쇼핑 얘기': ['장바구니 공동체', '살까 말까를 같이 고민하는 사이', 5],
    '음악 얘기': ['이어폰 한 쪽씩', '노래 한 곡이면 하루가 통하는 사이', 14],
  };
  // 챙겨 주는 말. 겨울 리포트에서 센다
  const CARE = /따뜻하게 입고|감기 조심(?:해)?|조심히(?: 와| 가| 들어가)?|푹 자|푹 쉬어|잘 자|밥 챙겨(?: 먹어)?|챙겨 먹(?:어|고|자)|약 먹(?:어|고|자|었어)|아프지 마|고생했어|수고했어|천천히 와|도착하면 연락해|우산 챙겨|핫팩|목도리|장갑|무리하지 마|데리러 (?:갈게|갈까|와)|걱정 마/g;
  const hourName = (h) => `${h < 5 ? '새벽' : h < 9 ? '아침' : h < 12 ? '오전' : h < 17 ? '낮' : h < 21 ? '저녁' : '밤'} ${h % 12 || 12}시`;
  function story(msgs, from, now) {
    msgs = msgs.filter((m) => m.at >= from && m.at <= now).sort((p, q) => p.at - q.at);
    const texts = msgs.filter((m) => m.text), by = { a: 0, b: 0 }, hours = Array.from({ length: 24 }, () => ({ a: 0, b: 0 })), funny = { a: 0, b: 0 };
    let giggle = '', said = { a: null, b: null };
    msgs.forEach((m) => {
      const joke = said[m.from === 'a' ? 'b' : 'a']; said[m.from] = m;
      by[m.from]++; hours[new Date(m.at).getHours()][m.from]++;
      const ha = (m.text || '').match(/[ㅋㅎ]{2,}/g); if (!ha) return;
      giggle += ha.join('');
      if (joke) funny[joke.from]++; // 직전에 상대가 한 말이 웃긴 말이다
    });
    const sum = (h) => h.a + h.b, peak = hours.reduce((best, h, i) => (sum(h) > sum(hours[best]) ? i : best), 0);
    const top = TOPICS.map(([label, re]) => ({ label, re, n: texts.filter((m) => re.test(m.text)).length })).sort((p, q) => q.n - p.n)[0];
    const words = top.n ? [...new Set(texts.flatMap((m) => m.text.match(new RegExp(top.re.source, 'g')) || []).map((w) => w.replace(/^보고\s?싶(?:다|어)?$/, '보고 싶다')))].filter((w) => !PLAIN.test(w)) : [];
    const night = texts.filter((m) => top.n && top.re.test(m.text) && (new Date(m.at).getHours() + 5) % 24 < 10).length * 2 > top.n; // 저녁 7시부터 새벽 5시
    const kind = giggle && texts.filter((m) => /ㅋㅋ|ㅎㅎ/.test(m.text)).length * 5 >= texts.length * 2 ? ['웃음 버튼 한 쌍', '말끝마다 ㅋ가 붙는 사이', 16]
      : !top.n ? ['조용한 단짝', '말은 적어도 매일 찾는 사이', 3] : top.label === '먹는 얘기' && night ? ['야식 원정대', '밤이 되면 입맛이 통하는 사이', 8] : TYPES[top.label];
    // 계절마다 따로 세는 것
    const early = (t) => dayStart(t - 5 * 36e5), pair = () => ({ a: 0, b: 0 }), opener = pair(), chars = pair(), care = pair(), gaps = { a: [], b: [] }, dawn = new Set(), kind2 = [];
    const span = Math.floor((dayStart(now) - dayStart(from)) / 864e5 + 0.5) + 1, daily = Array.from({ length: span }, (_, i) => ({ at: new Date(from).setDate(new Date(from).getDate() + i), ...pair() }));
    msgs.forEach((m, i) => {
      const prev = msgs[i - 1], t = m.text || '', day = daily[Math.round((dayStart(m.at) - dayStart(from)) / 864e5)]; if (day) day[m.from]++;
      if (!prev || early(prev.at) !== early(m.at)) opener[m.from]++; // 새벽 5시에 하루가 바뀐다
      if (prev && prev.from !== m.from && m.at - prev.at < 6 * 36e5) gaps[m.from].push(m.at - prev.at);
      chars[m.from] += [...t.replace(/\s/g, '')].length;
      const warm = t.match(CARE); if (warm) { care[m.from]++; kind2.push(...warm); }
      if (new Date(m.at).getHours() < 5) dawn.add(dayStart(m.at));
    });
    const mid = (xs) => (xs.length < 3 ? null : Math.max(1, Math.round(xs.sort((p, q) => p - q)[Math.floor(xs.length / 2)] / 6e4)));
    const weeks = []; daily.forEach((x, i) => { const w = (weeks[Math.floor(i / 7)] ||= { at: x.at, a: 0, b: 0 }); w.a += x.a; w.b += x.b; w.to = x.at; });
    const hot = daily.reduce((best, x) => (sum(x) > sum(best) ? x : best), daily[0]), long = texts.reduce((best, m) => (m.text.length > (best?.text.length || 0) ? m : best), null), hello = texts[0];
    const quote = (m) => m && { text: mask(m.text).text, from: m.from, at: m.at, n: [...m.text.replace(/\s/g, '')].length };
    return { opener, chars, care, warm: [...new Set(kind2)], reply: { a: mid(gaps.a), b: mid(gaps.b) }, nights: dawn.size, daily, weeks, hot, long: quote(long), hello: quote(hello), by, hours, peak: msgs.length ? hourName(peak) : null, peakHour: peak, giggle, funny: funny.a === funny.b ? null : funny.a > funny.b ? 'a' : 'b', words, type: { name: kind[0], line: kind[1], petals: kind[2] } };
  }
  // 계절마다 그 계절에 센 것으로 별명을 짓는다. 맞는 것이 없으면 제일 많이 한 얘기로 정한다
  const PERSONA = {
    spring: [[(d) => d.walks.length > 2, '봄볕 산책단', '날이 풀리면 신발부터 신는 사이'], [(d) => Math.max(d.opener.a, d.opener.b) > 9, '아침 인사 당번', '눈뜨면 서로부터 찾는 사이']],
    summer: [[(d) => d.nights > 9, '열대야 수다파', '자정이 지나야 진짜 얘기가 나오는 사이'], [(d) => d.reply.a && d.reply.b && Math.max(d.reply.a, d.reply.b) < 4, '번개 답장 듀오', '읽자마자 답이 오는 사이'], [(d) => d.giggle.length > 99, '웃음 버튼 한 쌍', '말끝마다 ㅋ가 붙는 사이']],
    autumn: [[(d) => d.topics[0]?.label === '먹는 얘기', '천고마비 클럽', '하늘은 높고 우리는 배부른 사이'], [(d) => d.long?.n > 79, '가을 편지 동호회', '할 말이 있으면 길게 쓰는 사이']],
    winter: [[(d) => d.care.a + d.care.b > 9, '인간 핫팩 한 쌍', '서로를 챙기느라 바쁜 사이'], [(d) => d.topics[0]?.label === '보고 싶다는 말', '자석 한 쌍', '떨어져 있으면 티가 나는 사이']],
  };
  const persona = (d, key) => { const hit = (PERSONA[key] || []).find(([ok]) => ok(d)); return hit ? { ...d.type, name: hit[1], line: hit[2] } : d.type; };

  // 달력 한 달: 날짜마다 사귄 날, 100일 단위, 주년, 생일을 붙인다
  function month(y, m, start, births = []) {
    const s = new Date(start + 'T00:00:00'), out = [], same = (a, b) => a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
    for (let i = 1, last = new Date(y, m + 1, 0).getDate(); i <= last; i++) {
      const d = new Date(y, m, i), n = dday(start, d), years = d.getFullYear() - s.getFullYear();
      out.push({ at: d.getTime(), no: n, marks: [n === 1 && '사귄 날', n > 0 && n % 100 === 0 && n + '일', years > 0 && same(d, s) && years + '주년',
        ...births.map((b) => b.date && same(d, new Date(b.date + 'T00:00:00')) && b.label)].filter(Boolean) });
    }
    return { blanks: new Date(y, m, 1).getDay(), days: out };
  }

  function contrast(hex) {
    const c = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255)
      .map((v) => (v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4));
    return 1.05 / (0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2] + 0.05);
  }

  const api = { LISTS, spring, mask, parseDate, detect, extract, note, recap, story, seasons, past, persona, brief, planName, month, josa, dday, contrast, milestones, COLORS };
  if (typeof module !== 'undefined') module.exports = api;
  else root.Logic = api;
})(this);
