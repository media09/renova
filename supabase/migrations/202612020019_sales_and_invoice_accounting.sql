-- Sales workflow: quotations, invoices, receivables and balanced accounting postings.
insert into public.ledger_accounts(organization_id,code,name,account_class)
select o.id,'4431','TVA facturée','liability' from public.organizations o
on conflict(organization_id,code) do nothing;

create or replace function public.seed_organization_chart() returns trigger
language plpgsql security definer set search_path=''
as $$
begin
 insert into public.ledger_accounts(organization_id,code,name,account_class) values
 (new.id,'521','Banques','asset'),(new.id,'571','Caisse','asset'),(new.id,'411','Clients','asset'),
 (new.id,'401','Fournisseurs','liability'),(new.id,'101','Capital','equity'),
 (new.id,'701','Ventes et prestations','income'),(new.id,'4431','TVA facturée','liability'),
 (new.id,'601','Achats de matériaux','expense'),(new.id,'61','Services extérieurs','expense'),(new.id,'66','Charges de personnel','expense')
 on conflict(organization_id,code) do nothing;
 return new;
end $$;
revoke all on function public.seed_organization_chart() from public,anon,authenticated;

revoke insert,update,delete on public.quotations,public.quotation_lines,public.invoices,public.invoice_lines,public.payments from authenticated;

create function public.create_quotation(
 p_organization_id uuid,p_client_id uuid,p_number text,p_lines jsonb,
 p_project_id uuid default null,p_valid_until date default null,p_tax_total numeric default 0,
 p_notes text default null,p_quotation_id uuid default gen_random_uuid()
) returns uuid language plpgsql security definer set search_path=''
as $$
declare v_subtotal numeric(18,2); v_discount numeric(18,2); v_total numeric(18,2); v_count integer; v_existing public.quotations%rowtype;
begin
 if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
 if not public.has_organization_permission(p_organization_id,'finance.manage') then raise exception 'finance_permission_required' using errcode='42501'; end if;
 if p_quotation_id is null or length(trim(coalesce(p_number,'')))<2 then raise exception 'quotation_number_required' using errcode='22023'; end if;
 if not exists(select 1 from public.clients c where c.id=p_client_id and c.organization_id=p_organization_id) then raise exception 'quotation_client_not_in_organization' using errcode='23503'; end if;
 if p_project_id is not null and not exists(select 1 from public.projects p where p.id=p_project_id and p.organization_id=p_organization_id) then raise exception 'quotation_project_not_in_organization' using errcode='23503'; end if;
 if p_tax_total is null or p_tax_total<0 or p_tax_total in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric) then raise exception 'quotation_tax_invalid' using errcode='22023'; end if;
 if jsonb_typeof(p_lines)<>'array' then raise exception 'quotation_lines_must_be_array' using errcode='22023'; end if;
 select count(*) into v_count from jsonb_array_elements(p_lines);
 if v_count<1 or v_count>100 then raise exception 'quotation_requires_lines' using errcode='22023'; end if;
 if exists(select 1 from jsonb_array_elements(p_lines) l where length(trim(coalesce(l->>'description','')))<2
  or coalesce((l->>'quantity')::numeric,0)<=0 or coalesce((l->>'unit_price')::numeric,0)<0
  or coalesce((l->>'discount_percent')::numeric,0)<0 or coalesce((l->>'discount_percent')::numeric,0)>100
  or coalesce((l->>'quantity')::numeric,0) in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric)
  or coalesce((l->>'unit_price')::numeric,0) in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric)) then
  raise exception 'quotation_line_invalid' using errcode='22023';
 end if;
 select coalesce(sum((l->>'quantity')::numeric*(l->>'unit_price')::numeric*(1-coalesce((l->>'discount_percent')::numeric,0)/100)),0),
        coalesce(sum((l->>'quantity')::numeric*(l->>'unit_price')::numeric*coalesce((l->>'discount_percent')::numeric,0)/100),0)
 into v_subtotal,v_discount from jsonb_array_elements(p_lines) l;
 v_total:=v_subtotal+p_tax_total;
 if v_total in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric) then raise exception 'quotation_total_invalid' using errcode='22023'; end if;
 select * into v_existing from public.quotations where id=p_quotation_id;
 if found then
  if v_existing.organization_id<>p_organization_id or v_existing.number<>p_number then raise exception 'quotation_idempotency_key_reused' using errcode='23505'; end if;
  return v_existing.id;
 end if;
 insert into public.quotations(id,organization_id,project_id,client_id,number,status,valid_until,currency_code,subtotal,tax_total,discount_total,total,notes,created_by)
 values(p_quotation_id,p_organization_id,p_project_id,p_client_id,trim(p_number),'draft',p_valid_until,'XAF',v_subtotal,p_tax_total,v_discount,v_total,p_notes,(select auth.uid()));
 insert into public.quotation_lines(organization_id,quotation_id,position,description,unit,quantity,unit_price,discount_percent,line_total)
 select p_organization_id,p_quotation_id,row_number() over(),trim(l->>'description'),coalesce(nullif(l->>'unit',''),'unité'),
 (l->>'quantity')::numeric,(l->>'unit_price')::numeric,coalesce((l->>'discount_percent')::numeric,0),
 round((l->>'quantity')::numeric*(l->>'unit_price')::numeric*(1-coalesce((l->>'discount_percent')::numeric,0)/100),2)
 from jsonb_array_elements(p_lines) l;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
 values(p_organization_id,(select auth.uid()),'quotation.created','quotation',p_quotation_id,jsonb_build_object('number',p_number,'total',v_total,'line_count',v_count));
 return p_quotation_id;
end $$;

create function public.send_quotation(p_quotation_id uuid) returns void
language plpgsql security definer set search_path=''
as $$
declare v_quote public.quotations%rowtype;
begin
 select * into v_quote from public.quotations where id=p_quotation_id for update;
 if not found or not public.has_organization_permission(v_quote.organization_id,'finance.manage') then raise exception 'quotation_not_found_or_forbidden' using errcode='42501'; end if;
 if v_quote.status<>'draft' then raise exception 'quotation_not_draft' using errcode='55000'; end if;
 update public.quotations set status='sent' where id=p_quotation_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id) values(v_quote.organization_id,(select auth.uid()),'quotation.sent','quotation',p_quotation_id);
end $$;

create function public.accept_quotation(p_quotation_id uuid) returns void
language plpgsql security definer set search_path=''
as $$
declare v_quote public.quotations%rowtype;
begin
 select * into v_quote from public.quotations where id=p_quotation_id for update;
 if not found or not public.has_organization_permission(v_quote.organization_id,'finance.manage') then raise exception 'quotation_not_found_or_forbidden' using errcode='42501'; end if;
 if v_quote.status<>'sent' then raise exception 'quotation_not_sent' using errcode='55000'; end if;
 update public.quotations set status='accepted' where id=p_quotation_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id) values(v_quote.organization_id,(select auth.uid()),'quotation.accepted','quotation',p_quotation_id);
end $$;

create function public.create_invoice_from_quotation(
 p_quotation_id uuid,p_invoice_number text,p_due_date date default null,p_invoice_id uuid default gen_random_uuid()
) returns uuid language plpgsql security definer set search_path=''
as $$
declare v_quote public.quotations%rowtype; v_invoice_id uuid;
begin
 select * into v_quote from public.quotations where id=p_quotation_id for update;
 if not found or not public.has_organization_permission(v_quote.organization_id,'finance.manage') then raise exception 'quotation_not_found_or_forbidden' using errcode='42501'; end if;
 if v_quote.status<>'accepted' then raise exception 'quotation_must_be_accepted_before_invoicing' using errcode='55000'; end if;
 if p_invoice_id is null or length(trim(coalesce(p_invoice_number,'')))<2 then raise exception 'invoice_number_required' using errcode='22023'; end if;
 insert into public.invoices(id,organization_id,quotation_id,project_id,client_id,number,status,issue_date,due_date,currency_code,subtotal,tax_total,total,notes,created_by)
 values(p_invoice_id,v_quote.organization_id,v_quote.id,v_quote.project_id,v_quote.client_id,trim(p_invoice_number),'draft',current_date,p_due_date,v_quote.currency_code,v_quote.subtotal,v_quote.tax_total,v_quote.total,v_quote.notes,(select auth.uid()));
 insert into public.invoice_lines(organization_id,invoice_id,position,description,unit,quantity,unit_price,line_total)
 select l.organization_id,p_invoice_id,l.position,l.description,l.unit,l.quantity,l.unit_price,l.line_total
 from public.quotation_lines l where l.quotation_id=p_quotation_id;
 update public.quotations set status='converted' where id=p_quotation_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
 values(v_quote.organization_id,(select auth.uid()),'invoice.created_from_quotation','invoice',p_invoice_id,jsonb_build_object('quotation_id',p_quotation_id));
 return p_invoice_id;
end $$;

create function public.issue_invoice(p_invoice_id uuid) returns uuid
language plpgsql security definer set search_path=''
as $$
declare v_invoice public.invoices%rowtype; v_receivable uuid; v_revenue uuid; v_tax uuid; v_lines jsonb; v_entry_id uuid;
begin
 select * into v_invoice from public.invoices where id=p_invoice_id for update;
 if not found or not public.has_organization_permission(v_invoice.organization_id,'finance.manage') then raise exception 'invoice_not_found_or_forbidden' using errcode='42501'; end if;
 if v_invoice.status<>'draft' then raise exception 'invoice_not_draft' using errcode='55000'; end if;
 if v_invoice.total<=0 or not exists(select 1 from public.invoice_lines where invoice_id=p_invoice_id) then raise exception 'invoice_requires_positive_total_and_lines' using errcode='23514'; end if;
 select id into v_receivable from public.ledger_accounts where organization_id=v_invoice.organization_id and code='411' and is_active;
 select id into v_revenue from public.ledger_accounts where organization_id=v_invoice.organization_id and code='701' and is_active;
 if v_receivable is null or v_revenue is null then raise exception 'required_ledger_accounts_missing' using errcode='23503'; end if;
 v_lines:=jsonb_build_array(jsonb_build_object('account_id',v_receivable,'memo',v_invoice.number,'debit',v_invoice.total,'credit',0),
                            jsonb_build_object('account_id',v_revenue,'memo',v_invoice.number,'debit',0,'credit',v_invoice.subtotal));
 if v_invoice.tax_total>0 then
  select id into v_tax from public.ledger_accounts where organization_id=v_invoice.organization_id and code='4431' and is_active;
  if v_tax is null then raise exception 'tax_ledger_account_missing' using errcode='23503'; end if;
  v_lines:=v_lines||jsonb_build_array(jsonb_build_object('account_id',v_tax,'memo',v_invoice.number,'debit',0,'credit',v_invoice.tax_total));
 end if;
 v_entry_id:=public.post_journal_entry(v_invoice.organization_id,v_invoice.issue_date,'Facture '+v_invoice.number,v_lines,'invoice_issue',v_invoice.id);
 update public.invoices set status='issued' where id=p_invoice_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
 values(v_invoice.organization_id,(select auth.uid()),'invoice.issued','invoice',p_invoice_id,jsonb_build_object('journal_entry_id',v_entry_id));
 return v_entry_id;
end $$;

create function public.record_invoice_payment(
 p_invoice_id uuid,p_payment_id uuid,p_amount numeric,p_payment_method text,p_reference text default null,
 p_notes text default null,p_paid_at timestamptz default now()
) returns uuid language plpgsql security definer set search_path=''
as $$
declare v_invoice public.invoices%rowtype; v_existing public.payments%rowtype; v_account uuid; v_receivable uuid; v_entry_id uuid; v_new_paid numeric(18,2);
begin
 if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
 select * into v_invoice from public.invoices where id=p_invoice_id for update;
 if not found or not public.has_organization_permission(v_invoice.organization_id,'finance.manage') then raise exception 'invoice_not_found_or_forbidden' using errcode='42501'; end if;
 if p_payment_id is null or p_amount is null or p_amount<=0 or p_amount in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric) then raise exception 'invoice_payment_amount_invalid' using errcode='22023'; end if;
 if p_payment_method not in ('cash','bank_transfer','mobile_money','cheque','card','other') then raise exception 'invoice_payment_method_invalid' using errcode='22023'; end if;
 select * into v_existing from public.payments where id=p_payment_id;
 if found then
  if v_existing.organization_id<>v_invoice.organization_id or v_existing.invoice_id<>p_invoice_id or v_existing.amount<>p_amount or v_existing.payment_method<>p_payment_method then raise exception 'invoice_payment_idempotency_key_reused' using errcode='23505'; end if;
  return v_existing.id;
 end if;
 if v_invoice.status not in ('issued','partially_paid','overdue') then raise exception 'invoice_not_payable' using errcode='55000'; end if;
 if v_invoice.amount_paid+p_amount>v_invoice.total then raise exception 'invoice_payment_exceeds_outstanding_balance' using errcode='23514'; end if;
 select id into v_receivable from public.ledger_accounts where organization_id=v_invoice.organization_id and code='411' and is_active;
 select id into v_account from public.ledger_accounts where organization_id=v_invoice.organization_id and code=case when p_payment_method='cash' or p_payment_method='other' then '571' else '521' end and is_active;
 if v_receivable is null or v_account is null then raise exception 'required_payment_accounts_missing' using errcode='23503'; end if;
 insert into public.payments(id,organization_id,invoice_id,amount,currency_code,payment_method,reference,paid_at,notes,recorded_by)
 values(p_payment_id,v_invoice.organization_id,p_invoice_id,p_amount,v_invoice.currency_code,p_payment_method,p_reference,p_paid_at,p_notes,(select auth.uid()));
 v_new_paid:=v_invoice.amount_paid+p_amount;
 update public.invoices set amount_paid=v_new_paid,status=case when v_new_paid=v_invoice.total then 'paid' else 'partially_paid' end where id=p_invoice_id;
 v_entry_id:=public.post_journal_entry(v_invoice.organization_id,p_paid_at::date,'Règlement facture '+v_invoice.number,
 jsonb_build_array(jsonb_build_object('account_id',v_account,'memo',coalesce(p_reference,v_invoice.number),'debit',p_amount,'credit',0),
                    jsonb_build_object('account_id',v_receivable,'memo',coalesce(p_reference,v_invoice.number),'debit',0,'credit',p_amount)),
 'invoice_payment',p_payment_id);
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
 values(v_invoice.organization_id,(select auth.uid()),'invoice.payment_recorded','payment',p_payment_id,jsonb_build_object('invoice_id',p_invoice_id,'journal_entry_id',v_entry_id,'amount',p_amount));
 return p_payment_id;
end $$;

revoke all on function public.create_quotation(uuid,uuid,text,jsonb,uuid,date,numeric,text,uuid) from public,anon;
revoke all on function public.send_quotation(uuid) from public,anon;
revoke all on function public.accept_quotation(uuid) from public,anon;
revoke all on function public.create_invoice_from_quotation(uuid,text,date,uuid) from public,anon;
revoke all on function public.issue_invoice(uuid) from public,anon;
revoke all on function public.record_invoice_payment(uuid,uuid,numeric,text,text,text,timestamptz) from public,anon;
grant execute on function public.create_quotation(uuid,uuid,text,jsonb,uuid,date,numeric,text,uuid) to authenticated;
grant execute on function public.send_quotation(uuid) to authenticated;
grant execute on function public.accept_quotation(uuid) to authenticated;
grant execute on function public.create_invoice_from_quotation(uuid,text,date,uuid) to authenticated;
grant execute on function public.issue_invoice(uuid) to authenticated;
grant execute on function public.record_invoice_payment(uuid,uuid,numeric,text,text,text,timestamptz) to authenticated;
