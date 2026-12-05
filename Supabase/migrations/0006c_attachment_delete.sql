-- 0006c · Zbatuar në Supabase më 2026-11-07 (version 20261107223939). Skedari shtohet më 2026-12-05
-- që repo të përputhet me serverin: rregulli i fshirjes së dorëzimeve përdor `sq_can_delete`
-- (vetëm nxënësi i vet, vetëm ndërsa testi është i hapur), jo `sq_can_upload` si te 0006.
create or replace function public.sq_can_delete(p_name text) returns boolean
language plpgsql stable security definer set search_path = app, pg_temp as $$
declare p record;
begin
  select * into p from public.sq_attachment_parts(p_name);
  if p.attempt_id is null or app."current_role"() is distinct from 'student' then return false; end if;
  return exists(select 1 from app.attempts a join app.exams e on e.id = a.exam_id
                 where a.id = p.attempt_id and a.student_id = auth.uid()
                   and a.submitted_at is null and a.deadline_at > now() and e.status <> 'closed');
end $$;
revoke all on function public.sq_can_delete(text) from public, anon;
grant execute on function public.sq_can_delete(text) to authenticated;
drop policy if exists "sq_submissions_delete" on storage.objects;
create policy "sq_submissions_delete" on storage.objects for delete to authenticated
  using (bucket_id = 'submissions' and public.sq_can_delete(name));
