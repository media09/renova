-- Split write policies from SELECT policies to reduce permissive-policy overlap.
drop policy if exists clients_org_manage on public.clients;
create policy clients_org_insert on public.clients for insert to authenticated with check(public.has_organization_permission(organization_id,'projects.manage'));
create policy clients_org_update on public.clients for update to authenticated using(public.has_organization_permission(organization_id,'projects.manage')) with check(public.has_organization_permission(organization_id,'projects.manage'));
create policy clients_org_delete on public.clients for delete to authenticated using(public.has_organization_permission(organization_id,'projects.manage'));

drop policy if exists member_permission_overrides_manage on public.organization_member_permission_overrides;
create policy member_permission_overrides_insert on public.organization_member_permission_overrides for insert to authenticated with check(public.has_organization_permission(organization_id,'members.manage'));
create policy member_permission_overrides_update on public.organization_member_permission_overrides for update to authenticated using(public.has_organization_permission(organization_id,'members.manage')) with check(public.has_organization_permission(organization_id,'members.manage'));
create policy member_permission_overrides_delete on public.organization_member_permission_overrides for delete to authenticated using(public.has_organization_permission(organization_id,'members.manage'));

drop policy if exists project_members_manage on public.project_members;
create policy project_members_insert on public.project_members for insert to authenticated with check(public.has_organization_permission(organization_id,'members.manage'));
create policy project_members_update on public.project_members for update to authenticated using(public.has_organization_permission(organization_id,'members.manage')) with check(public.has_organization_permission(organization_id,'members.manage'));
create policy project_members_delete on public.project_members for delete to authenticated using(public.has_organization_permission(organization_id,'members.manage'));

drop policy if exists site_members_manage on public.site_members;
create policy site_members_insert on public.site_members for insert to authenticated with check(public.has_organization_permission(organization_id,'members.manage'));
create policy site_members_update on public.site_members for update to authenticated using(public.has_organization_permission(organization_id,'members.manage')) with check(public.has_organization_permission(organization_id,'members.manage'));
create policy site_members_delete on public.site_members for delete to authenticated using(public.has_organization_permission(organization_id,'members.manage'));

drop policy if exists milestones_manage_site on public.site_milestones;
create policy milestones_insert_site on public.site_milestones for insert to authenticated with check(public.has_site_permission(site_id,'sites.manage'));
create policy milestones_update_site on public.site_milestones for update to authenticated using(public.has_site_permission(site_id,'sites.manage')) with check(public.has_site_permission(site_id,'sites.manage'));
create policy milestones_delete_site on public.site_milestones for delete to authenticated using(public.has_site_permission(site_id,'sites.manage'));

drop policy if exists ledger_accounts_manage on public.ledger_accounts;
create policy ledger_accounts_insert on public.ledger_accounts for insert to authenticated with check(public.has_organization_permission(organization_id,'finance.manage'));
create policy ledger_accounts_update on public.ledger_accounts for update to authenticated using(public.has_organization_permission(organization_id,'finance.manage')) with check(public.has_organization_permission(organization_id,'finance.manage'));
create policy ledger_accounts_delete on public.ledger_accounts for delete to authenticated using(public.has_organization_permission(organization_id,'finance.manage'));

do $$
declare t text; perm text;
begin
 foreach t in array array['suppliers','materials','warehouses','stock_movements','quotations','quotation_lines','invoices','invoice_lines','payments','purchase_orders','purchase_order_lines','expenses','employees','work_logs','documents'] loop
  perm:=case when t in ('payments','expenses','invoices','invoice_lines','quotations','quotation_lines') then 'finance.manage'
   when t in ('suppliers','materials','warehouses','stock_movements','purchase_orders','purchase_order_lines') then 'inventory.manage'
   when t in ('employees','work_logs') then 'members.manage' else 'documents.manage' end;
  execute format('drop policy if exists %I on public.%I',t||'_manage_org',t);
  execute format('create policy %I on public.%I for insert to authenticated with check(public.has_organization_permission(organization_id,%L))',t||'_insert_org',t,perm);
  execute format('create policy %I on public.%I for update to authenticated using(public.has_organization_permission(organization_id,%L)) with check(public.has_organization_permission(organization_id,%L))',t||'_update_org',t,perm,perm);
  execute format('create policy %I on public.%I for delete to authenticated using(public.has_organization_permission(organization_id,%L))',t||'_delete_org',t,perm);
 end loop;
end $$;

drop policy if exists documents_read_org on public.documents;
drop policy if exists documents_site_member_read on public.documents;
create policy documents_read_scoped on public.documents for select to authenticated
using(public.is_organization_member(organization_id) or (site_id is not null and public.has_site_permission(site_id,'documents.read')));
