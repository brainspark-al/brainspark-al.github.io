-- Juri · «Ping» që e mban projektin Supabase (falas) aktiv.
-- Supabase pezullon projektet falas pa aktivitet 7 ditë. Rrjedha .github/workflows/supabase-zgjuar.yml
-- e thërret këtë funksion një herë në ditë me çelësin publik. Nuk lexon dhe nuk kthen asnjë të dhënë të përdoruesve.
create or replace function public.api_ping(p_body jsonb default '{}') returns jsonb
language sql stable security invoker set search_path = pg_temp as $$
  select jsonb_build_object('ok', true, 'at', now())
$$;
revoke all on function public.api_ping(jsonb) from public;
grant execute on function public.api_ping(jsonb) to anon, authenticated;
