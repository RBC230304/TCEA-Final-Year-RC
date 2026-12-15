begin;
-- TPO-led coordinator access. Apply in Supabase SQL Editor after the existing schema files.
-- Permissions are stored centrally and can be changed by the TPO at any time.
create table if not exists public.coordinator_permissions (
  coordinator_id uuid primary key references public.profiles(id) on delete cascade,
  can_view_applicants boolean not null default false,
  can_shortlist boolean not null default false,
  can_download_cvs boolean not null default false,
  granted_by uuid references public.profiles(id) on delete set null,
  updated_at timestamptz not null default now()
);

alter table public.coordinator_permissions enable row level security;

drop policy if exists "TPO manage coordinator permissions" on public.coordinator_permissions;
create policy "TPO manage coordinator permissions" on public.coordinator_permissions
  for all to authenticated using (public.current_role() in ('tpo','admin'))
  with check (public.current_role() in ('tpo','admin'));

drop policy if exists "Coordinator read own permissions" on public.coordinator_permissions;
create policy "Coordinator read own permissions" on public.coordinator_permissions
  for select to authenticated using (coordinator_id = auth.uid());

-- Coordinators can only read drives/applications/profiles when the corresponding permission is granted.
drop policy if exists "Coordinator read placement jobs" on public.jobs;
create policy "Coordinator read placement jobs" on public.jobs for select to authenticated
  using (public.current_role()::text = 'coordinator' and exists (
    select 1 from public.coordinator_permissions cp where cp.coordinator_id = auth.uid() and cp.can_view_applicants = true
  ));

drop policy if exists "Coordinator read applications with permission" on public.applications;
create policy "Coordinator read applications with permission" on public.applications for select to authenticated
  using (public.current_role()::text = 'coordinator' and exists (
    select 1 from public.coordinator_permissions cp where cp.coordinator_id = auth.uid() and cp.can_view_applicants = true
  ));

drop policy if exists "Coordinator update application status with permission" on public.applications;
create policy "Coordinator update application status with permission" on public.applications for update to authenticated
  using (public.current_role()::text = 'coordinator' and exists (
    select 1 from public.coordinator_permissions cp where cp.coordinator_id = auth.uid() and cp.can_shortlist = true
  ))
  with check (public.current_role()::text = 'coordinator' and exists (
    select 1 from public.coordinator_permissions cp where cp.coordinator_id = auth.uid() and cp.can_shortlist = true
  ));

drop policy if exists "Coordinator read applicant profiles with permission" on public.profiles;
create policy "Coordinator read applicant profiles with permission" on public.profiles for select to authenticated
  using (public.current_role()::text = 'coordinator' and role = 'student' and id in (
    select a.student_id from public.applications a
    where exists (select 1 from public.coordinator_permissions cp where cp.coordinator_id = auth.uid() and cp.can_view_applicants = true)
  ));

-- Allow the TPO workspace to manage website content and published placement information.
drop policy if exists "TPO manage site settings" on public.site_settings;
create policy "TPO manage site settings" on public.site_settings for all to authenticated
  using (public.current_role() in ('tpo','admin')) with check (public.current_role() in ('tpo','admin'));
drop policy if exists "TPO manage placement stats" on public.placement_stats;
create policy "TPO manage placement stats" on public.placement_stats for all to authenticated
  using (public.current_role() in ('tpo','admin')) with check (public.current_role() in ('tpo','admin'));
drop policy if exists "TPO manage notices" on public.notices;
create policy "TPO manage notices" on public.notices for all to authenticated
  using (public.current_role() in ('tpo','admin')) with check (public.current_role() in ('tpo','admin'));
drop policy if exists "TPO manage jobs" on public.jobs;
create policy "TPO manage jobs" on public.jobs for all to authenticated
  using (public.current_role() in ('tpo','admin')) with check (public.current_role() in ('tpo','admin'));

-- CV template storage is also available to the TPO and authorized company workflow.
drop policy if exists "cv template company upload" on storage.objects;
create policy "cv template company upload" on storage.objects for insert to authenticated
  with check (bucket_id='cv-templates' and public.current_role() in ('company','tpo','admin'));
drop policy if exists "cv template company update" on storage.objects;
create policy "cv template company update" on storage.objects for update to authenticated
  using (bucket_id='cv-templates' and public.current_role() in ('company','tpo','admin'))
  with check (bucket_id='cv-templates' and public.current_role() in ('company','tpo','admin'));
drop policy if exists "cv template company delete" on storage.objects;
create policy "cv template company delete" on storage.objects for delete to authenticated
  using (bucket_id='cv-templates' and public.current_role() in ('company','tpo','admin'));
-- Apply after the existing schema patches. Does not modify student records.
drop policy if exists "Company read own applicant profiles" on public.profiles;
create policy "Company read own applicant profiles" on public.profiles
for select to authenticated using (
 role = 'student' and public.current_role() = 'company' and exists (
 select 1 from public.applications a join public.jobs j on j.id=a.job_id
 join public.companies c on c.id=j.company_id
 where a.student_id=profiles.id and c.user_id=auth.uid()
 )
);

create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path=public
as $$
declare
  meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_role public.user_role := case
    when meta->>'role' in ('student','company','coordinator') then (meta->>'role')::public.user_role
    else 'student'::public.user_role
  end;
  self_signup boolean := true;
  v_skills text[] := case when coalesce(meta->>'skills','')='' then '{}' else array(select trim(x) from unnest(string_to_array(meta->>'skills',',')) x where trim(x)<>'') end;
  v_certs text[] := case when coalesce(meta->>'certifications','')='' then '{}' else array(select trim(x) from unnest(string_to_array(meta->>'certifications',',')) x where trim(x)<>'') end;
  v_projects text[] := case when coalesce(meta->>'projects','')='' then '{}' else array(select trim(x) from unnest(string_to_array(meta->>'projects',E'\n')) x where trim(x)<>'') end;
begin
  insert into public.profiles(
    id, full_name, role, department, roll_no, cgpa, email, phone,
    qualification, skills, certifications, projects, preferred_location, experience,
    validated, is_active, approval_status
  ) values (
    new.id,
    coalesce(meta->>'full_name','User'),
    v_role,
    nullif(trim(meta->>'department'),''),
    nullif(trim(meta->>'roll_no'),''),
    case when nullif(trim(meta->>'cgpa'),'') is null then null else (meta->>'cgpa')::numeric end,
    new.email,
    nullif(trim(meta->>'phone'),''),
    nullif(trim(meta->>'qualification'),''),
    v_skills,
    v_certs,
    v_projects,
    nullif(trim(meta->>'preferred_location'),''),
    nullif(trim(meta->>'experience'),'') ,
    not self_signup,
    not self_signup,
    case when self_signup then 'pending' else 'approved' end
  )
  on conflict(id) do update set
    email=excluded.email,
    full_name=coalesce(nullif(excluded.full_name,''), public.profiles.full_name);

  if v_role='company' then
    insert into public.companies(user_id,name,email,contact_name,phone,website,verified)
    values (
      new.id,
      coalesce(nullif(trim(meta->>'company_name'),''), nullif(trim(meta->>'full_name'),''), 'Company'),
      new.email,
      nullif(trim(meta->>'contact_name'),''),
      nullif(trim(meta->>'phone'),''),
      nullif(trim(meta->>'website'),''),
      not self_signup
    )
    on conflict(user_id) do update set
      name=excluded.name,
      email=excluded.email,
      contact_name=coalesce(excluded.contact_name, public.companies.contact_name),
      phone=coalesce(excluded.phone, public.companies.phone),
      website=coalesce(excluded.website, public.companies.website);
  end if;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.handle_new_user();

-- Approval is atomic and restricted to active, approved TPO/admin accounts.
create or replace function public.tpo_approve_account(target_id uuid) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare r public.user_role;
begin
 if not exists(select 1 from public.profiles where id=auth.uid() and role in ('tpo','admin') and is_active and validated and approval_status='approved') then raise exception 'TPO access required'; end if;
 select role into r from public.profiles where id=target_id for update;
 if r is null or r::text not in ('student','company','coordinator') then raise exception 'Invalid account'; end if;
 update auth.users set email_confirmed_at=coalesce(email_confirmed_at,now()) where id=target_id;
 if not found then raise exception 'Authentication account missing'; end if;
 update public.profiles set validated=true,is_active=true,approval_status='approved',approved_at=now(),approved_by=auth.uid(),approval_note=null where id=target_id;
 if r='company' then
 insert into public.companies(user_id,name,email,verified,approved_at,approved_by) select id,full_name,email,true,now(),auth.uid() from public.profiles where id=target_id
 on conflict(user_id) do update set verified=true,approved_at=now(),approved_by=auth.uid(),approval_note=null;
 end if;
end; $$;
revoke all on function public.tpo_approve_account(uuid) from public,anon;
grant execute on function public.tpo_approve_account(uuid) to authenticated;
create or replace function public.current_role() returns public.user_role language sql stable security definer set search_path=public as $$ select role from public.profiles where id=auth.uid() and is_active and validated and approval_status='approved'; $$;
-- Prevent users from granting themselves roles or approval via profile update.
create or replace function public.v36_protect_profile() returns trigger language plpgsql security definer set search_path=public as $$
begin
 if auth.uid() is not null and coalesce(auth.role(),'') <> 'service_role' and public.current_role() is distinct from 'tpo'::public.user_role and public.current_role() is distinct from 'admin'::public.user_role then
 if (new.role,new.validated,new.is_active,new.approval_status,new.approved_by,new.approved_at,new.approval_note) is distinct from (old.role,old.validated,old.is_active,old.approval_status,old.approved_by,old.approved_at,old.approval_note) then raise exception 'Only TPO may change account approval'; end if;
 end if; return new;
end; $$;
drop trigger if exists v36_protect_profile on public.profiles;
create trigger v36_protect_profile before update on public.profiles for each row execute function public.v36_protect_profile();
-- Pending users cannot access private recruitment tables even through direct API calls.
create or replace function public.v36_active_account() returns boolean language sql stable security definer set search_path=public as $$ select exists(select 1 from public.profiles where id=auth.uid() and is_active and validated and approval_status='approved'); $$;
do $$ declare t text; begin foreach t in array array['applications','interviews','messages','notifications','companies','coordinator_permissions'] loop
 execute format('drop policy if exists v36_active_only on public.%I',t);
 execute format('create policy v36_active_only on public.%I as restrictive for all to authenticated using (public.v36_active_account()) with check (public.v36_active_account())',t);
end loop; end $$;
insert into storage.buckets(id,name,public) values ('cv-templates','cv-templates',true) on conflict(id) do update set public=true;
create or replace function public.v36_protect_company() returns trigger language plpgsql security definer set search_path=public as $$
begin
 if auth.uid() is not null and coalesce(auth.role(),'') <> 'service_role' and coalesce(public.current_role()::text,'') not in ('tpo','admin') then
 if TG_OP='INSERT' then if new.verified is true then raise exception 'Only TPO may verify companies'; end if;
 elsif (new.verified,new.approved_by,new.approved_at,new.approval_note) is distinct from (old.verified,old.approved_by,old.approved_at,old.approval_note) then raise exception 'Only TPO may verify companies'; end if;
 end if; return new;
end; $$;
drop trigger if exists v36_protect_company on public.companies;
create trigger v36_protect_company before insert or update on public.companies for each row execute function public.v36_protect_company();
drop policy if exists "admin tpo company manage jobs" on public.jobs;
create policy "admin tpo company manage jobs" on public.jobs for all to authenticated using (public.current_role() in ('admin','tpo') or (public.current_role()='company' and company_id in (select id from public.companies where user_id=auth.uid() and verified))) with check (public.current_role() in ('admin','tpo') or (public.current_role()='company' and company_id in (select id from public.companies where user_id=auth.uid() and verified)));
commit;
notify pgrst, 'reload schema';
