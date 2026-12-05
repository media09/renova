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
      and v_assignment.assigned_by<>(select auth.uid())
      and exists(
        select 1 from public.site_members sm
        where sm.site_id=v_assignment.site_id and sm.user_id=v_assignment.assigned_by and sm.status='active'
      )
      and (
        exists(select 1 from public.construction_sites s where s.id=v_assignment.site_id and s.created_by=v_assignment.assigned_by)
        or exists(
          select 1 from public.site_member_permissions mp
          where mp.site_id=v_assignment.site_id and mp.user_id=v_assignment.assigned_by and mp.permission_key='tasks.manage'
        )
      );
end;
$function$
;
revoke all on function public.respond_site_task(uuid,text,text,text) from public,anon;
grant execute on function public.respond_site_task(uuid,text,text,text) to authenticated;
