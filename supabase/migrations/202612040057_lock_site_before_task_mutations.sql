CREATE OR REPLACE FUNCTION public.assign_site_task(p_task_id uuid, p_user_ids uuid[] DEFAULT '{}'::uuid[], p_team_ids uuid[] DEFAULT '{}'::uuid[], p_role_keys text[] DEFAULT '{}'::text[])
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_task public.site_tasks%rowtype; v_count integer; v_site_id uuid; v_site_status text;
begin
  select site_id into v_site_id from public.site_tasks where id=p_task_id;
  if not found then raise exception 'Tâche introuvable.' using errcode='P0002'; end if;
  select status into v_site_status from public.construction_sites where id=v_site_id for update;
  if not found then raise exception 'Chantier introuvable.' using errcode='P0002'; end if;
  select * into v_task from public.site_tasks where id=p_task_id for update;
  if not found or v_task.site_id is distinct from v_site_id then raise exception 'Tâche introuvable.' using errcode='P0002'; end if;
  if not public.has_site_permission(v_task.site_id,'tasks.manage') then
    raise exception 'Permission de gestion des tâches requise.' using errcode='42501';
  end if;
  if v_task.status='done' then raise exception 'Cette tâche est déjà terminée.' using errcode='55000'; end if;
  if v_site_status not in ('planned','active') then
    raise exception 'Le chantier est fermé aux nouvelles affectations.' using errcode='55000';
  end if;
  if exists (
    select 1 from unnest(coalesce(p_user_ids,'{}')) u
    where not exists(select 1 from public.site_members sm where sm.site_id=v_task.site_id and sm.user_id=u and sm.status='active')
  ) then raise exception 'Chaque personne affectée doit être membre actif du chantier.' using errcode='23514'; end if;
  if exists (
    select 1 from unnest(coalesce(p_team_ids,'{}')) t
    where not exists(select 1 from public.site_teams st where st.id=t and st.site_id=v_task.site_id)
  ) then raise exception 'Une équipe ne correspond pas à ce chantier.' using errcode='23514'; end if;
  if exists (
    select 1 from unnest(coalesce(p_role_keys,'{}')) r
    where r not in ('engineer','architect','project_manager','site_supervisor','mason','artisan','contractor','technician','supplier','owner','client','member','laborer')
  ) then raise exception 'Un rôle sélectionné est invalide.' using errcode='22023'; end if;

  with recipients as (
    select x.user_id,x.team_id
    from (
      select unnest(coalesce(p_user_ids,'{}')) as user_id,null::uuid as team_id
      union all
      select tm.user_id,tm.team_id
      from public.site_team_members tm
      join public.site_members sm on sm.site_id=tm.site_id and sm.user_id=tm.user_id and sm.status='active'
      where tm.site_id=v_task.site_id and tm.team_id=any(coalesce(p_team_ids,'{}'))
      union all
      select sm.user_id,null::uuid
      from public.site_members sm
      where sm.site_id=v_task.site_id and sm.status='active'
        and sm.role_key=any(coalesce(p_role_keys,'{}'))
    ) x
  ), deduplicated as (
    select distinct on (user_id) user_id,team_id
    from recipients
    order by user_id,team_id nulls last
  ), inserted as (
    insert into public.site_task_assignments(task_id,site_id,organization_id,user_id,team_id,assigned_by)
    select v_task.id,v_task.site_id,v_task.organization_id,d.user_id,d.team_id,(select auth.uid())
    from deduplicated d
    on conflict(task_id,user_id) do nothing
    returning id,task_id,site_id,user_id
  ), events as (
    insert into public.site_task_assignment_events(assignment_id,task_id,site_id,user_id,actor_id,event_type)
    select i.id,i.task_id,i.site_id,i.user_id,(select auth.uid()),'assigned' from inserted i
    returning assignment_id
  ), notifications as (
    insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
    select i.user_id,v_task.organization_id,'task_assigned','Nouvelle tâche attribuée',
      'La tâche « '||v_task.title||' » vous a été attribuée.',
      jsonb_build_object('site_id',v_task.site_id,'task_id',v_task.id,'assignment_id',i.id)
    from inserted i where i.user_id<>(select auth.uid())
    returning id
  )
  select count(*) into v_count from inserted;
  perform public.recalculate_site_task_status(v_task.id);
  return v_count;
end;
$function$;

CREATE OR REPLACE FUNCTION public.update_site_task_details(p_task_id uuid, p_title text, p_description text DEFAULT NULL::text, p_starts_on date DEFAULT NULL::date, p_due_on date DEFAULT NULL::date, p_priority text DEFAULT 'normal'::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_task public.site_tasks%rowtype;v_title text:=trim(coalesce(p_title,''));v_site_id uuid;v_site_status text;
begin
  select site_id into v_site_id from public.site_tasks where id=p_task_id;
  if not found then raise exception 'Tâche introuvable.' using errcode='P0002'; end if;
  select status into v_site_status from public.construction_sites where id=v_site_id for update;
  if not found then raise exception 'Chantier introuvable.' using errcode='P0002'; end if;
  select * into v_task from public.site_tasks where id=p_task_id for update;
  if not found or v_task.site_id is distinct from v_site_id then raise exception 'Tâche introuvable.' using errcode='P0002'; end if;
  if not public.has_site_permission(v_task.site_id,'tasks.manage') then raise exception 'Permission de gestion des tâches requise.' using errcode='42501'; end if;
  if v_site_status not in ('planned','active') then raise exception 'Ce chantier est fermé aux modifications de tâches.' using errcode='55000'; end if;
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

CREATE OR REPLACE FUNCTION public.update_site_task_priority(p_task_id uuid, p_priority text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_task public.site_tasks%rowtype;v_site_id uuid;v_site_status text;
begin
  select site_id into v_site_id from public.site_tasks where id=p_task_id;
  if not found then raise exception 'Tâche introuvable.' using errcode='P0002'; end if;
  select status into v_site_status from public.construction_sites where id=v_site_id for update;
  if not found then raise exception 'Chantier introuvable.' using errcode='P0002'; end if;
  select * into v_task from public.site_tasks where id=p_task_id for update;
  if not found or v_task.site_id is distinct from v_site_id then raise exception 'Tâche introuvable.' using errcode='P0002'; end if;
  if not public.has_site_permission(v_task.site_id,'tasks.manage') then raise exception 'Permission de gestion des tâches requise.' using errcode='42501'; end if;
  if v_site_status not in ('planned','active') or v_task.status='done' then
    raise exception 'La priorité de cette tâche ne peut plus être modifiée.' using errcode='55000';
  end if;
  if p_priority not in ('low','normal','high','urgent') then raise exception 'Priorité invalide.' using errcode='22023'; end if;
  update public.site_tasks set priority=p_priority,updated_at=now() where id=p_task_id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
  values(v_task.organization_id,(select auth.uid()),'site.task_priority_changed','site_task',p_task_id,
    jsonb_build_object('priority',p_priority));
end;
$function$;


revoke all on function public.assign_site_task(uuid,uuid[],uuid[],text[]) from public,anon;
grant execute on function public.assign_site_task(uuid,uuid[],uuid[],text[]) to authenticated;

revoke all on function public.update_site_task_details(uuid,text,text,date,date,text) from public,anon;
grant execute on function public.update_site_task_details(uuid,text,text,date,date,text) to authenticated;

revoke all on function public.update_site_task_priority(uuid,text) from public,anon;
grant execute on function public.update_site_task_priority(uuid,text) to authenticated;
