-- Atomic quotation creation and draft update with consistent discount arithmetic.
-- Run against a disposable/test database. All fixture data is rolled back.
begin;
do $$
declare
  v_user uuid;
  v_org uuid := gen_random_uuid();
  v_client uuid := gen_random_uuid();
  v_quote uuid := gen_random_uuid();
  v_result jsonb;
begin
  select id into v_user from public.profiles order by created_at limit 1;
  if v_user is null then raise exception 'A test profile is required'; end if;
  perform set_config('request.jwt.claim.sub',v_user::text,true);
  perform set_config('request.jwt.claim.role','authenticated',true);
  insert into public.organizations(id,name,organization_type,created_by)
  values(v_org,'RENOVA ATOMIC QUOTATION TEST','company',v_user);
  insert into public.clients(id,organization_id,display_name)
  values(v_client,v_org,'Client test');

  perform public.create_quotation_with_details(
    v_org,v_client,'DEV-ATOMIC',
    '[{"description":"Maçonnerie","unit":"m²","quantity":2,"unit_price":1000,"discount_percent":10}]'::jsonb,
    500,'Notes',v_quote,'Villa','building','Douala','Fondations',90,
    '30/40/30','Cuisine exclue','Sol stable','Réception'
  );
  if not exists (
    select 1 from public.quotations
    where id=v_quote and subtotal=2000 and discount_total=200 and total=2300 and project_title='Villa'
  ) then raise exception 'Atomic quotation creation totals are incorrect'; end if;

  v_result := public.save_quotation_draft(
    v_quote,
    '[{"description":"Maçonnerie révisée","unit":"m²","quantity":3,"unit_price":1000,"discount_percent":5}]'::jsonb,
    100,'Notes modifiées','Villa R+1','building','Douala','Fondations et élévation',
    120,'20/40/40','Cuisine exclue','Sol stable','Réception'
  );
  if not exists (
    select 1 from public.quotations
    where id=v_quote and subtotal=3000 and discount_total=150 and total=2950 and project_title='Villa R+1'
  ) then raise exception 'Atomic draft save totals or details are incorrect'; end if;
  if not exists(select 1 from public.quotation_revisions where quotation_id=v_quote and version_number=1) then
    raise exception 'Draft snapshot missing'; end if;
end $$;
rollback;
