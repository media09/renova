-- Purchase order lifecycle with atomic stock receipts.
create table public.purchase_receipts (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null,
 purchase_order_id uuid not null, warehouse_id uuid not null, receipt_number text,
 received_at timestamptz not null default now(), notes text, created_by uuid not null references auth.users(id),
 created_at timestamptz not null default now(),
 unique(id,organization_id), unique(organization_id,receipt_number),
 foreign key(purchase_order_id,organization_id) references public.purchase_orders(id,organization_id),
 foreign key(warehouse_id,organization_id) references public.warehouses(id,organization_id)
);
create table public.purchase_receipt_lines (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null, receipt_id uuid not null,
 purchase_order_line_id uuid not null, stock_movement_id uuid not null references public.stock_movements(id),
 quantity numeric(18,3) not null check(quantity>0), unit_cost numeric(18,2) check(unit_cost is null or unit_cost>=0),
 foreign key(receipt_id,organization_id) references public.purchase_receipts(id,organization_id) on delete cascade,
 foreign key(purchase_order_line_id,organization_id) references public.purchase_order_lines(id,organization_id)
);
alter table public.purchase_receipts enable row level security;
alter table public.purchase_receipt_lines enable row level security;
create policy purchase_receipts_read on public.purchase_receipts for select to authenticated using(public.has_organization_permission(organization_id,'inventory.manage'));
create policy purchase_receipt_lines_read on public.purchase_receipt_lines for select to authenticated using(public.has_organization_permission(organization_id,'inventory.manage'));
grant select on public.purchase_receipts,public.purchase_receipt_lines to authenticated;
revoke insert,update,delete on public.purchase_orders,public.purchase_order_lines from authenticated;

create function public.create_purchase_order(
 p_organization_id uuid,p_supplier_id uuid,p_number text,p_lines jsonb,
 p_site_id uuid default null,p_expected_date date default null,p_notes text default null,
 p_purchase_order_id uuid default gen_random_uuid()
) returns uuid language plpgsql security definer set search_path=''
as $$
declare v_total numeric(18,2); v_count integer; v_existing public.purchase_orders%rowtype;
begin
 if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
 if not public.has_organization_permission(p_organization_id,'inventory.manage') then raise exception 'inventory_permission_required' using errcode='42501'; end if;
 if p_purchase_order_id is null or length(trim(coalesce(p_number,'')))<2 then raise exception 'purchase_order_number_required' using errcode='22023'; end if;
 if jsonb_typeof(p_lines)<>'array' then raise exception 'purchase_order_lines_must_be_array' using errcode='22023'; end if;
 select count(*) into v_count from jsonb_array_elements(p_lines);
 if v_count<1 or v_count>100 then raise exception 'purchase_order_requires_between_one_and_one_hundred_lines' using errcode='22023'; end if;
 select coalesce(sum((l->>'quantity')::numeric*(l->>'unit_price')::numeric),0) into v_total from jsonb_array_elements(p_lines) l;
 if exists(select 1 from jsonb_array_elements(p_lines) l where length(trim(coalesce(l->>'description','')))<2
  or coalesce((l->>'quantity')::numeric,0)<=0 or coalesce((l->>'unit_price')::numeric,0)<0
  or coalesce((l->>'quantity')::numeric,0) in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric)
  or coalesce((l->>'unit_price')::numeric,0) in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric)) then
  raise exception 'purchase_order_line_invalid' using errcode='22023';
 end if;
 if exists(select 1 from jsonb_array_elements(p_lines) l where l->>'material_id' is not null
  and not exists(select 1 from public.materials m where m.id=(l->>'material_id')::uuid and m.organization_id=p_organization_id)) then
  raise exception 'purchase_order_material_not_in_organization' using errcode='23503';
 end if;
 if p_supplier_id is not null and not exists(select 1 from public.suppliers s where s.id=p_supplier_id and s.organization_id=p_organization_id) then raise exception 'purchase_order_supplier_not_in_organization' using errcode='23503'; end if;
 if p_site_id is not null and not exists(select 1 from public.construction_sites s where s.id=p_site_id and s.organization_id=p_organization_id) then raise exception 'purchase_order_site_not_in_organization' using errcode='23503'; end if;
 select * into v_existing from public.purchase_orders where id=p_purchase_order_id;
 if found then
  if v_existing.organization_id<>p_organization_id or v_existing.number<>p_number then raise exception 'purchase_order_idempotency_key_reused' using errcode='23505'; end if;
  return v_existing.id;
 end if;
 insert into public.purchase_orders(id,organization_id,supplier_id,site_id,number,status,expected_date,currency_code,total,notes,created_by)
 values(p_purchase_order_id,p_organization_id,p_supplier_id,p_site_id,trim(p_number),'draft',p_expected_date,'XAF',v_total,p_notes,(select auth.uid()));
 insert into public.purchase_order_lines(organization_id,purchase_order_id,material_id,description,unit,quantity,unit_price)
 select p_organization_id,p_purchase_order_id,nullif(l->>'material_id','')::uuid,trim(l->>'description'),coalesce(nullif(l->>'unit',''),'unité'),
 (l->>'quantity')::numeric,(l->>'unit_price')::numeric from jsonb_array_elements(p_lines) l;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
 values(p_organization_id,(select auth.uid()),'purchase_order.created','purchase_order',p_purchase_order_id,jsonb_build_object('number',p_number,'total',v_total,'line_count',v_count));
 return p_purchase_order_id;
end $$;

create function public.submit_purchase_order(p_purchase_order_id uuid) returns void
language plpgsql security definer set search_path=''
as $$
declare v_order public.purchase_orders%rowtype;
begin
 select * into v_order from public.purchase_orders where id=p_purchase_order_id for update;
 if not found or not public.has_organization_permission(v_order.organization_id,'inventory.manage') then raise exception 'purchase_order_not_found_or_forbidden' using errcode='42501'; end if;
 if v_order.status<>'draft' then raise exception 'purchase_order_not_draft' using errcode='55000'; end if;
 if not exists(select 1 from public.purchase_order_lines where purchase_order_id=p_purchase_order_id) then raise exception 'purchase_order_has_no_lines' using errcode='23514'; end if;
 update public.purchase_orders set status='submitted' where id=p_purchase_order_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id) values(v_order.organization_id,(select auth.uid()),'purchase_order.submitted','purchase_order',p_purchase_order_id);
end $$;

create function public.approve_purchase_order(p_purchase_order_id uuid) returns void
language plpgsql security definer set search_path=''
as $$
declare v_order public.purchase_orders%rowtype;
begin
 select * into v_order from public.purchase_orders where id=p_purchase_order_id for update;
 if not found or not public.has_organization_permission(v_order.organization_id,'projects.manage') then raise exception 'purchase_order_approval_forbidden' using errcode='42501'; end if;
 if v_order.status<>'submitted' then raise exception 'purchase_order_not_submitted' using errcode='55000'; end if;
 update public.purchase_orders set status='approved' where id=p_purchase_order_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id) values(v_order.organization_id,(select auth.uid()),'purchase_order.approved','purchase_order',p_purchase_order_id);
end $$;

create function public.receive_purchase_order(
 p_purchase_order_id uuid,p_receipt_id uuid,p_warehouse_id uuid,p_lines jsonb,
 p_receipt_number text default null,p_notes text default null
) returns uuid language plpgsql security definer set search_path=''
as $$
declare v_order public.purchase_orders%rowtype; v_receipt public.purchase_receipts%rowtype;
 v_line jsonb; v_order_line public.purchase_order_lines%rowtype; v_qty numeric(18,3); v_movement_id uuid; v_count integer; v_all_received boolean;
begin
 if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
 select * into v_order from public.purchase_orders where id=p_purchase_order_id for update;
 if not found or not public.has_organization_permission(v_order.organization_id,'inventory.manage') then raise exception 'purchase_order_not_found_or_forbidden' using errcode='42501'; end if;
 if p_receipt_id is null then raise exception 'purchase_receipt_id_required' using errcode='22023'; end if;
 select * into v_receipt from public.purchase_receipts where id=p_receipt_id;
 if found then
  if v_receipt.organization_id<>v_order.organization_id or v_receipt.purchase_order_id<>p_purchase_order_id then raise exception 'purchase_receipt_idempotency_key_reused' using errcode='23505'; end if;
  return v_receipt.id;
 end if;
 if v_order.status not in ('approved','partially_received') then raise exception 'purchase_order_not_ready_for_receipt' using errcode='55000'; end if;
 if not exists(select 1 from public.warehouses where id=p_warehouse_id and organization_id=v_order.organization_id) then raise exception 'purchase_receipt_warehouse_invalid' using errcode='23503'; end if;
 if jsonb_typeof(p_lines)<>'array' then raise exception 'purchase_receipt_lines_must_be_array' using errcode='22023'; end if;
 select count(*) into v_count from jsonb_array_elements(p_lines);
 if v_count<1 or v_count>100 then raise exception 'purchase_receipt_requires_lines' using errcode='22023'; end if;
 insert into public.purchase_receipts(id,organization_id,purchase_order_id,warehouse_id,receipt_number,notes,created_by)
 values(p_receipt_id,v_order.organization_id,p_purchase_order_id,p_warehouse_id,p_receipt_number,p_notes,(select auth.uid()));
 for v_line in select * from jsonb_array_elements(p_lines) loop
  select * into v_order_line from public.purchase_order_lines l
   where l.id=(v_line->>'purchase_order_line_id')::uuid and l.purchase_order_id=p_purchase_order_id and l.organization_id=v_order.organization_id for update;
  if not found or v_order_line.material_id is null then raise exception 'purchase_receipt_line_invalid_or_without_material' using errcode='23503'; end if;
  v_qty:=(v_line->>'quantity')::numeric;
  if v_qty is null or v_qty<=0 or v_qty in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric) or v_order_line.received_quantity+v_qty>v_order_line.quantity then
   raise exception 'purchase_receipt_quantity_exceeds_ordered_quantity' using errcode='23514';
  end if;
  v_movement_id:=gen_random_uuid();
  perform public.record_stock_movement(v_order.organization_id,v_order_line.material_id,p_warehouse_id,'receipt',v_qty,v_order_line.unit_price,v_order.site_id,v_order.number,p_notes,v_movement_id);
  update public.purchase_order_lines set received_quantity=received_quantity+v_qty where id=v_order_line.id;
  insert into public.purchase_receipt_lines(organization_id,receipt_id,purchase_order_line_id,stock_movement_id,quantity,unit_cost)
  values(v_order.organization_id,p_receipt_id,v_order_line.id,v_movement_id,v_qty,v_order_line.unit_price);
 end loop;
 select bool_and(received_quantity>=quantity) into v_all_received from public.purchase_order_lines where purchase_order_id=p_purchase_order_id;
 update public.purchase_orders set status=case when v_all_received then 'received' else 'partially_received' end where id=p_purchase_order_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
 values(v_order.organization_id,(select auth.uid()),'purchase_order.received','purchase_receipt',p_receipt_id,jsonb_build_object('purchase_order_id',p_purchase_order_id,'warehouse_id',p_warehouse_id,'line_count',v_count));
 return p_receipt_id;
end $$;

revoke all on function public.create_purchase_order(uuid,uuid,text,jsonb,uuid,date,text,uuid) from public,anon;
revoke all on function public.submit_purchase_order(uuid) from public,anon;
revoke all on function public.approve_purchase_order(uuid) from public,anon;
revoke all on function public.receive_purchase_order(uuid,uuid,uuid,jsonb,text,text) from public,anon;
grant execute on function public.create_purchase_order(uuid,uuid,text,jsonb,uuid,date,text,uuid) to authenticated;
grant execute on function public.submit_purchase_order(uuid) to authenticated;
grant execute on function public.approve_purchase_order(uuid) to authenticated;
grant execute on function public.receive_purchase_order(uuid,uuid,uuid,jsonb,text,text) to authenticated;
