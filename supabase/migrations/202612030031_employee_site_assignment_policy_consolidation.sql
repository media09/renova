drop policy if exists employee_site_assignments_write on public.employee_site_assignments;

drop policy if exists employee_site_assignments_insert on public.employee_site_assignments;
create policy employee_site_assignments_insert
on public.employee_site_assignments for insert to authenticated
with check (public.has_organization_permission(organization_id, 'members.manage'));

drop policy if exists employee_site_assignments_update on public.employee_site_assignments;
create policy employee_site_assignments_update
on public.employee_site_assignments for update to authenticated
using (public.has_organization_permission(organization_id, 'members.manage'))
with check (public.has_organization_permission(organization_id, 'members.manage'));

drop policy if exists employee_site_assignments_delete on public.employee_site_assignments;
create policy employee_site_assignments_delete
on public.employee_site_assignments for delete to authenticated
using (public.has_organization_permission(organization_id, 'members.manage'));