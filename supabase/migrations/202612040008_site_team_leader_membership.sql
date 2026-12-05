create or replace function public.create_site_team(p_site_id uuid,p_name text,p_description text default null)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare v_org uuid; v_id uuid;
begin
  if not public.has_site_permission(p_site_id,'teams.manage') and not public.is_site_primary_admin(p_site_id) then
    raise exception 'Permission de gestion des équipes requise.' using errcode='42501';
  end if;
  select organization_id into v_org from public.construction_sites where id=p_site_id and status in ('planned','active');
  if v_org is null then raise exception 'Le chantier est fermé.' using errcode='55000'; end if;
  insert into public.site_teams(site_id,organization_id,name,description,created_by)
    values(p_site_id,v_org,trim(p_name),nullif(trim(p_description),''),(select auth.uid())) returning id into v_id;
  insert into public.site_team_members(team_id,site_id,user_id,team_role,added_by)
    values(v_id,p_site_id,(select auth.uid()),'leader',(select auth.uid()));
  update public.site_teams set leader_user_id=(select auth.uid()) where id=v_id;
  insert into public.site_conversations(site_id,organization_id,conversation_type,team_id,title,created_by)
    values(p_site_id,v_org,'team',v_id,trim(p_name),(select auth.uid()));
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_org,(select auth.uid()),'site.team_created','site_team',v_id,jsonb_build_object('site_id',p_site_id));
  return v_id;
end;
$$;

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


create unique index if not exists site_team_one_leader_idx
  on public.site_team_members(team_id) where team_role='leader';
