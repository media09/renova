insert into public.organization_role_permissions(role_key,permission_key) values
 ('owner','documents.confidential.read'),
 ('admin','documents.confidential.read'),
 ('accountant','documents.confidential.read'),
 ('architect','documents.confidential.read'),
 ('engineer','documents.confidential.read'),
 ('contractor','documents.confidential.read'),
 ('project_manager','documents.confidential.read')
on conflict do nothing;

drop policy if exists documents_read_permission on public.documents;
create policy documents_read_permission on public.documents for select to authenticated
using (
  (
    public.has_organization_permission(organization_id,'documents.read')
    or public.has_organization_permission(organization_id,'documents.manage')
    or (site_id is not null and public.has_site_permission(site_id,'documents.read'))
  )
  and (
    not is_confidential
    or public.has_organization_permission(organization_id,'documents.confidential.read')
  )
);

drop policy if exists documents_insert_org on public.documents;
create policy documents_insert_org on public.documents for insert to authenticated
with check (
  public.has_organization_permission(organization_id,'documents.manage')
  and (not is_confidential or public.has_organization_permission(organization_id,'documents.confidential.read'))
  and uploaded_by=(select auth.uid())
);
drop policy if exists documents_update_org on public.documents;
create policy documents_update_org on public.documents for update to authenticated
using (
  public.has_organization_permission(organization_id,'documents.manage')
  and (not is_confidential or public.has_organization_permission(organization_id,'documents.confidential.read'))
)
with check (
  public.has_organization_permission(organization_id,'documents.manage')
  and (not is_confidential or public.has_organization_permission(organization_id,'documents.confidential.read'))
);
drop policy if exists documents_delete_org on public.documents;
create policy documents_delete_org on public.documents for delete to authenticated
using (
  public.has_organization_permission(organization_id,'documents.manage')
  and (not is_confidential or public.has_organization_permission(organization_id,'documents.confidential.read'))
);
