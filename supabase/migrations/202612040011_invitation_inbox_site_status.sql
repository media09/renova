drop function if exists public.my_site_invitations();

create or replace function public.my_site_invitations()
returns table(invitation_id uuid,site_id uuid,site_name text,site_address text,site_city text,
  inviter_name text,role_key text,can_view_finances boolean,can_view_documents boolean,
  can_post_observations boolean,permission_keys text[],expires_at timestamptz,site_status text)
language sql security definer set search_path = ''
as $function$
  select i.id,s.id,s.name,s.address,s.city,coalesce(p.full_name,'Responsable du chantier'),
    i.role_key,i.can_view_finances,i.can_view_documents,i.can_post_observations,
    i.permission_keys,i.expires_at,s.status
  from public.site_invitations i
  join public.construction_sites s on s.id=i.site_id
  left join public.profiles p on p.id=i.invited_by
  where lower(i.invited_email)=(select lower(email) from auth.users where id=(select auth.uid()))
    and i.accepted_at is null and i.declined_at is null and i.revoked_at is null and i.expires_at>now()
    and s.status in ('planned','active')
  order by i.created_at desc
$function$;



revoke all on function public.my_site_invitations() from public,anon;
grant execute on function public.my_site_invitations() to authenticated;
