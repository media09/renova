create or replace function public.site_pending_invitations(p_site_id uuid)
returns table(
  invitation_id uuid,
  invited_email text,
  role_key text,
  invited_by_name text,
  created_at timestamptz,
  expires_at timestamptz,
  permission_keys text[],
  requires_code boolean
)
language plpgsql
security definer
set search_path=''
as $function$
begin
  if (select auth.uid()) is null then
    raise exception 'Authentification requise.' using errcode='42501';
  end if;
  if not public.can_manage_site_members(p_site_id) then
    raise exception 'Vous ne pouvez pas consulter les invitations de ce chantier.' using errcode='42501';
  end if;
  return query
  select i.id,i.invited_email,i.role_key,
    coalesce(p.full_name,'Responsable du chantier'),
    i.created_at,i.expires_at,i.permission_keys,i.requires_code
  from public.site_invitations i
  left join public.profiles p on p.id=i.invited_by
  where i.site_id=p_site_id
    and i.accepted_at is null
    and i.declined_at is null
    and i.revoked_at is null
    and i.expires_at>now()
  order by i.created_at desc;
end;
$function$;

revoke all on function public.site_pending_invitations(uuid) from public,anon;
grant execute on function public.site_pending_invitations(uuid) to authenticated;
