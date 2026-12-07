create index if not exists takeoff_sessions_project_org_idx on public.takeoff_sessions(project_id,organization_id);
create index if not exists takeoff_sessions_document_org_idx on public.takeoff_sessions(plan_document_id,organization_id);
create index if not exists takeoff_materials_catalogue_org_idx on public.takeoff_material_requirements(material_id,organization_id);
