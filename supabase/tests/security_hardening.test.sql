begin;
select plan(4);
select ok(not has_function_privilege('anon','public.handle_new_auth_user()','EXECUTE'),
 'Le déclencheur de profil n’est pas exposé à anon');
select ok(not has_function_privilege('authenticated','public.handle_new_auth_user()','EXECUTE'),
 'Le déclencheur de profil n’est pas exposé comme RPC authentifiée');
select ok(not has_function_privilege('anon','public.seed_organization_chart()','EXECUTE'),
 'Le déclencheur comptable n’est pas exposé à anon');
select ok(
 exists(select 1 from pg_policies where schemaname='public' and tablename='site_report_versions'
 and policyname='report_versions_read_site' and cmd='SELECT'),
 'Les versions de rapports utilisent une politique de lecture dédiée'
);
select * from finish();
rollback;
