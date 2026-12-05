drop policy if exists site_members_read on public.site_members;
create policy site_members_read on public.site_members
for select to authenticated
using (
  user_id=(select auth.uid())
  or public.can_manage_site_members(site_id)
  or public.has_site_permission(site_id,'members.read')
  or public.has_site_permission(site_id,'tasks.manage')
  or public.has_site_permission(site_id,'teams.manage')
);

drop policy if exists site_members_insert on public.site_members;
create policy site_members_insert on public.site_members
for insert to authenticated with check (false);
drop policy if exists site_members_update on public.site_members;
create policy site_members_update on public.site_members
for update to authenticated using (false) with check (false);
drop policy if exists site_members_delete on public.site_members;
create policy site_members_delete on public.site_members
for delete to authenticated using (false);

drop policy if exists site_invitations_create_manage on public.site_invitations;
create policy site_invitations_create_manage on public.site_invitations
for insert to authenticated with check (false);
drop policy if exists site_invitations_read_manage on public.site_invitations;
create policy site_invitations_read_manage on public.site_invitations
for select to authenticated using (public.can_manage_site_members(site_id));
drop policy if exists site_invitations_revoke_manage on public.site_invitations;
create policy site_invitations_revoke_manage on public.site_invitations
for update to authenticated using (false) with check (false);

drop policy if exists milestones_read_permission on public.site_milestones;
create policy milestones_read_permission on public.site_milestones
for select to authenticated using (public.is_site_member(site_id));

drop policy if exists reports_read_permission on public.site_reports;
create policy reports_read_permission on public.site_reports
for select to authenticated using (public.is_site_member(site_id));

drop policy if exists site_tasks_read_permission on public.site_tasks;
create policy site_tasks_read_permission on public.site_tasks
for select to authenticated using (public.is_site_member(site_id));

drop policy if exists observations_read_permission on public.site_observations;
create policy observations_read_permission on public.site_observations
for select to authenticated using (
  exists(
    select 1 from public.site_report_versions v
    join public.site_reports r on r.id=v.report_id
    where v.id=site_observations.report_version_id
      and v.status='published'
      and public.is_site_member(r.site_id)
  )
);

drop policy if exists site_conversations_create on public.site_conversations;
create policy site_conversations_create on public.site_conversations
for insert to authenticated with check (false);

drop policy if exists site_tasks_delete on public.site_tasks;
create policy site_tasks_delete on public.site_tasks
for delete to authenticated using (false);
