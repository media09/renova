create policy renova_site_docs_delete on storage.objects for delete to authenticated
using(bucket_id='renova-site-documents'
 and (storage.foldername(name))[1] ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
 and (storage.foldername(name))[2] ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
 and exists(select 1 from public.construction_sites s where s.organization_id::text=(storage.foldername(name))[1] and s.id::text=(storage.foldername(name))[2]
  and (public.has_organization_permission(s.organization_id,'documents.manage') or public.has_site_permission(s.id,'reports.publish'))));
create policy renova_org_docs_delete on storage.objects for delete to authenticated
using(bucket_id='renova-org-documents'
 and (storage.foldername(name))[1] ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
 and public.has_organization_permission(((storage.foldername(name))[1])::uuid,'documents.manage'));