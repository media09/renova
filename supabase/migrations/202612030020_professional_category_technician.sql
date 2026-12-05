alter table public.profiles drop constraint if exists profiles_professional_category_check;
alter table public.profiles add constraint profiles_professional_category_check
check (professional_category in ('engineer','architect','mason','artisan','contractor','company','site_manager','project_manager','supplier','technician','owner','other'));
