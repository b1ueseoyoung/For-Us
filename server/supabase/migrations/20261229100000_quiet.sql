-- 알림에 메시지 내용을 보일지는 휴대폰마다 고른다. 숨기기로 하면 내용이 Apple 에도 가지 않는다

alter table public.devices add column shows boolean not null default true;

drop function public.device(text, boolean);
create function public.device(token text, sandbox boolean, shows boolean default true) returns void
language sql security definer set search_path = '' as $$
  insert into public.devices (token, user_id, sandbox, shows) values (device.token, auth.uid(), device.sandbox, device.shows)
  on conflict on constraint devices_pkey do update set user_id = excluded.user_id, sandbox = excluded.sandbox, shows = excluded.shows, at = now()
$$;

create or replace function public.letter(id uuid, recipient uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'kind', m.body ->> 'kind',
    'text', left(coalesce(m.body ->> 'text', m.body -> 'plan' ->> 'label', m.body -> 'plan' ->> 'title'), 300),
    'badge', (select count(*) from public.mail x where x.recipient = letter.recipient and x.body ->> 'kind' in ('text', 'photo')),
    'devices', (select coalesce(jsonb_agg(jsonb_build_object('token', d.token, 'sandbox', d.sandbox, 'shows', d.shows)), '[]') from public.devices d where d.user_id = letter.recipient))
  from public.mail m where m.recipient = letter.recipient and m.id = letter.id
$$;

revoke execute on function public.device(text, boolean, boolean) from public, anon;
grant execute on function public.device(text, boolean, boolean) to authenticated;
