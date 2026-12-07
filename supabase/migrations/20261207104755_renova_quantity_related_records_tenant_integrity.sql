alter table public.projects add constraint projects_id_org_unique unique (id, organization_id);
alter table public.documents add constraint documents_id_org_unique unique (id, organization_id);
alter table public.materials add constraint materials_id_org_unique unique (id, organization_id);
alter table public.takeoff_sessions drop constraint if exists takeoff_sessions_project_id_fkey;
alter table public.takeoff_sessions drop constraint if exists takeoff_sessions_plan_document_id_fkey;
alter table public.takeoff_sessions add constraint takeoff_sessions_project_org_fk foreign key (project_id, organization_id) references public.projects(id, organization_id) on delete set null (project_id);
alter table public.takeoff_sessions add constraint takeoff_sessions_document_org_fk foreign key (plan_document_id, organization_id) references public.documents(id, organization_id) on delete set null (plan_document_id);
alter table public.takeoff_material_requirements drop constraint if exists takeoff_material_requirements_material_id_fkey;
alter table public.takeoff_material_requirements add constraint takeoff_materials_catalogue_org_fk foreign key (material_id, organization_id) references public.materials(id, organization_id) on delete set null (material_id);
