drop policy if exists site_members_read on public.site_members;
create policy site_members_read on public.site_members
for select to authenticated
using (
  user_id=(select auth.uid())
  or has_organization_permission(organization_id,'members.read')
  or public.can_manage_site_members(site_id)
  or public.has_site_permission(site_id,'members.read')
  or public.has_site_permission(site_id,'tasks.manage')
  or public.has_site_permission(site_id,'teams.manage')
);
