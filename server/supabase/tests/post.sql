begin;
select plan(17);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@example.com'), ('00000000-0000-0000-0000-00000000000b', 'b@example.com'), ('00000000-0000-0000-0000-00000000000c', 'c@example.com');
create function pg_temp.be(who text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-00000000000' || who, 'role', 'authenticated')::text, true)
$$;

select is((select count(*)::int from pg_tables where schemaname = 'public' and not rowsecurity), 0, '모든 테이블에 행 보안이 켜져 있다');
select is((select count(*)::int from information_schema.role_table_grants where table_schema = 'public' and grantee in ('anon', 'authenticated')), 0, '테이블을 직접 다룰 수 없다');
select is((select count(*)::int from pg_proc p where p.pronamespace = 'public'::regnamespace and has_function_privilege('anon', p.oid, 'execute')), 0, '로그인하지 않으면 함수를 부를 수 없다');
select ok(not has_function_privilege('authenticated', 'public.sweep()', 'execute'), '청소는 사용자가 부를 수 없다');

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
select throws_ok($$select public.send(gen_random_uuid(), jsonb_build_object('text', repeat('가', 16384)))$$, '23514', null, '너무 큰 봉투는 받지 않는다');

update public.mail set at = now() - interval '7 days 1 minute';
select public.sweep();
select is((select count(*)::int from public.mail), 0, '7일이 지나면 지운다');
select is((select count(*)::int from cron.job where jobname = 'forus-sweep' and active), 1, '청소가 예약되어 있다');

select public.leave();
select is((select count(*)::int from public.members), 0, '한쪽이 나가면 둘 다 풀린다');

select * from finish();
rollback;
