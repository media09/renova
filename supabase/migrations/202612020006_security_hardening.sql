-- Security hardening for the exposed public schema.
revoke all on function public.add_site_creator_membership() from public,anon,authenticated;
revoke all on function public.audit_site_report_publication() from public,anon,authenticated;
revoke all on function public.handle_new_auth_user() from public,anon,authenticated;
revoke all on function public.handle_new_organization() from public,anon,authenticated;
revoke all on function public.revoke_internal_site_memberships() from public,anon,authenticated;
revoke all on function public.validate_site_membership() from public,anon,authenticated;
revoke all on function public.prevent_creator_change() from public,anon,authenticated;
revoke all on function public.prevent_published_report_mutation() from public,anon,authenticated;
revoke all on function public.validate_site_report_version_insert() from public,anon,authenticated;
revoke all on function public.prevent_audit_log_mutation() from public,anon,authenticated;
revoke all on function public.set_site_task_updated_at() from public,anon,authenticated;
revoke all on function public.protect_site_task_creator() from public,anon,authenticated;
revoke all on function public.seed_organization_chart() from public,anon,authenticated;
drop policy if exists report_versions_read_site on public.site_report_versions;
create policy report_versions_read_site on public.site_report_versions for select to authenticated
using(exists(select 1 from public.site_reports r where r.id=report_id and
(public.has_site_permission(r.site_id,'reports.publish') or (status='published' and public.is_site_member(r.site_id)))));
do $$
declare t text;
begin
 foreach t in array array['ledger_accounts','journal_entries','journal_entry_lines','quotations','quotation_lines','invoices','invoice_lines','payments','expenses'] loop
  execute format('create policy %I on public.%I as restrictive for select to authenticated using (public.has_organization_permission(organization_id,%L))',t||'_finance_read_guard',t,'finance.read');
 end loop;
end $$;
create policy employees_hr_read_guard on public.employees as restrictive for select to authenticated
using(public.has_organization_permission(organization_id,'members.manage') or public.has_organization_permission(organization_id,'finance.read'));
create policy employees_hr_write_guard on public.employees as restrictive for all to authenticated
using(public.has_organization_permission(organization_id,'members.manage')) with check(public.has_organization_permission(organization_id,'members.manage'));
create policy documents_confidential_read_guard on public.documents as restrictive for select to authenticated
using(not is_confidential or public.has_organization_permission(organization_id,'documents.manage'));
create policy documents_site_member_read on public.documents for select to authenticated
using(site_id is not null and public.has_site_permission(site_id,'documents.read'));
insert into public.organization_role_permissions(role_key,permission_key) values
('owner','hr.manage'),('owner','hr.read'),('admin','hr.manage'),('admin','hr.read'),('accountant','hr.read')
on conflict do nothing;
