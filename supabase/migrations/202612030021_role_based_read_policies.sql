insert into public.organization_role_permissions(role_key,permission_key) values
 ('owner','clients.read'),('owner','documents.read'),('owner','inventory.read'),
 ('admin','clients.read'),('admin','documents.read'),('admin','inventory.read'),
 ('accountant','clients.read'),('accountant','documents.read'),
 ('architect','clients.read'),('architect','documents.read'),
 ('artisan','documents.read'),
 ('contractor','clients.read'),('contractor','documents.read'),('contractor','inventory.read'),
 ('engineer','clients.read'),('engineer','documents.read'),
 ('procurement','clients.read'),('procurement','documents.read'),('procurement','inventory.read'),
 ('project_manager','clients.read'),('project_manager','documents.read'),('project_manager','inventory.read'),
 ('site_supervisor','documents.read'),('site_supervisor','inventory.read'),
 ('supplier','inventory.read'),
 ('technician','documents.read')
on conflict do nothing;

-- Finance data must never be exposed merely because a user belongs to the organization.
drop policy if exists expenses_read_org on public.expenses;
create policy expenses_finance_read on public.expenses for select to authenticated
using (public.has_organization_permission(organization_id,'finance.read'));
drop policy if exists invoice_lines_read_org on public.invoice_lines;
create policy invoice_lines_finance_read on public.invoice_lines for select to authenticated
using (public.has_organization_permission(organization_id,'finance.read'));
drop policy if exists invoices_read_org on public.invoices;
create policy invoices_finance_read on public.invoices for select to authenticated
using (public.has_organization_permission(organization_id,'finance.read'));
drop policy if exists ledger_accounts_read on public.ledger_accounts;
create policy ledger_accounts_finance_read on public.ledger_accounts for select to authenticated
using (public.has_organization_permission(organization_id,'finance.read'));
drop policy if exists payments_read_org on public.payments;
create policy payments_finance_read on public.payments for select to authenticated
using (public.has_organization_permission(organization_id,'finance.read'));
drop policy if exists quotations_read_org on public.quotations;
create policy quotations_finance_read on public.quotations for select to authenticated
using (public.has_organization_permission(organization_id,'finance.read'));
drop policy if exists quotation_lines_read_org on public.quotation_lines;
create policy quotation_lines_finance_read on public.quotation_lines for select to authenticated
using (public.has_organization_permission(organization_id,'finance.read'));

-- Inventory and procurement details are limited to inventory roles.
drop policy if exists materials_read_org on public.materials;
create policy materials_inventory_read on public.materials for select to authenticated
using (public.has_organization_permission(organization_id,'inventory.read')
  or public.has_organization_permission(organization_id,'inventory.manage'));
drop policy if exists purchase_order_lines_read_org on public.purchase_order_lines;
create policy purchase_order_lines_inventory_read on public.purchase_order_lines for select to authenticated
using (public.has_organization_permission(organization_id,'inventory.read')
  or public.has_organization_permission(organization_id,'inventory.manage'));
drop policy if exists purchase_orders_read_org on public.purchase_orders;
create policy purchase_orders_inventory_read on public.purchase_orders for select to authenticated
using (public.has_organization_permission(organization_id,'inventory.read')
  or public.has_organization_permission(organization_id,'inventory.manage'));
drop policy if exists stock_movements_read_org on public.stock_movements;
create policy stock_movements_inventory_read on public.stock_movements for select to authenticated
using (public.has_organization_permission(organization_id,'inventory.read')
  or public.has_organization_permission(organization_id,'inventory.manage'));
drop policy if exists suppliers_read_org on public.suppliers;
create policy suppliers_inventory_read on public.suppliers for select to authenticated
using (public.has_organization_permission(organization_id,'inventory.read')
  or public.has_organization_permission(organization_id,'inventory.manage'));
drop policy if exists warehouses_read_org on public.warehouses;
create policy warehouses_inventory_read on public.warehouses for select to authenticated
using (public.has_organization_permission(organization_id,'inventory.read')
  or public.has_organization_permission(organization_id,'inventory.manage'));

-- HR records are not visible to every organization member.
drop policy if exists employees_read_org on public.employees;
create policy employees_hr_read on public.employees for select to authenticated
using (public.has_organization_permission(organization_id,'hr.read')
  or public.has_organization_permission(organization_id,'hr.manage'));
drop policy if exists work_logs_read_org on public.work_logs;
create policy work_logs_hr_read on public.work_logs for select to authenticated
using (public.has_organization_permission(organization_id,'hr.read')
  or public.has_organization_permission(organization_id,'hr.manage'));

-- Client CRM, projects, sites and documents use explicit functional permissions.
drop policy if exists clients_org_read on public.clients;
create policy clients_read_permission on public.clients for select to authenticated
using (public.has_organization_permission(organization_id,'clients.read')
  or public.has_organization_permission(organization_id,'projects.manage'));
drop policy if exists projects_org_read on public.projects;
create policy projects_read_permission on public.projects for select to authenticated
using (public.has_organization_permission(organization_id,'projects.read')
  or public.has_organization_permission(organization_id,'projects.manage'));
drop policy if exists sites_read_org_or_site_member on public.construction_sites;
create policy sites_read_permission on public.construction_sites for select to authenticated
using (public.has_organization_permission(organization_id,'sites.read')
  or public.has_organization_permission(organization_id,'sites.manage')
  or public.is_site_member(id));
drop policy if exists milestones_read_site on public.site_milestones;
create policy milestones_read_permission on public.site_milestones for select to authenticated
using (public.has_organization_permission(organization_id,'sites.read')
  or public.has_organization_permission(organization_id,'sites.manage')
  or public.is_site_member(site_id));
drop policy if exists site_tasks_read on public.site_tasks;
create policy site_tasks_read_permission on public.site_tasks for select to authenticated
using (public.has_organization_permission(organization_id,'sites.read')
  or public.has_organization_permission(organization_id,'sites.manage')
  or public.is_site_member(site_id));
drop policy if exists reports_read_site on public.site_reports;
create policy reports_read_permission on public.site_reports for select to authenticated
using (public.has_organization_permission(organization_id,'sites.read')
  or public.has_organization_permission(organization_id,'sites.manage')
  or public.is_site_member(site_id));
drop policy if exists observations_read_site on public.site_observations;
create policy observations_read_permission on public.site_observations for select to authenticated
using (
  exists (
    select 1 from public.site_report_versions v
    join public.site_reports r on r.id=v.report_id
    where v.id=site_observations.report_version_id
      and (
        public.has_organization_permission(r.organization_id,'sites.read')
        or public.has_organization_permission(r.organization_id,'sites.manage')
        or (v.status='published' and public.is_site_member(r.site_id))
      )
  )
);
drop policy if exists documents_read_scoped on public.documents;
create policy documents_read_permission on public.documents for select to authenticated
using (
  public.has_organization_permission(organization_id,'documents.read')
  or public.has_organization_permission(organization_id,'documents.manage')
  or (site_id is not null and public.has_site_permission(site_id,'documents.read'))
);

drop policy if exists organization_subscriptions_read_org on public.organization_subscriptions;
create policy organization_subscriptions_manage_read on public.organization_subscriptions for select to authenticated
using (public.has_organization_permission(organization_id,'organization.manage'));
