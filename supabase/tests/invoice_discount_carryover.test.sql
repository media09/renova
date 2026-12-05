-- Invoice conversion preserves the full quotation discount breakdown and is idempotent.
-- Run against a disposable/test database. All fixture data is rolled back.
begin;
do $$
declare
  v_user uuid;
  v_org uuid := gen_random_uuid();
  v_client uuid := gen_random_uuid();
  v_quote uuid := gen_random_uuid();
  v_invoice uuid := gen_random_uuid();
  v_result uuid;
begin
  select id into v_user from public.profiles order by created_at limit 1;
  if v_user is null then raise exception 'A test profile is required'; end if;
  perform set_config('request.jwt.claim.sub',v_user::text,true);
  perform set_config('request.jwt.claim.role','authenticated',true);
  insert into public.organizations(id,name,organization_type,created_by)
  values(v_org,'RENOVA INVOICE DISCOUNT TEST','company',v_user);
  insert into public.clients(id,organization_id,display_name)
  values(v_client,v_org,'Client test');
  insert into public.quotations(id,organization_id,client_id,number,status,subtotal,discount_total,tax_total,total,created_by)
  values(v_quote,v_org,v_client,'DEV-INVOICE-DISCOUNT','accepted',2000,200,500,2300,v_user);
  insert into public.quotation_lines(organization_id,quotation_id,position,description,unit,quantity,unit_price,discount_percent,line_total)
  values(v_org,v_quote,1,'Maçonnerie','m²',2,1000,10,1800);
  v_result := public.create_invoice_from_quotation(v_quote,'FAC-INVOICE-DISCOUNT',null,v_invoice);
  if v_result<>v_invoice then raise exception 'Invoice id mismatch'; end if;
  if not exists (
    select 1 from public.invoices
    where id=v_invoice and subtotal=2000 and discount_total=200 and tax_total=500 and total=2300
  ) then raise exception 'Invoice did not preserve quotation discount breakdown'; end if;
  if not exists(select 1 from public.invoice_lines where invoice_id=v_invoice and line_total=1800) then
    raise exception 'Invoice line net total mismatch'; end if;
  if public.create_invoice_from_quotation(v_quote,'FAC-INVOICE-DISCOUNT',null,v_invoice)<>v_invoice then
    raise exception 'Invoice conversion retry was not idempotent'; end if;
end $$;
rollback;
