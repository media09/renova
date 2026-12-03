-- A site invitation grants only the invited site's permissions, without organization-wide membership.
-- Run against a disposable/test database. All fixture data is rolled back.
begin;
do $$
declare
  v_user uuid;
  v_org uuid := gen_random_uuid();
  v_client uuid := gen_random_uuid();
  v_project uuid := gen_random_uuid();
  v_site uuid := gen_random_uuid();
begin
  select id into v_user from public.profiles order by created_at limit 1;
  if v_user is null then raise exception 'A test profile is required'; end if;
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

  update public.site_members
  set role_key='site_supervisor',can_view_finances=false,can_view_documents=true,can_post_observations=true
  where site_id=v_site and user_id=v_user;
  delete from public.organization_members where organization_id=v_org and user_id=v_user;

  if not public.is_site_member(v_site) then raise exception 'Site-only member could not access the invited site'; end if;
  if not public.has_site_permission(v_site,'sites.manage') then raise exception 'Site supervisor cannot manage assigned site'; end if;
  if not public.has_site_permission(v_site,'documents.read') then raise exception 'Document permission was not respected'; end if;
  if not public.has_site_permission(v_site,'observations.create') then raise exception 'Observation permission was not respected'; end if;
  if public.has_site_permission(v_site,'finance.read') then raise exception 'Finance permission must remain disabled'; end if;
end $$;
rollback;
