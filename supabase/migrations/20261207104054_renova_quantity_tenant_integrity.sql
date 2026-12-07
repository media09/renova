alter table public.takeoff_sessions add constraint takeoff_sessions_id_org_unique unique (id, organization_id);
alter table public.takeoff_items add constraint takeoff_items_id_org_unique unique (id, organization_id);
alter table public.takeoff_items add constraint takeoff_items_session_org_fk foreign key (session_id, organization_id) references public.takeoff_sessions(id, organization_id) on delete cascade;
alter table public.takeoff_measurements add constraint takeoff_measurements_session_org_fk foreign key (session_id, organization_id) references public.takeoff_sessions(id, organization_id) on delete cascade;
alter table public.takeoff_measurements add constraint takeoff_measurements_item_org_fk foreign key (item_id, organization_id) references public.takeoff_items(id, organization_id) on delete cascade;
alter table public.takeoff_material_requirements add constraint takeoff_material_session_org_fk foreign key (session_id, organization_id) references public.takeoff_sessions(id, organization_id) on delete cascade;
alter table public.takeoff_material_requirements add constraint takeoff_material_item_org_fk foreign key (item_id, organization_id) references public.takeoff_items(id, organization_id) on delete cascade;
