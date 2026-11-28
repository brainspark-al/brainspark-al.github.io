-- Juri · Dyluftim me një shok: 5 pyetje, të njëjtat për të dy, me kohë.
-- Vetëm mes shokëve të pranuar (app.relation = 'friend'), që të dy nxënës të pranuar në klasë (app.friend_eligible),
-- dhe jo kur njëri ka bllokuar tjetrin (app.blocked_either). Ruhen vetëm: kush, pyetjet (ID), pikët dhe koha.
-- Pikët i llogarit app-i; serveri i kufizon në 0–5 dhe pranon një përgjigje për secilin.

create table if not exists app.duels (
  id uuid primary key default gen_random_uuid(),
  challenger uuid not null references app.profiles(id) on delete cascade,
  opponent uuid not null references app.profiles(id) on delete cascade,
  level smallint not null check (level between 1 and 5),
  question_ids text[] not null check (cardinality(question_ids) = 5),
  challenger_score smallint not null check (challenger_score between 0 and 5),
  challenger_ms integer not null check (challenger_ms between 0 and 3600000),
  opponent_score smallint check (opponent_score between 0 and 5),
  opponent_ms integer check (opponent_ms between 0 and 3600000),
  status text not null default 'waiting' check (status in ('waiting', 'done', 'declined')),
  created_at timestamptz not null default now(),
  finished_at timestamptz,
  check (challenger <> opponent)
);
create index if not exists duels_challenger_idx on app.duels(challenger, created_at desc);
create index if not exists duels_opponent_idx on app.duels(opponent, created_at desc);
alter table app.duels enable row level security;

-- Krijo dyluftimin pasi sfiduesi ka luajtur pyetjet e tij.
create or replace function public.api_duelCreate(p_body jsonb) returns jsonb
language plpgsql security definer set search_path = app, pg_temp as $$
declare
  v_other uuid;
  v_block text;
  v_ids text[];
  v_id uuid;
  v_username text := lower(regexp_replace(trim(coalesce(p_body->>'username', '')), '^@', ''));
begin
  perform app.gate(array['student']);
  v_block := app.friend_block_reason();
  if v_block is not null then return jsonb_build_object('error', v_block); end if;
  select id into v_other from app.profiles where username = v_username;
  if v_other is null or v_other = auth.uid() or not app.friend_eligible(v_other)
     or app.blocked_either(auth.uid(), v_other) or app.relation(v_other) <> 'friend' then
    return jsonb_build_object('error', 'Mund të sfidosh vetëm shokët e tu.');
  end if;
  select array_agg(left(x, 40)) into v_ids from jsonb_array_elements_text(coalesce(p_body->'questionIds', '[]'::jsonb)) x;
  if coalesce(cardinality(v_ids), 0) <> 5 then return jsonb_build_object('error', 'Dyluftimi ka 5 pyetje.'); end if;
  if (select count(*) from app.duels where challenger = auth.uid() and created_at > now() - interval '1 day') >= 20 then
    return jsonb_build_object('error', 'Sot ke bërë shumë dyluftime. Provo nesër.');
  end if;
  if (select count(*) from app.duels where challenger = auth.uid() and opponent = v_other and status = 'waiting') >= 3 then
    return jsonb_build_object('error', 'Shoku yt ka ende dyluftime pa luajtur me ty.');
  end if;
  insert into app.duels(challenger, opponent, level, question_ids, challenger_score, challenger_ms)
  values (auth.uid(), v_other,
          greatest(1, least(coalesce((p_body->>'level')::int, 1), 5)),
          v_ids,
          greatest(0, least(coalesce((p_body->>'score')::int, 0), 5)),
          greatest(0, least(coalesce((p_body->>'ms')::int, 0), 3600000)))
  returning id into v_id;
  return jsonb_build_object('ok', true, 'id', v_id);
end $$;

-- Kundërshtari luan të njëjtat pyetje.
create or replace function public.api_duelAnswer(p_body jsonb) returns jsonb
language plpgsql security definer set search_path = app, pg_temp as $$
declare v_id uuid := nullif(p_body->>'id', '')::uuid;
begin
  perform app.gate(array['student']);
  update app.duels set
    opponent_score = greatest(0, least(coalesce((p_body->>'score')::int, 0), 5)),
    opponent_ms = greatest(0, least(coalesce((p_body->>'ms')::int, 0), 3600000)),
    status = 'done', finished_at = now()
  where id = v_id and opponent = auth.uid() and status = 'waiting';
  if not found then return jsonb_build_object('error', 'Ky dyluftim nuk është më i hapur.'); end if;
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.api_duelDecline(p_body jsonb) returns jsonb
language plpgsql security definer set search_path = app, pg_temp as $$
begin
  perform app.gate(array['student']);
  update app.duels set status = 'declined', finished_at = now()
  where id = nullif(p_body->>'id', '')::uuid and opponent = auth.uid() and status = 'waiting';
  return jsonb_build_object('ok', true);
end $$;

-- Dyluftimet e 30 ditëve të fundit. Pikët e sfiduesit fshihen derisa kundërshtari të luajë (që të mos ndikohet).
create or replace function public.api_duelList(p_body jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = app, pg_temp as $$
begin
  perform app.gate(array['student']);
  return jsonb_build_object('duels', coalesce((
    select jsonb_agg(row order by created desc) from (
      select d.created_at as created, jsonb_build_object(
        'id', d.id,
        'mineFirst', d.challenger = auth.uid(),
        'status', d.status,
        'level', d.level,
        'questionIds', to_jsonb(d.question_ids),
        'other', app.public_user(p),
        'myScore', case when d.challenger = auth.uid() then d.challenger_score else d.opponent_score end,
        'myMs', case when d.challenger = auth.uid() then d.challenger_ms else d.opponent_ms end,
        'theirScore', case when d.challenger = auth.uid() then d.opponent_score
                           when d.status = 'done' then d.challenger_score end,
        'theirMs', case when d.challenger = auth.uid() then d.opponent_ms
                        when d.status = 'done' then d.challenger_ms end,
        'createdAt', d.created_at) as row
      from app.duels d
      join app.profiles p on p.id = case when d.challenger = auth.uid() then d.opponent else d.challenger end
      where (d.challenger = auth.uid() or d.opponent = auth.uid())
        and d.created_at > now() - interval '30 days'
        and not app.blocked_either(d.challenger, d.opponent)
      order by d.created_at desc
      limit 40) s), '[]'::jsonb));
end $$;

do $$ declare f record; begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('api_duelcreate', 'api_duelanswer', 'api_dueldecline', 'api_duellist')
  loop execute format('revoke all on function %s from public, anon', f.sig); execute format('grant execute on function %s to authenticated', f.sig); end loop;
end $$;
