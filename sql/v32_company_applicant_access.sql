-- Apply after the existing schema patches. Does not modify student records.
begin;
drop policy if exists "Company read own applicant profiles" on public.profiles;
create policy "Company read own applicant profiles" on public.profiles
for select to authenticated using (
 role = 'student' and public.current_role() = 'company' and exists (
 select 1 from public.applications a join public.jobs j on j.id=a.job_id
 join public.companies c on c.id=j.company_id
 where a.student_id=profiles.id and c.user_id=auth.uid()
 )
);
commit;
