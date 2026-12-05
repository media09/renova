-- Task timeline dates must be coherent.
begin;
do $$
declare
  v_user uuid;
  v_org uuid:=gen_random_uuid();
  v_client uuid:=gen_random_uuid();
  v_project uuid:=gen_random_uuid();
  v_site uuid:=gen_random_uuid();
begin
  select id into v_user from public.profiles order by created_at limit 1;
  if v_user is null then raise exception 'A test profile is required'; end if;
  insert into public.organizations(id,name,organization_type,created_by)
  values(v_org,'RENOVA TASK TIMELINE TEST','company',v_user);
  insert into public.clients(id,organization_id,display_name) values(v_client,v_org,'Client');
  insert into public.projects(id,organization_id,client_id,name,status,created_by)
  values(v_project,v_org,v_client,'Projet','planning',v_user);
  insert into public.construction_sites(id,organization_id,project_id,name,status,created_by)
  values(v_site,v_org,v_project,'Chantier','planned',v_user);

  insert into public.site_tasks(site_id,organization_id,title,starts_on,due_on,created_by)
  values(v_site,v_org,'Tâche valide','2026-12-01','2026-12-10',v_user);

  begin
    insert into public.site_tasks(site_id,organization_id,title,starts_on,due_on,created_by)
    values(v_site,v_org,'Tâche invalide','2026-12-11','2026-12-10',v_user);
    raise exception 'Task with start date after due date should be rejected';
  exception when check_violation then null;
  end;

  if (select count(*) from public.site_tasks where site_id=v_site)<>1 then
    raise exception 'Invalid task date range was not rejected';
  end if;
end $$;
rollback;
