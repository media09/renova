create or replace function public.recalculate_site_task_status(p_task_id uuid)
returns void language plpgsql security definer set search_path=''
as $function$
declare v_total integer;v_completed integer;v_refused integer;v_blocked integer;v_in_progress integer;v_status text;
begin
  select count(*),
    count(*) filter(where response_status='completed'),
    count(*) filter(where response_status='refused'),
    count(*) filter(where response_status='blocked'),
    count(*) filter(where response_status='in_progress')
  into v_total,v_completed,v_refused,v_blocked,v_in_progress
  from public.site_task_assignments where task_id=p_task_id;
  v_status:=case
    when v_total=0 then 'todo'
    when v_completed=v_total then 'done'
    when v_blocked>0 or v_refused=v_total then 'blocked'
    when v_in_progress>0 or v_completed>0 then 'in_progress'
    else 'todo'
  end;
  update public.site_tasks set status=v_status,updated_at=now() where id=p_task_id;
end;
$function$;
revoke all on function public.recalculate_site_task_status(uuid) from public,anon,authenticated;

CREATE OR REPLACE FUNCTION public.respond_site_task(p_assignment_id uuid, p_response_status text, p_note text DEFAULT NULL::text, p_evidence_path text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_assignment public.site_task_assignments%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'Authentification requise.' using errcode='42501'; end if;
  if p_response_status not in ('acknowledged','refused','clarification_requested','in_progress','blocked','completed') then
    raise exception 'Réponse à la tâche invalide.' using errcode='22023';
  end if;
  if p_response_status in ('refused','clarification_requested','blocked') and length(trim(coalesce(p_note,'')))<3 then
    raise exception 'Un motif est obligatoire pour ce statut.' using errcode='22023';
  end if;
  select * into v_assignment from public.site_task_assignments where id=p_assignment_id for update;
  if not found or v_assignment.user_id is distinct from (select auth.uid()) then
    raise exception 'Cette affectation ne vous appartient pas.' using errcode='42501';
  end if;
  if not exists(select 1 from public.site_members where site_id=v_assignment.site_id and user_id=(select auth.uid()) and status='active') then
    raise exception 'Votre accès à ce chantier n’est plus actif.' using errcode='42501';
  end if;
  if (v_assignment.response_status='pending' and p_response_status not in ('acknowledged','refused','clarification_requested'))
    or (v_assignment.response_status='acknowledged' and p_response_status not in ('in_progress','blocked','refused','clarification_requested'))
    or (v_assignment.response_status='clarification_requested' and p_response_status not in ('acknowledged','refused'))
    or (v_assignment.response_status='in_progress' and p_response_status not in ('blocked','completed'))
    or (v_assignment.response_status='blocked' and p_response_status not in ('in_progress','refused'))
    or (v_assignment.response_status in ('refused','completed')) then
    raise exception 'Cette transition de tâche n’est pas autorisée depuis le statut actuel.' using errcode='55000';
  end if;
  if p_evidence_path is not null and p_evidence_path not like
    v_assignment.site_id::text||'/'||v_assignment.task_id::text||'/'||(select auth.uid())::text||'/%' then
    raise exception 'Chemin de preuve de tâche invalide.' using errcode='22023';
  end if;
  update public.site_task_assignments set response_status=p_response_status,
    response_note=case when p_note is null then response_note else trim(p_note) end,
    evidence_path=coalesce(p_evidence_path,evidence_path),
    acknowledged_at=case when p_response_status='acknowledged' then coalesce(acknowledged_at,now()) else acknowledged_at end,
    started_at=case when p_response_status='in_progress' then coalesce(started_at,now()) else started_at end,
    refused_at=case when p_response_status='refused' then now() else refused_at end,
    blocked_at=case when p_response_status='blocked' then now() else blocked_at end,
    completed_at=case when p_response_status='completed' then now() else completed_at end,
    updated_at=now()
  where id=p_assignment_id;
  perform public.recalculate_site_task_status(v_assignment.task_id);
  insert into public.site_task_assignment_events(assignment_id,task_id,site_id,user_id,actor_id,event_type,note)
    values(p_assignment_id,v_assignment.task_id,v_assignment.site_id,v_assignment.user_id,
      (select auth.uid()),p_response_status,nullif(trim(coalesce(p_note,'')),''));
  insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
    select v_assignment.assigned_by,t.organization_id,'task_response','Réponse à une tâche',
      'Un membre a répondu à la tâche « '||t.title||' ».',
      jsonb_build_object('site_id',t.site_id,'task_id',t.id,'assignment_id',p_assignment_id,'status',p_response_status)
    from public.site_tasks t where t.id=v_assignment.task_id
      and v_assignment.assigned_by<>(select auth.uid());
end;
$function$
;
CREATE OR REPLACE FUNCTION public.remove_site_member(p_site_id uuid, p_user_id uuid, p_reason text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_org uuid; v_task_id uuid;
begin
  if not public.can_manage_site_members(p_site_id) then
    raise exception 'Vous ne pouvez pas retirer ce membre.' using errcode='42501';
  end if;
  if exists(select 1 from public.construction_sites where id=p_site_id and created_by=p_user_id) then
    raise exception 'Le responsable principal ne peut pas être retiré.' using errcode='42501';
  end if;
  if length(trim(coalesce(p_reason,'')))<3 then raise exception 'Indiquez un motif.' using errcode='22023'; end if;
  update public.site_members set status='revoked',revoked_at=now()
    where site_id=p_site_id and user_id=p_user_id and status='active';
  delete from public.site_member_permissions where site_id=p_site_id and user_id=p_user_id;
  update public.site_teams set leader_user_id=null where site_id=p_site_id and leader_user_id=p_user_id;
  delete from public.site_team_members where site_id=p_site_id and user_id=p_user_id;
  update public.site_invitations i set revoked_at=now()
    where i.site_id=p_site_id and lower(i.invited_email)=(select lower(u.email) from auth.users u where u.id=p_user_id)
      and i.accepted_at is null and i.declined_at is null and i.revoked_at is null;
  select organization_id into v_org from public.construction_sites where id=p_site_id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_org,(select auth.uid()),'site.member_removed','site_member',p_user_id,
      jsonb_build_object('site_id',p_site_id,'reason',trim(p_reason)));
  update public.site_task_assignments a set response_status='blocked',
    response_note='Accès au chantier révoqué par le responsable.',
    blocked_at=coalesce(a.blocked_at,now()),updated_at=now()
    where a.site_id=p_site_id and a.user_id=p_user_id and a.response_status in ('pending','acknowledged','in_progress');
  for v_task_id in select distinct a.task_id from public.site_task_assignments a
    where a.site_id=p_site_id and a.user_id=p_user_id and a.response_status='blocked'
      and a.updated_at>=now()-interval '1 second'
  loop
    perform public.recalculate_site_task_status(v_task_id);
  end loop;
  insert into public.site_task_assignment_events(assignment_id,task_id,site_id,user_id,actor_id,event_type,note)
    select a.id,a.task_id,a.site_id,a.user_id,(select auth.uid()),'member_removed','Accès au chantier révoqué.'
    from public.site_task_assignments a where a.site_id=p_site_id and a.user_id=p_user_id
      and a.response_status='blocked' and a.updated_at>=now()-interval '1 second';
  insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
    values(p_user_id,v_org,'site_access_revoked','Accès au chantier retiré',
      'Votre accès à un chantier a été retiré.',jsonb_build_object('site_id',p_site_id));
end;
$function$
;
CREATE OR REPLACE FUNCTION public.assign_site_task(p_task_id uuid, p_user_ids uuid[] DEFAULT '{}'::uuid[], p_team_ids uuid[] DEFAULT '{}'::uuid[], p_role_keys text[] DEFAULT '{}'::text[])
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_task public.site_tasks%rowtype; v_count integer;
begin
  select * into v_task from public.site_tasks where id=p_task_id for update;
  if not found then raise exception 'Tâche introuvable.' using errcode='P0002'; end if;
  if v_task.status='done' then raise exception 'Cette tâche est déjà terminée.' using errcode='55000'; end if;
  if not public.has_site_permission(v_task.site_id,'tasks.manage') then
    raise exception 'Permission de gestion des tâches requise.' using errcode='42501';
  end if;
  if (select status from public.construction_sites where id=v_task.site_id) not in ('planned','active') then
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
  return v_count;
end;
$function$
;
revoke all on function public.respond_site_task(uuid,text,text,text) from public,anon;
grant execute on function public.respond_site_task(uuid,text,text,text) to authenticated;
revoke all on function public.remove_site_member(uuid,uuid,text) from public,anon;
grant execute on function public.remove_site_member(uuid,uuid,text) to authenticated;
revoke all on function public.assign_site_task(uuid,uuid[],uuid[],text[]) from public,anon;
grant execute on function public.assign_site_task(uuid,uuid[],uuid[],text[]) to authenticated;
