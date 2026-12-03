create or replace function public.issue_invoice(p_invoice_id uuid) returns uuid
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
 v_entry_id:=public.post_journal_entry(v_invoice.organization_id,v_invoice.issue_date,'Facture '||v_invoice.number,v_lines,'invoice_issue',v_invoice.id);
 update public.invoices set status='issued' where id=p_invoice_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
 values(v_invoice.organization_id,(select auth.uid()),'invoice.issued','invoice',p_invoice_id,jsonb_build_object('journal_entry_id',v_entry_id));
 return v_entry_id;
end $$;

create or replace function public.record_invoice_payment(
 p_invoice_id uuid,p_payment_id uuid,p_amount numeric,p_payment_method text,p_reference text default null,
 p_notes text default null,p_paid_at timestamptz default now()
) returns uuid language plpgsql security definer set search_path=''
as $$
declare v_invoice public.invoices%rowtype; v_existing public.payments%rowtype; v_account uuid; v_receivable uuid; v_entry_id uuid; v_new_paid numeric(18,2); v_amount numeric(18,2);
begin
 if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
 select * into v_invoice from public.invoices where id=p_invoice_id for update;
 if not found or not public.has_organization_permission(v_invoice.organization_id,'finance.manage') then raise exception 'invoice_not_found_or_forbidden' using errcode='42501'; end if;
 if p_payment_id is null or p_paid_at is null or p_amount is null or p_amount<=0 or p_amount in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric) then raise exception 'invoice_payment_amount_invalid' using errcode='22023'; end if;
 v_amount:=round(p_amount,2);
 if v_amount<=0 then raise exception 'invoice_payment_amount_too_small' using errcode='22023'; end if;
 if p_payment_method not in ('cash','bank_transfer','mobile_money','cheque','card','other') then raise exception 'invoice_payment_method_invalid' using errcode='22023'; end if;
 select * into v_existing from public.payments where id=p_payment_id;
 if found then
  if v_existing.organization_id<>v_invoice.organization_id or v_existing.invoice_id<>p_invoice_id or v_existing.amount<>v_amount or v_existing.payment_method<>p_payment_method then raise exception 'invoice_payment_idempotency_key_reused' using errcode='23505'; end if;
  return v_existing.id;
 end if;
 if v_invoice.status not in ('issued','partially_paid','overdue') then raise exception 'invoice_not_payable' using errcode='55000'; end if;
 if v_invoice.amount_paid+v_amount>v_invoice.total then raise exception 'invoice_payment_exceeds_outstanding_balance' using errcode='23514'; end if;
 select id into v_receivable from public.ledger_accounts where organization_id=v_invoice.organization_id and code='411' and is_active;
 select id into v_account from public.ledger_accounts where organization_id=v_invoice.organization_id and code=case when p_payment_method='cash' or p_payment_method='other' then '571' else '521' end and is_active;
 if v_receivable is null or v_account is null then raise exception 'required_payment_accounts_missing' using errcode='23503'; end if;
 insert into public.payments(id,organization_id,invoice_id,amount,currency_code,payment_method,reference,paid_at,notes,recorded_by)
 values(p_payment_id,v_invoice.organization_id,p_invoice_id,v_amount,v_invoice.currency_code,p_payment_method,p_reference,p_paid_at,p_notes,(select auth.uid()));
 v_new_paid:=v_invoice.amount_paid+v_amount;
 update public.invoices set amount_paid=v_new_paid,status=case when v_new_paid=v_invoice.total then 'paid' else 'partially_paid' end where id=p_invoice_id;
 v_entry_id:=public.post_journal_entry(v_invoice.organization_id,p_paid_at::date,'Règlement facture '||v_invoice.number,
 jsonb_build_array(jsonb_build_object('account_id',v_account,'memo',coalesce(p_reference,v_invoice.number),'debit',v_amount,'credit',0),
                    jsonb_build_object('account_id',v_receivable,'memo',coalesce(p_reference,v_invoice.number),'debit',0,'credit',v_amount)),
 'invoice_payment',p_payment_id);
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
 values(v_invoice.organization_id,(select auth.uid()),'invoice.payment_recorded','payment',p_payment_id,jsonb_build_object('invoice_id',p_invoice_id,'journal_entry_id',v_entry_id,'amount',v_amount));
 return p_payment_id;
end $$;