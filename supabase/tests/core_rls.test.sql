begin;
select plan(9);

select has_table('public', 'profiles', 'Les profils existent');
select has_table('public', 'organizations', 'Les organisations existent');
select has_table('public', 'organization_members', 'Les adhésions organisation existent');
select has_table('public', 'projects', 'Les projets existent');
select has_table('public', 'construction_sites', 'Les chantiers existent');
select has_table('public', 'site_invitations', 'Les invitations de chantier existent');
select has_table('public', 'site_report_versions', 'Les versions de rapport existent');
select has_table('public', 'site_report_acknowledgements', 'Les accusés de lecture existent');

select ok(
  (select count(*) = 18 from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname in (
     'profiles','organizations','organization_members','organization_role_permissions',
     'organization_member_permission_overrides','clients','projects','project_members',
     'construction_sites','site_members','site_invitations','site_milestones','site_reports',
     'site_report_versions','site_report_media','site_observations','site_report_acknowledgements','audit_logs'
   ) and c.relrowsecurity),
  'Toutes les tables applicatives de base activent RLS'
);

select * from finish();
rollback;
