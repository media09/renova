CREATE OR REPLACE FUNCTION public.create_site_team(p_site_id uuid, p_name text, p_description text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_org uuid; v_id uuid;
begin
  if not public.has_site_permission(p_site_id,'teams.manage') and not public.is_site_primary_admin(p_site_id) then
    raise exception 'Permission de gestion des équipes requise.' using errcode='42501';
  end if;
  select organization_id into v_org from public.construction_sites where id=p_site_id and status in ('planned','active') for update;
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
$function$
;
CREATE OR REPLACE FUNCTION public.set_site_team_member(p_team_id uuid, p_user_id uuid, p_added boolean, p_team_role text DEFAULT 'member'::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_team public.site_teams%rowtype;
  v_was_member boolean:=false;
  v_old_role text;
  v_previous_leader uuid;
  v_category text;
  v_title text;
  v_body text;
  v_action text;
begin
  select * into v_team from public.site_teams where id=p_team_id;
  if not found then raise exception 'Équipe introuvable.' using errcode='P0002'; end if;
  perform 1 from public.construction_sites where id=v_team.site_id for update;
  select * into v_team from public.site_teams where id=p_team_id for update;
  if not found or (not public.has_site_permission(v_team.site_id,'teams.manage') and not public.is_site_primary_admin(v_team.site_id)) then
    raise exception 'Gestion de cette équipe non autorisée.' using errcode='42501';
  end if;
  select team_role into v_old_role from public.site_team_members where team_id=p_team_id and user_id=p_user_id;
  v_was_member:=found;
  if p_added then
    if (select status from public.construction_sites where id=v_team.site_id) not in ('planned','active') then
      raise exception 'Ce chantier n’accepte plus de nouveaux membres dans les équipes.' using errcode='55000';
    end if;
    if not exists(select 1 from public.site_members where site_id=v_team.site_id and user_id=p_user_id and status='active') then
      raise exception 'La personne doit d’abord être membre actif du chantier.' using errcode='23514';
    end if;
    if p_team_role not in ('leader','member') then raise exception 'Rôle d’équipe invalide.' using errcode='22023'; end if;
    if p_team_role='leader' then
      select user_id into v_previous_leader from public.site_team_members
        where team_id=p_team_id and team_role='leader' and user_id<>p_user_id limit 1;
      update public.site_team_members set team_role='member' where team_id=p_team_id and team_role='leader' and user_id<>p_user_id;
    end if;
    insert into public.site_team_members(team_id,site_id,user_id,team_role,added_by)
      values(p_team_id,v_team.site_id,p_user_id,p_team_role,(select auth.uid()))
      on conflict(team_id,user_id) do update set team_role=excluded.team_role,added_by=excluded.added_by;
    if p_team_role='leader' then
      update public.site_teams set leader_user_id=p_user_id where id=p_team_id;
    else
      update public.site_teams set leader_user_id=null where id=p_team_id and leader_user_id=p_user_id;
    end if;
    if not v_was_member then
      v_action:='site.team_member_added';
      v_category:='site_team_member_added';
      v_title:='Ajouté à une équipe';
      v_body:='Vous avez été ajouté à l’équipe « '||v_team.name||' ».';
    elsif v_old_role is distinct from p_team_role then
      v_action:='site.team_member_role_changed';
      v_category:='site_team_role_changed';
      v_title:='Rôle d’équipe modifié';
      v_body:='Votre rôle dans l’équipe « '||v_team.name||' » a été modifié.';
    end if;
  else
    delete from public.site_team_members where team_id=p_team_id and user_id=p_user_id;
    update public.site_teams set leader_user_id=null where id=p_team_id and leader_user_id=p_user_id;
    if v_was_member then
      v_action:='site.team_member_removed';
      v_category:='site_team_member_removed';
      v_title:='Retiré d’une équipe';
      v_body:='Vous avez été retiré de l’équipe « '||v_team.name||' ».';
    end if;
  end if;
  if v_action is not null then
    insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
      values(v_team.organization_id,(select auth.uid()),v_action,'site_team',p_team_id,
        jsonb_build_object('user_id',p_user_id,'team_role',p_team_role));
  end if;
  if v_category is not null and p_user_id<>(select auth.uid()) then
    insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
      values(p_user_id,v_team.organization_id,v_category,v_title,v_body,
        jsonb_build_object('site_id',v_team.site_id,'team_id',p_team_id));
  end if;
  if v_previous_leader is not null and v_previous_leader<>(select auth.uid()) then
    insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
      values(v_previous_leader,v_team.organization_id,'site_team_role_changed',
        'Rôle d’équipe modifié','Vous n’êtes plus chef de l’équipe « '||v_team.name||' ». ',
        jsonb_build_object('site_id',v_team.site_id,'team_id',p_team_id));
    insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
      values(v_team.organization_id,(select auth.uid()),'site.team_leader_reassigned','site_team',p_team_id,
        jsonb_build_object('previous_leader_id',v_previous_leader,'new_leader_id',p_user_id));
  end if;
end;
$function$
;
revoke all on function public.create_site_team(uuid,text,text) from public,anon;
grant execute on function public.create_site_team(uuid,text,text) to authenticated;
revoke all on function public.set_site_team_member(uuid,uuid,boolean,text) from public,anon;
grant execute on function public.set_site_team_member(uuid,uuid,boolean,text) to authenticated;
