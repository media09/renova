drop trigger if exists grant_default_site_member_permissions on public.site_members;
drop trigger if exists grant_default_site_member_permissions_on_reactivation on public.site_members;
create trigger grant_default_site_member_permissions
after insert on public.site_members
for each row execute function public.grant_default_site_member_permissions();
create trigger grant_default_site_member_permissions_on_reactivation
after update of status on public.site_members
for each row
when (old.status is distinct from new.status and new.status='active')
execute function public.grant_default_site_member_permissions();
