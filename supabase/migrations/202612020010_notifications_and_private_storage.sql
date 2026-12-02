-- Notification delivery preferences, push-device registration and private document storage.
create table public.user_notification_preferences (
 user_id uuid not null references auth.users(id) on delete cascade,
 category text not null,
 in_app_enabled boolean not null default true,
 push_enabled boolean not null default true,
 updated_at timestamptz not null default now(),
 primary key(user_id,category)
);
alter table public.user_notification_preferences enable row level security;
create policy notification_preferences_read_self on public.user_notification_preferences for select to authenticated using(user_id=(select auth.uid()));
create policy notification_preferences_insert_self on public.user_notification_preferences for insert to authenticated with check(user_id=(select auth.uid()));
create policy notification_preferences_update_self on public.user_notification_preferences for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
create policy notification_preferences_delete_self on public.user_notification_preferences for delete to authenticated using(user_id=(select auth.uid()));
grant select,insert,update,delete on public.user_notification_preferences to authenticated;

create table public.device_push_tokens (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 token text not null unique,
 platform text not null check(platform in ('android','ios','web')),
 device_label text,
 is_active boolean not null default true,
 last_seen_at timestamptz not null default now(),
 created_at timestamptz not null default now()
);
create index device_push_tokens_user_active_idx on public.device_push_tokens(user_id,is_active);
alter table public.device_push_tokens enable row level security;
create policy device_tokens_read_self on public.device_push_tokens for select to authenticated using(user_id=(select auth.uid()));
create policy device_tokens_insert_self on public.device_push_tokens for insert to authenticated with check(user_id=(select auth.uid()));
create policy device_tokens_update_self on public.device_push_tokens for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
create policy device_tokens_delete_self on public.device_push_tokens for delete to authenticated using(user_id=(select auth.uid()));
grant select,insert,update,delete on public.device_push_tokens to authenticated;

create function public.notify_site_report_published() returns trigger
language plpgsql security definer set search_path=''
as $$
declare v_site_id uuid; v_org_id uuid;
begin
 if old.status='draft' and new.status='published' then
  select r.site_id,r.organization_id into v_site_id,v_org_id from public.site_reports r where r.id=new.report_id;
  insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
  select sm.user_id,v_org_id,'site_report','Nouveau rapport de chantier',
   'Un nouveau rapport de chantier est disponible à consulter.',
   jsonb_build_object('site_id',v_site_id,'report_version_id',new.id,'report_id',new.report_id)
  from public.site_members sm
  where sm.site_id=v_site_id and sm.status='active' and sm.user_id is distinct from new.published_by;
 end if;
 return new;
end $$;
create trigger notify_members_after_site_report
after update of status on public.site_report_versions
for each row execute function public.notify_site_report_published();

create function public.notify_engineers_site_observation() returns trigger
language plpgsql security definer set search_path=''
as $$
declare v_site_id uuid; v_org_id uuid;
begin
 select r.site_id,r.organization_id into v_site_id,v_org_id
 from public.site_report_versions v join public.site_reports r on r.id=v.report_id
 where v.id=new.report_version_id and v.status='published';
 if v_site_id is not null then
  insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
  select sm.user_id,v_org_id,'site_observation','Nouvelle observation du propriétaire',
   'Une observation a été ajoutée à un rapport de chantier.',
   jsonb_build_object('site_id',v_site_id,'report_version_id',new.report_version_id,'observation_id',new.id)
  from public.site_members sm
  where sm.site_id=v_site_id and sm.status='active' and sm.role_key='engineer'
   and sm.user_id is distinct from new.author_id;
 end if;
 return new;
end $$;
create trigger notify_engineers_after_site_observation
after insert on public.site_observations
for each row execute function public.notify_engineers_site_observation();
revoke all on function public.notify_site_report_published() from public,anon,authenticated;
revoke all on function public.notify_engineers_site_observation() from public,anon,authenticated;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values
 ('renova-site-documents','renova-site-documents',false,52428800,array['image/jpeg','image/png','image/webp','application/pdf','application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document','application/vnd.ms-excel','application/vnd.openxmlformats-officedocument.spreadsheetml.sheet']),
 ('renova-org-documents','renova-org-documents',false,52428800,array['image/jpeg','image/png','image/webp','application/pdf','application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document','application/vnd.ms-excel','application/vnd.openxmlformats-officedocument.spreadsheetml.sheet']),
 ('renova-profile-media','renova-profile-media',false,10485760,array['image/jpeg','image/png','image/webp'])
on conflict(id) do update set public=false,file_size_limit=excluded.file_size_limit,allowed_mime_types=excluded.allowed_mime_types;

create policy renova_site_docs_read on storage.objects for select to authenticated
using(bucket_id='renova-site-documents'
 and (storage.foldername(name))[1] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
 and (storage.foldername(name))[2] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
 and exists(select 1 from public.construction_sites s
  where s.organization_id::text=(storage.foldername(name))[1]
   and s.id::text=(storage.foldername(name))[2]
   and public.has_site_permission(s.id,'documents.read')));
create policy renova_site_docs_insert on storage.objects for insert to authenticated
with check(bucket_id='renova-site-documents'
 and (storage.foldername(name))[1] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
 and (storage.foldername(name))[2] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
 and exists(select 1 from public.construction_sites s
  where s.organization_id::text=(storage.foldername(name))[1]
   and s.id::text=(storage.foldername(name))[2]
   and (public.has_organization_permission(s.organization_id,'documents.manage') or public.has_site_permission(s.id,'reports.publish'))));

create policy renova_org_docs_read on storage.objects for select to authenticated
using(bucket_id='renova-org-documents'
 and (storage.foldername(name))[1] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
 and public.has_organization_permission(((storage.foldername(name))[1])::uuid,'documents.manage'));
create policy renova_org_docs_insert on storage.objects for insert to authenticated
with check(bucket_id='renova-org-documents'
 and (storage.foldername(name))[1] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
 and public.has_organization_permission(((storage.foldername(name))[1])::uuid,'documents.manage'));

create policy renova_profile_media_read on storage.objects for select to authenticated
using(bucket_id='renova-profile-media' and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy renova_profile_media_insert on storage.objects for insert to authenticated
with check(bucket_id='renova-profile-media' and (storage.foldername(name))[1]=(select auth.uid())::text);
