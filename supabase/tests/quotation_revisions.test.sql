-- Draft editing, immutable snapshots and superseding quotation revisions.
-- Run against a disposable/test database. All fixture data is rolled back.
begin;
do $$
declare
  v_user uuid;
  v_org uuid := gen_random_uuid();
  v_client uuid := gen_random_uuid();
  v_quote uuid := gen_random_uuid();
  v_new uuid := gen_random_uuid();
  v_share uuid := gen_random_uuid();
  v_result jsonb;
  v_repeat jsonb;
begin
  select id into v_user from public.profiles order by created_at limit 1;
  if v_user is null then raise exception 'A test profile is required'; end if;
  perform set_config('request.jwt.claim.sub',v_user::text,true);
  perform set_config('request.jwt.claim.role','authenticated',true);

  insert into public.organizations(id,name,organization_type,created_by)
  values(v_org,'RENOVA QUOTATION REVISION TEST','company',v_user);
  insert into public.clients(id,organization_id,display_name)
  values(v_client,v_org,'Client test');
  insert into public.quotations(id,organization_id,client_id,number,status,subtotal,tax_total,discount_total,total,created_by)
  values(v_quote,v_org,v_client,'DEV-REVISION','sent',1000,0,0,1000,v_user);
  insert into public.quotation_lines(organization_id,quotation_id,position,description,unit,quantity,unit_price,discount_percent,line_total)
  values(v_org,v_quote,1,'Prestation initiale','m²',1,1000,0,1000);
  insert into public.quotation_share_links(organization_id,quotation_id,token_hash,snapshot,created_by)
  values(v_org,v_quote,repeat('e',64),'{"quotation":{"number":"DEV-REVISION"}}'::jsonb,v_user);

  v_result := public.create_quotation_revision(v_quote,v_new);
  if v_result->>'number'<>'DEV-REVISION-R2' or v_result->>'revision_number'<>'2' then
    raise exception 'Unexpected revision number';
  end if;
  v_repeat := public.create_quotation_revision(v_quote,v_new);
  if v_repeat->>'already_created'<>'true' or v_repeat->>'quotation_id'<>v_new::text then
    raise exception 'Repeated revision request should return the original draft';
  end if;
  if (select status from public.quotations where id=v_quote)<>'revised' then
    raise exception 'Original quotation was not superseded';
  end if;
  if not exists(select 1 from public.quotation_share_links where quotation_id=v_quote and revoked_at is not null) then
    raise exception 'Old pending share link was not revoked';
  end if;

  perform public.update_quotation_draft(v_new,
    '[{"description":"Nouvelle prestation","unit":"m²","quantity":2,"unit_price":1000,"discount_percent":10}]'::jsonb,
    500,'Révision technique'
  );
  if not exists(
    select 1 from public.quotations
    where id=v_new and status='draft' and revision_of=v_quote and revision_number=2
      and number='DEV-REVISION-R2' and subtotal=2000 and discount_total=200 and total=2300
  ) then raise exception 'Revised draft was not recalculated correctly'; end if;
  if not exists(select 1 from public.quotation_revisions where quotation_id=v_new and version_number=1) then
    raise exception 'Previous draft snapshot was not preserved'; end if;
end $$;
rollback;
