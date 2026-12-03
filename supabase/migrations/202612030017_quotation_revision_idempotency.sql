create or replace function public.create_quotation_revision(
  p_source_quotation_id uuid,
  p_new_quotation_id uuid
) returns jsonb
language plpgsql security definer set search_path=''
as $$
declare
  v_source public.quotations%rowtype;
  v_existing public.quotations%rowtype;
  v_root uuid;
  v_root_number text;
  v_next integer;
  v_number text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
  if p_new_quotation_id is null then raise exception 'new_quotation_id_required' using errcode='22023'; end if;
  select * into v_source from public.quotations where id=p_source_quotation_id for update;
  if not found or not public.has_organization_permission(v_source.organization_id,'finance.manage') then
    raise exception 'quotation_not_found_or_forbidden' using errcode='42501';
  end if;
  v_root:=coalesce(v_source.revision_of,v_source.id);
  select * into v_existing from public.quotations where id=p_new_quotation_id;
  if found then
    if v_existing.organization_id<>v_source.organization_id or v_existing.revision_of<>v_root then
      raise exception 'quotation_revision_idempotency_key_reused' using errcode='23505';
    end if;
    return jsonb_build_object('quotation_id',v_existing.id,'number',v_existing.number,
      'revision_number',v_existing.revision_number,'already_created',true);
  end if;
  if v_source.status not in ('sent','accepted','rejected','expired') or v_source.project_id is not null then
    raise exception 'quotation_cannot_be_revised_after_project_conversion' using errcode='55000';
  end if;

  select q.number into v_root_number from public.quotations q
  where q.id=v_root and q.organization_id=v_source.organization_id;
  select coalesce(max(q.revision_number),1)+1 into v_next
  from public.quotations q
  where q.organization_id=v_source.organization_id and (q.id=v_root or q.revision_of=v_root);
  v_number:=v_root_number||'-R'||v_next;

  insert into public.quotations(
    id,organization_id,client_id,project_id,number,status,issue_date,valid_until,currency_code,
    subtotal,tax_total,discount_total,total,notes,created_by,
    project_title,project_type,project_location,scope_description,estimated_duration_days,
    payment_terms,exclusions,assumptions,warranty_terms,revision_of,revision_number
  ) values (
    p_new_quotation_id,v_source.organization_id,v_source.client_id,null,v_number,'draft',current_date,null,v_source.currency_code,
    v_source.subtotal,v_source.tax_total,v_source.discount_total,v_source.total,v_source.notes,(select auth.uid()),
    v_source.project_title,v_source.project_type,v_source.project_location,v_source.scope_description,v_source.estimated_duration_days,
    v_source.payment_terms,v_source.exclusions,v_source.assumptions,v_source.warranty_terms,v_root,v_next
  );

  insert into public.quotation_lines(organization_id,quotation_id,position,description,unit,quantity,unit_price,discount_percent,line_total)
  select organization_id,p_new_quotation_id,position,description,unit,quantity,unit_price,discount_percent,line_total
  from public.quotation_lines where quotation_id=p_source_quotation_id order by position;

  update public.quotations set status='revised',updated_at=now() where id=p_source_quotation_id;
  update public.quotation_share_links set revoked_at=now()
  where quotation_id=p_source_quotation_id and response_status='pending' and revoked_at is null;

  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
  values(v_source.organization_id,(select auth.uid()),'quotation.revision_created','quotation',p_new_quotation_id,
    jsonb_build_object('source_quotation_id',p_source_quotation_id,'revision_of',v_root,'revision_number',v_next,'number',v_number));
  return jsonb_build_object('quotation_id',p_new_quotation_id,'number',v_number,'revision_number',v_next,'already_created',false);
end;
$$;
