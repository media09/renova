create or replace function public.update_quotation_draft(
  p_quotation_id uuid,
  p_lines jsonb,
  p_tax_total numeric,
  p_notes text default null
) returns jsonb
language plpgsql security definer set search_path=''
as $$
declare
  v_quote public.quotations%rowtype;
  v_line jsonb;
  v_position integer:=0;
  v_quantity numeric;
  v_price numeric;
  v_discount numeric;
  v_line_total numeric;
  v_subtotal numeric:=0;
  v_discount_total numeric:=0;
  v_total numeric;
  v_revision integer;
  v_description text;
  v_unit text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
  select * into v_quote from public.quotations where id=p_quotation_id for update;
  if not found or not public.has_organization_permission(v_quote.organization_id,'finance.manage') then
    raise exception 'quotation_not_found_or_forbidden' using errcode='42501';
  end if;
  if v_quote.status<>'draft' then raise exception 'only_draft_quotations_can_be_edited' using errcode='55000'; end if;
  if p_lines is null or jsonb_typeof(p_lines)<>'array' then raise exception 'quotation_lines_invalid' using errcode='22023'; end if;
  if jsonb_array_length(p_lines)<1 or jsonb_array_length(p_lines)>200 then raise exception 'quotation_lines_invalid' using errcode='22023'; end if;
  if p_tax_total is null or p_tax_total<0
     or p_tax_total in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric)
     or length(coalesce(p_notes,''))>4000 then
    raise exception 'quotation_totals_or_notes_invalid' using errcode='22023';
  end if;

  select coalesce(max(version_number),0)+1 into v_revision
  from public.quotation_revisions where quotation_id=p_quotation_id;
  insert into public.quotation_revisions(organization_id,quotation_id,version_number,snapshot,created_by)
  values(v_quote.organization_id,p_quotation_id,v_revision,
    jsonb_build_object('quotation',to_jsonb(v_quote),'lines',
      coalesce((select jsonb_agg(to_jsonb(l) order by l.position) from public.quotation_lines l where l.quotation_id=p_quotation_id),'[]'::jsonb)),
    (select auth.uid()));

  delete from public.quotation_lines where quotation_id=p_quotation_id;
  for v_line in select value from jsonb_array_elements(p_lines) loop
    v_position:=v_position+1;
    v_description:=nullif(trim(coalesce(v_line->>'description','')),'');
    v_unit:=coalesce(nullif(trim(coalesce(v_line->>'unit','')),''),'unité');
    begin
      v_quantity:=(v_line->>'quantity')::numeric;
      v_price:=(v_line->>'unit_price')::numeric;
      v_discount:=coalesce((v_line->>'discount_percent')::numeric,0);
    exception when others then
      raise exception 'quotation_line_numeric_value_invalid' using errcode='22023';
    end;
    if v_description is null or v_quantity is null or v_price is null
       or v_quantity<=0 or v_price<0 or v_discount<0 or v_discount>100
       or v_quantity in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric)
       or v_price in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric)
       or v_discount in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric) then
      raise exception 'quotation_line_validation_failed' using errcode='22023';
    end if;
    v_line_total:=round(v_quantity*v_price*(1-v_discount/100),2);
    v_subtotal:=v_subtotal+(v_quantity*v_price);
    v_discount_total:=v_discount_total+(v_quantity*v_price*v_discount/100);
    insert into public.quotation_lines(organization_id,quotation_id,position,description,unit,quantity,unit_price,discount_percent,line_total)
    values(v_quote.organization_id,p_quotation_id,v_position,v_description,v_unit,v_quantity,v_price,v_discount,v_line_total);
  end loop;

  v_total:=greatest(0,v_subtotal-v_discount_total+p_tax_total);
  if v_total in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric) then raise exception 'quotation_total_invalid' using errcode='22023'; end if;
  update public.quotations set subtotal=round(v_subtotal,2),discount_total=round(v_discount_total,2),
    tax_total=p_tax_total,total=round(v_total,2),notes=nullif(trim(coalesce(p_notes,'')),''),
    updated_at=now() where id=p_quotation_id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
  values(v_quote.organization_id,(select auth.uid()),'quotation.draft_updated','quotation',p_quotation_id,
    jsonb_build_object('revision_snapshot',v_revision,'line_count',v_position,'total',round(v_total,2)));
  return jsonb_build_object('quotation_id',p_quotation_id,'revision_snapshot',v_revision,'subtotal',round(v_subtotal,2),
    'discount_total',round(v_discount_total,2),'tax_total',p_tax_total,'total',round(v_total,2));
end;
$$;
