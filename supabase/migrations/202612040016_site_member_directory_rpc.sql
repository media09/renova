create or replace function public.site_member_directory(p_site_id uuid)
returns table(user_id uuid,full_name text,role_key text)
language plpgsql stable security definer set search_path = ''
as $function$
begin
  if not public.is_site_member(p_site_id) then
    raise exception 'Vous devez être membre du chantier.' using errcode='42501';
  end if;
  if not (
    public.can_manage_site_members(p_site_id)
    or public.has_site_permission(p_site_id,'members.read')
    or public.has_site_permission(p_site_id,'tasks.manage')
    or public.has_site_permission(p_site_id,'teams.manage')
    or public.has_site_permission(p_site_id,'chat.read')
  ) then
    raise exception 'Accès à la liste des membres non autorisé.' using errcode='42501';
  end if;
  return query
    select sm.user_id,coalesce(nullif(trim(p.full_name),''),'Membre RENOVA'),sm.role_key
    from public.site_members sm
    left join public.profiles p on p.id=sm.user_id
    where sm.site_id=p_site_id and sm.status='active'
    order by lower(coalesce(p.full_name,'')),sm.joined_at;
end;
$function$;
revoke all on function public.site_member_directory(uuid) from public,anon;
grant execute on function public.site_member_directory(uuid) to authenticated;
