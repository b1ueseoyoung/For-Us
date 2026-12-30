-- 신고. 신고한 사람이 고른 말 하나와 까닭만 남기고, 운영자만 대시보드에서 본다. 상대에게는 알리지 않는다

create table public.flags (
  id uuid primary key default gen_random_uuid(),
  at timestamptz not null default now(),
  from_user uuid references auth.users on delete set null,
  about uuid references auth.users on delete set null,
  why text not null check (why in ('threat', 'sexual', 'scam', 'other')),
  kind text check (kind in ('text', 'photo')), -- 말을 고르지 않고 사람을 신고했으면 비어 있다
  said text check (char_length(said) <= 4000), -- 사진은 받지 않는다
  said_at timestamptz
);
create index on public.flags (from_user, at);
alter table public.flags enable row level security;
revoke all on public.flags from anon, authenticated;

create function public.flag(why text, kind text default null, said text default null, said_ms bigint default null) returns text
language plpgsql security definer set search_path = '' as $$
declare
  you uuid;
begin
  select o.user_id into you from public.members m join public.members o on o.couple_id = m.couple_id and o.user_id <> m.user_id where m.user_id = auth.uid();
  if you is null then return 'not_linked'; end if;
  if (select count(*) from public.flags f where f.from_user = auth.uid() and f.at > now() - interval '1 day') >= 20 then return 'too_many'; end if;
  insert into public.flags (from_user, about, why, kind, said, said_at)
  values (auth.uid(), you, flag.why, flag.kind, left(flag.said, 4000), to_timestamp(flag.said_ms / 1000.0));
  return 'ok';
end $$;

-- 신고는 90일 뒤에 지운다
create or replace function public.sweep() returns void
language sql security definer set search_path = '' as $$
  delete from public.mail where at < now() - interval '7 days';
  delete from public.invites where expires_at <= now();
  delete from public.tries where at < now() - interval '1 day';
  delete from public.uses where month < now() - interval '60 days';
  delete from public.flags where at < now() - interval '90 days';
$$;

revoke execute on function public.flag(text, text, text, bigint) from public, anon;
grant execute on function public.flag(text, text, text, bigint) to authenticated;
