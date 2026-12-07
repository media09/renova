alter table public.takeoff_measurements drop constraint takeoff_measurements_item_org_fk;
alter table public.takeoff_measurements add constraint takeoff_measurements_item_org_fk foreign key (item_id, organization_id) references public.takeoff_items(id, organization_id) on delete cascade;
