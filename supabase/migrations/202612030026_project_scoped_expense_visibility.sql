drop policy if exists expenses_finance_read on public.expenses;
create policy expenses_finance_read on public.expenses for select to authenticated
using (
  public.has_organization_permission(organization_id,'finance.read')
  or (site_id is not null and public.has_site_permission(site_id,'finance.read'))
  or exists (
    select 1 from public.construction_sites s
    where s.project_id=expenses.project_id and public.has_site_permission(s.id,'finance.read')
  )
);
