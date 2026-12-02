alter table public.warehouses drop constraint if exists warehouses_site_id_organization_id_fkey;
alter table public.warehouses add constraint warehouses_site_id_organization_id_fkey
foreign key(site_id,organization_id) references public.construction_sites(id,organization_id) on delete restrict;