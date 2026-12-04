create or replace function public.create_site_task(
  p_site_id uuid,
  p_title text,
  p_description text default null,
  p_starts_on date default null,
  p_due_on date default null,
  p_priority text default 'normal'
) returns uuid language plpgsql security definer set search_path=''
as $function$
declare v_site public.construction_sites%rowtype;v_task_id uuid;v_title text:=trim(coalesce(p_title,''));
begin
  if (select auth.uid()) is null then raise exception 'Authentification requise.' using errcode='42501'; end if;
  if not public.has_site_permission(p_site_id,'tasks.manage') then raise exception 'Permission de gestion des tâches requise.' using errcode='42501'; end if;
  select * into v_site from public.construction_sites where id=p_site_id for update;
  if not found then raise exception 'Chantier introuvable.' using errcode='P0002'; end if;
  if v_site.status not in ('planned','active') then raise exception 'Ce chantier est fermé aux nouvelles tâches.' using errcode='55000'; end if;
  if length(v_title)<3 or length(v_title)>180 then raise exception 'Le titre doit contenir entre 3 et 180 caractères.' using errcode='22023'; end if;
  if p_priority not in ('low','normal','high','urgent') then raise exception 'Priorité invalide.' using errcode='22023'; end if;
  if p_starts_on is not null and p_due_on is not null and p_due_on<p_starts_on then
    raise exception 'L’échéance doit être postérieure au début.' using errcode='22023';
  end if;
  insert into public.site_tasks(site_id,organization_id,title,description,starts_on,due_on,priority,status,created_by)
  values(p_site_id,v_site.organization_id,v_title,nullif(trim(coalesce(p_description,'')),''),p_starts_on,p_due_on,p_priority,'todo',(select auth.uid()))
  returning id into v_task_id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
  values(v_site.organization_id,(select auth.uid()),'site.task_created','site_task',v_task_id,
    jsonb_build_object('site_id',p_site_id,'title',v_title,'priority',p_priority));
  return v_task_id;
end;
$function$;

create or replace function public.update_site_task_details(
  p_task_id uuid,
  p_title text,
  p_description text default null,
  p_starts_on date default null,
  p_due_on date default null,
  p_priority text default 'normal'
) returns void language plpgsql security definer set search_path=''
as $function$
declare v_task public.site_tasks%rowtype;v_title text:=trim(coalesce(p_title,''));
begin
  select * into v_task from public.site_tasks where id=p_task_id for update;
  if not found then raise exception 'Tâche introuvable.' using errcode='P0002'; end if;
  if not public.has_site_permission(v_task.site_id,'tasks.manage') then raise exception 'Permission de gestion des tâches requise.' using errcode='42501'; end if;
  if (select status from public.construction_sites where id=v_task.site_id) not in ('planned','active') then raise exception 'Ce chantier est fermé aux modifications de tâches.' using errcode='55000'; end if;
  if v_task.status='done' then raise exception 'Une tâche terminée ne peut plus être modifiée.' using errcode='55000'; end if;
  if length(v_title)<3 or length(v_title)>180 then raise exception 'Le titre doit contenir entre 3 et 180 caractères.' using errcode='22023'; end if;
  if p_priority not in ('low','normal','high','urgent') then raise exception 'Priorité invalide.' using errcode='22023'; end if;
  if p_starts_on is not null and p_due_on is not null and p_due_on<p_starts_on then
    raise exception 'L’échéance doit être postérieure au début.' using errcode='22023';
  end if;
  update public.site_tasks set title=v_title,description=nullif(trim(coalesce(p_description,'')),''),starts_on=p_starts_on,due_on=p_due_on,priority=p_priority,updated_at=now()
  where id=p_task_id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
  values(v_task.organization_id,(select auth.uid()),'site.task_updated','site_task',p_task_id,
    jsonb_build_object('title',v_title,'priority',p_priority,'starts_on',p_starts_on,'due_on',p_due_on));
end;
$function$;

create or replace function public.update_site_task_priority(p_task_id uuid,p_priority text)
returns void language plpgsql security definer set search_path=''
as $function$
declare v_task public.site_tasks%rowtype;
begin
  select * into v_task from public.site_tasks where id=p_task_id for update;
  if not found then raise exception 'Tâche introuvable.' using errcode='P0002'; end if;
  if not public.has_site_permission(v_task.site_id,'tasks.manage') then raise exception 'Permission de gestion des tâches requise.' using errcode='42501'; end if;
  if (select status from public.construction_sites where id=v_task.site_id) not in ('planned','active') or v_task.status='done' then
    raise exception 'La priorité de cette tâche ne peut plus être modifiée.' using errcode='55000';
  end if;
  if p_priority not in ('low','normal','high','urgent') then raise exception 'Priorité invalide.' using errcode='22023'; end if;
  update public.site_tasks set priority=p_priority,updated_at=now() where id=p_task_id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
  values(v_task.organization_id,(select auth.uid()),'site.task_priority_changed','site_task',p_task_id,
    jsonb_build_object('priority',p_priority));
end;
$function$;

revoke all on function public.create_site_task(uuid,text,text,date,date,text) from public,anon;
grant execute on function public.create_site_task(uuid,text,text,date,date,text) to authenticated;
revoke all on function public.update_site_task_details(uuid,text,text,date,date,text) from public,anon;
grant execute on function public.update_site_task_details(uuid,text,text,date,date,text) to authenticated;
revoke all on function public.update_site_task_priority(uuid,text) from public,anon;
grant execute on function public.update_site_task_priority(uuid,text) to authenticated;

drop policy if exists site_task_insert on public.site_tasks;
create policy site_task_insert on public.site_tasks for insert to authenticated with check (false);
drop policy if exists site_tasks_update on public.site_tasks;
create policy site_tasks_update on public.site_tasks for update to authenticated using (false) with check (false);
