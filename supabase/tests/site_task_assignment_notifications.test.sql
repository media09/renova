-- Site tasks may only be assigned to active site members, and assignment/status
-- changes produce private in-app notifications for the affected users.
begin;
do $$
declare
  v_user uuid;
  v_other uuid;
  v_org uuid := gen_random_uuid();
  v_client uuid := gen_random_uuid();
  v_project uuid := gen_random_uuid();
  v_site uuid := gen_random_uuid();
  v_task uuid := gen_random_uuid();
begin
  select id into v_user from public.profiles order by created_at limit 1;
  select id into v_other from public.profiles where id <> v_user order by created_at limit 1;
  if v_user is null then raise exception 'A test profile is required'; end if;
  if v_other is null then raise exception 'A second test profile is required'; end if;

  insert into public.organizations(id,name,organization_type,created_by)
  values(v_org,'RENOVA TASK ASSIGNMENT TEST','company',v_user);
  insert into public.clients(id,organization_id,display_name)
  values(v_client,v_org,'Client test');
  insert into public.projects(id,organization_id,client_id,name,status,created_by)
  values(v_project,v_org,v_client,'Projet test','planning',v_user);
  insert into public.construction_sites(id,organization_id,project_id,name,status,created_by)
  values(v_site,v_org,v_project,'Chantier test','planned',v_user);

  begin
    insert into public.site_tasks(id,site_id,organization_id,title,assigned_to,created_by)
    values(v_task,v_site,v_org,'Affectation interdite',v_other,v_user);
    raise exception 'An inactive site member must not be assignable';
  exception when check_violation then null;
  end;

  insert into public.site_members(
    site_id,organization_id,user_id,role_key,status,
    can_view_finances,can_view_documents,can_post_observations
  ) values(v_site,v_org,v_other,'mason','active',false,false,false);

  insert into public.site_tasks(id,site_id,organization_id,title,created_by)
  values(v_task,v_site,v_org,'Préparer le coffrage',v_user);

  perform set_config('request.jwt.claim.sub',v_other::text,true);
  perform public.claim_site_task(v_task);
  if (select assigned_to from public.site_tasks where id=v_task) is distinct from v_other then
    raise exception 'An eligible professional must be able to claim an unassigned task';
  end if;
  if not exists(
    select 1 from public.user_notifications
    where user_id=v_user and organization_id=v_org
      and category='task_claimed' and payload->>'task_id'=v_task::text
  ) then raise exception 'The task creator must be notified when a task is claimed'; end if;

  perform public.set_my_site_task_status(v_task,'in_progress');
  if not exists(
    select 1 from public.user_notifications
    where user_id=v_user and organization_id=v_org
      and category='task_status' and payload->>'task_id'=v_task::text
  ) then raise exception 'The task creator must receive a status notification'; end if;

  perform set_config('request.jwt.claim.sub',v_user::text,true);
  begin
    perform public.set_my_site_task_status(v_task,'done');
    raise exception 'A non-assignee must not update task status';
  exception when insufficient_privilege then null;
  end;
  perform set_config('request.jwt.claim.sub',v_other::text,true);

  perform public.release_site_task(v_task);
  if (select assigned_to from public.site_tasks where id=v_task) is not null then
    raise exception 'The current assignee must be able to release the task';
  end if;
  if not exists(
    select 1 from public.user_notifications
    where user_id=v_user and organization_id=v_org
      and category='task_released' and payload->>'task_id'=v_task::text
  ) then raise exception 'The task creator must be notified when a task is released'; end if;
end $$;
rollback;
