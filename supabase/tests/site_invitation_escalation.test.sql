-- Site-only managers can invite other people but cannot self-invite, grant finance access, or upgrade an active member via an invitation.
-- Run against a disposable/test database. All fixture data is rolled back.
begin;
do $$
declare
  v_user uuid;
  v_email text;
  v_org uuid := gen_random_uuid();
  v_client uuid := gen_random_uuid();
  v_project uuid := gen_random_uuid();
  v_site uuid := gen_random_uuid();
  v_self_token text := repeat('1',64);
  v_invitation uuid;
begin
  select id into v_user from public.profiles order by created_at limit 1;
  if v_user is null then raise exception 'A test profile is required'; end if;
  select email into v_email from auth.users where id=v_user;
  perform set_config('request.jwt.claim.sub',v_user::text,true);
  perform set_config('request.jwt.claim.role','authenticated',true);

  insert into public.organizations(id,name,organization_type,created_by)
  values(v_org,'RENOVA INVITATION ESCALATION TEST','company',v_user);
  insert into public.clients(id,organization_id,display_name) values(v_client,v_org,'Client');
  insert into public.projects(id,organization_id,client_id,name,status,created_by)
  values(v_project,v_org,v_client,'Projet','planning',v_user);
  insert into public.construction_sites(id,organization_id,project_id,name,status,created_by)
  values(v_site,v_org,v_project,'Chantier','active',v_user);
  update public.site_members set role_key='site_supervisor',can_view_finances=false,can_post_observations=true
  where site_id=v_site and user_id=v_user;

  -- An organization manager may create an invitation for the user's own address, but acceptance cannot alter an active membership.
  perform public.create_site_invitation(v_site,v_email,'architect',v_self_token,now()+interval '7 days',false,true,true);
  delete from public.organization_members where organization_id=v_org and user_id=v_user;

  -- A site-only supervisor may invite a different professional.
  select invitation_id into v_invitation from public.create_site_invitation(
    v_site,'another.person@example.com','technician',repeat('f',64),now()+interval '7 days',false,true,true
  );
  if not exists(select 1 from public.site_invitations where id=v_invitation and role_key='technician' and not can_view_finances) then
    raise exception 'Site-only supervisor could not invite another professional';
  end if;

  begin
    perform public.create_site_invitation(v_site,v_email,'owner',repeat('2',64),now()+interval '7 days',false,true,true);
    raise exception 'Site-only supervisor should not self-invite';
  exception when sqlstate '42501' then null;
  end;
  begin
    perform public.create_site_invitation(v_site,'another.person@example.com','technician',repeat('3',64),now()+interval '7 days',true,true,true);
    raise exception 'Site-only supervisor should not grant financial visibility';
  exception when sqlstate '42501' then null;
  end;
  begin
    perform public.accept_site_invitation(v_self_token);
    raise exception 'Invitation should not change an already-active member role';
  exception when sqlstate '55000' then null;
  end;

  if not exists(select 1 from public.site_members where site_id=v_site and user_id=v_user and role_key='site_supervisor' and not can_view_finances) then
    raise exception 'Existing site supervisor membership was changed unexpectedly';
  end if;
end $$;
rollback;
