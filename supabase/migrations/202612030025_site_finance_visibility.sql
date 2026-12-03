drop policy if exists projects_read_permission on public.projects;
create policy projects_read_permission on public.projects for select to authenticated
using (
  public.has_organization_permission(organization_id,'projects.read')
  or public.has_organization_permission(organization_id,'projects.manage')
  or exists (
    select 1 from public.construction_sites s
    where s.project_id=projects.id and public.has_site_permission(s.id,'finance.read')
  )
);

drop policy if exists expenses_finance_read on public.expenses;
drop policy if exists expenses_finance_read_guard on public.expenses;
create policy expenses_finance_read on public.expenses for select to authenticated
using (
  public.has_organization_permission(organization_id,'finance.read')
  or (site_id is not null and public.has_site_permission(site_id,'finance.read'))
);

drop policy if exists invoices_finance_read on public.invoices;
drop policy if exists invoices_finance_read_guard on public.invoices;
create policy invoices_finance_read on public.invoices for select to authenticated
using (
  public.has_organization_permission(organization_id,'finance.read')
  or exists (
    select 1 from public.construction_sites s
    where s.project_id=invoices.project_id and public.has_site_permission(s.id,'finance.read')
  )
);

drop policy if exists invoice_lines_finance_read on public.invoice_lines;
drop policy if exists invoice_lines_finance_read_guard on public.invoice_lines;
create policy invoice_lines_finance_read on public.invoice_lines for select to authenticated
using (
  public.has_organization_permission(organization_id,'finance.read')
  or exists (
    select 1 from public.invoices i
    join public.construction_sites s on s.project_id=i.project_id
    where i.id=invoice_lines.invoice_id and public.has_site_permission(s.id,'finance.read')
  )
);

drop policy if exists payments_finance_read on public.payments;
drop policy if exists payments_finance_read_guard on public.payments;
create policy payments_finance_read on public.payments for select to authenticated
using (
  public.has_organization_permission(organization_id,'finance.read')
  or exists (
    select 1 from public.invoices i
    join public.construction_sites s on s.project_id=i.project_id
    where i.id=payments.invoice_id and public.has_site_permission(s.id,'finance.read')
  )
);

drop policy if exists quotations_finance_read on public.quotations;
drop policy if exists quotations_finance_read_guard on public.quotations;
create policy quotations_finance_read on public.quotations for select to authenticated
using (
  public.has_organization_permission(organization_id,'finance.read')
  or exists (
    select 1 from public.construction_sites s
    where s.project_id=quotations.project_id and public.has_site_permission(s.id,'finance.read')
  )
);

drop policy if exists quotation_lines_finance_read on public.quotation_lines;
drop policy if exists quotation_lines_finance_read_guard on public.quotation_lines;
create policy quotation_lines_finance_read on public.quotation_lines for select to authenticated
using (
  public.has_organization_permission(organization_id,'finance.read')
  or exists (
    select 1 from public.quotations q
    join public.construction_sites s on s.project_id=q.project_id
    where q.id=quotation_lines.quotation_id and public.has_site_permission(s.id,'finance.read')
  )
);
