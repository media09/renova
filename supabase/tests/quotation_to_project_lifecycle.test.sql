-- End-to-end commercial flow: proposal -> public client acceptance -> invoice -> project/site.
-- Run against a disposable/test database. All fixture data is rolled back.
begin;
do $$
declare
  v_user uuid;
  v_org uuid := gen_random_uuid();
  v_client uuid := gen_random_uuid();
  v_quote uuid := gen_random_uuid();
  v_invoice uuid := gen_random_uuid();
  v_share uuid := gen_random_uuid();
  v_project uuid;
  v_site uuid;
  v_result jsonb;
begin
  select id into v_user from public.profiles order by created_at limit 1;
  if v_user is null then raise exception 'A test profile is required'; end if;
  perform set_config('request.jwt.claim.sub',v_user::text,true);
  perform set_config('request.jwt.claim.role','authenticated',true);

  insert into public.organizations(id,name,organization_type,created_by)
  values(v_org,'RENOVA END-TO-END TEST','company',v_user);
  insert into public.clients(id,organization_id,display_name)
  values(v_client,v_org,'Client chantier test');

  perform public.create_quotation_with_details(
    v_org,v_client,'DEV-E2E',
    '[{"description":"Béton armé","unit":"m³","quantity":2,"unit_price":1000,"discount_percent":10}]'::jsonb,
    500,'Note chantier',v_quote,'Villa familiale','building','Yaoundé','Fondations et élévation',
    120,'30/40/30','Clôture exclue','Sol étudié','Réception contradictoire'
  );
  update public.quotations set status='sent' where id=v_quote;

  insert into public.quotation_share_links(id,organization_id,quotation_id,token_hash,snapshot,created_by)
  values(v_share,v_org,v_quote,repeat('a',64),
    '{"quotation":{"number":"DEV-E2E","total":2300},"lines":[{"description":"Béton armé"}]}'::jsonb,v_user);

  perform set_config('request.jwt.claim.role','service_role',true);
  perform public.record_public_quotation_response(v_share,'accepted','Client chantier test','client@example.com','Je valide la proposition.');
  perform set_config('request.jwt.claim.role','authenticated',true);

  if not exists(select 1 from public.quotations where id=v_quote and status='accepted') then
    raise exception 'Public client acceptance did not update quotation status'; end if;
  if not exists(select 1 from public.quotation_share_links where id=v_share and response_status='accepted') then
    raise exception 'Public acceptance response was not stored'; end if;

  perform public.create_invoice_from_quotation(v_quote,'FAC-E2E',null,v_invoice);
  if not exists(select 1 from public.invoices where id=v_invoice and subtotal=2000 and discount_total=200 and tax_total=500 and total=2300) then
    raise exception 'Invoice did not preserve the accepted quotation amounts'; end if;

  v_result:=public.convert_accepted_quotation_to_project(v_quote,'Villa familiale','Chantier Villa','Rue test','Yaoundé');
  v_project:=(v_result->>'project_id')::uuid;
  v_site:=(v_result->>'site_id')::uuid;
  if not exists(select 1 from public.projects where id=v_project and budget=2300 and status='planning') then
    raise exception 'Project was not created with accepted budget and planning status'; end if;
  if not exists(select 1 from public.construction_sites where id=v_site and project_id=v_project and status='planned') then
    raise exception 'Construction site was not created in planned status'; end if;
  if not exists(select 1 from public.quotations where id=v_quote and project_id=v_project and status='converted') then
    raise exception 'Quotation was not linked to its new project'; end if;
  if (public.convert_accepted_quotation_to_project(v_quote,'Ignored project name','Ignored site name')->>'already_created')<>'true' then
    raise exception 'Project conversion retry was not idempotent'; end if;
end $$;
rollback;
