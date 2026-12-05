-- Workforce assignments and auditable time records.
create table public.employee_site_assignments (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null,
 employee_id uuid not null, site_id uuid not null, assignment_role text not null,
 starts_on date not null default current_date, ends_on date, is_active boolean not null default true,
 assigned_by uuid not null references auth.users(id), created_at timestamptz not null default now(),
 foreign key(employee_id,organization_id) references public.employees(id,organization_id) on delete cascade,
 foreign key(site_id,organization_id) references public.construction_sites(id,organization_id),
 check(ends_on is null or ends_on>=starts_on),
 unique(employee_id,site_id,starts_on)
);
create index employee_site_assignments_active_idx on public.employee_site_assignments(organization_id,site_id,is_active);
alter table public.employee_site_assignments enable row level security;
create policy employee_site_assignments_read on public.employee_site_assignments for select to authenticated
using(public.has_organization_permission(organization_id,'members.manage') or public.has_site_permission(site_id,'tasks.read'));
create policy employee_site_assignments_write on public.employee_site_assignments for all to authenticated
using(public.has_organization_permission(organization_id,'members.manage'))
with check(public.has_organization_permission(organization_id,'members.manage'));
grant select on public.employee_site_assignments to authenticated;
revoke insert,update,delete on public.employee_site_assignments,public.employees,public.work_logs from authenticated;

create policy work_logs_hr_read_guard on public.work_logs as restrictive for select to authenticated
using(public.has_organization_permission(organization_id,'members.manage') or (site_id is not null and public.has_site_permission(site_id,'tasks.read')));

create function public.create_employee(
 p_organization_id uuid,p_full_name text,p_job_title text default null,p_phone text default null,
 p_email text default null,p_employee_number text default null,p_hire_date date default null,
 p_base_salary numeric default null,p_employee_id uuid default gen_random_uuid()
) returns uuid language plpgsql security definer set search_path=''
as $$
declare v_id uuid;
begin
 if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
 if not public.has_organization_permission(p_organization_id,'members.manage') then raise exception 'workforce_management_permission_required' using errcode='42501'; end if;
 if p_employee_id is null or length(trim(coalesce(p_full_name,'')))<2 then raise exception 'employee_name_required' using errcode='22023'; end if;
 if p_base_salary is not null and (p_base_salary<0 or p_base_salary in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric)) then raise exception 'employee_salary_invalid' using errcode='22023'; end if;
 insert into public.employees(id,organization_id,full_name,job_title,phone,email,employee_number,hire_date,base_salary)
 values(p_employee_id,p_organization_id,trim(p_full_name),nullif(trim(coalesce(p_job_title,'')),''),nullif(trim(coalesce(p_phone,'')),''),nullif(trim(coalesce(p_email,'')),''),nullif(trim(coalesce(p_employee_number,'')),''),p_hire_date,p_base_salary)
 returning id into v_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id)
 values(p_organization_id,(select auth.uid()),'workforce.employee_created','employee',v_id);
 return v_id;
end $$;

create function public.assign_employee_to_site(
 p_employee_id uuid,p_site_id uuid,p_assignment_role text,p_starts_on date default current_date,
 p_ends_on date default null
) returns uuid language plpgsql security definer set search_path=''
as $$
declare v_org uuid; v_id uuid;
begin
 select organization_id into v_org from public.employees where id=p_employee_id;
 if v_org is null or not (public.has_organization_permission(v_org,'members.manage') or public.has_organization_permission(v_org,'sites.manage')) then raise exception 'employee_assignment_forbidden' using errcode='42501'; end if;
 if not exists(select 1 from public.construction_sites where id=p_site_id and organization_id=v_org) then raise exception 'employee_site_not_in_organization' using errcode='23503'; end if;
 if length(trim(coalesce(p_assignment_role,'')))<2 or (p_ends_on is not null and p_ends_on<p_starts_on) then raise exception 'employee_assignment_invalid' using errcode='22023'; end if;
 insert into public.employee_site_assignments(organization_id,employee_id,site_id,assignment_role,starts_on,ends_on,assigned_by)
 values(v_org,p_employee_id,p_site_id,trim(p_assignment_role),p_starts_on,p_ends_on,(select auth.uid()))
 returning id into v_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id)
 values(v_org,(select auth.uid()),'workforce.employee_assigned','employee_site_assignment',v_id);
 return v_id;
end $$;

create function public.record_work_log(
 p_organization_id uuid,p_employee_id uuid,p_site_id uuid,p_work_date date,p_hours numeric,
 p_task_description text default null,p_work_log_id uuid default gen_random_uuid()
) returns uuid language plpgsql security definer set search_path=''
as $$
declare v_id uuid; v_existing public.work_logs%rowtype;
begin
 if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
 if not (public.has_organization_permission(p_organization_id,'members.manage') or (p_site_id is not null and public.has_site_permission(p_site_id,'tasks.manage'))) then raise exception 'work_log_permission_required' using errcode='42501'; end if;
 if p_work_log_id is null or p_hours is null or p_hours<=0 or p_hours>24 or p_hours in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric) then raise exception 'work_log_hours_invalid' using errcode='22023'; end if;
 select * into v_existing from public.work_logs where id=p_work_log_id;
 if found then
  if v_existing.organization_id<>p_organization_id or v_existing.employee_id<>p_employee_id or v_existing.site_id is distinct from p_site_id or v_existing.hours<>p_hours then raise exception 'work_log_idempotency_key_reused' using errcode='23505'; end if;
  return v_existing.id;
 end if;
 if not exists(select 1 from public.employees where id=p_employee_id and organization_id=p_organization_id and employment_status='active') then raise exception 'employee_not_active_in_organization' using errcode='23503'; end if;
 if p_site_id is not null and not exists(select 1 from public.construction_sites where id=p_site_id and organization_id=p_organization_id) then raise exception 'work_log_site_not_in_organization' using errcode='23503'; end if;
 insert into public.work_logs(id,organization_id,employee_id,site_id,work_date,hours,task_description,created_by)
 values(p_work_log_id,p_organization_id,p_employee_id,p_site_id,coalesce(p_work_date,current_date),p_hours,nullif(trim(coalesce(p_task_description,'')),''),(select auth.uid()))
 returning id into v_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
 values(p_organization_id,(select auth.uid()),'workforce.work_log_recorded','work_log',v_id,jsonb_build_object('employee_id',p_employee_id,'hours',p_hours,'site_id',p_site_id));
 return v_id;
end $$;

create function public.approve_work_log(p_work_log_id uuid) returns void
language plpgsql security definer set search_path=''
as $$
declare v_log public.work_logs%rowtype;
begin
 select * into v_log from public.work_logs where id=p_work_log_id for update;
 if not found or not (public.has_organization_permission(v_log.organization_id,'members.manage') or (v_log.site_id is not null and public.has_site_permission(v_log.site_id,'tasks.manage'))) then raise exception 'work_log_approval_forbidden' using errcode='42501'; end if;
 if v_log.approved_by is not null then raise exception 'work_log_already_approved' using errcode='55000'; end if;
 update public.work_logs set approved_by=(select auth.uid()) where id=p_work_log_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id)
 values(v_log.organization_id,(select auth.uid()),'workforce.work_log_approved','work_log',p_work_log_id);
end $$;

revoke all on function public.create_employee(uuid,text,text,text,text,text,date,numeric,uuid) from public,anon;
revoke all on function public.assign_employee_to_site(uuid,uuid,text,date,date) from public,anon;
revoke all on function public.record_work_log(uuid,uuid,uuid,date,numeric,text,uuid) from public,anon;
revoke all on function public.approve_work_log(uuid) from public,anon;
grant execute on function public.create_employee(uuid,text,text,text,text,text,date,numeric,uuid) to authenticated;
grant execute on function public.assign_employee_to_site(uuid,uuid,text,date,date) to authenticated;
grant execute on function public.record_work_log(uuid,uuid,uuid,date,numeric,text,uuid) to authenticated;
grant execute on function public.approve_work_log(uuid) to authenticated;