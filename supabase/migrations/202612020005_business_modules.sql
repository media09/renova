-- Business modules: suppliers, stock, commercial documents, HR, costs and notifications.
create table public.suppliers (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
 name text not null, email text, phone text, address text, city text, tax_id text, notes text,
 is_active boolean not null default true, created_by uuid not null references auth.users(id),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(), unique(id,organization_id)
);
create table public.materials (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
 sku text, name text not null, description text, category text, unit text not null default 'unité',
 default_unit_price numeric(18,2) not null default 0 check(default_unit_price>=0),
 currency_code char(3) not null default 'XAF', is_active boolean not null default true,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 unique(id,organization_id), unique(organization_id,sku)
);
create table public.warehouses (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
 name text not null, address text, site_id uuid, created_at timestamptz not null default now(),
 unique(id,organization_id), foreign key(site_id,organization_id) references public.construction_sites(id,organization_id)
);
create table public.stock_movements (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null, material_id uuid not null, warehouse_id uuid not null,
 site_id uuid, movement_type text not null check(movement_type in ('receipt','issue','transfer_in','transfer_out','adjustment')),
 quantity numeric(18,3) not null check(quantity>0), unit_cost numeric(18,2) check(unit_cost is null or unit_cost>=0),
 reference text, notes text, moved_at timestamptz not null default now(), created_by uuid not null references auth.users(id),
 foreign key(material_id,organization_id) references public.materials(id,organization_id),
 foreign key(warehouse_id,organization_id) references public.warehouses(id,organization_id),
 foreign key(site_id,organization_id) references public.construction_sites(id,organization_id)
);
create index stock_movements_org_material_date_idx on public.stock_movements(organization_id,material_id,moved_at desc);
create table public.quotations (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
 project_id uuid, client_id uuid, number text not null, status text not null default 'draft' check(status in ('draft','sent','accepted','rejected','expired','converted')),
 issue_date date not null default current_date, valid_until date, currency_code char(3) not null default 'XAF',
 subtotal numeric(18,2) not null default 0 check(subtotal>=0), tax_total numeric(18,2) not null default 0 check(tax_total>=0),
 discount_total numeric(18,2) not null default 0 check(discount_total>=0), total numeric(18,2) not null default 0 check(total>=0),
 notes text, created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 unique(id,organization_id), unique(organization_id,number),
 foreign key(project_id,organization_id) references public.projects(id,organization_id),
 foreign key(client_id,organization_id) references public.clients(id,organization_id),
 check(valid_until is null or valid_until>=issue_date)
);
create table public.quotation_lines (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null, quotation_id uuid not null,
 position integer not null default 0, description text not null, unit text not null default 'unité',
 quantity numeric(18,3) not null check(quantity>0), unit_price numeric(18,2) not null check(unit_price>=0),
 discount_percent numeric(5,2) not null default 0 check(discount_percent between 0 and 100), line_total numeric(18,2) not null check(line_total>=0),
 foreign key(quotation_id,organization_id) references public.quotations(id,organization_id) on delete cascade
);
create table public.invoices (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
 quotation_id uuid, project_id uuid, client_id uuid, number text not null,
 status text not null default 'draft' check(status in ('draft','issued','partially_paid','paid','overdue','cancelled')),
 issue_date date not null default current_date, due_date date, currency_code char(3) not null default 'XAF',
 subtotal numeric(18,2) not null default 0 check(subtotal>=0), tax_total numeric(18,2) not null default 0 check(tax_total>=0),
 total numeric(18,2) not null default 0 check(total>=0), amount_paid numeric(18,2) not null default 0 check(amount_paid>=0 and amount_paid<=total),
 notes text, created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 unique(id,organization_id), unique(organization_id,number),
 foreign key(quotation_id,organization_id) references public.quotations(id,organization_id),
 foreign key(project_id,organization_id) references public.projects(id,organization_id),
 foreign key(client_id,organization_id) references public.clients(id,organization_id),
 check(due_date is null or due_date>=issue_date)
);
create table public.invoice_lines (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null, invoice_id uuid not null,
 position integer not null default 0, description text not null, unit text not null default 'unité',
 quantity numeric(18,3) not null check(quantity>0), unit_price numeric(18,2) not null check(unit_price>=0), line_total numeric(18,2) not null check(line_total>=0),
 foreign key(invoice_id,organization_id) references public.invoices(id,organization_id) on delete cascade
);
create table public.payments (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
 invoice_id uuid, amount numeric(18,2) not null check(amount>0), currency_code char(3) not null default 'XAF',
 payment_method text not null check(payment_method in ('cash','bank_transfer','mobile_money','cheque','card','other')),
 reference text, paid_at timestamptz not null default now(), notes text, recorded_by uuid not null references auth.users(id), created_at timestamptz not null default now(),
 foreign key(invoice_id,organization_id) references public.invoices(id,organization_id)
);
create table public.purchase_orders (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
 supplier_id uuid, site_id uuid, number text not null, status text not null default 'draft' check(status in ('draft','submitted','approved','partially_received','received','cancelled')),
 order_date date not null default current_date, expected_date date, currency_code char(3) not null default 'XAF',
 total numeric(18,2) not null default 0 check(total>=0), notes text, created_by uuid not null references auth.users(id), created_at timestamptz not null default now(),
 unique(id,organization_id), unique(organization_id,number),
 foreign key(supplier_id,organization_id) references public.suppliers(id,organization_id),
 foreign key(site_id,organization_id) references public.construction_sites(id,organization_id)
);
create table public.purchase_order_lines (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null, purchase_order_id uuid not null, material_id uuid,
 description text not null, unit text not null default 'unité', quantity numeric(18,3) not null check(quantity>0),
 received_quantity numeric(18,3) not null default 0 check(received_quantity>=0 and received_quantity<=quantity), unit_price numeric(18,2) not null check(unit_price>=0),
 foreign key(purchase_order_id,organization_id) references public.purchase_orders(id,organization_id) on delete cascade,
 foreign key(material_id,organization_id) references public.materials(id,organization_id)
);
create table public.expenses (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
 project_id uuid, site_id uuid, category text not null, description text not null, amount numeric(18,2) not null check(amount>0),
 currency_code char(3) not null default 'XAF', expense_date date not null default current_date, receipt_path text,
 status text not null default 'recorded' check(status in ('draft','recorded','reimbursed','cancelled')),
 recorded_by uuid not null references auth.users(id), created_at timestamptz not null default now(),
 foreign key(project_id,organization_id) references public.projects(id,organization_id),
 foreign key(site_id,organization_id) references public.construction_sites(id,organization_id)
);
create table public.employees (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
 user_id uuid references auth.users(id) on delete set null, employee_number text, full_name text not null, phone text, email text, job_title text,
 employment_status text not null default 'active' check(employment_status in ('active','inactive','suspended')),
 hire_date date, base_salary numeric(18,2) check(base_salary is null or base_salary>=0), currency_code char(3) not null default 'XAF',
 private_notes text, created_at timestamptz not null default now(), unique(id,organization_id), unique(organization_id,employee_number)
);
create table public.work_logs (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null, employee_id uuid not null, site_id uuid,
 work_date date not null default current_date, hours numeric(6,2) not null check(hours>0 and hours<=24), task_description text,
 approved_by uuid references auth.users(id), created_by uuid not null references auth.users(id), created_at timestamptz not null default now(),
 foreign key(employee_id,organization_id) references public.employees(id,organization_id) on delete cascade,
 foreign key(site_id,organization_id) references public.construction_sites(id,organization_id)
);
create table public.documents (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
 project_id uuid, site_id uuid, title text not null, category text not null default 'general', storage_path text not null, mime_type text,
 file_size bigint check(file_size is null or file_size>=0), version_number integer not null default 1 check(version_number>0),
 is_confidential boolean not null default false, uploaded_by uuid not null references auth.users(id), created_at timestamptz not null default now(),
 foreign key(project_id,organization_id) references public.projects(id,organization_id),
 foreign key(site_id,organization_id) references public.construction_sites(id,organization_id)
);
create table public.user_notifications (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
 organization_id uuid references public.organizations(id) on delete cascade, category text not null, title text not null, body text not null,
 payload jsonb not null default '{}'::jsonb, read_at timestamptz, created_at timestamptz not null default now()
);
create index user_notifications_user_date_idx on public.user_notifications(user_id,created_at desc);
create table public.organization_subscriptions (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null unique references public.organizations(id) on delete cascade,
 plan_key text not null default 'starter' check(plan_key in ('starter','professional','business','enterprise')),
 status text not null default 'trial' check(status in ('trial','active','past_due','cancelled','expired')),
 started_at timestamptz not null default now(), ends_at timestamptz, metadata jsonb not null default '{}'::jsonb
);
create function public.seed_organization_chart() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.ledger_accounts(organization_id,code,name,account_class) values
 (new.id,'521','Banques','asset'),(new.id,'571','Caisse','asset'),(new.id,'411','Clients','asset'),
 (new.id,'401','Fournisseurs','liability'),(new.id,'101','Capital','equity'),
 (new.id,'701','Ventes et prestations','income'),(new.id,'601','Achats de matériaux','expense'),
 (new.id,'61','Services extérieurs','expense'),(new.id,'66','Charges de personnel','expense')
 on conflict(organization_id,code) do nothing;
 return new;
end $$;
create trigger seed_organization_chart_after_insert after insert on public.organizations for each row execute function public.seed_organization_chart();
do $$
declare t text; perm text;
begin
 foreach t in array array['suppliers','materials','warehouses','stock_movements','quotations','quotation_lines','invoices','invoice_lines','payments','purchase_orders','purchase_order_lines','expenses','employees','work_logs','documents'] loop
  perm:=case when t in ('payments','expenses','invoices','invoice_lines','quotations','quotation_lines') then 'finance.manage'
   when t in ('suppliers','materials','warehouses','stock_movements','purchase_orders','purchase_order_lines') then 'inventory.manage'
   when t in ('employees','work_logs') then 'members.manage' else 'documents.manage' end;
  execute format('alter table public.%I enable row level security',t);
  execute format('create policy %I on public.%I for select to authenticated using (public.is_organization_member(organization_id))',t||'_read_org',t);
  execute format('create policy %I on public.%I for all to authenticated using (public.has_organization_permission(organization_id,%L)) with check (public.has_organization_permission(organization_id,%L))',t||'_manage_org',t,perm,perm);
  execute format('grant select,insert,update,delete on public.%I to authenticated',t);
 end loop;
end $$;
alter table public.user_notifications enable row level security;
create policy user_notifications_read_self on public.user_notifications for select to authenticated using(user_id=(select auth.uid()));
create policy user_notifications_update_self on public.user_notifications for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
grant select,update on public.user_notifications to authenticated;
alter table public.organization_subscriptions enable row level security;
create policy subscriptions_read_org on public.organization_subscriptions for select to authenticated using(public.is_organization_member(organization_id));
grant select on public.organization_subscriptions to authenticated;
create policy ledger_accounts_manage on public.ledger_accounts for all to authenticated using(public.has_organization_permission(organization_id,'finance.manage')) with check(public.has_organization_permission(organization_id,'finance.manage'));
grant insert,update,delete on public.ledger_accounts to authenticated;
revoke all on function public.seed_organization_chart() from public,anon,authenticated;
