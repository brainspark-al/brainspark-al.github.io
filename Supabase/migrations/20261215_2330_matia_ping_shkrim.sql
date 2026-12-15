-- Matia · Supabase zgjuar v2. Supabase dërgoi sërish paralajmërim për pezullim (15 dhjetor) edhe pse
-- api_ping thirrej çdo ditë: ai vetëm kthente `now()` pa prekur asnjë tabelë, dhe Supabase numëron
-- «aktivitetin e bazës së të dhënave» (pyetje dhe shkrime në tabela). Tani api_ping:
--   • shkruan një rresht të vetëm në `app.heartbeat` (koha + numëruesi; s'ka të dhëna përdoruesish),
--   • lexon një numërim nga një tabelë e vërtetë (app.profiles), pa kthyer asgjë nga ajo.
-- Mbetet i thirrshëm me çelësin publik, por bën vetëm këtë përditësim të një rreshti dhe s'kthen të dhëna.
create table if not exists app.heartbeat (
  id smallint primary key default 1 check (id = 1),
  last_ping timestamptz not null default now(),
  pings bigint not null default 0
);
alter table app.heartbeat enable row level security;
insert into app.heartbeat(id) values (1) on conflict do nothing;

drop function if exists public.api_ping(jsonb);
create function public.api_ping(p_body jsonb default '{}') returns jsonb
language plpgsql volatile security definer set search_path = app, pg_temp as $$
declare v_count bigint;
begin
  update app.heartbeat set last_ping = now(), pings = pings + 1 where id = 1;
  select count(*) into v_count from app.profiles;   -- vetëm aktivitet leximi; numri nuk kthehet
  return jsonb_build_object('ok', true, 'at', now());
end $$;
revoke all on function public.api_ping(jsonb) from public;
grant execute on function public.api_ping(jsonb) to anon, authenticated;
