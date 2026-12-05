-- Public quotation sharing, one-time response, notifications and project conversion.
-- Run against a disposable/test database. All fixture data is rolled back.
begin;
do $$
declare
  v_user uuid;
  v_org uuid := gen_random_uuid();
  v_client uuid := gen_random_uuid();
  v_quote uuid := gen_random_uuid();
  v_share uuid := gen_random_uuid();
  v_result jsonb;
  v_repeat jsonb;
  v_count integer;
begin
  select id into v_user from public.profiles order by created_at limit 1;
  if v_user is null then raise exception 'A test profile is required'; end if;
  perform set_config('request.jwt.claim.sub',v_user::text,true);
  perform set_config('request.jwt.claim.role','authenticated',true);

  insert into public.organizations(id,name,organization_type,created_by)
  values(v_org,'RENOVA SHARE TEST','company',v_user);
  insert into public.clients(id,organization_id,display_name)
  values(v_client,v_org,'Client test');
  insert into public.quotations(id,organization_id,client_id,number,status,subtotal,total,created_by)
  values(v_quote,v_org,v_client,'DEV-SHARE-TEST','sent',50000,50000,v_user);
  insert into public.quotation_lines(organization_id,quotation_id,description,unit,quantity,unit_price,line_total)
  values(v_org,v_quote,'Travaux test','m²',5,10000,50000);
  insert into public.quotation_share_links(id,organization_id,quotation_id,token_hash,snapshot,created_by)
  values(v_share,v_org,v_quote,repeat('b',64),'{"immutable":true}'::jsonb,v_user);

  perform set_config('request.jwt.claim.role','service_role',true);
  v_result := public.record_public_quotation_response(v_share,'accepted','Client test',null,'Accord');
  if v_result->>'response_status' <> 'accepted' then raise exception 'Public response was not accepted'; end if;
  if (select status from public.quotations where id=v_quote) <> 'accepted' then
    raise exception 'Accepted response did not update quotation status';
  end if;
  select count(*) into v_count from public.user_notifications
  where organization_id=v_org and category='quotation_response';
  if v_count < 1 then raise exception 'Organization members were not notified'; end if;

  begin
    perform public.record_public_quotation_response(v_share,'rejected','Client test',null,null);
    raise exception 'Duplicate response should be rejected';
  exception when sqlstate '55000' then null;
  end;
  begin
    update public.quotation_share_links set snapshot='{"tampered":true}'::jsonb where id=v_share;
    raise exception 'Snapshot mutation should be rejected';
  exception when sqlstate '55000' then null;
  end;

  perform set_config('request.jwt.claim.role','authenticated',true);
  v_result := public.convert_accepted_quotation_to_project(v_quote,'Projet test','Chantier test',null,'Douala');
  if v_result->>'project_id' is null or v_result->>'site_id' is null then
    raise exception 'Accepted quotation did not create a project and site';
  end if;
  if not exists (
    select 1 from public.projects
    where id=(v_result->>'project_id')::uuid and budget=50000 and client_id=v_client
  ) then raise exception 'Project did not preserve client and accepted budget'; end if;
  if not exists (
    select 1 from public.construction_sites
    where id=(v_result->>'site_id')::uuid and status='planned'
  ) then raise exception 'New construction site should start in planned status'; end if;
  v_repeat := public.convert_accepted_quotation_to_project(v_quote,'Nom ignoré','Chantier ignoré',null,null);
  if v_repeat->>'already_created' <> 'true' or v_repeat->>'project_id' <> v_result->>'project_id' then
    raise exception 'Repeated conversion should return the original project without creating duplicates';
  end if;
end $$;
rollback;
