create index if not exists takeoff_items_org_idx on public.takeoff_items(organization_id);
create index if not exists takeoff_materials_item_org_idx on public.takeoff_material_requirements(item_id,organization_id);
create index if not exists takeoff_materials_session_org_idx on public.takeoff_material_requirements(session_id,organization_id);
create index if not exists takeoff_measurements_item_org_idx on public.takeoff_measurements(item_id,organization_id);
create index if not exists takeoff_measurements_session_org_idx on public.takeoff_measurements(session_id,organization_id);
