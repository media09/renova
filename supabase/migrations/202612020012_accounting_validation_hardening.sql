create or replace function public.post_journal_entry(
 p_organization_id uuid,p_entry_date date,p_description text,p_lines jsonb,
 p_source_type text default null,p_source_id uuid default null
) returns uuid language plpgsql security definer set search_path=''
as $$
declare v_entry_id uuid; v_debits numeric(18,2); v_credits numeric(18,2); v_line_count integer; v_account_count integer;
begin
 if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
 if not public.has_organization_permission(p_organization_id,'finance.manage') then raise exception 'finance_permission_required' using errcode='42501'; end if;
 if length(trim(coalesce(p_description,'')))<3 then raise exception 'journal_description_required' using errcode='22023'; end if;
 if jsonb_typeof(p_lines)<>'array' then raise exception 'journal_lines_must_be_array' using errcode='22023'; end if;
 if exists(
  select 1 from jsonb_array_elements(p_lines) line
  where coalesce((line->>'debit')::numeric,0) in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric)
     or coalesce((line->>'credit')::numeric,0) in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric)
 ) then raise exception 'journal_amounts_must_be_finite' using errcode='22023'; end if;
 if exists(
  select 1 from jsonb_array_elements(p_lines) line
  left join public.ledger_accounts a on a.id=(line->>'account_id')::uuid and a.organization_id=p_organization_id
  where a.id is null or not a.is_active
 ) then raise exception 'journal_account_invalid_or_inactive' using errcode='22023'; end if;
 select count(*),count(distinct line->>'account_id'),
        coalesce(sum((line->>'debit')::numeric),0),coalesce(sum((line->>'credit')::numeric),0)
 into v_line_count,v_account_count,v_debits,v_credits from jsonb_array_elements(p_lines) line;
 if v_line_count<2 or v_account_count<2 or v_debits<=0 or v_debits<>v_credits then
  raise exception 'journal_entry_must_balance_on_distinct_accounts' using errcode='22023';
 end if;
 if p_source_type is not null and p_source_id is not null then
  select id into v_entry_id from public.journal_entries where organization_id=p_organization_id and source_type=p_source_type and source_id=p_source_id;
  if v_entry_id is not null then return v_entry_id; end if;
 end if;
 insert into public.journal_entries(organization_id,entry_date,description,source_type,source_id,created_by)
 values(p_organization_id,p_entry_date,p_description,p_source_type,p_source_id,(select auth.uid()))
 on conflict(organization_id,source_type,source_id) where source_type is not null and source_id is not null
 do nothing returning id into v_entry_id;
 if v_entry_id is null then
  select id into v_entry_id from public.journal_entries where organization_id=p_organization_id and source_type=p_source_type and source_id=p_source_id;
  return v_entry_id;
 end if;
 insert into public.journal_entry_lines(entry_id,organization_id,account_id,memo,debit,credit)
 select v_entry_id,p_organization_id,(line->>'account_id')::uuid,nullif(line->>'memo',''),
 coalesce((line->>'debit')::numeric,0),coalesce((line->>'credit')::numeric,0) from jsonb_array_elements(p_lines) line;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
 values(p_organization_id,(select auth.uid()),'journal_entry.posted','journal_entry',v_entry_id,
 jsonb_build_object('entry_date',p_entry_date,'line_count',v_line_count,'total',v_debits));
 return v_entry_id;
end $$;
revoke all on function public.post_journal_entry(uuid,date,text,jsonb,text,uuid) from public,anon;
grant execute on function public.post_journal_entry(uuid,date,text,jsonb,text,uuid) to authenticated;