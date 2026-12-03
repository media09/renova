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
  v_description text;
begin
  if v_user_id is null then
    raise exception 'authentication_required' using errcode = '42501';
  end if;
  if length(trim(coalesce(p_project_name,''))) < 2
     or length(trim(coalesce(p_site_name,''))) < 2 then
    raise exception 'project_and_site_names_required' using errcode = '22023';
  end if;

  select * into v_quote from public.quotations where id=p_quotation_id for update;
  if not found then raise exception 'quotation_not_found' using errcode='P0002'; end if;
  if not public.has_organization_permission(v_quote.organization_id,'projects.manage')
     or not public.has_organization_permission(v_quote.organization_id,'sites.manage') then
    raise exception 'project_and_site_permissions_required' using errcode='42501';
  end if;
  if v_quote.status not in ('accepted','converted') then
    raise exception 'quotation_must_be_accepted_before_project_creation' using errcode='55000';
  end if;

  if v_quote.project_id is not null then
    select s.id into v_site_id from public.construction_sites s
    where s.project_id=v_quote.project_id and s.organization_id=v_quote.organization_id
    order by s.created_at limit 1;
    return jsonb_build_object('project_id',v_quote.project_id,'site_id',v_site_id,'already_created',true);
  end if;

  select c.display_name into v_client_name from public.clients c
  where c.id=v_quote.client_id and c.organization_id=v_quote.organization_id;

  v_description := concat_ws(E'\n\n',
    'Projet issu du devis '||v_quote.number,
    case v_quote.project_type
      when 'building' then 'Nature : Construction neuve'
      when 'renovation' then 'Nature : Rénovation / réhabilitation'
      when 'architecture' then 'Nature : Études architecturales'
      when 'engineering' then 'Nature : Études techniques / ingénierie'
      when 'finishing' then 'Nature : Finitions et aménagement'
      when 'roadworks' then 'Nature : Voirie et terrassement'
      when 'other' then 'Nature : Autres travaux'
      else null end,
    nullif('Localisation : '||coalesce(v_quote.project_location,''),'Localisation : '),
    nullif('Durée estimée : '||coalesce(v_quote.estimated_duration_days::text,'')||' jours','Durée estimée :  jours'),
    nullif('Périmètre : '||coalesce(v_quote.scope_description,''),'Périmètre : '),
    nullif('Modalités de paiement : '||coalesce(v_quote.payment_terms,''),'Modalités de paiement : '),
    nullif('Prestations exclues : '||coalesce(v_quote.exclusions,''),'Prestations exclues : '),
    nullif('Hypothèses : '||coalesce(v_quote.assumptions,''),'Hypothèses : '),
    nullif('Garantie / réception : '||coalesce(v_quote.warranty_terms,''),'Garantie / réception : '),
    case when coalesce(v_client_name,'')<>'' then 'Client : '||v_client_name else null end,
    nullif(v_quote.notes,'')
  );

  insert into public.projects(organization_id,client_id,name,description,status,currency_code,budget,created_by)
  values(v_quote.organization_id,v_quote.client_id,trim(p_project_name),v_description,'planning',v_quote.currency_code,v_quote.total,v_user_id)
  returning id into v_project_id;

  insert into public.construction_sites(organization_id,project_id,name,address,city,status,created_by)
  values(v_quote.organization_id,v_project_id,trim(p_site_name),
    nullif(trim(coalesce(p_site_address,'')),''),
    nullif(trim(coalesce(p_site_city,'')),''),
    'active',v_user_id)
  returning id into v_site_id;

  update public.quotations set project_id=v_project_id,updated_at=now() where id=p_quotation_id;

  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
  values(v_quote.organization_id,v_user_id,'quotation.converted_to_project','project',v_project_id,
    jsonb_build_object('quotation_id',p_quotation_id,'quotation_number',v_quote.number,'site_id',v_site_id,
      'project_title',v_quote.project_title,'project_location',v_quote.project_location));

  return jsonb_build_object('project_id',v_project_id,'site_id',v_site_id,'already_created',false);
end;
$$;
