-- Matia · Forcim sigurie në server (pa kontrolle të reja llogarie, pa ndryshime në app).
--
-- 1. Funksionet e reja nuk janë më të thirrshme nga çdokush si parazgjedhje.
--    PostgreSQL u jep çdo funksioni të ri EXECUTE për PUBLIC, dhe Supabase u jep edhe `anon`-it.
--    Çdo migrim ynë i heq me dorë; kjo e bën të njëjtën gjë automatikisht, që një funksion i harruar
--    të mos dalë kurrë i hapur. `authenticated` dhe roli i serverit mbeten si më parë (migrimet u japin leje me emër).
alter default privileges for role postgres revoke execute on functions from public;
alter default privileges for role postgres in schema public revoke execute on functions from anon;
alter default privileges for role postgres in schema app revoke execute on functions from anon, authenticated;

-- 2. Mbrojtje shtesë: asnjë funksion i skemës `app` s'mund të thirret drejtpërdrejt nga klienti
--    (skema është tashmë e mbyllur; kjo heq edhe lejet e mbetura, në rast se dikush e hap gabimisht).
do $$ declare f record; begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'app'
  loop execute format('revoke all on function %s from public, anon, authenticated', f.sig); end loop;
end $$;

-- 3. Funksionet ndihmëse të Storage-it: vetëm `authenticated` (asnjëherë anon), si duhet të jenë.
do $$ declare f record; begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname like 'sq\_%'
  loop execute format('revoke all on function %s from public, anon', f.sig);
       execute format('grant execute on function %s to authenticated', f.sig); end loop;
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname like 'internal\_%'
  loop execute format('revoke all on function %s from public, anon, authenticated', f.sig); end loop;
end $$;

-- 4. api_ping (i vetmi funksion publik pa hyrje): kufi 120 thirrje në orë për gjithë projektin.
--    Mbi kufi kthen të njëjtën përgjigje pa shkruar asgjë, që askush të mos e mbingarkojë bazën.
create or replace function public.api_ping(p_body jsonb default '{}') returns jsonb
language plpgsql volatile security definer set search_path = app, pg_temp as $$
declare v_count bigint;
begin
  if app.hit('ping', 120, interval '1 hour') then
    update app.heartbeat set last_ping = now(), pings = pings + 1 where id = 1;
    select count(*) into v_count from app.profiles;   -- vetëm aktivitet leximi; numri nuk kthehet
  end if;
  return jsonb_build_object('ok', true, 'at', now());
end $$;
revoke all on function public.api_ping(jsonb) from public;
grant execute on function public.api_ping(jsonb) to anon, authenticated;
