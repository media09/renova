drop policy if exists employees_hr_read_guard on public.employees;
drop policy if exists work_logs_hr_read_guard on public.work_logs;
drop policy if exists subscriptions_read_org on public.organization_subscriptions;
drop policy if exists documents_confidential_read_guard on public.documents;
drop policy if exists documents_read_permission on public.documents;
create policy documents_read_permission on public.documents for select to authenticated
using (
  (
    public.has_organization_permission(organization_id,'documents.read')
    or public.has_organization_permission(organization_id,'documents.manage')
    or (site_id is not null and public.has_site_permission(site_id,'documents.read'))
  )
  and (
    not is_confidential
    or public.has_organization_permission(organization_id,'documents.manage')
  )
);
