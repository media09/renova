-- Create organizations through a trusted authenticated RPC.
-- The caller cannot choose created_by: it is always auth.uid().
create or replace function public.create_organization(
  p_name text,
  p_organization_type text default 'company',
  p_city text default null
)
returns public.organizations
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := (select auth.uid());
  v_organization public.organizations;
begin
  if v_user_id is null then
    raise exception 'Authentification requise pour créer une organisation.'
      using errcode = '42501';
  end if;

  if p_name is null or length(trim(p_name)) < 2 then
    raise exception 'Le nom de l’organisation doit contenir au moins deux caractères.'
      using errcode = '22023';
  end if;

  insert into public.organizations (
    name,
    organization_type,
    city,
    created_by
  )
  values (
    trim(p_name),
    coalesce(nullif(trim(p_organization_type), ''), 'company'),
    nullif(trim(p_city), ''),
    v_user_id
  )
  returning * into v_organization;

  return v_organization;
end;
$function$;

revoke all on function public.create_organization(text, text, text) from public, anon;
grant execute on function public.create_organization(text, text, text) to authenticated;
