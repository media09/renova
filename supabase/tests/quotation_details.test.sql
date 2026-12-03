-- Draft quotation detail fields can only be stored by an authorized organization member.
-- Run against a disposable/test database. All fixture data is rolled back.
begin;
do $$
declare
  v_user uuid;
  v_org uuid := gen_random_uuid();
  v_client uuid := gen_random_uuid();
  v_quote uuid := gen_random_uuid();
begin
  select id into v_user from public.profiles order by created_at limit 1;
  if v_user is null then raise exception 'A test profile is required'; end if;
  perform set_config('request.jwt.claim.sub',v_user::text,true);
  perform set_config('request.jwt.claim.role','authenticated',true);

  insert into public.organizations(id,name,organization_type,created_by)
  values(v_org,'RENOVA QUOTATION DETAILS TEST','company',v_user);
  insert into public.clients(id,organization_id,display_name)
  values(v_client,v_org,'Client test');
  insert into public.quotations(id,organization_id,client_id,number,status,subtotal,total,created_by)
  values(v_quote,v_org,v_client,'DEV-DETAILS-TEST','draft',10000,10000,v_user);

  perform public.update_quotation_details(
    v_quote,'Villa R+1','building','Bonamoussadi, Douala',
    'Fondations, élévation et toiture',180,'30/40/30',
    'Équipements de cuisine','Sol supposé stable','Garantie selon réception'
  );
  if not exists (
    select 1 from public.quotations
    where id=v_quote and project_title='Villa R+1'
      and estimated_duration_days=180 and payment_terms='30/40/30'
  ) then raise exception 'Quotation details were not persisted'; end if;
end $$;
rollback;
