create or replace function public.remove_site_member(p_site_id uuid,p_user_id uuid,p_reason text)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_org uuid;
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
    blocked_at=coalesce(blocked_at,now()),updated_at=now()
    where a.site_id=p_site_id and a.user_id=p_user_id and a.response_status in ('pending','acknowledged','in_progress');
  insert into public.site_task_assignment_events(assignment_id,task_id,site_id,user_id,actor_id,event_type,note)
    select a.id,a.task_id,a.site_id,a.user_id,(select auth.uid()),'member_removed','Accès au chantier révoqué.'
    from public.site_task_assignments a where a.site_id=p_site_id and a.user_id=p_user_id
      and a.response_status='blocked' and a.updated_at>=now()-interval '1 second';
  insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
    values(p_user_id,v_org,'site_access_revoked','Accès au chantier retiré',
      'Votre accès à un chantier a été retiré.',jsonb_build_object('site_id',p_site_id));
end;
$$;


create or replace function public.my_site_invitations()
returns table(invitation_id uuid,site_id uuid,site_name text,site_address text,site_city text,
  inviter_name text,role_key text,can_view_finances boolean,can_view_documents boolean,
  can_post_observations boolean,permission_keys text[],expires_at timestamptz)
language sql security definer set search_path = ''
as $function$
  select i.id,s.id,s.name,s.address,s.city,coalesce(p.full_name,'Responsable du chantier'),
    i.role_key,i.can_view_finances,i.can_view_documents,i.can_post_observations,
    i.permission_keys,i.expires_at
  from public.site_invitations i
  join public.construction_sites s on s.id=i.site_id
  left join public.profiles p on p.id=i.invited_by
  where lower(i.invited_email)=(select lower(email) from auth.users where id=(select auth.uid()))
    and i.accepted_at is null and i.revoked_at is null and i.expires_at>now()
    and s.status in ('planned','active')
  order by i.created_at desc
$function$;


create or replace function public.assign_site_task(p_task_id uuid,p_user_ids uuid[] default '{}',p_team_ids uuid[] default '{}')
returns integer language plpgsql security definer set search_path = ''
as $$
declare v_task public.site_tasks%rowtype; v_count integer;
begin
  select * into v_task from public.site_tasks where id=p_task_id for update;
  if not found then raise exception 'Tâche introuvable.' using errcode='P0002'; end if;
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
  insert into public.site_task_assignments(task_id,site_id,organization_id,user_id,team_id,assigned_by)
  select v_task.id,v_task.site_id,v_task.organization_id,rec.user_id,rec.team_id,(select auth.uid())
  from (
    select distinct x.user_id,null::uuid as team_id from unnest(coalesce(p_user_ids,'{}')) x(user_id)
    union
    select distinct tm.user_id,tm.team_id from public.site_team_members tm
      join public.site_members sm on sm.site_id=tm.site_id and sm.user_id=tm.user_id and sm.status='active'
      where tm.site_id=v_task.site_id and tm.team_id=any(coalesce(p_team_ids,'{}'))
  ) rec
  on conflict(task_id,user_id) do nothing;
  get diagnostics v_count = row_count;
  insert into public.site_task_assignment_events(assignment_id,task_id,site_id,user_id,actor_id,event_type)
    select a.id,a.task_id,a.site_id,a.user_id,(select auth.uid()),'assigned'
    from public.site_task_assignments a
    where a.task_id=v_task.id and a.assigned_by=(select auth.uid())
      and a.assigned_at=now()
      and a.response_status='pending';
  insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
    select a.user_id,v_task.organization_id,'task_assigned','Nouvelle tâche attribuée',
      'La tâche « '||v_task.title||' » vous a été attribuée.',
      jsonb_build_object('site_id',v_task.site_id,'task_id',v_task.id,'assignment_id',a.id)
    from public.site_task_assignments a
    where a.task_id=v_task.id and a.assigned_by=(select auth.uid())
      and a.assigned_at>=now()-interval '2 minutes' and a.response_status='pending'
      and a.user_id<>(select auth.uid());
  return v_count;
end;
$$;



revoke all on function public.remove_site_member(uuid,uuid,text) from public,anon;
grant execute on function public.remove_site_member(uuid,uuid,text) to authenticated;
revoke all on function public.assign_site_task(uuid,uuid[],uuid[]) from public,anon;
grant execute on function public.assign_site_task(uuid,uuid[],uuid[]) to authenticated;
