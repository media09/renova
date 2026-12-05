-- Keep report-photo access aligned with published site reports, not the separate documents permission.
drop policy if exists report_media_read_site on public.site_report_media;
create policy report_media_read_site
on public.site_report_media
for select
to authenticated
using (
  exists (
    select 1
    from public.site_report_versions v
    join public.site_reports r on r.id = v.report_id
    where v.id = site_report_media.report_version_id
      and (
        (v.status = 'published' and public.is_site_member(r.site_id))
        or public.has_site_permission(r.site_id, 'reports.publish')
      )
  )
);

-- Correct the outer storage.objects path reference and bind reads to a visible report version.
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
      and split_part(objects.name, '/', 3) like v.id::text || '\\_%' escape '\\'
      and public.has_site_permission(s.id, 'reports.publish')
  )
);

drop policy if exists site_report_storage_read on storage.objects;
create policy site_report_storage_read
on storage.objects
for select
to authenticated
using (
  bucket_id = 'construction-site-reports'
  and exists (
    select 1
    from public.site_report_media m
    join public.site_report_versions v on v.id = m.report_version_id
    join public.site_reports r on r.id = v.report_id
    where m.storage_path = objects.name
      and (
        (v.status = 'published' and public.is_site_member(r.site_id))
        or public.has_site_permission(r.site_id, 'reports.publish')
      )
  )
);
