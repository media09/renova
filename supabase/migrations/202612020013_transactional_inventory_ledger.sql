-- Transactional stock balances and idempotent stock movement RPCs.
alter table public.stock_movements add column movement_batch_id uuid not null default gen_random_uuid();
alter table public.stock_movements drop constraint if exists stock_movements_movement_type_check;
alter table public.stock_movements add constraint stock_movements_movement_type_check
 check(movement_type in ('receipt','issue','transfer_in','transfer_out','adjustment_in','adjustment_out'));

create table public.inventory_balances (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 material_id uuid not null, warehouse_id uuid not null,
 quantity_on_hand numeric(18,3) not null default 0 check(quantity_on_hand>=0),
 updated_at timestamptz not null default now(),
 unique(organization_id,material_id,warehouse_id),
 foreign key(material_id,organization_id) references public.materials(id,organization_id),
 foreign key(warehouse_id,organization_id) references public.warehouses(id,organization_id)
);
create index inventory_balances_org_warehouse_idx on public.inventory_balances(organization_id,warehouse_id);
alter table public.inventory_balances enable row level security;
create policy inventory_balances_read on public.inventory_balances for select to authenticated
using(public.has_organization_permission(organization_id,'inventory.manage'));
grant select on public.inventory_balances to authenticated;

drop policy if exists stock_movements_insert_org on public.stock_movements;
drop policy if exists stock_movements_update_org on public.stock_movements;
drop policy if exists stock_movements_delete_org on public.stock_movements;
create policy stock_movements_inventory_read_guard on public.stock_movements as restrictive
for select to authenticated using(public.has_organization_permission(organization_id,'inventory.manage'));
revoke insert,update,delete on public.stock_movements from authenticated;
grant select on public.stock_movements to authenticated;

create function public.record_stock_movement(
 p_organization_id uuid,p_material_id uuid,p_warehouse_id uuid,p_movement_type text,p_quantity numeric,
 p_unit_cost numeric default null,p_site_id uuid default null,p_reference text default null,p_notes text default null,
 p_movement_id uuid default gen_random_uuid()
) returns uuid language plpgsql security definer set search_path=''
as $$
declare v_existing public.stock_movements%rowtype; v_balance numeric(18,3); v_delta numeric(18,3); v_id uuid;
begin
 if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
 if not public.has_organization_permission(p_organization_id,'inventory.manage') then raise exception 'inventory_permission_required' using errcode='42501'; end if;
 if p_movement_type not in ('receipt','issue','adjustment_in','adjustment_out') then raise exception 'invalid_stock_movement_type' using errcode='22023'; end if;
 if p_quantity is null or p_quantity<=0 or p_quantity in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric) then raise exception 'stock_quantity_must_be_positive_and_finite' using errcode='22023'; end if;
 if p_unit_cost is not null and (p_unit_cost<0 or p_unit_cost in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric)) then raise exception 'stock_unit_cost_must_be_finite_and_non_negative' using errcode='22023'; end if;
 select * into v_existing from public.stock_movements where id=p_movement_id;
 if found then
  if v_existing.organization_id<>p_organization_id then raise exception 'stock_movement_id_already_used' using errcode='23505'; end if;
  return v_existing.id;
 end if;
 if p_site_id is not null and not exists(select 1 from public.construction_sites s where s.id=p_site_id and s.organization_id=p_organization_id) then
  raise exception 'stock_site_not_in_organization' using errcode='23503';
 end if;
 insert into public.inventory_balances(organization_id,material_id,warehouse_id,quantity_on_hand)
 values(p_organization_id,p_material_id,p_warehouse_id,0)
 on conflict(organization_id,material_id,warehouse_id) do nothing;
 select quantity_on_hand into v_balance from public.inventory_balances
 where organization_id=p_organization_id and material_id=p_material_id and warehouse_id=p_warehouse_id for update;
 v_delta:=case when p_movement_type in ('receipt','adjustment_in') then p_quantity else -p_quantity end;
 if v_balance+v_delta<0 then raise exception 'insufficient_stock_available' using errcode='23514'; end if;
 update public.inventory_balances set quantity_on_hand=quantity_on_hand+v_delta,updated_at=now()
 where organization_id=p_organization_id and material_id=p_material_id and warehouse_id=p_warehouse_id;
 insert into public.stock_movements(id,movement_batch_id,organization_id,material_id,warehouse_id,site_id,movement_type,quantity,unit_cost,reference,notes,created_by)
 values(p_movement_id,p_movement_id,p_organization_id,p_material_id,p_warehouse_id,p_site_id,p_movement_type,p_quantity,p_unit_cost,p_reference,p_notes,(select auth.uid()))
 returning id into v_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
 values(p_organization_id,(select auth.uid()),'stock.movement_recorded','stock_movement',v_id,
 jsonb_build_object('movement_type',p_movement_type,'quantity',p_quantity,'warehouse_id',p_warehouse_id,'material_id',p_material_id));
 return v_id;
end $$;

create function public.transfer_stock(
 p_organization_id uuid,p_material_id uuid,p_from_warehouse_id uuid,p_to_warehouse_id uuid,
 p_quantity numeric,p_transfer_id uuid,p_unit_cost numeric default null,p_site_id uuid default null,
 p_reference text default null,p_notes text default null
) returns uuid language plpgsql security definer set search_path=''
as $$
declare v_from numeric(18,3); v_to numeric(18,3); v_existing_count integer;
begin
 if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
 if not public.has_organization_permission(p_organization_id,'inventory.manage') then raise exception 'inventory_permission_required' using errcode='42501'; end if;
 if p_from_warehouse_id=p_to_warehouse_id then raise exception 'stock_transfer_warehouses_must_differ' using errcode='22023'; end if;
 if p_quantity is null or p_quantity<=0 or p_quantity in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric) then raise exception 'stock_quantity_must_be_positive_and_finite' using errcode='22023'; end if;
 if p_unit_cost is not null and (p_unit_cost<0 or p_unit_cost in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric)) then raise exception 'stock_unit_cost_must_be_finite_and_non_negative' using errcode='22023'; end if;
 select count(*) into v_existing_count from public.stock_movements where organization_id=p_organization_id and movement_batch_id=p_transfer_id;
 if v_existing_count=2 then return p_transfer_id; end if;
 if v_existing_count<>0 then raise exception 'stock_transfer_batch_incomplete' using errcode='55000'; end if;
 if not exists(select 1 from public.warehouses where id=p_from_warehouse_id and organization_id=p_organization_id)
 or not exists(select 1 from public.warehouses where id=p_to_warehouse_id and organization_id=p_organization_id)
 or not exists(select 1 from public.materials where id=p_material_id and organization_id=p_organization_id) then
  raise exception 'stock_transfer_resource_not_in_organization' using errcode='23503';
 end if;
 if p_site_id is not null and not exists(select 1 from public.construction_sites where id=p_site_id and organization_id=p_organization_id) then
  raise exception 'stock_site_not_in_organization' using errcode='23503';
 end if;
 insert into public.inventory_balances(organization_id,material_id,warehouse_id,quantity_on_hand)
 values(p_organization_id,p_material_id,p_from_warehouse_id,0),(p_organization_id,p_material_id,p_to_warehouse_id,0)
 on conflict(organization_id,material_id,warehouse_id) do nothing;
 perform 1 from public.inventory_balances
 where organization_id=p_organization_id and material_id=p_material_id
 and warehouse_id in (p_from_warehouse_id,p_to_warehouse_id)
 order by warehouse_id for update;
 select quantity_on_hand into v_from from public.inventory_balances where organization_id=p_organization_id and material_id=p_material_id and warehouse_id=p_from_warehouse_id;
 select quantity_on_hand into v_to from public.inventory_balances where organization_id=p_organization_id and material_id=p_material_id and warehouse_id=p_to_warehouse_id;
 if v_from<p_quantity then raise exception 'insufficient_stock_available' using errcode='23514'; end if;
 update public.inventory_balances set quantity_on_hand=quantity_on_hand-p_quantity,updated_at=now()
 where organization_id=p_organization_id and material_id=p_material_id and warehouse_id=p_from_warehouse_id;
 update public.inventory_balances set quantity_on_hand=quantity_on_hand+p_quantity,updated_at=now()
 where organization_id=p_organization_id and material_id=p_material_id and warehouse_id=p_to_warehouse_id;
 insert into public.stock_movements(movement_batch_id,organization_id,material_id,warehouse_id,site_id,movement_type,quantity,unit_cost,reference,notes,created_by)
 values
 (p_transfer_id,p_organization_id,p_material_id,p_from_warehouse_id,p_site_id,'transfer_out',p_quantity,p_unit_cost,p_reference,p_notes,(select auth.uid())),
 (p_transfer_id,p_organization_id,p_material_id,p_to_warehouse_id,p_site_id,'transfer_in',p_quantity,p_unit_cost,p_reference,p_notes,(select auth.uid()));
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,metadata)
 values(p_organization_id,(select auth.uid()),'stock.transferred','stock_transfer',
 jsonb_build_object('transfer_id',p_transfer_id,'material_id',p_material_id,'from_warehouse_id',p_from_warehouse_id,'to_warehouse_id',p_to_warehouse_id,'quantity',p_quantity));
 return p_transfer_id;
end $$;
revoke all on function public.record_stock_movement(uuid,uuid,uuid,text,numeric,numeric,uuid,text,text,uuid) from public,anon;
revoke all on function public.transfer_stock(uuid,uuid,uuid,uuid,numeric,uuid,numeric,uuid,text,text) from public,anon;
grant execute on function public.record_stock_movement(uuid,uuid,uuid,text,numeric,numeric,uuid,text,text,uuid) to authenticated;
grant execute on function public.transfer_stock(uuid,uuid,uuid,uuid,numeric,uuid,numeric,uuid,text,text) to authenticated;
