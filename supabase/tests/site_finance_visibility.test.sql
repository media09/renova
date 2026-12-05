-- The site finance flag grants only that site's linked project finance records.
-- Run against a disposable/test database. All fixture data is rolled back.
begin;
do $$
declare
  v_user uuid;
  v_org uuid := gen_random_uuid();
  v_client uuid := gen_random_uuid();
  v_project uuid := gen_random_uuid();
  v_site uuid := gen_random_uuid();
  v_quote uuid := gen_random_uuid();
  v_invoice uuid := gen_random_uuid();
  v_count integer;
begin
  select id into v_user from public.profiles order by created_at limit 1;
  if v_user is null then raise exception 'A test profile is required'; end if;
  perform set_config('request.jwt.claim.sub',v_user::text,true);
  perform set_config('request.jwt.claim.role','authenticated',true);

  insert into public.organizations(id,name,organization_type,created_by)
  values(v_org,'RENOVA SITE FINANCE TEST','company',v_user);
  insert into public.clients(id,organization_id,display_name)
  values(v_client,v_org,'Client test');
  insert into public.projects(id,organization_id,client_id,name,status,budget,created_by)
  values(v_project,v_org,v_client,'Projet finance','planning',1000000,v_user);
  insert into public.construction_sites(id,organization_id,project_id,name,status,created_by)
  values(v_site,v_org,v_project,'Chantier finance','planned',v_user);
  insert into public.quotations(id,organization_id,project_id,client_id,number,status,subtotal,total,created_by)
  values(v_quote,v_org,v_project,v_client,'DEV-SITE-FIN','accepted',100000,100000,v_user);
  insert into public.quotation_lines(organization_id,quotation_id,position,description,unit,quantity,unit_price,line_total)
  values(v_org,v_quote,1,'Travaux','forfait',1,100000,100000);
  insert into public.invoices(id,organization_id,quotation_id,project_id,client_id,number,status,subtotal,total,created_by)
  values(v_invoice,v_org,v_quote,v_project,v_client,'FAC-SITE-FIN','issued',100000,100000,v_user);
  insert into public.invoice_lines(organization_id,invoice_id,position,description,quantity,unit_price,line_total)
  values(v_org,v_invoice,1,'Travaux',1,100000,100000);
  insert into public.payments(organization_id,invoice_id,amount,payment_method,recorded_by)
  values(v_org,v_invoice,25000,'cash',v_user);
  insert into public.expenses(organization_id,project_id,site_id,category,description,amount,recorded_by)
  values(v_org,v_project,v_site,'materials','Ciment',10000,v_user);

  update public.site_members set role_key='owner',can_view_finances=true,can_view_documents=true,can_post_observations=true
  where site_id=v_site and user_id=v_user;
  delete from public.organization_members where organization_id=v_org and user_id=v_user;

  set local role authenticated;
  select count(*) into v_count from public.projects where id=v_project;
  if v_count<>1 then raise exception 'Site finance permission did not grant project access'; end if;
  select count(*) into v_count from public.expenses where site_id=v_site;
  if v_count<>1 then raise exception 'Site finance permission did not grant expense access'; end if;
  select count(*) into v_count from public.invoices where id=v_invoice;
  if v_count<>1 then raise exception 'Site finance permission did not grant invoice access'; end if;
  select count(*) into v_count from public.invoice_lines where invoice_id=v_invoice;
  if v_count<>1 then raise exception 'Site finance permission did not grant invoice line access'; end if;
  select count(*) into v_count from public.payments where invoice_id=v_invoice;
  if v_count<>1 then raise exception 'Site finance permission did not grant payment access'; end if;
  select count(*) into v_count from public.quotations where id=v_quote;
  if v_count<>1 then raise exception 'Site finance permission did not grant linked quotation access'; end if;
  select count(*) into v_count from public.quotation_lines where quotation_id=v_quote;
  if v_count<>1 then raise exception 'Site finance permission did not grant quotation line access'; end if;
  reset role;

  update public.site_members set can_view_finances=false where site_id=v_site and user_id=v_user;
  set local role authenticated;
  select count(*) into v_count from public.projects where id=v_project;
  if v_count<>0 then raise exception 'Project budget leaked after finance permission was disabled'; end if;
  select count(*) into v_count from public.expenses where site_id=v_site;
  if v_count<>0 then raise exception 'Site expenses leaked after finance permission was disabled'; end if;
  select count(*) into v_count from public.invoices where id=v_invoice;
  if v_count<>0 then raise exception 'Invoices leaked after finance permission was disabled'; end if;
end $$;
rollback;
