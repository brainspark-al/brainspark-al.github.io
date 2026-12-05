-- Matia · Ditari i klasës (jo zyrtar): prezenca e ditës, vonesat, detyrat, pjesëmarrja dhe sjellja pozitive.
-- NUK është regjistri zyrtar: notat dhe mungesat zyrtare janë në SMIP (app-i e thotë qartë dhe ka butonin «Hap SMIP»).
-- Shohin: mësuesit e klasës (app.teaches_in), vetë nxënësi dhe prindi i lidhur (app.parent_links). Askush tjetër.
-- Prindi mund ta arsyetojë një mungesë me një shënim të shkurtër.

create table if not exists app.diary_entries (
  id uuid primary key default gen_random_uuid(),
  class_id uuid not null references app.classes(id) on delete cascade,
  student_id uuid not null references app.profiles(id) on delete cascade,
  teacher_id uuid references app.profiles(id) on delete set null,
  day date not null,
  kind text not null check (kind in ('mungese', 'vonese', 'detyre', 'pjesemarrje', 'sjellje')),
  value text not null check (char_length(value) between 1 and 30),
  note text not null default '' check (char_length(note) <= 200),
  justification text check (char_length(justification) <= 200),
  justified_at timestamptz,
  created_at timestamptz not null default now()
);
-- Një shënim për nxënës/ditë/lloj në një klasë; për sjelljen, një për çdo baldhëz.
create unique index if not exists diary_one_per_kind on app.diary_entries(class_id, student_id, day, kind) where kind <> 'sjellje';
create unique index if not exists diary_one_per_badge on app.diary_entries(class_id, student_id, day, kind, value) where kind = 'sjellje';
create index if not exists diary_student_idx on app.diary_entries(student_id, day desc);
create index if not exists diary_teacher_idx on app.diary_entries(teacher_id);
alter table app.diary_entries enable row level security;

create or replace function app.diary_value_ok(p_kind text, p_value text) returns boolean
language sql immutable set search_path = pg_catalog as $$
  select case p_kind
    when 'mungese' then p_value in ('mungon')
    when 'vonese' then p_value in ('vonese')
    when 'detyre' then p_value in ('bere', 'pa_bere')
    when 'pjesemarrje' then p_value in ('aktiv', 'pasiv')
    when 'sjellje' then p_value in ('ndihmues', 'kurioz', 'bashkepunues', 'i_rregullt', 'krijues', 'perparim')
    else false end
$$;

-- Mësuesi: nxënësit e klasës me shënimet e një dite.
create or replace function public.api_diaryClass(p_body jsonb) returns jsonb
language plpgsql stable security definer set search_path = app, pg_temp as $$
declare v_class uuid := nullif(p_body->>'classId', '')::uuid; v_day date;
begin
  perform app.gate(array['teacher']);
  if not app.teaches_in(auth.uid(), v_class) then return jsonb_build_object('error', 'Nuk jep mësim në këtë klasë.'); end if;
  v_day := coalesce(nullif(p_body->>'day', '')::date, app.today_tirane());
  return jsonb_build_object('day', v_day, 'students', coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', p.id,
      'name', coalesce(nullif(p.display_name, ''), split_part(p.email, '@', 1)),
      'entries', coalesce((select jsonb_agg(jsonb_build_object('id', d.id, 'kind', d.kind, 'value', d.value, 'note', d.note,
                                                               'justification', d.justification))
                           from app.diary_entries d where d.class_id = v_class and d.student_id = p.id and d.day = v_day), '[]'::jsonb))
      order by coalesce(nullif(p.display_name, ''), p.email))
    from app.class_members m join app.profiles p on p.id = m.user_id
    where m.class_id = v_class and m.approved and p.role = 'student'), '[]'::jsonb));
end $$;

-- Mësuesi shënon ose heq një shënim.
create or replace function public.api_diaryMark(p_body jsonb) returns jsonb
language plpgsql security definer set search_path = app, pg_temp as $$
declare
  v_class uuid := nullif(p_body->>'classId', '')::uuid;
  v_student uuid := nullif(p_body->>'studentId', '')::uuid;
  v_day date := coalesce(nullif(p_body->>'day', '')::date, app.today_tirane());
  v_kind text := p_body->>'kind';
  v_value text := p_body->>'value';
begin
  perform app.gate(array['teacher']);
  if not app.teaches_in(auth.uid(), v_class) then return jsonb_build_object('error', 'Nuk jep mësim në këtë klasë.'); end if;
  if not exists(select 1 from app.class_members where class_id = v_class and user_id = v_student and approved) then
    return jsonb_build_object('error', 'Nxënësi nuk është në këtë klasë.'); end if;
  if v_day > app.today_tirane() or v_day < app.today_tirane() - 30 then
    return jsonb_build_object('error', 'Mund të shënosh vetëm 30 ditët e fundit.'); end if;
  if coalesce((p_body->>'remove')::boolean, false) then
    delete from app.diary_entries where class_id = v_class and student_id = v_student and day = v_day and kind = v_kind
      and (v_kind <> 'sjellje' or value = v_value);
    return jsonb_build_object('ok', true);
  end if;
  if not app.diary_value_ok(v_kind, v_value) then return jsonb_build_object('error', 'Shënim i panjohur.'); end if;
  if v_kind = 'sjellje' then
    insert into app.diary_entries(class_id, student_id, teacher_id, day, kind, value, note)
    values (v_class, v_student, auth.uid(), v_day, v_kind, v_value, left(coalesce(p_body->>'note', ''), 200))
    on conflict (class_id, student_id, day, kind, value) where kind = 'sjellje' do update set note = excluded.note, teacher_id = excluded.teacher_id;
  else
    insert into app.diary_entries(class_id, student_id, teacher_id, day, kind, value, note)
    values (v_class, v_student, auth.uid(), v_day, v_kind, v_value, left(coalesce(p_body->>'note', ''), 200))
    on conflict (class_id, student_id, day, kind) where kind <> 'sjellje' do update
      set value = excluded.value, note = excluded.note, teacher_id = excluded.teacher_id;
    -- Mungesa dhe vonesa përjashtojnë njëra-tjetrën.
    if v_kind in ('mungese', 'vonese') then
      delete from app.diary_entries where class_id = v_class and student_id = v_student and day = v_day
        and kind = case v_kind when 'mungese' then 'vonese' else 'mungese' end;
    end if;
  end if;
  return jsonb_build_object('ok', true);
end $$;

-- Nxënësi (vetes) ose prindi (fëmijës së lidhur): 60 ditët e fundit + përmbledhja.
create or replace function public.api_diaryStudent(p_body jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = app, pg_temp as $$
declare v_role text; v_student uuid;
begin
  v_role := app.gate(array['student', 'parent']);
  if v_role = 'student' then v_student := auth.uid();
  else
    v_student := nullif(p_body->>'childId', '')::uuid;
    if not exists(select 1 from app.parent_links where parent_id = auth.uid() and child_id = v_student) then
      return jsonb_build_object('error', 'Mund të shohësh vetëm fëmijët e tu.'); end if;
  end if;
  return jsonb_build_object(
    'entries', coalesce((select jsonb_agg(jsonb_build_object(
        'id', d.id, 'day', d.day, 'kind', d.kind, 'value', d.value, 'note', d.note,
        'justification', d.justification, 'className', c.name,
        'teacher', coalesce(nullif(t.display_name, ''), split_part(t.email, '@', 1))) order by d.day desc, d.created_at desc)
      from app.diary_entries d join app.classes c on c.id = d.class_id left join app.profiles t on t.id = d.teacher_id
      where d.student_id = v_student and d.day >= app.today_tirane() - 60), '[]'::jsonb),
    'summary', (select jsonb_build_object(
        'mungesa', count(*) filter (where kind = 'mungese'),
        'paArsyetuar', count(*) filter (where kind = 'mungese' and justification is null),
        'vonesa', count(*) filter (where kind = 'vonese'),
        'detyraBere', count(*) filter (where kind = 'detyre' and value = 'bere'),
        'detyraPaBere', count(*) filter (where kind = 'detyre' and value = 'pa_bere'),
        'baldheza', count(*) filter (where kind = 'sjellje'))
      from app.diary_entries where student_id = v_student and day >= app.today_tirane() - 60));
end $$;

-- Prindi arsyeton një mungesë ose vonesë të fëmijës.
create or replace function public.api_diaryJustify(p_body jsonb) returns jsonb
language plpgsql security definer set search_path = app, pg_temp as $$
declare v_text text := trim(coalesce(p_body->>'text', ''));
begin
  perform app.gate(array['parent']);
  if char_length(v_text) < 3 then return jsonb_build_object('error', 'Shkruaj arsyen (p.sh. «ishte i sëmurë»).'); end if;
  update app.diary_entries d set justification = left(v_text, 200), justified_at = now()
  where d.id = nullif(p_body->>'id', '')::uuid and d.kind in ('mungese', 'vonese')
    and exists(select 1 from app.parent_links pl where pl.parent_id = auth.uid() and pl.child_id = d.student_id);
  if not found then return jsonb_build_object('error', 'Nuk u gjet mungesa.'); end if;
  return jsonb_build_object('ok', true);
end $$;

revoke all on function app.diary_value_ok(text, text) from public, anon, authenticated;
do $$ declare f record; begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('api_diaryclass', 'api_diarymark', 'api_diarystudent', 'api_diaryjustify')
  loop execute format('revoke all on function %s from public, anon', f.sig); execute format('grant execute on function %s to authenticated', f.sig); end loop;
end $$;
