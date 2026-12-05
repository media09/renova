-- Public, revocable quotation links. Raw bearer tokens are never stored.
create table public.quotation_share_links (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  quotation_id uuid not null,
  token_hash text not null unique check (token_hash ~ '^[0-9a-f]{64}$'),
  snapshot jsonb not null,
  response_status text not null default 'pending'
    check (response_status in ('pending','accepted','changes_requested','rejected')),
  respondent_name text,
  respondent_email text,
  response_message text,
  responded_at timestamptz,
  expires_at timestamptz not null default (now() + interval '30 days'),
  revoked_at timestamptz,
  view_count integer not null default 0 check (view_count >= 0),
  last_viewed_at timestamptz,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  foreign key (quotation_id, organization_id)
    references public.quotations(id, organization_id) on delete cascade,
  unique (id, organization_id)
);
create index quotation_share_links_org_quote_idx
  on public.quotation_share_links(organization_id, quotation_id, created_at desc);
create index quotation_share_links_expiry_idx
  on public.quotation_share_links(expires_at) where revoked_at is null;
alter table public.quotation_share_links enable row level security;
revoke all on public.quotation_share_links from public, anon, authenticated;
grant all on public.quotation_share_links to service_role;

create or replace function public.convert_accepted_quotation_to_project(
  p_quotation_id uuid,
  p_project_name text,
  p_site_name text,
  p_site_address text default null,
  p_site_city text default null
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_quote public.quotations%rowtype;
  v_client_name text;
  v_project_id uuid;
  v_site_id uuid;
  v_user_id uuid := (select auth.uid());
begin
  if v_user_id is null then
    raise exception 'authentication_required' using errcode = '42501';
  end if;
  if length(trim(coalesce(p_project_name,''))) < 2
     or length(trim(coalesce(p_site_name,''))) < 2 then
    raise exception 'project_and_site_names_required' using errcode = '22023';
  end if;

  select * into v_quote
  from public.quotations
  where id = p_quotation_id
  for update;

  if not found then
    raise exception 'quotation_not_found' using errcode = 'P0002';
  end if;
  if not public.has_organization_permission(v_quote.organization_id,'projects.manage')
     or not public.has_organization_permission(v_quote.organization_id,'sites.manage') then
    raise exception 'project_and_site_permissions_required' using errcode = '42501';
  end if;
  if v_quote.status not in ('accepted','converted') then
    raise exception 'quotation_must_be_accepted_before_project_creation' using errcode = '55000';
  end if;

  if v_quote.project_id is not null then
    select s.id into v_site_id
    from public.construction_sites s
    where s.project_id = v_quote.project_id
      and s.organization_id = v_quote.organization_id
    order by s.created_at
    limit 1;
    return jsonb_build_object('project_id',v_quote.project_id,'site_id',v_site_id,'already_created',true);
  end if;

  select c.display_name into v_client_name
  from public.clients c
  where c.id = v_quote.client_id
    and c.organization_id = v_quote.organization_id;

  insert into public.projects(
    organization_id, client_id, name, description, status, currency_code, budget, created_by
  ) values (
    v_quote.organization_id,
    v_quote.client_id,
    trim(p_project_name),
    concat('Projet issu du devis ',v_quote.number,
      case when coalesce(v_client_name,'') <> '' then ' — Client : '||v_client_name else '' end,
      case when coalesce(v_quote.notes,'') <> '' then E'\n\n'||v_quote.notes else '' end),
    'planning',
    v_quote.currency_code,
    v_quote.total,
    v_user_id
  ) returning id into v_project_id;

  insert into public.construction_sites(
    organization_id, project_id, name, address, city, status, created_by
  ) values (
    v_quote.organization_id, v_project_id, trim(p_site_name),
    nullif(trim(coalesce(p_site_address,'')),''),
    nullif(trim(coalesce(p_site_city,'')),''),
    'active', v_user_id
  ) returning id into v_site_id;

  update public.quotations
  set project_id = v_project_id, updated_at = now()
  where id = p_quotation_id;

  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
  values (
    v_quote.organization_id,v_user_id,'quotation.converted_to_project',
    'project',v_project_id,
    jsonb_build_object('quotation_id',p_quotation_id,'quotation_number',v_quote.number,'site_id',v_site_id)
  );

  return jsonb_build_object('project_id',v_project_id,'site_id',v_site_id,'already_created',false);
end;
$$;
revoke all on function public.convert_accepted_quotation_to_project(uuid,text,text,text,text) from public, anon;
grant execute on function public.convert_accepted_quotation_to_project(uuid,text,text,text,text) to authenticated;
