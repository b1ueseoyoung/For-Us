-- ForUS 서버. 하는 일은 둘뿐이다: 두 사람을 잇기, 봉투를 배달하고 지우기.
-- 봉투의 내용(body)은 읽지 않는다. 테이블은 모두 닫혀 있고, 아래 함수로만 다룬다.

create table public.couples (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now()
);
create table public.members (
  user_id uuid primary key references auth.users on delete cascade, -- 한 사람은 한 곳에만 속한다
  couple_id uuid not null references public.couples on delete cascade
);
create index on public.members (couple_id);

create table public.invites (
  user_id uuid primary key references auth.users on delete cascade,
  code text not null unique check (code ~ '^\d{6}$'),
  expires_at timestamptz not null
);
-- 초대 코드를 틀린 기록. 여섯 자리를 하나씩 넣어 보는 것을 막는다.
create table public.tries (
  user_id uuid not null references auth.users on delete cascade,
  at timestamptz not null default now()
);
create index on public.tries (user_id, at);

create table public.mail (
  id uuid not null,
  recipient uuid not null references auth.users on delete cascade,
  couple_id uuid not null references public.couples on delete cascade,
  body jsonb not null check (octet_length(body::text) <= 16384),
  at timestamptz not null default clock_timestamp(),
  primary key (recipient, id)
);
create index on public.mail (recipient, at);
create index on public.mail (at);

alter table public.couples enable row level security;
alter table public.members enable row level security;
alter table public.invites enable row level security;
alter table public.tries enable row level security;
alter table public.mail enable row level security;
revoke all on public.couples, public.members, public.invites, public.tries, public.mail from anon, authenticated;

-- 내 초대 코드. 하루 동안 같은 코드를 준다.
create function public.invite() returns text
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  mine text;
begin
  if exists (select 1 from public.members where user_id = me) then return null; end if;
  delete from public.invites where expires_at <= now();
  select code into mine from public.invites where user_id = me;
  while mine is null loop
    -- 암호용 난수로 고른다. 이미 쓰는 숫자면 다시 뽑는다.
    insert into public.invites (user_id, code, expires_at)
    values (me, lpad((('x' || encode(extensions.gen_random_bytes(4), 'hex'))::bit(32)::bigint % 1000000)::text, 6, '0'), now() + interval '1 day')
    on conflict do nothing returning code into mine;
    if mine is null then select code into mine from public.invites where user_id = me; end if;
  end loop;
  return mine;
end $$;

-- 받은 코드로 잇는다. 틀린 횟수를 남겨야 하므로 오류를 던지지 않고 결과를 돌려준다.
create function public.accept(code text) returns text
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  host uuid;
  made uuid;
begin
  if exists (select 1 from public.members where user_id = me) then return 'already_linked'; end if;
  perform pg_advisory_xact_lock(hashtextextended(me::text, 0)); -- 한 사람이 동시에 여러 번 시도하지 못하게
  if (select count(*) from public.tries t where t.user_id = me and t.at > now() - interval '1 hour') >= 5 then return 'too_many'; end if;

  -- 같은 코드를 두 사람이 동시에 넣어도 한 사람만 가져간다
  select i.user_id into host from public.invites i where i.code = accept.code and i.expires_at > now() for update;
  if host is null then
    insert into public.tries (user_id) values (me);
    return 'not_found';
  end if;
  if host = me then return 'own'; end if;

  insert into public.couples default values returning id into made;
  -- 늘 같은 순서로 넣는다. 서로의 코드를 동시에 넣어도 교착에 빠지지 않는다
  insert into public.members (user_id, couple_id) select u, made from unnest(array[host, me]) u order by u;
  delete from public.invites where user_id in (host, me);
  delete from public.tries where user_id = me;
  return 'ok';
exception when unique_violation then
  return 'already_linked'; -- 서로의 코드를 동시에 넣은 경우. 먼저 끝난 쪽이 이어졌다
end $$;

-- 이어진 때(밀리초). 아직이면 null
create function public.linked() returns bigint
language sql stable security definer set search_path = '' as $$
  select (extract(epoch from c.created_at) * 1000)::bigint
  from public.members m join public.couples c on c.id = m.couple_id where m.user_id = auth.uid()
$$;

-- 상대의 우편함에 넣는다. 같은 id 로 다시 보내도 하나만 남는다.
create function public.send(id uuid, body jsonb) returns text
language plpgsql security definer set search_path = '' as $$
declare
  room uuid;
  you uuid;
begin
  select m.couple_id into room from public.members m where m.user_id = auth.uid();
  select m.user_id into you from public.members m where m.couple_id = room and m.user_id <> auth.uid();
  if you is null then return 'not_linked'; end if;
  insert into public.mail (id, recipient, couple_id, body) values (send.id, you, room, send.body) on conflict do nothing;
  return 'ok';
end $$;

-- 내 우편함. 받은 순서로 한 번에 200개까지
create function public.pull() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'at', (extract(epoch from x.at) * 1000)::bigint, 'body', x.body) order by x.at, x.id), '[]')
  from (select * from public.mail m where m.recipient = auth.uid() order by m.at, m.id limit 200) x
$$;

-- 기기에 저장한 봉투를 지운다
create function public.ack(ids uuid[]) returns int
language sql security definer set search_path = '' as $$
  with gone as (delete from public.mail m where m.recipient = auth.uid() and m.id = any (ids) returning 1)
  select count(*)::int from gone
$$;

-- 헤어지기. 배달되지 않은 봉투도 함께 사라진다.
create function public.leave() returns void
language sql security definer set search_path = '' as $$
  delete from public.couples c using public.members m where m.couple_id = c.id and m.user_id = auth.uid()
$$;

-- 받지 않은 봉투는 7일 뒤에 지운다
create function public.sweep() returns void
language sql security definer set search_path = '' as $$
  delete from public.mail where at < now() - interval '7 days';
  delete from public.invites where expires_at <= now();
  delete from public.tries where at < now() - interval '1 day';
$$;

revoke execute on function public.invite(), public.accept(text), public.linked(), public.send(uuid, jsonb), public.pull(), public.ack(uuid[]), public.leave(), public.sweep() from public, anon, authenticated;
grant execute on function public.invite(), public.accept(text), public.linked(), public.send(uuid, jsonb), public.pull(), public.ack(uuid[]), public.leave() to authenticated;

create extension if not exists pg_cron;
select cron.schedule('forus-sweep', '7 * * * *', 'select public.sweep()');
