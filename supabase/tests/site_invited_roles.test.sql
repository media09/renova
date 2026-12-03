-- Full site invitation acceptance for an external professional, with site-only permissions.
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
  v_token text := repeat('d',64);
begin
  select id into v_user from public.profiles order by created_at limit 1;
  if v_user is null then raise exception 'A test profile is required'; end if;
  select email into v_email from auth.users where id=v_user;
  perform set_config('request.jwt.claim.sub',v_user::text,true);
  perform set_config('request.jwt.claim.role','authenticated',true);

  insert into public.organizations(id,name,organization_type,created_by)
  values(v_org,'RENOVA SITE INVITATION TEST','company',v_user);
  insert into public.clients(id,organization_id,display_name)
  values(v_client,v_org,'Client test');
  insert into public.projects(id,organization_id,client_id,name,status,created_by)
  values(v_project,v_org,v_client,'Projet test','planning',v_user);
  insert into public.construction_sites(id,organization_id,project_id,name,status,created_by)
  values(v_site,v_org,v_project,'Chantier test','active',v_user);

  delete from public.site_members where site_id=v_site and user_id=v_user;
  perform public.create_site_invitation(v_site,v_email,'architect',v_token,now()+interval '7 days',false,true,true);
  perform public.accept_site_invitation(v_token);
  delete from public.organization_members where organization_id=v_org and user_id=v_user;

  if not exists (
    select 1 from public.site_members
    where site_id=v_site and user_id=v_user and role_key='architect'
      and can_view_documents and can_post_observations and not can_view_finances
  ) then raise exception 'Architect invitation was not accepted with the expected site permissions'; end if;
  if not public.is_site_member(v_site) then raise exception 'Invited architect cannot access assigned site'; end if;
  if not public.has_site_permission(v_site,'reports.publish') then raise exception 'Invited architect cannot publish site reports'; end if;
  if not public.has_site_permission(v_site,'documents.read') then raise exception 'Invited architect cannot view assigned documents'; end if;
  if public.has_site_permission(v_site,'finance.read') then raise exception 'Invited architect received financial access'; end if;
end $$;
rollback;
