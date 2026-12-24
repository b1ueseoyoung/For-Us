// 실행: node --test
const test = require('node:test');
const assert = require('node:assert');
const L = require('./logic.js');
const base = new Date(2026, 11, 24, 13, 0).getTime(); // 목요일
const day = (t) => { const d = new Date(L.parseDate(t, base).at); return `${d.getMonth() + 1}/${d.getDate()} ${d.getHours()}:${d.getMinutes()}`; };

test('개인정보를 가린다', () => {
  for (const [s, kind] of [
    ['내 번호 010-1234-5678', '전화번호'], ['01012345678 로 해', '전화번호'],
    ['국민 123456-78-901234', '계좌번호'], ['1234-5678-9012-3456', '카드번호'],
    ['900101-1234567', '주민등록번호'], ['성수이로 88 302호로 와', '상세 주소'], ['101동 1203호', '상세 주소'],
  ]) {
    const r = L.mask(s);
    assert.deepEqual(r.found, [kind], s);
    assert.ok(!/\d{4}/.test(r.text), r.text);
  }
});
test('평범한 문장은 가리지 않는다', () => {
  for (const s of ['2026-12-25에 보자', '토요일 7시에 만나', '버스로 30분 걸려', '12월 31일 저녁 8시', '제주로 3일 가자'])
    assert.equal(L.mask(s).text, s);
});
test('날짜를 읽는다', () => {
  assert.equal(day('내일 7시'), '12/25 19:0');
  assert.equal(day('토요일 오전 11시 반'), '12/26 11:30');
  assert.equal(day('다음 주 화요일'), '12/29 0:0');
  assert.equal(day('이번 주 일요일'), '12/27 0:0');
  assert.equal(new Date(L.parseDate('1월 3일', base).at).getFullYear(), 2027);
  assert.equal(L.parseDate('3시간 걸렸어', base), null);
});
test('분류한다', () => {
  assert.equal(L.detect('나 복숭아 알레르기 있어', base), 'taste');
  assert.equal(L.detect('여기 가보고 싶다', base), 'wish');
  assert.equal(L.detect('토요일 7시에 성수역에서 봐', base), 'plan');
  assert.equal(L.detect('ㅋㅋㅋ 알겠어', base), null);
  assert.equal(L.extract('토요일 7시에 성수역에서 봐', base).place, '성수');
});
test('말 한마디를 메모장 한 줄로 줄인다', () => {
  for (const [s, list, title, about = 'self'] of [
    ['나 복숭아 알레르기 있잖아', '못 먹는 거', '복숭아 (알레르기)'], ['나 고수 진짜 못 먹어', '못 먹는 거', '고수'], ['떡볶이 좋아해', '좋아하는 거', '떡볶이'],
    ['나 노을 진짜 좋아해', '좋아하는 거', '노을'], ['난 비 오는 날 걷는 거 좋아해', '좋아하는 거', '비 오는 날 걷는 거'], ['산미 있는 커피는 싫어', '싫어하는 거', '산미 있는 커피'],
    ['다음엔 성수에 새로 생긴 카페 가보고 싶다', '가고 싶은 곳', '성수에 새로 생긴 카페'], ['강릉에 가고 싶다', '가고 싶은 곳', '강릉'], ['붕어빵 먹고 싶다', '먹고 싶은 거', '붕어빵'],
    ['너 고양이 좋아하잖아', '좋아하는 거', '고양이', 'partner'], ['여기 가보고 싶다', '가고 싶은 곳', '여기 가보고 싶다'], ['점심에 복숭아 나왔는데 못 먹었어', '기억할 것', '점심에 복숭아 나왔는데 못 먹었어'],
    ['너무 피곤해', '기억할 것', '너무 피곤해'],
  ]) assert.deepEqual(L.note(s), { list, title, about }, s);
});
test('스프링은 0에서 1로 간다', () => {
  const s = L.spring(0.32, 0.78);
  assert.match(s.easing, /^linear\(0,.*,1\)$/);
  assert.ok(s.duration > 300 && s.duration < 700);
});
test('사귄 날이 1일', () => assert.equal(L.dday('2026-12-24', base), 1));
test('약속 문장을 추억 이름으로 줄인다', () => {
  for (const [a, b] of [['내일 5시에 한강 야경 보러 갈까?', '한강 야경'], ['내일 저녁 7시에 우동 먹으러 가자', '우동'],
    ['토요일 7시에 성수역에서 볼까?', '성수역'], ['내일 7시에 보자', '만난 날'], ['12월 25일 영화', '영화']]) assert.equal(L.brief(a), b);
});
test('조사를 맞춘다', () => { assert.equal(L.josa('먹는 얘기'), '먹는 얘기를'); assert.equal(L.josa('만날 약속'), '만날 약속을'); });
test('정한 기간만 집계한다', () => {
  const H = 36e5, D = 864e5, m = (ago, text, from = 'a', x = {}) => ({ at: base - ago, text, from, ...x });
  const r = L.recap([
    m(9 * D, '밥 먹었어?'), m(2 * D, '밥 먹었어? ㅋㅋㅋ'), m(2 * D - H, '라면 먹자', 'b'), m(D + 12 * H, '회의 끝', 'b', { react: { a: '❤️' } }),
    { at: base - H, from: 'a', img: 'x' }, m(-H, '미래 메시지'),
  ], [{ title: '내일 7시에 우동 먹으러 가자', date: { at: base - 2 * D } }, { title: '다음 여행', date: { at: base + D } }], 'a', base - 6 * D, base);
  assert.equal(r.count, 4);
  assert.deepEqual(r.topics[0], { label: '먹는 얘기', n: 2 });
  assert.deepEqual(r.moments.map((x) => [x.label, x.photos]), [['우동', 0], ['사진 남긴 날', 1]]); // 앞으로의 약속은 넣지 않는다
  assert.equal(L.recap([m(H, '카페 가보고 싶다')], [], 'a', base - D, base).topics.some((t) => t.label === '보고 싶다는 말'), false);
  assert.equal(r.laughs, 1);
  assert.equal(r.quote, '회의 끝');
  assert.equal(r.latest, '01:00');
});
test('색은 글자가 잘 읽힌다', () => {
  // contrast 는 흰색과의 대비. 말풍선 글자(#15161a)와의 대비는 두 값의 비로 구한다.
  for (const [name, fill, deep] of Object.values(L.COLORS)) {
    assert.ok(L.contrast('#15161a') / L.contrast(fill) >= 7, name + ' 말풍선');
    assert.ok(L.contrast(deep) >= 4.5, name + ' 흰 바탕');
  }
});
test('다가오는 기념일을 가까운 순서로 센다', () => {
  const m = L.milestones('2026-03-15', base, [{ label: '민호 생일', date: '1997-01-23' }, { label: '지우 생일', date: '' }]);
  assert.deepEqual(m.map((x) => [x.label, x.left]), [['300일', 15], ['민호 생일', 30], ['1주년', 81]]);
  assert.equal(L.milestones('2026-12-24', base)[0].label, '100일');
  assert.deepEqual(L.milestones('2025-12-24', base).find((x) => /주년/.test(x.label)).left, 0);
});
test('달력 한 달에 기념일과 생일을 붙인다', () => {
  const b = [{ label: '민호 생일', date: '1997-01-23' }, { label: '내 생일', date: '' }];
  const marks = (y, m) => L.month(y, m, '2026-03-15', b).days.filter((d) => d.marks.length).map((d) => [new Date(d.at).getDate(), ...d.marks]);
  assert.deepEqual(marks(2027, 0), [[8, '300일'], [23, '민호 생일']]);
  assert.deepEqual(marks(2026, 2), [[15, '사귄 날']]);
  assert.deepEqual(marks(2027, 2), [[15, '1주년']]);
  const dec = L.month(2026, 11, '2026-03-15', b);
  assert.equal(dec.blanks, 2); assert.equal(dec.days.length, 31); assert.equal(dec.days[23].no, 285);
  assert.equal(L.month(2028, 1, '2026-03-15').days.length, 29);
});
test('최근 네 계절을 나눈다', () => {
  const f = (x) => { const d = new Date(x); return `${d.getFullYear()}/${d.getMonth() + 1}/${d.getDate()}`; }, at = (s) => new Date(s).getTime();
  const all = [{ at: at('2026-04-02T12:00') }, { at: at('2026-10-02T12:00') }, { at: at('2026-12-02T12:00') }];
  const p = (now, msgs) => { const r = L.seasons(at(now), msgs); return [r.map((x) => x.name).join(''), f(r[3].from), f(r[3].to), r.map((x) => x.n).join(''), r.fresh?.name]; };
  assert.deepEqual(p('2026-12-24T17:00', all), ['봄여름가을겨울', '2026/12/1', '2026/12/24', '1011', undefined]); // 계절 중간에는 알리지 않는다
  assert.deepEqual(p('2026-12-03T17:00', all), ['봄여름가을겨울', '2026/12/1', '2026/12/3', '1011', '가을']);
  assert.deepEqual([p('2026-12-14T23:00', all)[4], p('2026-12-15T01:00', all)[4]], ['가을', undefined]); // 두 주까지
  assert.deepEqual(p('2027-02-10T09:00', all), ['봄여름가을겨울', '2026/12/1', '2027/2/10', '1011', undefined]); // 겨울은 해를 넘긴다
  assert.deepEqual(p('2027-05-10T09:00', []), ['여름가을겨울봄', '2027/3/1', '2027/5/10', '0000', undefined]);
  assert.equal(p('2027-03-02T09:00', [])[4], undefined); // 나눈 말이 없던 계절은 알리지 않는다
  const last = L.seasons(at('2027-05-10T09:00'), all); assert.equal(f(last[2].to), '2027/2/28'); assert.equal(last[2].year, 2026); assert.equal(last.fresh, null);
});
test('지난 계절은 처음 이야기한 때까지 모두 남는다', () => {
  const at = (s) => new Date(s).getTime(), all = [{ at: at('2025-01-20T12:00') }, { at: at('2025-07-02T12:00') }, { at: at('2026-10-02T12:00') }, { at: at('2026-12-02T12:00') }];
  assert.deepEqual(L.past(at('2026-12-24T17:00'), all).map((x) => x.year + x.name), ['2026가을', '2025여름', '2024겨울']); // 이번 겨울과 말이 없던 계절은 빠진다
  assert.deepEqual(L.past(at('2026-12-24T17:00'), all.slice(3)), []); assert.deepEqual(L.past(at('2026-12-24T17:00'), []), []);
  assert.equal(new Date(L.seasons(at('2026-12-24T17:00')).next).toDateString(), 'Mon Mar 01 2027');
});
test('계절마다 다른 것을 센다', () => {
  const m = (d, hm, from, text) => ({ at: new Date(`2026-07-${d}T${hm}:00`).getTime(), from, text });
  const s = L.story([m('01', '09:00', 'a', '일어났어?'), m('01', '09:03', 'b', '응'), m('01', '09:04', 'a', '감기 조심해'), m('01', '09:14', 'b', '조심히 와'), m('01', '09:20', 'a', '도착'),
    m('02', '01:30', 'b', '잘 자'), m('02', '01:40', 'a', '너도 푹 자 내일 봐'), m('09', '08:00', 'b', '좋은 아침')], new Date('2026-07-01T00:00').getTime(), new Date('2026-07-10T12:00').getTime());
  assert.deepEqual(s.opener, { a: 1, b: 1 }); // 새벽 1시 반은 전날에 이어진 대화다
  assert.deepEqual(s.care, { a: 2, b: 2 }); assert.deepEqual(s.warm, ['감기 조심해', '조심히 와', '잘 자', '푹 자']);
  assert.deepEqual(s.reply, { a: 6, b: null }); /* 답장이 세 번은 넘어야 센다 */ assert.equal(s.nights, 1); assert.equal(s.daily.length, 10); assert.equal(s.weeks.length, 2);
  assert.equal(new Date(s.hot.at).getDate(), 1); assert.equal(s.long.text, '너도 푹 자 내일 봐'); assert.equal(s.hello.text, '일어났어?'); assert.equal(s.chars.b, 1 + 4 + 2 + 4);
});
test('계절 리포트 이야기를 센다', () => {
  const day = new Date('2026-12-22T00:00:00').getTime(), at = (h, m = 0) => day + (h * 60 + m) * 6e4, now = day + 864e5;
  const s = L.story([
    { from: 'a', text: '치킨 먹을까', at: at(22) }, { from: 'b', text: 'ㅋㅋㅋ 라면도', at: at(22, 1) }, { from: 'a', text: '김밥 추가', at: at(22, 2) },
    { from: 'b', text: '좋아', at: at(9) }, { from: 'b', img: 'x', at: at(23) }, { from: 'a', text: '지난주 말', at: day - 864e5 * 9 },
  ], day, now);
  assert.deepEqual(s.by, { a: 2, b: 3 }); assert.equal(s.peak, '밤 10시'); assert.deepEqual(s.hours[22], { a: 2, b: 1 });
  assert.equal(s.giggle, 'ㅋㅋㅋ'); assert.equal(s.funny, 'a'); assert.deepEqual(s.words, ['치킨', '라면', '김밥']); assert.equal(s.type.name, '야식 원정대');
  assert.equal(L.story([], day, now).type.name, '조용한 단짝');
  const miss = L.story([{ from: 'a', text: '보고 싶어', at: at(11) }, { from: 'b', text: '나도 보고싶다', at: at(11, 5) }], day, now);
  assert.deepEqual(miss.words, ['보고 싶다']); assert.equal(miss.peak, '오전 11시');
  for (const [n, x] of Object.entries({ '먹는 얘기': '점심은 밥', '만날 약속': '만나자', '일 얘기': '회의', '보고 싶다는 말': '사랑해', '드라마·영화 얘기': '넷플릭스', '여행 얘기': '비행기', '잠 얘기': '졸려', '게임 얘기': '게임', '운동 얘기': '헬스', '쇼핑 얘기': '택배', '음악 얘기': '노래' })) assert.notEqual(L.story([{ from: 'a', text: x, at: at(12) }], day, now).type.name, '조용한 단짝', n);
  assert.equal(L.persona({ ...L.story([], day, now), topics: [], walks: [1, 2, 3] }, 'spring').name, '봄볕 산책단');
  assert.equal(L.persona({ ...L.story([], day, now), topics: [], walks: [] }, 'winter').name, '조용한 단짝');
});
test('무엇인지 없는 말에는 기억하기를 제안하지 않는다', () => {
  for (const x of ['싫어', '싫어요', '좋아해', '집에 가고 싶다', '보고 싶다', '나도. 벌써 보고 싶다', '너무 보고싶어', '가고 싶다']) assert.equal(L.detect(x, Date.now()), null, x);
  assert.equal(L.detect('나 고양이 좋아해', Date.now()), 'taste');
  assert.equal(L.detect('나 짜장면 먹고싶어', Date.now()), 'wish');
  assert.equal(L.detect('그 영화 보고 싶다', Date.now()), 'wish');
});
test('직접 적은 약속은 줄이지 않는다', () => { assert.equal(L.planName({ title: '저녁 먹자', own: true }), '저녁 먹자'); assert.equal(L.planName({ title: '내일 7시에 우동 먹으러 가자' }), '우동'); });
test('이름 받침에 맞춰 조사를 붙인다', () => {
  assert.equal(L.josa('지우', '과', '와'), '지우와'); assert.equal(L.josa('민준', '과', '와'), '민준과'); assert.equal(L.josa('Kim', '이', '가'), 'Kim가');
});
