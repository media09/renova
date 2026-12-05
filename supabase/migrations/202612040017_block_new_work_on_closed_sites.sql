
update public.site_teams st set leader_user_id=null
where st.leader_user_id is not null
  and not exists(select 1 from public.site_team_members tm where tm.team_id=st.id and tm.user_id=st.leader_user_id and tm.team_role='leader');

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
  else
    delete from public.site_team_members where team_id=p_team_id and user_id=p_user_id;
  end if;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_team.organization_id,(select auth.uid()),case when p_added then 'site.team_member_added' else 'site.team_member_removed' end,
      'site_team',p_team_id,jsonb_build_object('user_id',p_user_id));
end;
$$;


create or replace function public.guard_site_task_insert()
returns trigger language plpgsql security definer set search_path = ''
as $function$
declare v_status text;
begin
  select status into v_status from public.construction_sites where id=new.site_id;
  if v_status not in ('planned','active') then
    raise exception 'Ce chantier n’accepte plus de nouvelles tâches.' using errcode='55000';
  end if;
  return new;
end;
$function$;
drop trigger if exists site_task_open_state_guard on public.site_tasks;
create trigger site_task_open_state_guard before insert on public.site_tasks
for each row execute function public.guard_site_task_insert();
revoke all on function public.guard_site_task_insert() from public,anon,authenticated;
