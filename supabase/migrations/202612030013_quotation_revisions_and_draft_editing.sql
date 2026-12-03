alter table public.quotations
  add column if not exists revision_of uuid,
  add column if not exists revision_number integer not null default 1;
alter table public.quotations
  add constraint quotations_revision_number_check check (revision_number>=1);
alter table public.quotations
  add constraint quotations_revision_of_organization_fkey
  foreign key (revision_of,organization_id)
  references public.quotations(id,organization_id) on delete restrict;
create index quotations_revision_chain_idx on public.quotations(organization_id,revision_of,revision_number);

create table public.quotation_revisions (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  quotation_id uuid not null,
  version_number integer not null check (version_number>=1),
  snapshot jsonb not null,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  foreign key (quotation_id,organization_id)
    references public.quotations(id,organization_id) on delete cascade,
  unique (quotation_id,version_number)
);
alter table public.quotation_revisions enable row level security;
revoke all on public.quotation_revisions from public,anon;
grant select on public.quotation_revisions to authenticated;
create policy quotation_revisions_read on public.quotation_revisions
for select to authenticated
using (public.has_organization_permission(organization_id,'finance.read'));

create or replace function public.guard_quotation_revision_immutability()
returns trigger language plpgsql set search_path=''
as $$
begin
  raise exception 'quotation_revision_snapshot_is_immutable' using errcode='55000';
end;
$$;
create trigger quotation_revision_immutable
before update or delete on public.quotation_revisions
for each row execute function public.guard_quotation_revision_immutability();
revoke all on function public.guard_quotation_revision_immutability() from public,anon,authenticated;

create or replace function public.update_quotation_draft(
  p_quotation_id uuid,
  p_lines jsonb,
  p_tax_total numeric,
  p_notes text default null
) returns jsonb
language plpgsql security definer set search_path=''
as $$
declare
  v_quote public.quotations%rowtype;
  v_line jsonb;
  v_position integer:=0;
  v_quantity numeric;
  v_price numeric;
  v_discount numeric;
  v_line_total numeric;
  v_subtotal numeric:=0;
  v_discount_total numeric:=0;
  v_total numeric;
  v_revision integer;
  v_description text;
  v_unit text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
  select * into v_quote from public.quotations where id=p_quotation_id for update;
  if not found or not public.has_organization_permission(v_quote.organization_id,'finance.manage') then
    raise exception 'quotation_not_found_or_forbidden' using errcode='42501';
  end if;
  if v_quote.status<>'draft' then raise exception 'only_draft_quotations_can_be_edited' using errcode='55000'; end if;
  if jsonb_typeof(p_lines)<>'array' or jsonb_array_length(p_lines)<1 or jsonb_array_length(p_lines)>200 then
    raise exception 'quotation_lines_invalid' using errcode='22023';
  end if;
  if p_tax_total is null or p_tax_total<0 or length(coalesce(p_notes,''))>4000 then
    raise exception 'quotation_totals_or_notes_invalid' using errcode='22023';
  end if;

  select coalesce(max(version_number),0)+1 into v_revision
  from public.quotation_revisions where quotation_id=p_quotation_id;
  insert into public.quotation_revisions(organization_id,quotation_id,version_number,snapshot,created_by)
  values(v_quote.organization_id,p_quotation_id,v_revision,
    jsonb_build_object('quotation',to_jsonb(v_quote),'lines',
      coalesce((select jsonb_agg(to_jsonb(l) order by l.position) from public.quotation_lines l where l.quotation_id=p_quotation_id),'[]'::jsonb)),
    (select auth.uid()));

  delete from public.quotation_lines where quotation_id=p_quotation_id;
  for v_line in select value from jsonb_array_elements(p_lines) loop
    v_position:=v_position+1;
    v_description:=nullif(trim(coalesce(v_line->>'description','')),'');
    v_unit:=coalesce(nullif(trim(coalesce(v_line->>'unit','')),''),'unité');
    begin
      v_quantity:=(v_line->>'quantity')::numeric;
      v_price:=(v_line->>'unit_price')::numeric;
      v_discount:=coalesce((v_line->>'discount_percent')::numeric,0);
    exception when others then
      raise exception 'quotation_line_numeric_value_invalid' using errcode='22023';
    end;
    if v_description is null or v_quantity<=0 or v_price<0 or v_discount<0 or v_discount>100 then
      raise exception 'quotation_line_validation_failed' using errcode='22023';
    end if;
    v_line_total:=round(v_quantity*v_price*(1-v_discount/100),2);
    v_subtotal:=v_subtotal+(v_quantity*v_price);
    v_discount_total:=v_discount_total+(v_quantity*v_price*v_discount/100);
    insert into public.quotation_lines(organization_id,quotation_id,position,description,unit,quantity,unit_price,discount_percent,line_total)
    values(v_quote.organization_id,p_quotation_id,v_position,v_description,v_unit,v_quantity,v_price,v_discount,v_line_total);
  end loop;

  v_total:=greatest(0,v_subtotal-v_discount_total+p_tax_total);
  update public.quotations set subtotal=round(v_subtotal,2),discount_total=round(v_discount_total,2),
    tax_total=p_tax_total,total=round(v_total,2),notes=nullif(trim(coalesce(p_notes,'')),''),
    updated_at=now() where id=p_quotation_id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
  values(v_quote.organization_id,(select auth.uid()),'quotation.draft_updated','quotation',p_quotation_id,
    jsonb_build_object('revision_snapshot',v_revision,'line_count',v_position,'total',round(v_total,2)));
  return jsonb_build_object('quotation_id',p_quotation_id,'revision_snapshot',v_revision,'subtotal',round(v_subtotal,2),
    'discount_total',round(v_discount_total,2),'tax_total',p_tax_total,'total',round(v_total,2));
end;
$$;
revoke all on function public.update_quotation_draft(uuid,jsonb,numeric,text) from public,anon;
grant execute on function public.update_quotation_draft(uuid,jsonb,numeric,text) to authenticated;

create or replace function public.create_quotation_revision(
  p_source_quotation_id uuid,
  p_new_quotation_id uuid
) returns jsonb
language plpgsql security definer set search_path=''
as $$
declare
  v_source public.quotations%rowtype;
  v_root uuid;
  v_next integer;
  v_number text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
  select * into v_source from public.quotations where id=p_source_quotation_id for update;
  if not found or not public.has_organization_permission(v_source.organization_id,'finance.manage') then
    raise exception 'quotation_not_found_or_forbidden' using errcode='42501';
  end if;
  if v_source.status not in ('sent','accepted','rejected','expired') or v_source.project_id is not null then
    raise exception 'quotation_cannot_be_revised_after_project_conversion' using errcode='55000';
  end if;
  v_root:=coalesce(v_source.revision_of,v_source.id);
  select coalesce(max(q.revision_number),1)+1 into v_next
  from public.quotations q
  where q.organization_id=v_source.organization_id
    and (q.id=v_root or q.revision_of=v_root);
  v_number:=v_source.number||'-R'||v_next;

  insert into public.quotations(
    id,organization_id,client_id,project_id,number,status,issue_date,valid_until,currency_code,
    subtotal,tax_total,discount_total,total,notes,created_by,
    project_title,project_type,project_location,scope_description,estimated_duration_days,
    payment_terms,exclusions,assumptions,warranty_terms,revision_of,revision_number
  ) values (
    p_new_quotation_id,v_source.organization_id,v_source.client_id,null,v_number,'draft',current_date,null,v_source.currency_code,
    v_source.subtotal,v_source.tax_total,v_source.discount_total,v_source.total,v_source.notes,(select auth.uid()),
    v_source.project_title,v_source.project_type,v_source.project_location,v_source.scope_description,v_source.estimated_duration_days,
    v_source.payment_terms,v_source.exclusions,v_source.assumptions,v_source.warranty_terms,v_root,v_next
  );

  insert into public.quotation_lines(organization_id,quotation_id,position,description,unit,quantity,unit_price,discount_percent,line_total)
  select organization_id,p_new_quotation_id,position,description,unit,quantity,unit_price,discount_percent,line_total
  from public.quotation_lines where quotation_id=p_source_quotation_id order by position;

  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
  values(v_source.organization_id,(select auth.uid()),'quotation.revision_created','quotation',p_new_quotation_id,
    jsonb_build_object('source_quotation_id',p_source_quotation_id,'revision_of',v_root,'revision_number',v_next,'number',v_number));
  return jsonb_build_object('quotation_id',p_new_quotation_id,'number',v_number,'revision_number',v_next);
end;
$$;
revoke all on function public.create_quotation_revision(uuid,uuid) from public,anon;
grant execute on function public.create_quotation_revision(uuid,uuid) to authenticated;
