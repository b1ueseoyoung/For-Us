begin;
select plan(46);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@example.com'), ('00000000-0000-0000-0000-00000000000b', 'b@example.com'), ('00000000-0000-0000-0000-00000000000c', 'c@example.com');
create function pg_temp.be(who text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-00000000000' || who, 'role', 'authenticated')::text, true)
$$;

select is((select count(*)::int from pg_tables where schemaname = 'public' and not rowsecurity), 0, '모든 테이블에 행 보안이 켜져 있다');
select is((select count(*)::int from information_schema.role_table_grants where table_schema = 'public' and grantee in ('anon', 'authenticated')), 0, '테이블을 직접 다룰 수 없다');
select is((select count(*)::int from pg_proc p where p.pronamespace = 'public'::regnamespace and has_function_privilege('anon', p.oid, 'execute')), 0, '로그인하지 않으면 함수를 부를 수 없다');
select ok(not has_function_privilege('authenticated', 'public.sweep()', 'execute'), '청소는 사용자가 부를 수 없다');
select is((select count(*)::int from (values ('public.letter(uuid,uuid)'), ('public.deafen(text)'), ('public.paid(uuid,bigint,bigint)'), ('public.giveback(uuid)')) f(n) where has_function_privilege('authenticated', n, 'execute')), 0, '서버의 함수는 사용자가 부를 수 없다');

select pg_temp.be('a');
create temp table code as select public.invite() as c;
grant select on code to authenticated;
select matches((select c from code), '^\d{6}$', '여섯 자리 코드');

select pg_temp.be('b');
update public.invites set expires_at = now() - interval '1 second';
select is(public.accept((select c from code)), 'not_found', '기한이 지난 코드는 쓸 수 없다');
select pg_temp.be('a');
update code set c = public.invite();
select pg_temp.be('b');
select is(public.accept((select c from code)), 'ok', '코드로 이어진다');
select is((select count(*)::int from public.tries), 0, '이어지면 틀린 기록을 지운다');
select is(public.invite(), null, '이어진 뒤에는 코드를 만들지 않는다');

select is(public.send('10000000-0000-0000-0000-000000000001', '{"kind":"text","text":"안녕"}'), 'ok', '보낸다');
select pg_temp.be('c');
select is(public.pull(), '[]'::jsonb, '남의 우편함은 보이지 않는다');
select is(public.send(gen_random_uuid(), '{}'), 'not_linked', '이어지지 않으면 보낼 수 없다');
select pg_temp.be('a');
select is(public.pull() -> 0 -> 'body' ->> 'text', '안녕', '받는다');

-- 종과 알림
select ok((select count(*) from realtime.messages where topic = 'mail:00000000-0000-0000-0000-00000000000a' and private) >= 1, '새 봉투가 오면 종이 울린다');
select is((select count(*)::int from realtime.messages where payload::text like '%안녕%'), 0, '종에는 내용이 없다');
select lives_ok($$select public.device(repeat('ab', 32), true)$$, '알림 받을 휴대폰을 적는다');
select is(public.letter('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000a') ->> 'text', '안녕', '알림에 적을 말');
select is(jsonb_array_length(public.letter('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000a') -> 'devices'), 1, '받을 휴대폰');
select public.device(repeat('ab', 32), true, false);
select is(public.letter('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000a') -> 'devices' -> 0 ->> 'shows', 'false', '알림에 내용을 숨긴 휴대폰');
select pg_temp.be('b');
select public.device(repeat('ab', 32), true);
select is((select count(*)::int from public.devices), 1, '한 휴대폰은 마지막에 로그인한 사람의 것');
select throws_ok($$select public.device('fcm:APA91b-' || repeat('xY_9', 30))$$, '23514', null, '아이폰의 번호가 아니다');
select lives_ok($$select public.device('fcm:APA91b-' || repeat('xY_9', 30), android => true)$$, '안드로이드 휴대폰을 적는다');
select is((select count(*)::int from public.devices where android and user_id = '00000000-0000-0000-0000-00000000000b'), 1, '어느 쪽으로 보낼지 안다');

-- 신고
select is(public.flag('scam', 'text', '계좌로 보내 줘', 1766000000000), 'ok', '고른 말과 까닭을 남긴다');
select is((select about::text || ' ' || said from public.flags), '00000000-0000-0000-0000-00000000000a 계좌로 보내 줘', '누구의 어떤 말인지 안다');
select is(public.flag('other'), 'ok', '말을 고르지 않아도 신고할 수 있다');
select throws_ok($$select public.flag('hello')$$, '23514', null, '모르는 까닭은 받지 않는다');
select is((select max(public.flag('other')) from generate_series(1, 20)), 'too_many', '하루에 스무 번까지');
select pg_temp.be('c');
select is(public.flag('other'), 'not_linked', '이어지지 않은 사람은 신고할 수 없다');
select pg_temp.be('b');

-- AI 횟수와 구독
select is(public.spend(), -2, '나이를 확인하지 않으면 AI 를 쓸 수 없다');
select is((select count(*)::int from public.uses), 0, '그때는 횟수도 쓰지 않는다');
select lives_ok($$select public.grown(), public.grown()$$, '만 18세 이상이라고 확인한다. 두 번 해도 된다');
select is((select min(public.spend()) from generate_series(1, 30)), 0, '한 달에 서른 번');
select is(public.spend(), -1, '서른한 번째는 안 된다');
select public.giveback('00000000-0000-0000-0000-00000000000b');
select is(public.spend(), 0, 'AI 가 답하지 못한 한 번은 돌려준다');
select public.paid('00000000-0000-0000-0000-00000000000a', (extract(epoch from now() + interval '1 day') * 1000)::bigint, 2000);
select ok(public.pro() is not null and public.spend() is null, '상대가 구독하면 나도 마음껏 쓴다');
select public.paid('00000000-0000-0000-0000-00000000000a', 0, 1000);
select ok(public.pro() is not null, '늦게 온 옛 결제 소식은 지나친다');
select public.paid('00000000-0000-0000-0000-00000000000a', 0, 3000);
select ok(public.pro() is null, '구독이 끝난다');
select pg_temp.be('a');

select throws_ok($$select public.send(gen_random_uuid(), jsonb_build_object('text', repeat('가', 16384)))$$, '23514', null, '너무 큰 봉투는 받지 않는다');

update public.mail set at = now() - interval '7 days 1 minute';
select public.sweep();
select is((select count(*)::int from public.mail), 0, '7일이 지나면 지운다');
update public.flags set at = now() - interval '91 days' where why = 'other';
select public.sweep();
select is((select count(*)::int from public.flags), 1, '신고는 90일 뒤에 지운다');
select is((select count(*)::int from cron.job where jobname = 'forus-sweep' and active), 1, '청소가 예약되어 있다');

select public.leave();
select is((select count(*)::int from public.members), 0, '한쪽이 나가면 둘 다 풀린다');

select public.erase();
select is((select count(*)::int from auth.users where id = '00000000-0000-0000-0000-00000000000a'), 0, '계정을 지운다');

delete from auth.users where id = '00000000-0000-0000-0000-00000000000b';
select is((select count(*)::int from public.flags where from_user is null and about is null), 1, '계정을 지우면 신고에서도 누구인지 지운다');

select * from finish();
rollback;
