-- 종과 셈. 우편함에 새것이 오면 바로 알리고, AI 를 쓴 횟수와 구독 기간을 센다.
-- 여기서도 봉투의 내용은 남기지 않는다. 밖으로 나가는 신호에는 봉투 번호만 담는다.

create extension if not exists pg_net;

create table public.devices (
  token text primary key check (token ~ '^[0-9a-f]+$' and length(token) between 32 and 400),
  user_id uuid not null references auth.users on delete cascade,
  sandbox boolean not null,
  at timestamptz not null default now()
);
create index on public.devices (user_id);

-- 한 달에 AI 를 쓴 횟수. 무엇을 물었는지는 적지 않는다
create table public.uses (
  user_id uuid not null references auth.users on delete cascade,
  month date not null,
  n int not null,
  primary key (user_id, month)
);

-- 구독이 끝나는 때. 산 사람에게 적고, 이어진 두 사람이 함께 쓴다
create table public.pros (
  user_id uuid primary key references auth.users on delete cascade,
  until timestamptz not null,
  heard timestamptz not null -- 결제 소식이 생긴 때. 늦게 온 옛 소식을 거른다
);

-- 휴대폰 알림을 보내는 함수의 주소와 열쇠. 없으면 알림만 가지 않는다
create table public.hooks (name text primary key, url text not null, secret text not null);

alter table public.devices enable row level security;
alter table public.uses enable row level security;
alter table public.pros enable row level security;
alter table public.hooks enable row level security;
revoke all on public.devices, public.uses, public.pros, public.hooks from anon, authenticated;

-- 새 봉투가 오면 켜져 있는 앱에는 실시간으로, 꺼져 있는 휴대폰에는 알림으로 알린다
create function public.ring() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  h public.hooks;
begin
  perform realtime.send('{}'::jsonb, 'mail', 'mail:' || new.recipient::text, true);
  if new.body ->> 'kind' in ('text', 'photo', 'plan') and exists (select 1 from public.devices d where d.user_id = new.recipient) then
    select * into h from public.hooks where name = 'push';
    if found then
      perform net.http_post(url := h.url, body := jsonb_build_object('id', new.id, 'to', new.recipient), headers := jsonb_build_object('content-type', 'application/json', 'x-forus-key', h.secret));
    end if;
  end if;
  return new;
exception when others then
  return new; -- 알리지 못해도 배달은 한다
end $$;
create trigger ring after insert on public.mail for each row execute function public.ring();

create policy "내 종만 듣는다" on realtime.messages for select to authenticated
  using (realtime.messages.extension = 'broadcast' and realtime.topic() = 'mail:' || (select auth.uid())::text);

-- 우리 방 번호. 사진을 둘 자리를 정할 때 쓴다
create function public.room() returns uuid
language sql stable security definer set search_path = '' as $$
  select m.couple_id from public.members m where m.user_id = auth.uid()
$$;

-- 알림을 받을 휴대폰. 한 휴대폰은 마지막에 로그인한 사람의 것이다
create function public.device(token text, sandbox boolean) returns void
language sql security definer set search_path = '' as $$
  insert into public.devices (token, user_id, sandbox) values (device.token, auth.uid(), device.sandbox)
  on conflict on constraint devices_pkey do update set user_id = excluded.user_id, sandbox = excluded.sandbox, at = now()
$$;
create function public.undevice(token text) returns void
language sql security definer set search_path = '' as $$
  delete from public.devices d where d.token = undevice.token and d.user_id = auth.uid()
$$;

-- 두 사람 가운데 한 명이라도 구독 중이면 끝나는 때(밀리초)
create function public.pro() returns bigint
language sql stable security definer set search_path = '' as $$
  select (extract(epoch from max(p.until)) * 1000)::bigint from public.pros p
  where p.until > now() and (p.user_id = auth.uid()
    or p.user_id in (select o.user_id from public.members m join public.members o on o.couple_id = m.couple_id where m.user_id = auth.uid()))
$$;

-- 이번 달에 남은 AI 횟수. 구독 중이면 null. 달은 한국 시간으로 바뀐다
create function public.quota() returns int
language sql stable security definer set search_path = '' as $$
  select case when public.pro() is not null then null else
    30 - coalesce((select u.n from public.uses u where u.user_id = auth.uid() and u.month = date_trunc('month', now() at time zone 'Asia/Seoul')::date), 0) end
$$;
-- AI 를 한 번 쓴다. 남은 횟수를 돌려주고, 다 썼으면 -1, 구독 중이면 null
create function public.spend() returns int
language plpgsql security definer set search_path = '' as $$
declare
  remain int;
begin
  if public.pro() is not null then return null; end if;
  insert into public.uses as u (user_id, month, n) values (auth.uid(), date_trunc('month', now() at time zone 'Asia/Seoul')::date, 1)
  on conflict (user_id, month) do update set n = u.n + 1 where u.n < 30
  returning 30 - u.n into remain;
  return coalesce(remain, -1);
end $$;

-- 계정 지우기. 이어짐도 함께 풀린다
create function public.erase() returns void
language sql security definer set search_path = '' as $$
  delete from public.couples c using public.members m where m.couple_id = c.id and m.user_id = auth.uid();
  delete from auth.users u where u.id = auth.uid();
$$;

-- 아래 셋은 서버의 함수만 부른다

-- 알림에 적을 것. 그새 받아 가서 봉투가 없으면 null
create function public.letter(id uuid, recipient uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'kind', m.body ->> 'kind',
    'text', left(coalesce(m.body ->> 'text', m.body -> 'plan' ->> 'label', m.body -> 'plan' ->> 'title'), 300),
    'badge', (select count(*) from public.mail x where x.recipient = letter.recipient and x.body ->> 'kind' in ('text', 'photo')),
    'devices', (select coalesce(jsonb_agg(jsonb_build_object('token', d.token, 'sandbox', d.sandbox)), '[]') from public.devices d where d.user_id = letter.recipient))
  from public.mail m where m.recipient = letter.recipient and m.id = letter.id
$$;
-- 앱을 지운 휴대폰
create function public.deafen(token text) returns void
language sql security definer set search_path = '' as $$ delete from public.devices d where d.token = deafen.token $$;
-- 결제 소식. 나중에 생긴 소식만 남는다
create function public.paid(who uuid, until_ms bigint, heard_ms bigint) returns void
language sql security definer set search_path = '' as $$
  insert into public.pros as p (user_id, until, heard)
  select u.id, to_timestamp(until_ms / 1000.0), to_timestamp(heard_ms / 1000.0) from auth.users u where u.id = who
  on conflict (user_id) do update set until = excluded.until, heard = excluded.heard where p.heard <= excluded.heard
$$;

create or replace function public.sweep() returns void
language sql security definer set search_path = '' as $$
  delete from public.mail where at < now() - interval '7 days';
  delete from public.invites where expires_at <= now();
  delete from public.tries where at < now() - interval '1 day';
  delete from public.uses where month < now() - interval '60 days';
$$;

revoke execute on function public.ring(), public.room(), public.device(text, boolean), public.undevice(text), public.pro(), public.quota(), public.spend(), public.erase(), public.letter(uuid, uuid), public.deafen(text), public.paid(uuid, bigint, bigint) from public, anon, authenticated;
grant execute on function public.room(), public.device(text, boolean), public.undevice(text), public.pro(), public.quota(), public.spend(), public.erase() to authenticated;
grant execute on function public.letter(uuid, uuid), public.deafen(text), public.paid(uuid, bigint, bigint) to service_role;
