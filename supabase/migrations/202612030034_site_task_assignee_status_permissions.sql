create or replace function public.claim_site_task(p_task_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_user uuid := (select auth.uid()); v_task public.site_tasks%rowtype;
begin
  if v_user is null then raise exception 'authentication_required' using errcode='42501'; end if;
  select * into v_task from public.site_tasks where id=p_task_id for update;
  if not found then raise exception 'task_not_found' using errcode='P0002'; end if;
  if not exists (select 1 from public.site_members sm where sm.site_id=v_task.site_id and sm.user_id=v_user and sm.status='active'
    and sm.role_key in ('engineer','architect','project_manager','site_supervisor','site_manager','mason','artisan','technician','contractor'))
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
    and sm.role_key in ('engineer','architect','project_manager','site_supervisor','site_manager','mason','artisan','technician','contractor'))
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
    and sm.role_key in ('engineer','architect','project_manager','site_supervisor','site_manager','mason','artisan','technician','contractor'))
  then raise exception 'active_professional_site_membership_required' using errcode='42501'; end if;
  update public.site_tasks set status=p_status where id=p_task_id;
end;
$$;

create or replace function public.notify_site_task_changes()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare v_status_label text;
begin
  if tg_op = 'INSERT' then
    if new.assigned_to is not null and new.assigned_to is distinct from new.created_by then
      insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
      values(new.assigned_to,new.organization_id,'task_assigned','Nouvelle tâche attribuée',
        'La tâche « '||new.title||' » vous a été attribuée.',jsonb_build_object('site_id',new.site_id,'task_id',new.id));
    end if;
    return new;
  end if;
  if old.assigned_to is distinct from new.assigned_to then
    if new.assigned_to is not null then
      if new.assigned_to is distinct from (select auth.uid()) then
        insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
        values(new.assigned_to,new.organization_id,'task_assigned','Nouvelle tâche attribuée',
          'La tâche « '||new.title||' » vous a été attribuée.',jsonb_build_object('site_id',new.site_id,'task_id',new.id));
      elsif new.created_by is distinct from new.assigned_to then
        insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
        values(new.created_by,new.organization_id,'task_claimed','Tâche prise en charge',
          'Un membre de l’équipe a pris en charge la tâche « '||new.title||' ».',jsonb_build_object('site_id',new.site_id,'task_id',new.id));
      end if;
    else
      if old.assigned_to is distinct from (select auth.uid()) then
        insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
        values(old.assigned_to,new.organization_id,'task_released','Affectation retirée',
          'La tâche « '||new.title||' » ne vous est plus attribuée.',jsonb_build_object('site_id',new.site_id,'task_id',new.id));
      elsif new.created_by is distinct from old.assigned_to then
        insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
        values(new.created_by,new.organization_id,'task_released','Tâche libérée',
          'La tâche « '||new.title||' » est de nouveau disponible.',jsonb_build_object('site_id',new.site_id,'task_id',new.id));
      end if;
    end if;
  end if;
  if old.status is distinct from new.status and new.created_by is distinct from (select auth.uid())
     and new.created_by is distinct from new.assigned_to then
    v_status_label := case new.status when 'todo' then 'À faire' when 'in_progress' then 'En cours'
      when 'blocked' then 'Bloquée' when 'done' then 'Terminée' else new.status end;
    insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
    values(new.created_by,new.organization_id,'task_status','Avancement d’une tâche',
      'La tâche « '||new.title||' » est maintenant : '||v_status_label||'.',
      jsonb_build_object('site_id',new.site_id,'task_id',new.id,'status',new.status));
  end if;
  return new;
end;
$$;

revoke all on function public.claim_site_task(uuid) from public, anon;
revoke all on function public.release_site_task(uuid) from public, anon;
revoke all on function public.set_my_site_task_status(uuid,text) from public, anon;
grant execute on function public.claim_site_task(uuid) to authenticated;
grant execute on function public.release_site_task(uuid) to authenticated;
grant execute on function public.set_my_site_task_status(uuid,text) to authenticated;
revoke all on function public.notify_site_task_changes() from public, anon, authenticated;