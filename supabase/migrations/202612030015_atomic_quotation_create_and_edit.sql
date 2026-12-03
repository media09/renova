create or replace function public.create_quotation(
  p_organization_id uuid,
  p_client_id uuid,
  p_number text,
  p_lines jsonb,
  p_project_id uuid default null,
  p_valid_until date default null,
  p_tax_total numeric default 0,
  p_notes text default null,
  p_quotation_id uuid default gen_random_uuid()
) returns uuid
language plpgsql security definer set search_path=''
as $$
declare
  v_gross_subtotal numeric(18,2);
  v_net_subtotal numeric(18,2);
  v_discount numeric(18,2);
  v_total numeric(18,2);
  v_count integer;
  v_existing public.quotations%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
  if not public.has_organization_permission(p_organization_id,'finance.manage') then raise exception 'finance_permission_required' using errcode='42501'; end if;
  if p_quotation_id is null or length(trim(coalesce(p_number,'')))<2 then raise exception 'quotation_number_required' using errcode='22023'; end if;
  if not exists(select 1 from public.clients c where c.id=p_client_id and c.organization_id=p_organization_id) then raise exception 'quotation_client_not_in_organization' using errcode='23503'; end if;
  if p_project_id is not null and not exists(select 1 from public.projects p where p.id=p_project_id and p.organization_id=p_organization_id) then raise exception 'quotation_project_not_in_organization' using errcode='23503'; end if;
  if p_tax_total is null or p_tax_total<0 or p_tax_total in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric) then raise exception 'quotation_tax_invalid' using errcode='22023'; end if;
  if p_lines is null or jsonb_typeof(p_lines)<>'array' then raise exception 'quotation_lines_must_be_array' using errcode='22023'; end if;
  select count(*) into v_count from jsonb_array_elements(p_lines);
  if v_count<1 or v_count>100 then raise exception 'quotation_requires_lines' using errcode='22023'; end if;
  if exists(
    select 1 from jsonb_array_elements(p_lines) l
    where length(trim(coalesce(l->>'description','')))<2
      or coalesce((l->>'quantity')::numeric,0)<=0
      or coalesce((l->>'unit_price')::numeric,0)<0
      or coalesce((l->>'discount_percent')::numeric,0)<0
      or coalesce((l->>'discount_percent')::numeric,0)>100
      or coalesce((l->>'quantity')::numeric,0) in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric)
      or coalesce((l->>'unit_price')::numeric,0) in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric)
  ) then raise exception 'quotation_line_invalid' using errcode='22023'; end if;

  select
    coalesce(sum(round((l->>'quantity')::numeric*(l->>'unit_price')::numeric,2)),0),
    coalesce(sum(round((l->>'quantity')::numeric*(l->>'unit_price')::numeric*(1-coalesce((l->>'discount_percent')::numeric,0)/100),2)),0),
    coalesce(sum(round((l->>'quantity')::numeric*(l->>'unit_price')::numeric,2)
      -round((l->>'quantity')::numeric*(l->>'unit_price')::numeric*(1-coalesce((l->>'discount_percent')::numeric,0)/100),2)),0)
  into v_gross_subtotal,v_net_subtotal,v_discount
  from jsonb_array_elements(p_lines) l;
  v_total:=v_net_subtotal+p_tax_total;
  if v_total in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric) then raise exception 'quotation_total_invalid' using errcode='22023'; end if;

  select * into v_existing from public.quotations where id=p_quotation_id;
  if found then
    if v_existing.organization_id<>p_organization_id or v_existing.number<>p_number then
      raise exception 'quotation_idempotency_key_reused' using errcode='23505';
    end if;
    return v_existing.id;
  end if;

  insert into public.quotations(id,organization_id,project_id,client_id,number,status,valid_until,currency_code,
    subtotal,tax_total,discount_total,total,notes,created_by)
  values(p_quotation_id,p_organization_id,p_project_id,p_client_id,trim(p_number),'draft',p_valid_until,'XAF',
    v_gross_subtotal,p_tax_total,v_discount,v_total,p_notes,(select auth.uid()));

  insert into public.quotation_lines(organization_id,quotation_id,position,description,unit,quantity,unit_price,discount_percent,line_total)
  select p_organization_id,p_quotation_id,row_number() over(),trim(l->>'description'),coalesce(nullif(l->>'unit',''),'unité'),
    (l->>'quantity')::numeric,(l->>'unit_price')::numeric,coalesce((l->>'discount_percent')::numeric,0),
    round((l->>'quantity')::numeric*(l->>'unit_price')::numeric*(1-coalesce((l->>'discount_percent')::numeric,0)/100),2)
  from jsonb_array_elements(p_lines) l;

  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
  values(p_organization_id,(select auth.uid()),'quotation.created','quotation',p_quotation_id,
    jsonb_build_object('number',p_number,'total',v_total,'line_count',v_count));
  return p_quotation_id;
end;
$$;

create or replace function public.create_quotation_with_details(
  p_organization_id uuid,p_client_id uuid,p_number text,p_lines jsonb,p_tax_total numeric,p_notes text,
  p_quotation_id uuid,p_project_title text,p_project_type text,p_project_location text,p_scope_description text,
  p_estimated_duration_days integer,p_payment_terms text,p_exclusions text,p_assumptions text,p_warranty_terms text
) returns uuid
language plpgsql security definer set search_path=''
as $$
declare v_id uuid;
begin
  v_id:=public.create_quotation(p_organization_id,p_client_id,p_number,p_lines,null,null,p_tax_total,p_notes,p_quotation_id);
  perform public.update_quotation_details(v_id,p_project_title,p_project_type,p_project_location,p_scope_description,
    p_estimated_duration_days,p_payment_terms,p_exclusions,p_assumptions,p_warranty_terms);
  return v_id;
end;
$$;
revoke all on function public.create_quotation_with_details(uuid,uuid,text,jsonb,numeric,text,uuid,text,text,text,text,integer,text,text,text,text) from public,anon;
grant execute on function public.create_quotation_with_details(uuid,uuid,text,jsonb,numeric,text,uuid,text,text,text,text,integer,text,text,text,text) to authenticated;

create or replace function public.save_quotation_draft(
  p_quotation_id uuid,p_lines jsonb,p_tax_total numeric,p_notes text,
  p_project_title text,p_project_type text,p_project_location text,p_scope_description text,
  p_estimated_duration_days integer,p_payment_terms text,p_exclusions text,p_assumptions text,p_warranty_terms text
) returns jsonb
language plpgsql security definer set search_path=''
as $$
declare v_result jsonb;
begin
  v_result:=public.update_quotation_draft(p_quotation_id,p_lines,p_tax_total,p_notes);
  perform public.update_quotation_details(p_quotation_id,p_project_title,p_project_type,p_project_location,p_scope_description,
    p_estimated_duration_days,p_payment_terms,p_exclusions,p_assumptions,p_warranty_terms);
  return v_result;
end;
$$;
revoke all on function public.save_quotation_draft(uuid,jsonb,numeric,text,text,text,text,text,integer,text,text,text,text) from public,anon;
grant execute on function public.save_quotation_draft(uuid,jsonb,numeric,text,text,text,text,text,integer,text,text,text,text) to authenticated;
