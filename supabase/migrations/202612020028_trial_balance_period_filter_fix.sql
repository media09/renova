create or replace function public.get_trial_balance(p_organization_id uuid,p_start_date date,p_end_date date)
returns table(account_code text,account_name text,debit_total numeric,credit_total numeric,debit_balance numeric,credit_balance numeric)
language plpgsql security definer set search_path=''
as $$
begin
 if (select auth.uid()) is null or not public.has_organization_permission(p_organization_id,'finance.read') then raise exception 'finance_read_permission_required' using errcode='42501'; end if;
 if p_start_date is null or p_end_date is null or p_end_date<p_start_date then raise exception 'financial_period_invalid' using errcode='22023'; end if;
 return query
 select a.code,a.name,coalesce(sum(case when e.id is not null then l.debit else 0 end),0)::numeric(18,2),
  coalesce(sum(case when e.id is not null then l.credit else 0 end),0)::numeric(18,2),
  greatest(coalesce(sum(case when e.id is not null then l.debit-l.credit else 0 end),0),0)::numeric(18,2),
  greatest(coalesce(sum(case when e.id is not null then l.credit-l.debit else 0 end),0),0)::numeric(18,2)
 from public.ledger_accounts a
 left join public.journal_entry_lines l on l.account_id=a.id
 left join public.journal_entries e on e.id=l.entry_id and e.organization_id=p_organization_id and e.status='posted' and e.entry_date between p_start_date and p_end_date
 where a.organization_id=p_organization_id and a.is_active
 group by a.code,a.name order by a.code;
end $$;