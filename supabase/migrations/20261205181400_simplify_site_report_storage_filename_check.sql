-- Match the report-version UUID prefix without LIKE escape ambiguity.
drop policy if exists site_report_storage_insert on storage.objects;
create policy site_report_storage_insert
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'construction-site-reports'
  and (storage.foldername(objects.name))[1] ~* '^[0-9a-f-]{36}$'
  and (storage.foldername(objects.name))[2] ~* '^[0-9a-f-]{36}$'
  and exists (
    select 1
    from public.site_report_versions v
    join public.site_reports r on r.id = v.report_id
    join public.construction_sites s on s.id = r.site_id
    where s.id::text = (storage.foldername(objects.name))[2]
      and s.organization_id::text = (storage.foldername(objects.name))[1]
      and v.status = 'draft'
      and left(split_part(objects.name, '/', 3), 37) = v.id::text || '_'
      and public.has_site_permission(s.id, 'reports.publish')
  )
);
