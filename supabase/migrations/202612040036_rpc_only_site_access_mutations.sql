drop policy if exists site_member_permissions_manage on public.site_member_permissions;
create policy site_member_permissions_manage on public.site_member_permissions
for all to authenticated using (false) with check (false);

drop policy if exists site_teams_manage on public.site_teams;
create policy site_teams_manage on public.site_teams
for all to authenticated using (false) with check (false);

drop policy if exists site_team_members_manage on public.site_team_members;
create policy site_team_members_manage on public.site_team_members
for all to authenticated using (false) with check (false);
