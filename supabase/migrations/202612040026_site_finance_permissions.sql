drop policy if exists expenses_insert_org on public.expenses;
drop policy if exists expenses_update_org on public.expenses;
drop policy if exists expenses_delete_org on public.expenses;

create policy expenses_insert_org on public.expenses
for insert to authenticated
with check (
  recorded_by=(select auth.uid())
  and (
    has_organization_permission(organization_id,'finance.manage')
    or (site_id is not null and has_site_permission(site_id,'finance.create'))
    or (project_id is not null and exists(
      select 1 from public.construction_sites s
      where s.project_id=expenses.project_id and has_site_permission(s.id,'finance.create')
    ))
  )
);

create policy expenses_update_org on public.expenses
for update to authenticated
using (
  has_organization_permission(organization_id,'finance.manage')
  or (site_id is not null and has_site_permission(site_id,'finance.update'))
  or (site_id is not null and has_site_permission(site_id,'finance.approve'))
  or (project_id is not null and exists(
    select 1 from public.construction_sites s
    where s.project_id=expenses.project_id
      and (has_site_permission(s.id,'finance.update') or has_site_permission(s.id,'finance.approve'))
  ))
)
with check (
  has_organization_permission(organization_id,'finance.manage')
  or (site_id is not null and has_site_permission(site_id,'finance.update'))
  or (site_id is not null and has_site_permission(site_id,'finance.approve'))
  or (project_id is not null and exists(
    select 1 from public.construction_sites s
    where s.project_id=expenses.project_id
      and (has_site_permission(s.id,'finance.update') or has_site_permission(s.id,'finance.approve'))
  ))
);

create policy expenses_delete_org on public.expenses
for delete to authenticated
using (
  has_organization_permission(organization_id,'finance.manage')
  or (site_id is not null and has_site_permission(site_id,'finance.approve'))
  or (project_id is not null and exists(
    select 1 from public.construction_sites s
    where s.project_id=expenses.project_id and has_site_permission(s.id,'finance.approve')
  ))
);

create or replace function public.guard_site_expense_update()
returns trigger language plpgsql set search_path = ''
as $function$
declare v_org_manage boolean; v_site_update boolean; v_site_approve boolean;
begin
  v_org_manage:=public.has_organization_permission(old.organization_id,'finance.manage');
  v_site_update:=(
    (old.site_id is not null and public.has_site_permission(old.site_id,'finance.update'))
    or (old.project_id is not null and exists(select 1 from public.construction_sites s
      where s.project_id=old.project_id and public.has_site_permission(s.id,'finance.update')))
  );
  v_site_approve:=(
    (old.site_id is not null and public.has_site_permission(old.site_id,'finance.approve'))
    or (old.project_id is not null and exists(select 1 from public.construction_sites s
      where s.project_id=old.project_id and public.has_site_permission(s.id,'finance.approve')))
  );
  if new.organization_id is distinct from old.organization_id
    or new.site_id is distinct from old.site_id
    or new.project_id is distinct from old.project_id
    or new.recorded_by is distinct from old.recorded_by then
    raise exception 'Le rattachement et l’auteur d’une dépense ne peuvent pas être modifiés.' using errcode='42501';
  end if;
  if new.status is distinct from old.status and not (v_org_manage or v_site_approve) then
    raise exception 'La permission d’approbation financière est requise pour changer le statut.' using errcode='42501';
  end if;
  if (
    new.category is distinct from old.category
    or new.description is distinct from old.description
    or new.amount is distinct from old.amount
    or new.currency_code is distinct from old.currency_code
    or new.expense_date is distinct from old.expense_date
    or new.receipt_path is distinct from old.receipt_path
  ) and not (v_org_manage or v_site_update) then
    raise exception 'La permission de modification financière est requise.' using errcode='42501';
  end if;
  return new;
end;
$function$;
drop trigger if exists guard_site_expense_update on public.expenses;
create trigger guard_site_expense_update before update on public.expenses
for each row execute function public.guard_site_expense_update();
revoke all on function public.guard_site_expense_update() from public,anon,authenticated;

create or replace function public.audit_site_expense_change()
returns trigger language plpgsql security definer set search_path = ''
as $function$
declare v_org uuid; v_id uuid; v_action text; v_metadata jsonb;
begin
  if tg_op='DELETE' then
    v_org:=old.organization_id;v_id:=old.id;v_action:='expense.deleted';
    v_metadata:=jsonb_build_object('site_id',old.site_id,'project_id',old.project_id,'amount',old.amount,'currency_code',old.currency_code,'status',old.status);
  elsif tg_op='INSERT' then
    v_org:=new.organization_id;v_id:=new.id;v_action:='expense.created';
    v_metadata:=jsonb_build_object('site_id',new.site_id,'project_id',new.project_id,'amount',new.amount,'currency_code',new.currency_code,'status',new.status);
  else
    v_org:=new.organization_id;v_id:=new.id;v_action:='expense.updated';
    v_metadata:=jsonb_build_object('site_id',new.site_id,'project_id',new.project_id,'old_status',old.status,'new_status',new.status,'old_amount',old.amount,'new_amount',new.amount);
  end if;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_org,(select auth.uid()),v_action,'expense',v_id,v_metadata);
  if tg_op='DELETE' then return old; end if;
  return new;
end;
$function$;
drop trigger if exists audit_site_expense_change on public.expenses;
create trigger audit_site_expense_change after insert or update or delete on public.expenses
for each row execute function public.audit_site_expense_change();
revoke all on function public.audit_site_expense_change() from public,anon,authenticated;
