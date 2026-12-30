// 말을 알아듣고 가리는 규칙. 아이폰(Dates · Remember · Mask)과 안드로이드의 것과 답이 같아야 한다: node web/test/rules.mjs <폴더> 로 뽑아 eval/score.mjs 로 견준다
const R = (s) => new RegExp(s, "u"), G = (s) => new RegExp(s, "gu");
const slang = [
  [String.raw`(?<![가-힣])낼(?![게께까래]|\s?(?:거야|거지|거니|거임|수\s|지\s))`, "내일"], [String.raw`(?<=[먹가보하갖사])구\s?싶`, "고 싶"], [String.raw`[고구]\s?시[퍼포펑]`, "고 싶어"], [String.raw`[고구]\s?시픈`, "고 싶은"], [String.raw`(?<=[먹가보하갖])고\s?파(?=[\s.,!?~ㅋㅎㅠㅜ]|$)`, "고 싶어"],
  [String.raw`[조죠]아(?![리려])|[조죠좋]앙`, "좋아"], [String.raw`(?<![마드보하])시러`, "싫어"], ["머거", "먹어"], [String.raw`머글(?=[래까게])`, "먹을"], [String.raw`(?<![가-힣])[머모](?=\s?[먹해])`, "뭐"],
  [String.raw`(?<=[가-힣])쟈(?=[\s.,!?~ㅋㅎㅠㅜ]|$)`, "자"], [String.raw`(?<=만나|먹|놀)장(?=[\s.,!?~ㅋㅎㅠㅜ]|$)`, "자"], ["봥", "봐"], [String.raw`(?<![가-힣])울집`, "우리집"],
];
const whole = (s) => s.normalize("NFC"), nfc = (s) => slang.reduce((t, [a, b]) => t.replace(G(a), b), whole(s));
const D = 864e5, ymd = (y, m, d) => Date.UTC(y, m - 1, d), iso = (t) => new Date(t).toISOString().slice(0, 10);
// ── Dates
const NOT = String.raw`\S{1,12}\s?말고\s*`;
const fullDay = R(String.raw`(\d{4})[-.](\d{1,2})[-.](\d{1,2})`), monthDay = R(String.raw`(\d{1,2})월\s?(\d{1,2})일`);
const slash = R(String.raw`(?<![\d/.])(\d{1,2})/(\d{1,2})(?=\s|$|에|날|\()`), dot = R(String.raw`^(\d{1,2})\.(\d{1,2})(?=\s|에|\()`);
const inMonth = R(String.raw`(?:(이번|다음|담)\s?달\s?)(\d{1,2})일|(?<![\d월~-])(\d{1,2})일(?=에(?!\s?(?:한|\d))|날|부터|까지|\s?(?:오전|오후|새벽|아침|점심|저녁|밤)|\s?\d{1,2}시(?!간)|\s[^\n]*(?:예약|예매|약속))`);
const weekday = R(String.raw`(이번\s?주|다다음\s?주|다음\s?주|담\s?주)?\s?([일월화수목금토])(?:요일|욜)`), weekend = R(String.raw`(이번|다다음|다음|담)\s?(?:주\s)?주말|주말에`);
const tomorrow = R(String.raw`내일|(?<![가-힣])낼(?=\s|\d|$|은|도)`);
const feasts = [["크리스마스\\s?이브", 12, 24], ["크리스마스|성탄절", 12, 25], ["발렌타인|밸런타인", 2, 14], ["화이트\\s?데이", 3, 14], ["빼빼로\\s?데이", 11, 11], ["할로윈|핼러윈", 10, 31], ["어린이날", 5, 5], ["새해\\s?첫날|신정", 1, 1]].map(([r, m, d]) => [R(r), m, d]);
const lunar = [[R("설날|구정|설\\s?연휴"), "2026-02-17 2027-02-07 2028-01-27 2029-02-13 2030-02-03 2031-01-23 2032-02-11 2033-01-31 2034-02-19 2035-02-08"], [R("추석|한가위"), "2026-09-25 2027-09-15 2028-10-03 2029-09-22 2030-09-12 2031-10-01 2032-09-19 2033-09-08 2034-09-27 2035-09-16"]];
const time = R(String.raw`(?:(오전|오후|새벽|아침|점심|저녁|밤)\s?)?(?:(\d{1,2})시(?!간)|(?<![가-힣])(한|두|세|네|다섯|여섯|일곱|여덟|아홉|열한|열두|열)\s?시(?![간도])|(\d{1,2}):(\d{2})(?!\d))\s?(?:(\d{1,2})분|(반)(?=에|쯤|까|부|이|인|\s|$|[.,!?~]))?`);
const hours = ["한", "두", "세", "네", "다섯", "여섯", "일곱", "여덟", "아홉", "열", "열한", "열두"];
const night = R("영화|공연|콘서트|뮤지컬|연극|야구|술|한잔|맥주|소주|치맥|회식|퇴근"); // 8시부터 11시까지는 이런 말이 있으면 밤으로 읽는다
const pick = (s) => nfc(s).replace(G(NOT), "");
export function clock(raw) {
  const text = pick(raw), t = time.exec(text); if (!t) return null;
  const h = t[2] ? +t[2] : t[3] ? hours.indexOf(t[3]) + 1 : +t[4], part = t[1]; if (h > 24) return null;
  const min = t[7] ? 30 : Math.min(+(t[6] ?? t[5] ?? 0), 59);
  const hour = part === "새벽" || part === "오전" ? h % 12 + (h > 12 ? 12 : 0) : part === "밤" ? (h === 12 ? 24 : h < 5 ? h + 24 : h < 12 ? h + 12 : h)
    : part === "아침" ? h : part ? (h < 12 ? h + 12 : h) : (h >= 1 && h <= 7) || (h >= 8 && h <= 11 && night.test(text)) ? h + 12 : h;
  return [hour, min];
}
export function day(raw, from) { // from: "YYYY-MM-DD"
  const text = pick(raw), [y, mo, da] = from.split("-").map(Number), today = ymd(y, mo, da);
  const make = (y, m, d) => m >= 1 && m <= 12 && d >= 1 && d <= 31 ? ymd(y, m, d) : null;
  const next = (m, d) => { const a = make(y, m, d); return a !== null && a < today ? make(y + 1, m, d) : a; };
  let h, r;
  if ((h = fullDay.exec(text)) && (r = make(+h[1], +h[2], +h[3])) !== null) return r;
  for (const rx of [monthDay, slash, dot]) if ((h = rx.exec(text)) && (r = next(+h[1], +h[2])) !== null) return r;
  if ((h = inMonth.exec(text))) {
    const d = +(h[2] ?? h[3]);
    if (d >= 1 && d <= 31) { // 그 날이 없는 달은 건너뛴다
      for (let k = h[1] && h[1] !== "이번" ? 1 : 0; k < 4; k++) { const t = Date.UTC(y, mo - 1 + k, d); if (new Date(t).getUTCDate() === d && (t >= today || h[1])) return t; }
    }
  }
  if (text.includes("글피")) return today + 3 * D;
  if (text.includes("모레")) return today + 2 * D;
  if (tomorrow.test(text)) return today + D;
  if (text.includes("오늘")) return today;
  const now = new Date(today).getUTCDay(), monday = today - (now + 6) % 7 * D, week = (w) => !w ? null : w.startsWith("다다음") ? 14 : /^[다담]/u.test(w) ? 7 : 0;
  if ((h = weekday.exec(text))) { const t = "일월화수목금토".indexOf(h[2]), w = week(h[1]); return w !== null ? monday + ((t + 6) % 7 + w) * D : today + (t - now + 7) % 7 * D; }
  if ((h = weekend.exec(text))) return Math.max(monday + (5 + (week(h[1]) ?? 0)) * D, today);
  for (const [rx, m, d] of feasts) if (rx.test(text)) return next(m, d);
  for (const [rx, list] of lunar) if (rx.test(text)) return list.split(" ").map((s) => ymd(...s.split("-").map(Number))).find((t) => t >= today) ?? null;
  return null;
}
export function read(text, from) {
  const d = day(text, from), c = clock(text);
  if (!c) return d === null ? null : { date: iso(d), time: null };
  const t = (d ?? ymd(...from.split("-").map(Number))) + Math.floor(c[0] / 24) * D;
  return { date: iso(t), time: `${String(c[0] % 24).padStart(2, "0")}:${String(c[1]).padStart(2, "0")}` };
}
// ── Remember
const allergy = R("알레르기|알러지"), OTHER = "기억할 것", very = "(?:진짜|너무|제일|젤|완전|정말|딱|더)";
const food = "(?:국|탕|찜|전|면|회|밥|빵|떡|볶이|찌개|커피|맥주|소주|막걸리|와인|치킨|피자|족발|보쌈|곱창|초밥|국수|만두|케이크|아이스크림)";
export const heads = [
  ["못 먹는 거", String.raw`\s*(?:(?:진짜|아예|잘|절대)?\s*(?:알레르기|알러지|못\s?(?:먹(?!었|겠|을래|고 )|마[셔시](?!었))|안\s?(?:먹(?!었|을|고 |어도|어\?)|마[셔시](?!었)))|(?:만\s)?(?:먹|마시)으?면\s[^\n]*(?:두드러기|배\s?아|탈\s?나|체해|가려|간지러|토해))`],
  ["싫어하는 거", String.raw`\s*(?:별로\s)?안\s?좋아[하해]|\s*좋아하지\s?(?:는\s)?않|\s*${very}?\s*(?:싫어|싫더라|별로야|질색|극혐|부담스러|무서워해)|\s(?:식감|냄새|맛|향|느낌)이?\s좀\s?그래`],
  ["먹고 싶은 거", String.raw`\s*(?:꼭|진짜|너무|한번)?\s*(?:먹(?:고\s?싶|어\s?보|으러\s?(?:가고\s?싶|가자|갈래))|먹어야\s?[돼해]|[땡당](?:긴다|겨|기네))|(?<=${food})(?:이|가)?\s*(?:진짜|너무|자꾸|또)?\s*생각[나난]`],
  ["가고 싶은 곳", String.raw`\s*(?:꼭|진짜|너무|한번|같이)?\s*(?:놀러\s*)?(?:가\s?보|와\s?보[자고]|가고\s?싶|가볼|가는\s?[게거]\s*(?:내\s)?(?:소원|꿈|로망)|가자)`],
  ["갖고 싶은 거", String.raw`\s*${very}?\s*(?:갖고|사고\s?싶|장만하고\s?싶|(?:예쁘|이쁘|귀엽|멋지)더라|탐[나난]|(?:예쁘|이쁘|귀엽|멋지)다[\s,!~]*사\s?줘)`],
  ["좋아하는 거", String.raw`\s*${very}?\s*(?:좋아하|좋아해|좋더라|좋아(?=[\s.!~ㅎㅋ]*$)|내\s?(?:스타일|취향)|취향\s?저격)|에\s?(?:완전\s?|푹\s?)?(?:빠졌|꽂혔)`],
].map(([l, r]) => [l, R(r)]);
const favorite = R(String.raw`최애(?:는|가)?\s+([^\n.!?~]+?)(?:이야|야|임|이지|지)?[\s.!~ㅎㅋ]*$`);
const toYou = R(String.raw`^(?:너|넌|네가|자기)(?=[는도]?\s)`), stop = G(String.raw`[.!?~\n]\s*`);
const lead = R(String.raw`^(?:(?:나는|나도|난|나|저는|저|너는|너도|넌|너|자기는|자기|우리|사실|근데|아|요즘|갑자기|다음엔|다음에는|다음에|나중에|언젠가|언제|꼭|진짜|같이|한번|너랑|자기랑|우리랑)\s+)+`);
const only = R("^(?:여기|거기|저기|이거|저거|그거|이건|그건|내|네)$"), toPlace = R(String.raw`(?<=\S)에$`);
const subject = R("좋아$|좋더라$"), named = R("(?:양|볶|랑|걸|놀|구|숭)이$"); // "가을이 제일 좋아" 의 이는 떼고 "고양이" 의 이는 둔다
const batchim = (c) => c && c >= "가" && c <= "힣" && (c.codePointAt(0) - 0xAC00) % 28 > 0;
export function note(raw) {
  const text = nfc(raw), about = toYou.test(text); let f;
  if ((f = favorite.exec(text))) return { list: "좋아하는 거", title: f[1].trim(), you: about };
  let list, hit; for (const [l, rx] of heads) if ((hit = rx.exec(text))) { list = l; break; }
  if (!hit) return { list: OTHER, title: whole(raw), you: about };
  let t = text.slice(0, hit.index); const cut = [...t.matchAll(stop)].at(-1); if (cut) t = t.slice(cut.index + cut[0].length);
  t = (t.trim() + " ").replace(lead, "").trim();
  if (t.length > 1) { const last = t.at(-1), closed = batchim(t.at(-2)); if (("은을".includes(last) && closed) || ("는를".includes(last) && !closed)) t = t.slice(0, -1); else if (subject.test(hit[0]) && ((last === "이" && closed && !named.test(t)) || (last === "가" && !closed))) t = t.slice(0, -1); }
  if (list === "가고 싶은 곳") t = t.replace(toPlace, "");
  if (!t || only.test(t)) return { list, title: whole(raw), you: about };
  return { list, title: allergy.test(hit[0]) ? `${t} (알레르기)` : t, you: about };
}
const taste = R(String.raw`좋아하|좋아해|좋더라|싫어|싫더라|최애|취향|내\s?스타일|질색|극혐|부담스러|무서워해|(?:은|는)\s(?:식감|냄새|맛|향|느낌)이?\s좀\s?그래|에\s?(?:완전\s?|푹\s?)?(?:빠졌|꽂혔)|(?:먹|마시)으?면\s[^\n]*(?:두드러기|배\s?아|탈\s?나|체해|가려|간지러|토해)|못\s?(?:먹(?!었|겠|을래|고 )|마[셔시](?!었))|안\s?(?:먹(?!었|을|고 |어도|어\?)|마[셔시](?!었))|^(?:나|난|나는|나도)\s[^\n]*별로야`);
const good = R(String.raw`(?:[가-힣][이가]|거|게)\s*${very}?\s*좋아(?=[\s.!~ㅎㅋ]*$)`), mood = R("날씨|기분|컨디션|네가|니가|너가|자기가|이게|그게");
const fact = R(String.raw`(?:옷|신발|반지|발)\s?사이즈|반지[^\n]{0,4}\d+호|혈액형|왼손잡이|공포증|멀미|이름은\s[가-힣]+야|^(?:나|난|나는)\s[^\n]*[가-힣](?<![고아양대슬])파(?:야|임|이야)?[\s.!~ㅎㅋ]*$|(?<!오늘|지금)[은는]\s[^\n]{1,12}만\s?(?:써|마셔|먹어|입어|신어|발라)[\s.!~ㅎㅋ]*$`);
const wish = R(String.raw`고\s?싶(?!지)|[가와]\s?보자|가볼(?![게께])|먹어\s?보자|맛집(?![^\n]*\?)|(?:예쁘|이쁘|귀엽|멋지)더라|갖고파|탐[나난]|[땡당](?:긴다|겨|기네)|(?<!약|밥|아침|점심|저녁)\s꼭\s?먹어야|${food}(?:이|가)?\s*(?:진짜|너무|자꾸|또)?\s*생각[나난]|(?:소원|로망)이|(?:예쁘|이쁘|귀엽|멋지)다[\s,!~]*사\s?줘|^(?:우리\s)?(?:언젠가|나중에|다음에|담에|언제)\s[^\n]*가자`);
const miss = R(String.raw`^(?:(?:나도|나|너|네가|자기|너무|진짜|벌써|많이|또|빨리|얼른|당장|엄청|완전|오늘|이제)[\s.,!~]+)*(?:보고|집에?\s?가고|밥\s?먹고)\s?싶|화장실`), seeing = R(String.raw`(?:^|[^가해어아워려타여겨쳐셔러져떠켜서써\s]\s+)보고\s?싶`), sight = R(String.raw`(?:영화|전시|전시회|공연|뮤지컬|연극|드라마|콘서트|경기|바다|야경|노을|일출|일몰|해돋이|불꽃놀이|축제|벚꽃|단풍|눈|별|오로라)\s?(?:꼭|진짜|너무|같이)?\s*보고\s?싶`);
const feeling = R(String.raw`(?:^|\s)(?:쉬|자|눕|듣|안|안기|울|죽|말하|얘기하|하|있|주|퇴근하|씻|놀|그만두|끝내|그만하|나가)고\s?싶|(?:^|\s)안\s?[가-힣]{1,2}고\s?싶`);
const asking = R(String.raw`뭐(?!니)|뭘|무슨|어떤|어디|왜|누구|(?:사람|말|거|데|곳)\s?있(?:어|었어|니|나)\??$`), denying = R(String.raw`기\s?${very}?\s*싫|(?:좋아|싫어)(?:하니까|하면|하겠|할)|요일|출근|야근|[거건게]\s?아[니닌냐]`);
const pointing = R("여기|거기|저기|[이저그](?:거|건)");
const ahead = R(String.raw`내일|모레|글피|다음|담주|(?<![가-힣])낼(?=\s)`), before = R(String.raw`지난|저번|작년|어제|그저께|엊그제|아까|방금|벌써`), booked = R(String.raw`예약|예매|잡았|잡혔|정했|약속|끊었|신청|기로\s?[했한]`);
const propose = R(String.raw`(?<![혼남여과피모각의환부])자(?=[\s.,!?~ㅋㅎ]|$)|[갈볼할]래|볼까|갈까|어때`), idle = R(String.raw`(?:비|눈)\s?(?:가\s|이\s)?(?:[오온와올]|내[리려])|날씨|추[워울]|춥|더[워울]|덥|싫|그런지|괜찮|힘들|피곤|야근|늦잠|[화파]이팅|내일\s?.요일|언제|몇\s?시`), open = R("뭐|어디"), turn = R(String.raw`(?:뭐|어디)[^\n?]*\?\s*\S`), later = R("연락|알려|말해|얘기|답장"), promise = R(String.raw`(?:연락|전화|톡|카톡)할[게께]|알람|시간\s?(?:돼|되|있|괜찮)`);
const bye = R(String.raw`(?:내일|낼)\s?(?:보자|봐)`), telling = R(String.raw`지금|아직|좋아|콜|ㅇㅋ|오케이|알겠|알았|끝|야근|퇴근|도착|시\s?(?:반|\d{1,2}분)?\s?(?:이?야|인데|이?네|이?다)(?=[\s.,!?~]|$)`);
const past = (t) => [...t].some((c) => c >= "가" && c <= "힣" && (c.codePointAt(0) - 0xAC00) % 28 === 20 && !"있겠밌".includes(c));
export function planned(text, from) {
  const w = read(text, from); if (!w) return false;
  if (w.time === null && w.date === from && text.includes("오늘")) return false;
  if (before.test(text) || (past(text) && !ahead.test(text) && !booked.test(text))) return false;
  if (promise.test(text) || (w.time === null && (bye.test(text) || (open.test(text) && !(propose.test(text) && turn.test(text))))) || (telling.test(text) && day(text, from) === null)) return false;
  if (propose.test(text)) return true;
  return !idle.test(text) && !(w.time === null && later.test(text));
}
const bare = (text) => { const n = note(text); return n.list !== OTHER && n.title === text; }; // 무엇인지 없는 말
export function detect(raw, from) {
  const text = nfc(raw); if (!text) return null;
  if (allergy.test(text)) return "taste";
  const plan = planned(text, from);
  if (plan && propose.test(text)) return "plan";
  const ok = !asking.test(text), empty = bare(text);
  if (ok && wish.test(text) && (!empty || pointing.test(text)) && !miss.test(text) && !feeling.test(text) && (!seeing.test(text) || sight.test(text))) return "wish";
  if (plan) return "plan";
  if (ok && !empty && !denying.test(text) && (taste.test(text) || (good.test(text) && !mood.test(text)) || fact.test(text))) return "taste";
  return null;
}
const place = R(String.raw`(성수|연남|한남|망원|을지로|여의도|서울숲|석촌호수|덕수궁|경복궁|강릉|부산|제주|속초|경주|여수|홍대|이태원|[가-힣]{1,5}역(?=\s|에|앞|$))`);
export const spot = (t) => place.exec(t)?.[1] ?? null;
const at = R(String.raw`([가-힣A-Za-z0-9]{1,12}\s(?:앞|옆|근처|뒤|입구|정문|로비|집|댁|\d{1,2}번\s?출구|[A-Za-z0-9]{1,12})|[가-힣A-Za-z0-9]{2,12}|집)에서(?=\s|$)`);
const site = R(String.raw`(?:[가-힣]{0,10}[^랑고에서은는이가을를도러야다자어아해지요\s]\s)?[가-힣]{0,10}(?:공항|공원|야구장|축구장|스키장|경기장|영화관|미술관|박물관|시장|백화점|터미널|해수욕장|수목원)`);
const more = R("정동진|건대|대학로|동대문|광화문|가로수길|문래|신림|판교|분당|일산|인천|송도|대구|대전|광주|울산|포항|해운대|광안리|서면|강남|잠실|용산|명동|종로|신촌|합정|압구정|북촌|서촌|익선동|남산|한강|수원|전주|춘천|양양|통영|거제|남해|가평|양평|파주|롯데월드|에버랜드|일본|도쿄|오사카|후쿠오카");
export function where(raw) {
  const t = plain(raw), a = at.exec(t)?.[1];
  return a && !pointing.test(a) ? spot(a) ?? a : spot(t) ?? site.exec(t)?.[0].trim() ?? more.exec(t)?.[0] ?? null;
}
const masked = String.raw`\[[^\]]+\]`;
const part = "(?:오전|오후|새벽|아침|점심|저녁|밤)";
const dayWord = String.raw`(?:(?:이번|다다음|다음)\s?(?:주\s?)?|담\s?주\s?)?[일월화수목금토](?:요일|욜)(?:에|날|부터)?|(?:이번|다다음|다음)\s?(?:주\s)?주말(?:에)?|주말에|오늘|내일|모레|글피|(?<![가-힣])낼(?=\s|\d|$)|\d{4}[-.]\d{1,2}[-.]\d{1,2}(?:에)?|(?<![\d/.])\d{1,2}/\d{1,2}(?=\s|$|에)(?:에)?|^\d{1,2}\.\d{1,2}(?=\s|에)(?:에)?|\d{1,2}월\s?\d{1,2}일(?:에)?|(?:(?:이번|다음|담)\s?달\s?)\d{1,2}일(?:에)?|(?<!\d)\d{1,2}일(?:에(?!\s?(?:한|\d))|날|(?=\s?\d{1,2}시(?!간)|\s[^\n]*(?:예약|예매|약속)))`;
const timeWord = String.raw`(?:${part}\s?)?(?:\d{1,2}시(?!간)|(?<![가-힣])(?:한|두|세|네|다섯|여섯|일곱|여덟|아홉|열한|열두|열)\s?시(?![간도])|\d{1,2}:\d{2}(?!\d))\s?(?:\d{1,2}분|반(?=에|쯤|까|부|이|인|\s|$|[.,!?~]))?(?:쯤|꺼)?(?:까지|부터|에(?!서)|에서(?=\s*\d))?`;
const partWord = `(?<![가-힣])${part}에\\s`;
const plain = (raw) => [NOT, masked, dayWord, timeWord, partWord].reduce((s, r) => s.replace(G(r), " "), nfc(raw)).replace(/\s+/gu, " ").trim();
export const timeless = (raw) => whole(raw).replace(G(timeWord), " ").replace(/\s+/gu, " ").trim() || raw;
const done = R(String.raw`(예약|예매)\s?(?:했어|할게|해\s?[놨뒀]어|완료)[\s.!~]*$`), has = R(String.raw`\s(?:있어|있대|있음)[\s.!~]*$`);
const ask = R(String.raw`\s*(?:에서|으로|로|에)?\s*(?:(?:보|먹으|하|마시|놀)러)?\s*(?:갈까|갈래|가자|볼까|볼래|보자|봐|만날까|만나자|만나|어때|할까|할래|하자|먹을까|먹을래|먹자|ㄱㄱ)?\s*[?!.~]*\s*$`);
export function brief(raw) {
  let t = plain(raw).replace(done, "$1").replace(has, ""); const e = ask.exec(t); if (e) t = t.slice(0, e.index);
  t = t.replace(/\s+/gu, " ").trim(); if (t.endsWith("이야") && batchim(t.at(-3))) t = t.slice(0, -2);
  return t || "만난 날";
}
const short = (s) => { const l = s.split(/[\n\r]/u).filter(Boolean).join(" "); return l.length > 60 ? l.slice(0, 59) + "…" : l; };
export function item(text, from) {
  const kind = detect(text, from) ?? "taste";
  if (kind === "plan") { const w = read(text, from); return { kind: "plan", title: brief(text), date: w.date, time: w.time, place: where(text) }; }
  const n = note(text); return { kind: "note", list: n.list, title: short(n.title), about: n.you ? "listener" : "speaker", place: spot(text) };
}
// ── Mask
const AREA = String.raw`(?:(?:서울|부산|대구|인천|광주|대전|울산|세종|경기|강원|충북|충남|전북|전남|경북|경남|제주)(?:특별시|광역시|특별자치시|특별자치도|시|도)?\s+)?(?:(?:(?!다시|혹시|역시|잠시|친구|입구|출구)[가-힣]{1,4}(?:시|군|구)\s+){1,2}(?:[가-힣]{1,4}(?:읍|면)\s+)?)?`;
const ROOM = String.raw`(?:,?\s?(?:지하\s?)?\d+(?:동|층|호))*`;
const COUNT = String.raw`(?!\s?(?:시|분|초|명|인|개|번(?!지)|일|월|주|회|년|원|만|천|층|살|세|가|편|잔|박|장|곡|권|마리|바퀴|정거장|킬로|kg|km|m|%|점|등|위|도|단계|배|칸|줄|쪽|페이지|퍼센트|프로))`;
const ROAD = String.raw`(?<![가-힣0-9])${AREA}(?!(?:별|새|서|바|따|앞으|뒤|위|그대|제대|대|때|주|절대|진짜|실제|차례|억지)로\s)[가-힣0-9]+(?:로|길)`;
const NUM = "[공영일이삼사오육칠팔구\\d]";
export const maskRules = [
  ["주민등록번호", String.raw`(?<!\d)\d{6}[- ]?[1-8]\d{6}(?!\d)`],
  ["카드번호", String.raw`(?<!\d)\d{4}[- ]?\d{4}[- ]?\d{4}[- ]?\d{4}(?!\d)`],
  ["이메일", String.raw`[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+`],
  ["전화번호", String.raw`(?<!\d)(?:\+?82[- .]?0?1[016-9]|01[016-9]|02|0[3-6]\d|070)[- ./]{0,3}\d{3,4}[- ./]{0,3}\d{4}(?!\d)`],
  ["전화번호", String.raw`(?<![\d가-힣])[0공영]\s?[1일]\s?[0공영][- ./]{0,3}${NUM}{3,4}[- ./]{0,3}${NUM}{4}`],
  ["전화번호", String.raw`번호[^\d\n]{0,8}\d{3,4}[- .]\d{4}(?![\d-])`],
  ["카드번호", String.raw`(?<![A-Za-z])[Cc][Vv][CcVv][^\d\n]{0,8}\d{3,4}(?!\d)`],
  ["주민등록번호", String.raw`(?:주민(?:등록)?\s?번호|[앞뒤뒷]\s?자리)[^\d\n]{0,8}\d{6,7}(?!\d)`],
  ["비밀번호", String.raw`(?:비밀\s?번호|비번|ㅂㅂ|ㅂㅁㅂㅎ|패스워드|암호|(?<![A-Za-z])(?:[Pp][Ww]|[Pp]assword)(?![A-Za-z]))[^\dA-Za-z\n]{0,14}(?!\d{4}(?:-\d{1,2}-|\s?년)|\d+\s?(?:원|만|천|명|개|보|걸음))(?=[A-Za-z!@#$%^&*]*\d)[A-Za-z0-9!@#$%^&*]{4,}`],
  ["비밀번호", String.raw`(?:비밀\s?번호|비번|암호)[^\d\n]{0,8}\d(?:[\s-]\d){3,7}(?!\d)`],
  ["비밀번호", String.raw`(?:현관(?:문)?|도어\s?락|열쇠(?:함|번호)?|번호\s?키|키\s?번호|문\s?번호|[라락]커|보관함|택배함|사물함|금고|출입문|와이파이|[Ww]i-?[Ff]i|핀\s?번호)[^\dA-Za-z\n]{0,8}(?<!\d)[0-9*#]*\d[0-9*#]{3,}(?![0-9*#])(?!\s?(?:원|만|천|년|호|동|명|개|시|분|번지|일|월|층|-))`],
  ["계좌번호", String.raw`(?:은행|뱅크|국민|신한|하나|기업|[카케]뱅|농협|수협|신협|새마을금고|우체국|토스|계좌(?:번호)?)[^\d\n]{0,8}(?!\d{4}-\d{1,2}-\d{1,2}(?![\d-]))\d(?:[\s-]?\d){9,13}(?!\d)`],
  ["계좌번호", String.raw`(?<![\d-])(?!\d{4}-\d{1,2}-\d{1,2}(?![\d-]))\d{2,6}-\d{2,6}-\d{2,8}(?:-\d{1,4})?(?![\d-])`],
  ["계좌번호", String.raw`(?<!\d)\d{10,14}(?!\d)`],
  ["상세 주소", String.raw`${ROAD}\s?\d+(?:번길|길)\s?\d+(?:-\d+)?(?![\d-])${ROOM}`],
  ["상세 주소", String.raw`${ROAD}\s?\d+(?:-\d+)?(?![\d-])${COUNT}${ROOM}`],
  ["상세 주소", String.raw`${AREA}[가-힣]{1,5}\d{0,2}(?:동|리|가)\s?(?:산\s?)?(?:\d{1,4}-\d{1,4}(?:번지)?(?![\d-])${COUNT}|\d{1,4}번지)${ROOM}`],
  ["상세 주소", String.raw`\d+동\s?\d+호`],
  ["상세 주소", String.raw`(?<=(?:집|방|빌라|텔|룸|파트|숙사|숙소)\s)[A-Za-z]?\d{3,4}호|(?<![A-Za-z])[A-Za-z]동?\s?\d{3,4}호|(?<!\d)\d{3,4}호(?=\s?(?:문\s?)?앞|\s?벨|\s?초인종)`],
].map(([n, r]) => [n, G(r)]);
export function mask(raw) { let text = raw; const found = []; for (const [n, rx] of maskRules) { const k = [...text.matchAll(rx)].length; if (!k) continue; for (let i = 0; i < k; i++) found.push(n); text = text.replace(rx, `[${n} 가림]`); } return { text, found }; }
/** 정하지 못해 묻는 말("뭐 먹지?"). 약속으로 권하지 않는다 */
const unsure = [R(String.raw`(?:뭐|뭘|무엇을?)\s?(?:먹지|먹을까|먹을래|먹을지|먹자|시킬까|시키지|시켜\s?먹)|(?:메뉴|점심|저녁|야식)\s?(?:뭐\s?하지|뭘로|뭐로|골라|추천|정하)`), R(String.raw`누가\s?(?:할래|할까|하지|할\s?거|낼래|낼까|내지|살래|살까|사지|치울|갈래|가지|운전)|(?:설거지|빨래|청소|분리수거|장보기|밥값|커피값|운전)(?:는|은)?\s?누가`), R(String.raw`어디(?:로|를)?\s?(?:갈까|가지|갈래|갈지|가\s?볼까)|데이트\s?(?:뭐|어디|코스)|뭐\s?하고\s?놀`)];
export function asks(raw) { const t = nfc(raw); return unsure.some((x) => x.test(t)); }
