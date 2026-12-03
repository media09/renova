create or replace function public.validate_site_membership()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.construction_sites s
    where s.id=new.site_id and s.organization_id=new.organization_id
  ) then
    raise exception 'Le membre doit être associé au chantier de la même organisation.' using errcode='23503';
  end if;
  if new.role_key not in (
    'engineer','architect','project_manager','site_supervisor','mason','artisan',
    'contractor','technician','supplier','owner','client','member'
  ) then
    raise exception 'Rôle de chantier invalide.' using errcode='22023';
  end if;
  return new;
end;
$$;
revoke all on function public.validate_site_membership() from public,anon,authenticated;
