-- Regression coverage for role-based reads of finance, inventory and confidential documents.
-- Run against a disposable/test database. All fixture data is rolled back.
begin;
do $$
declare
  v_user uuid;
  v_org uuid := gen_random_uuid();
  v_client uuid := gen_random_uuid();
  v_project uuid := gen_random_uuid();
  v_quote uuid := gen_random_uuid();
  v_material uuid := gen_random_uuid();
  v_doc_public uuid := gen_random_uuid();
  v_doc_private uuid := gen_random_uuid();
  v_count integer;
begin
  select id into v_user from public.profiles order by created_at limit 1;
  if v_user is null then raise exception 'A test profile is required'; end if;
  perform set_config('request.jwt.claim.sub',v_user::text,true);
  perform set_config('request.jwt.claim.role','authenticated',true);

  insert into public.organizations(id,name,organization_type,created_by)
  values(v_org,'RENOVA ROLE READ POLICY TEST','company',v_user);
  insert into public.clients(id,organization_id,display_name)
  values(v_client,v_org,'Client test');
  insert into public.projects(id,organization_id,client_id,name,status,created_by)
  values(v_project,v_org,v_client,'Projet test','planning',v_user);
  insert into public.quotations(id,organization_id,client_id,project_id,number,status,subtotal,total,created_by)
  values(v_quote,v_org,v_client,v_project,'DEV-RLS-ROLE','draft',1000,1000,v_user);
  insert into public.materials(id,organization_id,name,unit,default_unit_price)
  values(v_material,v_org,'Ciment','sac',5000);
  insert into public.documents(id,organization_id,project_id,title,storage_path,is_confidential,uploaded_by)
  values(v_doc_public,v_org,v_project,'Plan partagé','test/plan.pdf',false,v_user),
        (v_doc_private,v_org,v_project,'Contrat confidentiel','test/contract.pdf',true,v_user);

  update public.organization_members set role_key='engineer' where organization_id=v_org and user_id=v_user;
  set local role authenticated;
  select count(*) into v_count from public.quotations where id=v_quote;
  if v_count<>0 then raise exception 'Engineer can read finance data unexpectedly'; end if;
  select count(*) into v_count from public.materials where id=v_material;
  if v_count<>0 then raise exception 'Engineer can read inventory data unexpectedly'; end if;
  reset role;

  update public.organization_members set role_key='accountant' where organization_id=v_org and user_id=v_user;
  set local role authenticated;
  select count(*) into v_count from public.quotations where id=v_quote;
  if v_count<>1 then raise exception 'Accountant cannot read finance data'; end if;
  reset role;

  update public.organization_members set role_key='technician' where organization_id=v_org and user_id=v_user;
  set local role authenticated;
  select count(*) into v_count from public.documents where organization_id=v_org;
  if v_count<>1 then raise exception 'Technician should see only non-confidential documents'; end if;
  select count(*) into v_count from public.materials where id=v_material;
  if v_count<>0 then raise exception 'Technician can read inventory data unexpectedly'; end if;
  reset role;

  update public.organization_members set role_key='procurement' where organization_id=v_org and user_id=v_user;
  set local role authenticated;
  select count(*) into v_count from public.materials where id=v_material;
  if v_count<>1 then raise exception 'Procurement cannot read inventory data'; end if;
  reset role;
end $$;
rollback;
