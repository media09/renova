alter table public.quotations
  add column if not exists project_title text,
  add column if not exists project_type text,
  add column if not exists project_location text,
  add column if not exists scope_description text,
  add column if not exists estimated_duration_days integer,
  add column if not exists payment_terms text,
  add column if not exists exclusions text,
  add column if not exists assumptions text,
  add column if not exists warranty_terms text;

alter table public.quotations
  add constraint quotations_estimated_duration_days_check
  check (estimated_duration_days is null or estimated_duration_days between 1 and 3650);

create or replace function public.update_quotation_details(
  p_quotation_id uuid,
  p_project_title text default null,
  p_project_type text default null,
  p_project_location text default null,
  p_scope_description text default null,
  p_estimated_duration_days integer default null,
  p_payment_terms text default null,
  p_exclusions text default null,
  p_assumptions text default null,
  p_warranty_terms text default null
) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare v_quote public.quotations%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
  select * into v_quote from public.quotations where id=p_quotation_id for update;
  if not found or not public.has_organization_permission(v_quote.organization_id,'finance.manage') then
    raise exception 'quotation_not_found_or_forbidden' using errcode='42501';
  end if;
  if v_quote.status <> 'draft' then raise exception 'quotation_must_be_draft_to_edit_details' using errcode='55000'; end if;
  if p_estimated_duration_days is not null and p_estimated_duration_days not between 1 and 3650 then
    raise exception 'quotation_duration_invalid' using errcode='22023';
  end if;
  if length(coalesce(p_project_title,''))>180 or length(coalesce(p_project_type,''))>80
     or length(coalesce(p_project_location,''))>240 or length(coalesce(p_scope_description,''))>12000
     or length(coalesce(p_payment_terms,''))>4000 or length(coalesce(p_exclusions,''))>4000
     or length(coalesce(p_assumptions,''))>4000 or length(coalesce(p_warranty_terms,''))>4000 then
    raise exception 'quotation_detail_field_too_long' using errcode='22023';
  end if;
  update public.quotations set
    project_title=nullif(trim(coalesce(p_project_title,'')),''),
    project_type=nullif(trim(coalesce(p_project_type,'')),''),
    project_location=nullif(trim(coalesce(p_project_location,'')),''),
    scope_description=nullif(trim(coalesce(p_scope_description,'')),''),
    estimated_duration_days=p_estimated_duration_days,
    payment_terms=nullif(trim(coalesce(p_payment_terms,'')),''),
    exclusions=nullif(trim(coalesce(p_exclusions,'')),''),
    assumptions=nullif(trim(coalesce(p_assumptions,'')),''),
    warranty_terms=nullif(trim(coalesce(p_warranty_terms,'')),''),
    updated_at=now()
  where id=p_quotation_id;

  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id)
  values(v_quote.organization_id,(select auth.uid()),'quotation.details_updated','quotation',p_quotation_id);
end;
$$;
revoke all on function public.update_quotation_details(uuid,text,text,text,text,integer,text,text,text,text) from public,anon;
grant execute on function public.update_quotation_details(uuid,text,text,text,text,integer,text,text,text,text) to authenticated;
