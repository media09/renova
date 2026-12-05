create table if not exists public.professional_workbench_records (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  module_key text not null check (module_key in (
    'academy','materials_lab','simulator','plan_intelligence','challenge','career'
  )),
  title text not null check (length(trim(title)) between 2 and 180),
  description text not null default '',
  input_values jsonb not null default '{}'::jsonb
    check (jsonb_typeof(input_values) = 'object'),
  result_text text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists professional_workbench_records_user_created_idx
  on public.professional_workbench_records (user_id, created_at desc);
create index if not exists professional_workbench_records_user_module_idx
  on public.professional_workbench_records (user_id, module_key, created_at desc);

alter table public.professional_workbench_records enable row level security;

drop policy if exists professional_workbench_records_select_own
  on public.professional_workbench_records;
create policy professional_workbench_records_select_own
  on public.professional_workbench_records for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists professional_workbench_records_insert_own
  on public.professional_workbench_records;
create policy professional_workbench_records_insert_own
  on public.professional_workbench_records for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists professional_workbench_records_update_own
  on public.professional_workbench_records;
create policy professional_workbench_records_update_own
  on public.professional_workbench_records for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists professional_workbench_records_delete_own
  on public.professional_workbench_records;
create policy professional_workbench_records_delete_own
  on public.professional_workbench_records for delete to authenticated
  using ((select auth.uid()) = user_id);

revoke all on public.professional_workbench_records from public, anon;
grant select, insert, update, delete on public.professional_workbench_records to authenticated;
