-- AI 로 정리하기는 만 18세부터 쓴다. 나이는 휴대폰이 셈하고, 여기에는 생일 없이 확인한 때만 남긴다

create table public.grownups (
  user_id uuid primary key references auth.users on delete cascade,
  at timestamptz not null default now()
);
alter table public.grownups enable row level security;
revoke all on public.grownups from anon, authenticated;

create function public.grown() returns void
language sql security definer set search_path = '' as $$
  insert into public.grownups (user_id) values (auth.uid()) on conflict do nothing
$$;

-- AI 를 한 번 쓴다. 남은 횟수를 돌려주고, 다 썼으면 -1, 나이를 확인하지 않았으면 -2, 구독 중이면 null
create or replace function public.spend() returns int
language plpgsql security definer set search_path = '' as $$
declare
  remain int;
begin
  if not exists (select 1 from public.grownups g where g.user_id = auth.uid()) then return -2; end if;
  if public.pro() is not null then return null; end if;
  insert into public.uses as u (user_id, month, n) values (auth.uid(), date_trunc('month', now() at time zone 'Asia/Seoul')::date, 1)
  on conflict (user_id, month) do update set n = u.n + 1 where u.n < 30
  returning 30 - u.n into remain;
  return coalesce(remain, -1);
end $$;

revoke execute on function public.grown() from public, anon;
grant execute on function public.grown() to authenticated;
