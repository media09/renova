create or replace function public.my_site_invitation_history()
returns table(invitation_id uuid,site_id uuid,site_name text,role_key text,created_at timestamptz,
  expires_at timestamptz,accepted_at timestamptz,declined_at timestamptz,revoked_at timestamptz,
  site_status text,invitation_status text)
language sql security definer set search_path = ''
as $function$
  select i.id,s.id,s.name,i.role_key,i.created_at,i.expires_at,i.accepted_at,i.declined_at,i.revoked_at,s.status,
    case when i.accepted_at is not null then 'accepted'
      when i.declined_at is not null then 'declined'
      when i.revoked_at is not null then 'revoked'
      when i.expires_at<=now() then 'expired'
      when s.status not in ('planned','active') then 'closed'
      else 'pending' end
  from public.site_invitations i
  join public.construction_sites s on s.id=i.site_id
  where lower(i.invited_email)=(select lower(email) from auth.users where id=(select auth.uid()))
  order by i.created_at desc limit 100
$function$;
revoke all on function public.my_site_invitation_history() from public,anon;
grant execute on function public.my_site_invitation_history() to authenticated;
