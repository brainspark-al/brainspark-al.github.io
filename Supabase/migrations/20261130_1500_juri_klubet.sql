-- Juri · Klube, sport, art, konkurse dhe vullnetarizëm (#8, PROMPT §8).
-- Mësuesit krijojnë klube dhe aktivitete; nxënësit anëtarësohen dhe regjistrohen; për aktivitetet që e kërkojnë,
-- prindi i lidhur jep lejen; mësuesi shënon pjesëmarrjen dhe vendet në konkurs (shfaqen te portofoli i nxënësit).
-- Privatësia: nxënësit shohin vetëm numrin e anëtarëve; emrat i sheh vetëm mësuesi i klubit; prindi sheh vetëm fëmijët e vet.

create table if not exists app.clubs (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null references app.profiles(id) on delete cascade,
  name text not null check (char_length(name) between 2 and 60),
  category text not null check (category in ('shkence', 'sport', 'art', 'konkurs', 'vullnetarizem', 'tjeter')),
  emoji text not null default '⭐' check (char_length(emoji) between 1 and 8),
  details text not null default '' check (char_length(details) <= 600),
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists app.club_members (
  club_id uuid not null references app.clubs(id) on delete cascade,
  student_id uuid not null references app.profiles(id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (club_id, student_id)
);
create index if not exists club_members_student_idx on app.club_members(student_id);

create table if not exists app.club_events (
  id uuid primary key default gen_random_uuid(),
  club_id uuid not null references app.clubs(id) on delete cascade,
  kind text not null default 'takim' check (kind in ('takim', 'konkurs', 'dalje', 'shfaqje', 'tjeter')),
  title text not null check (char_length(title) between 2 and 80),
  starts_at timestamptz not null,
  place text not null default '' check (char_length(place) <= 80),
  details text not null default '' check (char_length(details) <= 600),
  needs_permission boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists club_events_club_idx on app.club_events(club_id, starts_at);

create table if not exists app.club_signups (
  event_id uuid not null references app.club_events(id) on delete cascade,
  student_id uuid not null references app.profiles(id) on delete cascade,
  status text not null check (status in ('going', 'awaiting_parent', 'parent_no')),
  attended boolean,
  placement smallint check (placement between 1 and 3),
  updated_at timestamptz not null default now(),
  primary key (event_id, student_id)
);
create index if not exists club_signups_student_idx on app.club_signups(student_id);

alter table app.clubs enable row level security;
alter table app.club_members enable row level security;
alter table app.club_events enable row level security;
alter table app.club_signups enable row level security;

-- Pamja e një aktiviteti për nxënësin `p_student` (statusi i tij) ose për mësuesin (numrat).
create or replace function app.club_event_json(e app.club_events, p_student uuid) returns jsonb
language sql stable security definer set search_path = app, pg_temp as $$
  select jsonb_build_object(
    'id', e.id, 'clubId', e.club_id, 'kind', e.kind, 'title', e.title, 'startsAt', e.starts_at,
    'place', e.place, 'details', e.details, 'needsPermission', e.needs_permission,
    'going', (select count(*) from app.club_signups s where s.event_id = e.id and s.status = 'going'),
    'myStatus', (select s.status from app.club_signups s where s.event_id = e.id and s.student_id = p_student),
    'attended', (select s.attended from app.club_signups s where s.event_id = e.id and s.student_id = p_student),
    'placement', (select s.placement from app.club_signups s where s.event_id = e.id and s.student_id = p_student))
$$;

-- Lista sipas rolit: klubet (me anëtarësinë time), aktivitetet e 60 ditëve të ardhshme dhe 120 të shkuarave,
-- dhe për prindin: lejet që presin për fëmijët e tij.
create or replace function public.api_clubs(p_body jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = app, pg_temp as $$
declare v_role text;
begin
  v_role := app.gate(array['student', 'teacher', 'parent']);
  return jsonb_build_object(
    'role', v_role,
    'clubs', coalesce((select jsonb_agg(jsonb_build_object(
        'id', c.id, 'name', c.name, 'category', c.category, 'emoji', c.emoji, 'details', c.details,
        'mine', c.owner = auth.uid(),
        'teacher', coalesce(nullif(o.display_name, ''), split_part(o.email, '@', 1)),
        'members', (select count(*) from app.club_members m where m.club_id = c.id),
        'member', exists(select 1 from app.club_members m where m.club_id = c.id and m.student_id = auth.uid()))
        order by c.name)
      from app.clubs c join app.profiles o on o.id = c.owner where c.active), '[]'::jsonb),
    'events', coalesce((select jsonb_agg(app.club_event_json(e, auth.uid()) order by e.starts_at)
      from app.club_events e join app.clubs c on c.id = e.club_id
      where c.active and e.starts_at between now() - interval '120 days' and now() + interval '60 days'), '[]'::jsonb),
    'permissions', case when v_role = 'parent' then coalesce((select jsonb_agg(jsonb_build_object(
        'eventId', e.id, 'title', e.title, 'startsAt', e.starts_at, 'place', e.place, 'details', e.details,
        'club', c.name, 'emoji', c.emoji, 'status', s.status,
        'child', s.student_id, 'childName', coalesce(nullif(ch.display_name, ''), split_part(ch.email, '@', 1)))
        order by e.starts_at)
      from app.club_signups s
      join app.club_events e on e.id = s.event_id
      join app.clubs c on c.id = e.club_id
      join app.profiles ch on ch.id = s.student_id
      join app.parent_links pl on pl.child_id = s.student_id and pl.parent_id = auth.uid()
      where e.needs_permission and e.starts_at > now() - interval '1 day'), '[]'::jsonb) else '[]'::jsonb end);
end $$;

-- Mësuesi krijon ose ndryshon klubin e vet; `remove: true` e çaktivizon.
create or replace function public.api_clubSave(p_body jsonb) returns jsonb
language plpgsql security definer set search_path = app, pg_temp as $$
declare v_id uuid := nullif(p_body->>'id', '')::uuid; v_name text := trim(coalesce(p_body->>'name', ''));
begin
  perform app.gate(array['teacher']);
  if v_id is not null and not exists(select 1 from app.clubs where id = v_id and owner = auth.uid()) then
    return jsonb_build_object('error', 'Mund të ndryshosh vetëm klubet e tua.'); end if;
  if coalesce((p_body->>'remove')::boolean, false) then
    update app.clubs set active = false where id = v_id and owner = auth.uid();
    return jsonb_build_object('ok', true);
  end if;
  if char_length(v_name) < 2 then return jsonb_build_object('error', 'Shkruaj emrin e klubit.'); end if;
  if v_id is null then
    if (select count(*) from app.clubs where owner = auth.uid() and active) >= 15 then
      return jsonb_build_object('error', 'Ke shumë klube aktive.'); end if;
    insert into app.clubs(owner, name, category, emoji, details)
    values (auth.uid(), left(v_name, 60), coalesce(p_body->>'category', 'tjeter'),
            left(coalesce(nullif(p_body->>'emoji', ''), '⭐'), 8), left(coalesce(p_body->>'details', ''), 600))
    returning id into v_id;
  else
    update app.clubs set name = left(v_name, 60), category = coalesce(p_body->>'category', category),
      emoji = left(coalesce(nullif(p_body->>'emoji', ''), emoji), 8), details = left(coalesce(p_body->>'details', ''), 600)
    where id = v_id and owner = auth.uid();
  end if;
  return jsonb_build_object('ok', true, 'id', v_id);
end $$;

-- Nxënësi hyn ose del nga klubi.
create or replace function public.api_clubJoin(p_body jsonb) returns jsonb
language plpgsql security definer set search_path = app, pg_temp as $$
declare v_club uuid := nullif(p_body->>'id', '')::uuid;
begin
  perform app.gate(array['student']);
  if not exists(select 1 from app.clubs where id = v_club and active) then return jsonb_build_object('error', 'Klubi nuk ekziston.'); end if;
  if coalesce((p_body->>'join')::boolean, true) then
    if (select count(*) from app.club_members where student_id = auth.uid()) >= 12 then
      return jsonb_build_object('error', 'Je tashmë në shumë klube.'); end if;
    insert into app.club_members(club_id, student_id) values (v_club, auth.uid()) on conflict do nothing;
  else
    delete from app.club_members where club_id = v_club and student_id = auth.uid();
    delete from app.club_signups s using app.club_events e
     where s.event_id = e.id and e.club_id = v_club and s.student_id = auth.uid() and e.starts_at > now();
  end if;
  return jsonb_build_object('ok', true);
end $$;

-- Mësuesi i klubit shton, ndryshon ose fshin një aktivitet.
create or replace function public.api_clubEventSave(p_body jsonb) returns jsonb
language plpgsql security definer set search_path = app, pg_temp as $$
declare
  v_id uuid := nullif(p_body->>'id', '')::uuid;
  v_club uuid := nullif(p_body->>'clubId', '')::uuid;
  v_title text := trim(coalesce(p_body->>'title', ''));
  v_start timestamptz;
begin
  perform app.gate(array['teacher']);
  if v_id is not null then select club_id into v_club from app.club_events where id = v_id; end if;
  if not exists(select 1 from app.clubs where id = v_club and owner = auth.uid() and active) then
    return jsonb_build_object('error', 'Mund të shtosh aktivitete vetëm te klubet e tua.'); end if;
  if coalesce((p_body->>'remove')::boolean, false) then
    delete from app.club_events where id = v_id;
    return jsonb_build_object('ok', true);
  end if;
  begin v_start := (p_body->>'startsAt')::timestamptz; exception when others then v_start := null; end;
  if v_start is null then return jsonb_build_object('error', 'Zgjidh datën dhe orën.'); end if;
  if char_length(v_title) < 2 then return jsonb_build_object('error', 'Shkruaj titullin e aktivitetit.'); end if;
  if v_id is null then
    insert into app.club_events(club_id, kind, title, starts_at, place, details, needs_permission)
    values (v_club, coalesce(p_body->>'kind', 'takim'), left(v_title, 80), v_start,
            left(coalesce(p_body->>'place', ''), 80), left(coalesce(p_body->>'details', ''), 600),
            coalesce((p_body->>'needsPermission')::boolean, false))
    returning id into v_id;
  else
    update app.club_events set kind = coalesce(p_body->>'kind', kind), title = left(v_title, 80), starts_at = v_start,
      place = left(coalesce(p_body->>'place', ''), 80), details = left(coalesce(p_body->>'details', ''), 600),
      needs_permission = coalesce((p_body->>'needsPermission')::boolean, needs_permission)
    where id = v_id;
  end if;
  return jsonb_build_object('ok', true, 'id', v_id);
end $$;

-- Nxënësi (anëtar i klubit) regjistrohet ose tërhiqet. Kur duhet leje, pret prindin.
create or replace function public.api_clubSignup(p_body jsonb) returns jsonb
language plpgsql security definer set search_path = app, pg_temp as $$
declare v_event uuid := nullif(p_body->>'eventId', '')::uuid; e app.club_events;
begin
  perform app.gate(array['student']);
  select * into e from app.club_events where id = v_event;
  if e.id is null or e.starts_at < now() then return jsonb_build_object('error', 'Ky aktivitet ka kaluar.'); end if;
  if not exists(select 1 from app.club_members where club_id = e.club_id and student_id = auth.uid()) then
    return jsonb_build_object('error', 'Hyr fillimisht në klub.'); end if;
  if not coalesce((p_body->>'going')::boolean, true) then
    delete from app.club_signups where event_id = v_event and student_id = auth.uid();
    return jsonb_build_object('ok', true);
  end if;
  insert into app.club_signups(event_id, student_id, status)
  values (v_event, auth.uid(), case when e.needs_permission then 'awaiting_parent' else 'going' end)
  on conflict (event_id, student_id) do update set
    status = case when app.club_signups.status = 'going' then 'going' when e.needs_permission then 'awaiting_parent' else 'going' end,
    updated_at = now();
  return jsonb_build_object('ok', true,
    'needsParent', e.needs_permission and not exists(select 1 from app.parent_links where child_id = auth.uid()));
end $$;

-- Prindi i lidhur jep ose refuzon lejen.
create or replace function public.api_clubPermission(p_body jsonb) returns jsonb
language plpgsql security definer set search_path = app, pg_temp as $$
declare v_child uuid := nullif(p_body->>'child', '')::uuid;
begin
  perform app.gate(array['parent']);
  if not exists(select 1 from app.parent_links where parent_id = auth.uid() and child_id = v_child) then
    return jsonb_build_object('error', 'Mund të japësh leje vetëm për fëmijët e tu.'); end if;
  update app.club_signups set status = case when coalesce((p_body->>'allow')::boolean, false) then 'going' else 'parent_no' end,
    updated_at = now()
  where event_id = nullif(p_body->>'eventId', '')::uuid and student_id = v_child;
  return jsonb_build_object('ok', true);
end $$;

-- Mësuesi i klubit: anëtarët, regjistrimet e një aktiviteti dhe shënimi i pjesëmarrjes / vendit.
create or replace function public.api_clubRoster(p_body jsonb) returns jsonb
language plpgsql stable security definer set search_path = app, pg_temp as $$
declare v_club uuid := nullif(p_body->>'clubId', '')::uuid; v_event uuid := nullif(p_body->>'eventId', '')::uuid;
begin
  perform app.gate(array['teacher']);
  if v_event is not null then select club_id into v_club from app.club_events where id = v_event; end if;
  if not exists(select 1 from app.clubs where id = v_club and owner = auth.uid()) then
    return jsonb_build_object('error', 'Vetëm mësuesi i klubit e sheh listën.'); end if;
  return jsonb_build_object('people', coalesce((select jsonb_agg(jsonb_build_object(
      'id', p.id, 'name', coalesce(nullif(p.display_name, ''), split_part(p.email, '@', 1)),
      'status', s.status, 'attended', s.attended, 'placement', s.placement) order by p.display_name)
    from app.club_members m join app.profiles p on p.id = m.student_id
    left join app.club_signups s on s.student_id = m.student_id and s.event_id = v_event
    where m.club_id = v_club), '[]'::jsonb));
end $$;

create or replace function public.api_clubMark(p_body jsonb) returns jsonb
language plpgsql security definer set search_path = app, pg_temp as $$
declare v_event uuid := nullif(p_body->>'eventId', '')::uuid; v_student uuid := nullif(p_body->>'student', '')::uuid;
begin
  perform app.gate(array['teacher']);
  if not exists(select 1 from app.club_events e join app.clubs c on c.id = e.club_id
                where e.id = v_event and c.owner = auth.uid()) then
    return jsonb_build_object('error', 'Vetëm mësuesi i klubit e shënon pjesëmarrjen.'); end if;
  if coalesce((p_body->>'removeMember')::boolean, false) then
    delete from app.club_members m using app.club_events e where e.id = v_event and m.club_id = e.club_id and m.student_id = v_student;
    return jsonb_build_object('ok', true);
  end if;
  if not exists(select 1 from app.club_members m join app.club_events e on e.club_id = m.club_id
                where e.id = v_event and m.student_id = v_student) then
    return jsonb_build_object('error', 'Nxënësi nuk është në këtë klub.'); end if;
  insert into app.club_signups(event_id, student_id, status, attended, placement)
  values (v_event, v_student, 'going', (p_body->>'attended')::boolean, nullif(p_body->>'placement', '')::smallint)
  on conflict (event_id, student_id) do update set
    attended = (p_body->>'attended')::boolean,
    placement = nullif(p_body->>'placement', '')::smallint,
    updated_at = now();
  return jsonb_build_object('ok', true);
end $$;

revoke all on function app.club_event_json(app.club_events, uuid) from public, anon, authenticated;
do $$ declare f record; begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('api_clubs', 'api_clubsave', 'api_clubjoin', 'api_clubeventsave',
                                                          'api_clubsignup', 'api_clubpermission', 'api_clubroster', 'api_clubmark')
  loop execute format('revoke all on function %s from public, anon', f.sig); execute format('grant execute on function %s to authenticated', f.sig); end loop;
end $$;
