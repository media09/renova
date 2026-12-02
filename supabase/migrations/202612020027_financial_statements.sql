create function public.get_trial_balance(p_organization_id uuid,p_start_date date,p_end_date date)
returns table(account_code text,account_name text,debit_total numeric,credit_total numeric,debit_balance numeric,credit_balance numeric)
language plpgsql security definer set search_path=''
as $$
begin
 if (select auth.uid()) is null or not public.has_organization_permission(p_organization_id,'finance.read') then raise exception 'finance_read_permission_required' using errcode='42501'; end if;
 if p_start_date is null or p_end_date is null or p_end_date<p_start_date then raise exception 'financial_period_invalid' using errcode='22023'; end if;
 return query
 select a.code,a.name,coalesce(sum(l.debit),0)::numeric(18,2),coalesce(sum(l.credit),0)::numeric(18,2),
  greatest(coalesce(sum(l.debit-l.credit),0),0)::numeric(18,2),
  greatest(coalesce(sum(l.credit-l.debit),0),0)::numeric(18,2)
 from public.ledger_accounts a
 left join public.journal_entry_lines l on l.account_id=a.id
 left join public.journal_entries e on e.id=l.entry_id and e.status='posted' and e.entry_date between p_start_date and p_end_date
 where a.organization_id=p_organization_id and a.is_active
 group by a.code,a.name order by a.code;
end $$;

create function public.get_income_statement(p_organization_id uuid,p_start_date date,p_end_date date)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_income numeric(18,2);v_expenses numeric(18,2);
begin
 if (select auth.uid()) is null or not public.has_organization_permission(p_organization_id,'finance.read') then raise exception 'finance_read_permission_required' using errcode='42501'; end if;
 if p_start_date is null or p_end_date is null or p_end_date<p_start_date then raise exception 'financial_period_invalid' using errcode='22023'; end if;
 select coalesce(sum(case when a.account_class='income' then l.credit-l.debit else 0 end),0),
        coalesce(sum(case when a.account_class='expense' then l.debit-l.credit else 0 end),0)
 into v_income,v_expenses
 from public.journal_entry_lines l join public.journal_entries e on e.id=l.entry_id
 join public.ledger_accounts a on a.id=l.account_id
 where e.organization_id=p_organization_id and e.status='posted' and e.entry_date between p_start_date and p_end_date;
 return jsonb_build_object('period_start',p_start_date,'period_end',p_end_date,'income',v_income,'expenses',v_expenses,'net_result',v_income-v_expenses,'currency_code','XAF');
end $$;

create function public.get_balance_sheet(p_organization_id uuid,p_end_date date)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_assets numeric(18,2);v_liabilities numeric(18,2);v_equity numeric(18,2);v_income numeric(18,2);v_expenses numeric(18,2);v_result numeric(18,2);
begin
 if (select auth.uid()) is null or not public.has_organization_permission(p_organization_id,'finance.read') then raise exception 'finance_read_permission_required' using errcode='42501'; end if;
 if p_end_date is null then raise exception 'balance_sheet_date_required' using errcode='22023'; end if;
 select coalesce(sum(case when a.account_class='asset' then l.debit-l.credit else 0 end),0),
        coalesce(sum(case when a.account_class='liability' then l.credit-l.debit else 0 end),0),
        coalesce(sum(case when a.account_class='equity' then l.credit-l.debit else 0 end),0),
        coalesce(sum(case when a.account_class='income' then l.credit-l.debit else 0 end),0),
        coalesce(sum(case when a.account_class='expense' then l.debit-l.credit else 0 end),0)
 into v_assets,v_liabilities,v_equity,v_income,v_expenses
 from public.journal_entry_lines l join public.journal_entries e on e.id=l.entry_id
 join public.ledger_accounts a on a.id=l.account_id
 where e.organization_id=p_organization_id and e.status='posted' and e.entry_date<=p_end_date;
 v_result:=v_income-v_expenses;
 return jsonb_build_object('as_of',p_end_date,'assets',v_assets,'liabilities',v_liabilities,'equity',v_equity+v_result,'current_result',v_result,'total_liabilities_and_equity',v_liabilities+v_equity+v_result,'difference',v_assets-(v_liabilities+v_equity+v_result),'currency_code','XAF');
end $$;

create function public.get_cash_flow(p_organization_id uuid,p_start_date date,p_end_date date)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_inflows numeric(18,2);v_outflows numeric(18,2);
begin
 if (select auth.uid()) is null or not public.has_organization_permission(p_organization_id,'finance.read') then raise exception 'finance_read_permission_required' using errcode='42501'; end if;
 if p_start_date is null or p_end_date is null or p_end_date<p_start_date then raise exception 'financial_period_invalid' using errcode='22023'; end if;
 select coalesce(sum(case when l.debit>0 then l.debit else 0 end),0),
        coalesce(sum(case when l.credit>0 then l.credit else 0 end),0)
 into v_inflows,v_outflows
 from public.journal_entry_lines l join public.journal_entries e on e.id=l.entry_id
 join public.ledger_accounts a on a.id=l.account_id
 where e.organization_id=p_organization_id and e.status='posted' and e.entry_date between p_start_date and p_end_date
 and a.code in ('521','571');
 return jsonb_build_object('period_start',p_start_date,'period_end',p_end_date,'cash_inflows',v_inflows,'cash_outflows',v_outflows,'net_change',v_inflows-v_outflows,'currency_code','XAF');
end $$;

revoke all on function public.get_trial_balance(uuid,date,date) from public,anon;
revoke all on function public.get_income_statement(uuid,date,date) from public,anon;
revoke all on function public.get_balance_sheet(uuid,date) from public,anon;
revoke all on function public.get_cash_flow(uuid,date,date) from public,anon;
grant execute on function public.get_trial_balance(uuid,date,date) to authenticated;
grant execute on function public.get_income_statement(uuid,date,date) to authenticated;
grant execute on function public.get_balance_sheet(uuid,date) to authenticated;
grant execute on function public.get_cash_flow(uuid,date,date) to authenticated;
