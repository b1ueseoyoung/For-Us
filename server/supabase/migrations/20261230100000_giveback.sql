-- AI 가 답하지 못했으면 쓴 한 번을 돌려준다. 서버의 함수만 부른다
create function public.giveback(who uuid) returns void
language sql security definer set search_path = '' as $$
  update public.uses set n = n - 1
  where user_id = who and month = date_trunc('month', now() at time zone 'Asia/Seoul')::date and n > 0;
$$;

revoke execute on function public.giveback(uuid) from public, anon, authenticated;
grant execute on function public.giveback(uuid) to service_role;
