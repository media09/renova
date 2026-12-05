create table if not exists public.ledger_accounts (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  code text not null,
  name text not null,
  account_class text not null check (account_class in ('asset','liability','equity','income','expense')),
  currency_code text not null default 'XAF' check (currency_code ~ '^[A-Z]{3}$'),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (organization_id, code),
  unique (id, organization_id)
);

create table if not exists public.journal_entries (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  entry_number bigint generated always as identity,
  entry_date date not null default current_date,
  description text not null check (length(trim(description)) between 3 and 500),
  source_type text,
  source_id uuid,
  status text not null default 'posted' check (status in ('posted','reversed')),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  unique (organization_id, entry_number),
  unique (id, organization_id)
);

create table if not exists public.journal_entry_lines (
  id uuid primary key default gen_random_uuid(),
  entry_id uuid not null,
  organization_id uuid not null,
  account_id uuid not null,
  memo text,
  debit numeric(18,2) not null default 0 check (debit >= 0),
  credit numeric(18,2) not null default 0 check (credit >= 0),
  created_at timestamptz not null default now(),
  foreign key (entry_id, organization_id) references public.journal_entries(id, organization_id) on delete cascade,
  foreign key (account_id, organization_id) references public.ledger_accounts(id, organization_id),
  check ((debit > 0 and credit = 0) or (credit > 0 and debit = 0))
);

create index if not exists journal_entries_org_date_idx on public.journal_entries(organization_id, entry_date desc);
create index if not exists journal_lines_account_idx on public.journal_entry_lines(account_id, entry_id);
alter table public.ledger_accounts enable row level security;
alter table public.journal_entries enable row level security;
alter table public.journal_entry_lines enable row level security;

create policy ledger_accounts_read on public.ledger_accounts for select to authenticated
  using (public.is_organization_member(organization_id));
create policy journal_entries_read on public.journal_entries for select to authenticated
  using (public.has_organization_permission(organization_id, 'finance.read'));
create policy journal_lines_read on public.journal_entry_lines for select to authenticated
  using (public.has_organization_permission(organization_id, 'finance.read'));
grant select on public.ledger_accounts, public.journal_entries, public.journal_entry_lines to authenticated;

create or replace function public.post_journal_entry(
  p_organization_id uuid,
  p_entry_date date,
  p_description text,
  p_lines jsonb,
  p_source_type text default null,
  p_source_id uuid default null
)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_entry_id uuid;
  v_debits numeric(18,2);
  v_credits numeric(18,2);
  v_line_count integer;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required' using errcode = '42501'; end if;
  if not public.has_organization_permission(p_organization_id, 'finance.manage') then
    raise exception 'finance_permission_required' using errcode = '42501';
  end if;
  if jsonb_typeof(p_lines) <> 'array' then raise exception 'journal_lines_must_be_array' using errcode = '22023'; end if;
  select count(*), coalesce(sum((line->>'debit')::numeric),0), coalesce(sum((line->>'credit')::numeric),0)
    into v_line_count, v_debits, v_credits from jsonb_array_elements(p_lines) line;
  if v_line_count < 2 or v_debits <= 0 or v_debits <> v_credits then
    raise exception 'journal_entry_must_balance' using errcode = '22023';
  end if;
  insert into public.journal_entries(organization_id, entry_date, description, source_type, source_id, created_by)
    values (p_organization_id, p_entry_date, p_description, p_source_type, p_source_id, (select auth.uid()))
    returning id into v_entry_id;
  insert into public.journal_entry_lines(entry_id, organization_id, account_id, memo, debit, credit)
    select v_entry_id, p_organization_id, (line->>'account_id')::uuid, nullif(line->>'memo',''),
      coalesce((line->>'debit')::numeric,0), coalesce((line->>'credit')::numeric,0)
    from jsonb_array_elements(p_lines) line;
  insert into public.audit_logs(organization_id, actor_id, action, entity_type, entity_id, metadata)
    values (p_organization_id, (select auth.uid()), 'journal_entry.posted', 'journal_entry', v_entry_id,
      jsonb_build_object('entry_date', p_entry_date, 'line_count', v_line_count, 'total', v_debits));
  return v_entry_id;
end;
$$;
revoke all on function public.post_journal_entry(uuid,date,text,jsonb,text,uuid) from public;
grant execute on function public.post_journal_entry(uuid,date,text,jsonb,text,uuid) to authenticated;


-- Idempotency for retried source-system postings is added in a later migration.
