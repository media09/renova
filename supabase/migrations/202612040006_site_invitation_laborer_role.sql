alter table public.site_invitations drop constraint if exists site_invitations_role_key_check;
alter table public.site_invitations add constraint site_invitations_role_key_check
  check (role_key in ('engineer','architect','project_manager','site_supervisor','mason','artisan',
    'contractor','technician','supplier','owner','client','member','laborer'));
