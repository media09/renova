create table if not exists public.takeoff_sessions (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  project_id uuid references public.projects(id) on delete set null,
  plan_document_id uuid references public.documents(id) on delete set null,
  title text not null check (length(btrim(title)) between 2 and 180),
  description text,
  status text not null default 'draft' check (status in ('draft','in_review','validated','archived')),
  currency_code char(3) not null default 'XAF',
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists public.takeoff_items (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.takeoff_sessions(id) on delete cascade,
  organization_id uuid not null references public.organizations(id) on delete cascade,
  code text,
  category text not null,
  description text not null check (length(btrim(description)) between 2 and 240),
  unit text not null,
  quantity numeric(18,4) not null check (quantity >= 0),
  formula text,
  assumptions text,
  parameters jsonb not null default '{}'::jsonb,
  position integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists public.takeoff_measurements (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.takeoff_sessions(id) on delete cascade,
  item_id uuid references public.takeoff_items(id) on delete set null,
  organization_id uuid not null references public.organizations(id) on delete cascade,
  sheet_label text,
  page_number integer check (page_number is null or page_number > 0),
  measurement_type text not null check (measurement_type in ('length','area','volume','count','perimeter','custom')),
  label text not null,
  raw_value numeric(18,4) not null check (raw_value >= 0),
  unit text not null,
  scale_reference_length_m numeric(18,4),
  scale_reference_pixels numeric(18,4),
  source text not null default 'manual' check (source in ('manual','plan_assisted','automatic')),
  geometry jsonb not null default '{}'::jsonb,
  notes text,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);
create table if not exists public.takeoff_material_requirements (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.takeoff_sessions(id) on delete cascade,
  item_id uuid not null references public.takeoff_items(id) on delete cascade,
  organization_id uuid not null references public.organizations(id) on delete cascade,
  material_id uuid references public.materials(id) on delete set null,
  material_name text not null,
  quantity numeric(18,4) not null check (quantity >= 0),
  unit text not null,
  unit_price_snapshot numeric(18,2) not null default 0 check (unit_price_snapshot >= 0),
  currency_code char(3) not null default 'XAF',
  waste_percent numeric(7,3) not null default 0 check (waste_percent between 0 and 100),
  calculation_basis text,
  created_at timestamptz not null default now()
);
create index if not exists takeoff_sessions_org_updated_idx on public.takeoff_sessions(organization_id, updated_at desc);
create index if not exists takeoff_items_session_position_idx on public.takeoff_items(session_id, position);
create index if not exists takeoff_measurements_session_idx on public.takeoff_measurements(session_id, created_at desc);
create index if not exists takeoff_materials_session_idx on public.takeoff_material_requirements(session_id);
alter table public.takeoff_sessions enable row level security;
alter table public.takeoff_items enable row level security;
alter table public.takeoff_measurements enable row level security;
alter table public.takeoff_material_requirements enable row level security;
create policy takeoff_sessions_read on public.takeoff_sessions for select to authenticated using (has_organization_permission(organization_id,'projects.read') or has_organization_permission(organization_id,'projects.manage'));
create policy takeoff_sessions_insert on public.takeoff_sessions for insert to authenticated with check (created_by=(select auth.uid()) and has_organization_permission(organization_id,'projects.manage'));
create policy takeoff_sessions_update on public.takeoff_sessions for update to authenticated using (has_organization_permission(organization_id,'projects.manage')) with check (has_organization_permission(organization_id,'projects.manage'));
create policy takeoff_sessions_delete on public.takeoff_sessions for delete to authenticated using (has_organization_permission(organization_id,'projects.manage'));
create policy takeoff_items_read on public.takeoff_items for select to authenticated using (has_organization_permission(organization_id,'projects.read') or has_organization_permission(organization_id,'projects.manage'));
create policy takeoff_items_manage on public.takeoff_items for all to authenticated using (has_organization_permission(organization_id,'projects.manage')) with check (has_organization_permission(organization_id,'projects.manage'));
create policy takeoff_measurements_read on public.takeoff_measurements for select to authenticated using (has_organization_permission(organization_id,'projects.read') or has_organization_permission(organization_id,'projects.manage'));
create policy takeoff_measurements_manage on public.takeoff_measurements for all to authenticated using (has_organization_permission(organization_id,'projects.manage')) with check (created_by=(select auth.uid()) and has_organization_permission(organization_id,'projects.manage'));
create policy takeoff_materials_read on public.takeoff_material_requirements for select to authenticated using (has_organization_permission(organization_id,'projects.read') or has_organization_permission(organization_id,'projects.manage'));
create policy takeoff_materials_manage on public.takeoff_material_requirements for all to authenticated using (has_organization_permission(organization_id,'projects.manage')) with check (has_organization_permission(organization_id,'projects.manage'));
grant select,insert,update,delete on public.takeoff_sessions to authenticated;
grant select,insert,update,delete on public.takeoff_items to authenticated;
grant select,insert,update,delete on public.takeoff_measurements to authenticated;
grant select,insert,update,delete on public.takeoff_material_requirements to authenticated;
