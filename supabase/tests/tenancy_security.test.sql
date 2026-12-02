begin;
select plan(5);

insert into auth.users(id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values
  ('10000000-0000-4000-8000-000000000001','authenticated','authenticated','rls-one@example.test','',now(),'{}','{}',now(),now()),
  ('10000000-0000-4000-8000-000000000002','authenticated','authenticated','rls-two@example.test','',now(),'{}','{}',now(),now())
on conflict (id) do nothing;

insert into public.organizations(id, name, created_by)
values
  ('20000000-0000-4000-8000-000000000001','Organisation de test A','10000000-0000-4000-8000-000000000001'),
  ('20000000-0000-4000-8000-000000000002','Organisation de test B','10000000-0000-4000-8000-000000000002');
insert into public.organization_members(organization_id,user_id,role_key)
values ('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','member');
insert into public.projects(id,organization_id,name,created_by)
values
  ('30000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','Projet A','10000000-0000-4000-8000-000000000001'),
  ('30000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000002','Projet B','10000000-0000-4000-8000-000000000002');

set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
select is((select count(*)::integer from public.projects where organization_id='20000000-0000-4000-8000-000000000001'),1,'Un membre autorisé voit le projet de son organisation');
select is((select count(*)::integer from public.projects where organization_id='20000000-0000-4000-8000-000000000002'),0,'Un membre ne voit pas le projet d’une autre organisation');
select throws_ok(
  $$update public.organization_members set role_key='owner' where organization_id='20000000-0000-4000-8000-000000000001' and user_id='10000000-0000-4000-8000-000000000002'$$,
  '42501', 'new row violates row-level security policy for table "organization_members"',
  'Un administrateur ne peut pas promouvoir un membre au rôle propriétaire'
);
reset role;

update public.organization_members set status='revoked', revoked_at=now()
where organization_id='20000000-0000-4000-8000-000000000001' and user_id='10000000-0000-4000-8000-000000000002';
set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',true);
select is((select count(*)::integer from public.projects where organization_id='20000000-0000-4000-8000-000000000001'),0,'La révocation supprime immédiatement l’accès à l’organisation');
reset role;

select ok((select count(*)=18 from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relname in ('profiles','organizations','organization_members','organization_role_permissions','organization_member_permission_overrides','clients','projects','project_members','construction_sites','site_members','site_invitations','site_milestones','site_reports','site_report_versions','site_report_media','site_observations','site_report_acknowledgements','audit_logs') and c.relrowsecurity),'RLS est activé sur les 18 tables métier de base');
select * from finish();
rollback;
