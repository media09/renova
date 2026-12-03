alter table public.invoices
  add column if not exists discount_total numeric(18,2) not null default 0;
alter table public.invoices
  add constraint invoices_discount_total_nonnegative check (discount_total>=0);

create or replace function public.create_invoice_from_quotation(
  p_quotation_id uuid,
  p_invoice_number text,
  p_due_date date default null,
  p_invoice_id uuid default gen_random_uuid()
) returns uuid
language plpgsql
security definer
set search_path=''
as $$
declare
  v_quote public.quotations%rowtype;
  v_existing public.invoices%rowtype;
begin
  select * into v_quote from public.quotations where id=p_quotation_id for update;
  if not found or not public.has_organization_permission(v_quote.organization_id,'finance.manage') then
    raise exception 'quotation_not_found_or_forbidden' using errcode='42501';
  end if;
  if p_invoice_id is null or length(trim(coalesce(p_invoice_number,'')))<2 then
    raise exception 'invoice_number_required' using errcode='22023';
  end if;
  select * into v_existing from public.invoices where id=p_invoice_id;
  if found then
    if v_existing.organization_id<>v_quote.organization_id or v_existing.quotation_id<>p_quotation_id or v_existing.number<>p_invoice_number then
      raise exception 'invoice_idempotency_key_reused' using errcode='23505';
    end if;
    return v_existing.id;
  end if;
  if v_quote.status<>'accepted' then raise exception 'quotation_must_be_accepted_before_invoicing' using errcode='55000'; end if;

  insert into public.invoices(
    id,organization_id,quotation_id,project_id,client_id,number,status,issue_date,due_date,currency_code,
    subtotal,discount_total,tax_total,total,notes,created_by
  ) values (
    p_invoice_id,v_quote.organization_id,v_quote.id,v_quote.project_id,v_quote.client_id,trim(p_invoice_number),
    'draft',current_date,p_due_date,v_quote.currency_code,v_quote.subtotal,v_quote.discount_total,
    v_quote.tax_total,v_quote.total,v_quote.notes,(select auth.uid())
  );

  insert into public.invoice_lines(organization_id,invoice_id,position,description,unit,quantity,unit_price,line_total)
  select l.organization_id,p_invoice_id,l.position,l.description,l.unit,l.quantity,l.unit_price,l.line_total
  from public.quotation_lines l where l.quotation_id=p_quotation_id;

  update public.quotations set status='converted',updated_at=now() where id=p_quotation_id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
  values(v_quote.organization_id,(select auth.uid()),'invoice.created_from_quotation','invoice',p_invoice_id,
    jsonb_build_object('quotation_id',p_quotation_id,'discount_total',v_quote.discount_total));
  return p_invoice_id;
end;
$$;
revoke all on function public.create_invoice_from_quotation(uuid,text,date,uuid) from public,anon;
grant execute on function public.create_invoice_from_quotation(uuid,text,date,uuid) to authenticated;
