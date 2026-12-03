drop policy if exists work_logs_hr_read on public.work_logs;
create policy work_logs_read_permission on public.work_logs for select to authenticated
using (
  public.has_organization_permission(organization_id,'hr.read')
  or public.has_organization_permission(organization_id,'hr.manage')
  or (site_id is not null and public.has_site_permission(site_id,'sites.manage'))
);
