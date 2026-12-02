drop policy if exists renova_org_docs_read on storage.objects;
drop policy if exists renova_org_docs_insert on storage.objects;
create policy renova_org_docs_read on storage.objects for select to authenticated
using(bucket_id='renova-org-documents' and (storage.foldername(name))[1] ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
 and public.has_organization_permission(((storage.foldername(name))[1])::uuid,'documents.manage'));
create policy renova_org_docs_insert on storage.objects for insert to authenticated
with check(bucket_id='renova-org-documents' and (storage.foldername(name))[1] ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
 and public.has_organization_permission(((storage.foldername(name))[1])::uuid,'documents.manage'));