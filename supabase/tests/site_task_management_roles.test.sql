-- Engineers and architects can manage their assigned site's task plan
-- without receiving the broader site administration permission.
begin;
do $$
declare
  v_user uuid;
  v_engineer uuid;
  v_org uuid:=gen_random_uuid();
  v_client uuid:=gen_random_uuid();
  v_project uuid:=gen_random_uuid();
  v_site uuid:=gen_random_uuid();
begin
  select id into v_user from public.profiles order by created_at limit 1;
  select id into v_engineer from public.profiles where id <> v_user order by created_at limit 1;
  if v_user is null or v_engineer is null then raise exception 'Two test profiles are required'; end if;
  insert into public.organizations(id,name,organization_type,created_by)
  values(v_org,'RENOVA TASK PERMISSION TEST','company',v_user);
  insert into public.clients(id,organization_id,display_name) values(v_client,v_org,'Client');
  insert into public.projects(id,organization_id,client_id,name,status,created_by)
  values(v_project,v_org,v_client,'Projet','planning',v_user);
  insert into public.construction_sites(id,organization_id,project_id,name,status,created_by)
  values(v_site,v_org,v_project,'Chantier','active',v_user);
  insert into public.site_members(
    site_id,organization_id,user_id,role_key,status,
    can_view_finances,can_view_documents,can_post_observations
  ) values(v_site,v_org,v_engineer,'engineer','active',false,false,false);
  perform set_config('request.jwt.claim.sub',v_engineer::text,true);
  if not public.has_site_permission(v_site,'tasks.manage') then
    raise exception 'An engineer must be allowed to manage tasks on the assigned site';
  end if;
  if public.has_site_permission(v_site,'sites.manage') then
    raise exception 'Task management must not grant broader site administration';
  end if;
end $$;
rollback;
