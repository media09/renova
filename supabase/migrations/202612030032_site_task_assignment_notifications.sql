create or replace function public.validate_site_task_assignment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.assigned_to is not null and not exists (
    select 1 from public.site_members sm
    where sm.site_id = new.site_id
      and sm.user_id = new.assigned_to
      and sm.status = 'active'
  ) then
    raise exception 'assigned_user_must_be_active_site_member' using errcode = '23514';
  end if;
  return new;
end;
$$;

drop trigger if exists site_tasks_validate_assignment on public.site_tasks;
create trigger site_tasks_validate_assignment
before insert or update of assigned_to, site_id on public.site_tasks
for each row execute function public.validate_site_task_assignment();

create or replace function public.notify_site_task_changes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare v_status_label text;
begin
  if tg_op = 'INSERT' then
    if new.assigned_to is not null and new.assigned_to is distinct from new.created_by then
      insert into public.user_notifications(user_id, organization_id, category, title, body, payload)
      values (new.assigned_to, new.organization_id, 'task_assigned',
        'Nouvelle tâche attribuée',
        'La tâche « ' || new.title || ' » vous a été attribuée.',
        jsonb_build_object('site_id', new.site_id, 'task_id', new.id));
    end if;
    return new;
  end if;

  if old.assigned_to is distinct from new.assigned_to
     and new.assigned_to is not null
     and new.assigned_to is distinct from (select auth.uid()) then
    insert into public.user_notifications(user_id, organization_id, category, title, body, payload)
    values (new.assigned_to, new.organization_id, 'task_assigned',
      'Nouvelle tâche attribuée',
      'La tâche « ' || new.title || ' » vous a été attribuée.',
      jsonb_build_object('site_id', new.site_id, 'task_id', new.id));
  end if;

  if old.status is distinct from new.status
     and new.created_by is distinct from (select auth.uid())
     and new.created_by is distinct from new.assigned_to then
    v_status_label := case new.status
      when 'todo' then 'À faire'
      when 'in_progress' then 'En cours'
      when 'blocked' then 'Bloquée'
      when 'done' then 'Terminée'
      else new.status
    end;
    insert into public.user_notifications(user_id, organization_id, category, title, body, payload)
    values (new.created_by, new.organization_id, 'task_status',
      'Avancement d’une tâche',
      'La tâche « ' || new.title || ' » est maintenant : ' || v_status_label || '.',
      jsonb_build_object('site_id', new.site_id, 'task_id', new.id, 'status', new.status));
  end if;
  return new;
end;
$$;

drop trigger if exists notify_site_task_changes_after_write on public.site_tasks;
create trigger notify_site_task_changes_after_write
after insert or update of assigned_to, status on public.site_tasks
for each row execute function public.notify_site_task_changes();

revoke all on function public.validate_site_task_assignment() from public, anon, authenticated;
revoke all on function public.notify_site_task_changes() from public, anon, authenticated;