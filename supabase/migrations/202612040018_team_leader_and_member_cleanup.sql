create or replace function public.set_site_team_member(p_team_id uuid,p_user_id uuid,p_added boolean,p_team_role text default 'member')
returns void language plpgsql security definer set search_path = ''
as $$
declare v_team public.site_teams%rowtype;
begin
  select * into v_team from public.site_teams where id=p_team_id;
  if not found or (not public.has_site_permission(v_team.site_id,'teams.manage') and not public.is_site_primary_admin(v_team.site_id)) then
    raise exception 'Gestion de cette équipe non autorisée.' using errcode='42501';
  end if;
  if p_added then
    if (select status from public.construction_sites where id=v_team.site_id) not in ('planned','active') then
      raise exception 'Ce chantier n’accepte plus de nouveaux membres dans les équipes.' using errcode='55000';
    end if;
    if not exists(select 1 from public.site_members where site_id=v_team.site_id and user_id=p_user_id and status='active') then
      raise exception 'La personne doit d’abord être membre actif du chantier.' using errcode='23514';
    end if;
    if p_team_role not in ('leader','member') then raise exception 'Rôle d’équipe invalide.' using errcode='22023'; end if;
    insert into public.site_team_members(team_id,site_id,user_id,team_role,added_by)
      values(p_team_id,v_team.site_id,p_user_id,p_team_role,(select auth.uid()))
      on conflict(team_id,user_id) do update set team_role=excluded.team_role,added_by=excluded.added_by;
    if p_team_role='leader' then
      update public.site_teams set leader_user_id=p_user_id where id=p_team_id;
    end if;
  else
    delete from public.site_team_members where team_id=p_team_id and user_id=p_user_id;
    update public.site_teams set leader_user_id=null where id=p_team_id and leader_user_id=p_user_id;
  end if;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_team.organization_id,(select auth.uid()),case when p_added then 'site.team_member_added' else 'site.team_member_removed' end,
      'site_team',p_team_id,jsonb_build_object('user_id',p_user_id));
end;
$$;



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
  insert into public.site_task_assignment_events(assignment_id,task_id,site_id,user_id,actor_id,event_type,note)
    select a.id,a.task_id,a.site_id,a.user_id,(select auth.uid()),'member_removed','Accès au chantier révoqué.'
    from public.site_task_assignments a where a.site_id=p_site_id and a.user_id=p_user_id
      and a.response_status='blocked' and a.updated_at>=now()-interval '1 second';
  insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
    values(p_user_id,v_org,'site_access_revoked','Accès au chantier retiré',
      'Votre accès à un chantier a été retiré.',jsonb_build_object('site_id',p_site_id));
end;
$$;




revoke all on function public.set_site_team_member(uuid,uuid,boolean,text) from public,anon;
grant execute on function public.set_site_team_member(uuid,uuid,boolean,text) to authenticated;
revoke all on function public.remove_site_member(uuid,uuid,text) from public,anon;
grant execute on function public.remove_site_member(uuid,uuid,text) to authenticated;
