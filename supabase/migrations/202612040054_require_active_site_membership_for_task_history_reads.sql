drop policy if exists site_task_assignments_read on public.site_task_assignments;
create policy site_task_assignments_read on public.site_task_assignments
for select to authenticated
using (
  public.is_site_member(site_id)
  and (user_id=(select auth.uid()) or public.has_site_permission(site_id,'tasks.manage'))
);
drop policy if exists site_task_assignment_events_read on public.site_task_assignment_events;
create policy site_task_assignment_events_read on public.site_task_assignment_events
for select to authenticated
using (
  public.is_site_member(site_id)
  and (user_id=(select auth.uid()) or public.has_site_permission(site_id,'tasks.manage'))
);
