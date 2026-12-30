-- 안드로이드 휴대폰에도 알린다. Google 이 주는 번호에는 글자와 기호가 섞여 있어서 어느 쪽 번호인지 함께 적는다

alter table public.devices add column android boolean not null default false;
alter table public.devices drop constraint devices_token_check;
alter table public.devices add constraint devices_token_check check (
  case when android then token ~ '^[0-9A-Za-z:_-]+$' and length(token) between 32 and 1000 else token ~ '^[0-9a-f]+$' and length(token) between 32 and 400 end
);

drop function public.device(text, boolean, boolean);
create function public.device(token text, sandbox boolean default false, shows boolean default true, android boolean default false) returns void
language sql security definer set search_path = '' as $$
  insert into public.devices (token, user_id, sandbox, shows, android) values (device.token, auth.uid(), device.sandbox, device.shows, device.android)
  on conflict on constraint devices_pkey do update set user_id = excluded.user_id, sandbox = excluded.sandbox, shows = excluded.shows, android = excluded.android, at = now()
$$;

create or replace function public.letter(id uuid, recipient uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'kind', m.body ->> 'kind',
    'text', left(coalesce(m.body ->> 'text', m.body -> 'plan' ->> 'label', m.body -> 'plan' ->> 'title'), 300),
    'badge', (select count(*) from public.mail x where x.recipient = letter.recipient and x.body ->> 'kind' in ('text', 'photo')),
    'devices', (select coalesce(jsonb_agg(jsonb_build_object('token', d.token, 'sandbox', d.sandbox, 'shows', d.shows, 'android', d.android)), '[]') from public.devices d where d.user_id = letter.recipient))
  from public.mail m where m.recipient = letter.recipient and m.id = letter.id
$$;

revoke execute on function public.device(text, boolean, boolean, boolean) from public, anon;
grant execute on function public.device(text, boolean, boolean, boolean) to authenticated;
