create or replace function public.claim_site_task(p_task_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_user uuid := (select auth.uid()); v_task public.site_tasks%rowtype;
begin
  if v_user is null then raise exception 'authentication_required' using errcode='42501'; end if;
  select * into v_task from public.site_tasks where id=p_task_id for update;
  if not found then raise exception 'task_not_found' using errcode='P0002'; end if;
  if not exists (select 1 from public.site_members sm where sm.site_id=v_task.site_id and sm.user_id=v_user and sm.status='active'
    and sm.role_key in ('engineer','architect','project_manager','site_supervisor','mason','artisan','technician','contractor'))
  then raise exception 'active_professional_site_membership_required' using errcode='42501'; end if;
  if v_task.assigned_to is not null then raise exception 'task_already_assigned' using errcode='55000'; end if;
  update public.site_tasks set assigned_to=v_user where id=p_task_id;
end;
$$;
create or replace function public.release_site_task(p_task_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_user uuid := (select auth.uid()); v_task public.site_tasks%rowtype;
begin
  if v_user is null then raise exception 'authentication_required' using errcode='42501'; end if;
  select * into v_task from public.site_tasks where id=p_task_id for update;
  if not found then raise exception 'task_not_found' using errcode='P0002'; end if;
  if v_task.assigned_to is distinct from v_user then raise exception 'only_current_assignee_can_release_task' using errcode='42501'; end if;
  if not exists (select 1 from public.site_members sm where sm.site_id=v_task.site_id and sm.user_id=v_user and sm.status='active'
    and sm.role_key in ('engineer','architect','project_manager','site_supervisor','mason','artisan','technician','contractor'))
  then raise exception 'active_professional_site_membership_required' using errcode='42501'; end if;
  update public.site_tasks set assigned_to=null where id=p_task_id;
end;
$$;
create or replace function public.set_my_site_task_status(p_task_id uuid,p_status text)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_user uuid := (select auth.uid()); v_task public.site_tasks%rowtype;
begin
  if v_user is null then raise exception 'authentication_required' using errcode='42501'; end if;
  if p_status not in ('todo','in_progress','blocked','done') then raise exception 'invalid_task_status' using errcode='22023'; end if;
  select * into v_task from public.site_tasks where id=p_task_id for update;
  if not found then raise exception 'task_not_found' using errcode='P0002'; end if;
  if v_task.assigned_to is distinct from v_user then raise exception 'only_current_assignee_can_update_task_status' using errcode='42501'; end if;
  if not exists (select 1 from public.site_members sm where sm.site_id=v_task.site_id and sm.user_id=v_user and sm.status='active'
    and sm.role_key in ('engineer','architect','project_manager','site_supervisor','mason','artisan','technician','contractor'))
  then raise exception 'active_professional_site_membership_required' using errcode='42501'; end if;
  update public.site_tasks set status=p_status where id=p_task_id;
end;
$$;
revoke all on function public.claim_site_task(uuid) from public, anon;
revoke all on function public.release_site_task(uuid) from public, anon;
revoke all on function public.set_my_site_task_status(uuid,text) from public, anon;
grant execute on function public.claim_site_task(uuid) to authenticated;
grant execute on function public.release_site_task(uuid) to authenticated;
grant execute on function public.set_my_site_task_status(uuid,text) to authenticated;