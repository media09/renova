create policy purchase_orders_inventory_read_guard on public.purchase_orders as restrictive
for select to authenticated using(public.has_organization_permission(organization_id,'inventory.manage'));
create policy purchase_order_lines_inventory_read_guard on public.purchase_order_lines as restrictive
for select to authenticated using(public.has_organization_permission(organization_id,'inventory.manage'));