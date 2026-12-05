create or replace function public.set_site_member_permission(
  p_site_id uuid,p_user_id uuid,p_permission_key text,p_granted boolean
) returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not public.is_site_primary_admin(p_site_id) then
    raise exception 'Seul le responsable principal peut modifier les permissions.' using errcode='42501';
  end if;
  if p_permission_key not in ('members.manage','members.read','sites.manage','tasks.manage','teams.manage',
    'reports.publish','observations.create','documents.read','documents.manage','finance.read',
    'finance.create','finance.update','finance.approve','chat.read','chat.post') then
    raise exception 'Permission invalide.' using errcode='22023';
  end if;
  if not exists(select 1 from public.site_members where site_id=p_site_id and user_id=p_user_id and status='active') then
    raise exception 'Membre actif introuvable.' using errcode='P0002';
  end if;
  if p_permission_key='chat.read' and not p_granted then
    delete from public.site_member_permissions where site_id=p_site_id and user_id=p_user_id and permission_key='chat.post';
  end if;
  if p_permission_key='chat.post' and p_granted then
    insert into public.site_member_permissions(site_id,user_id,permission_key,granted_by)
      values(p_site_id,p_user_id,'chat.read',(select auth.uid()))
      on conflict(site_id,user_id,permission_key) do nothing;
  end if;
  if p_granted then
    insert into public.site_member_permissions(site_id,user_id,permission_key,granted_by)
      values(p_site_id,p_user_id,p_permission_key,(select auth.uid()))
      on conflict(site_id,user_id,permission_key) do update set granted_by=excluded.granted_by,created_at=now();
  else
    delete from public.site_member_permissions
      where site_id=p_site_id and user_id=p_user_id and permission_key=p_permission_key;
  end if;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    select sm.organization_id,(select auth.uid()),case when p_granted then 'site.permission_granted' else 'site.permission_revoked' end,
      'site_member',p_user_id,jsonb_build_object('site_id',p_site_id,'permission',p_permission_key)
    from public.site_members sm where sm.site_id=p_site_id and sm.user_id=p_user_id;
end;
$$;


revoke all on function public.set_site_member_permission(uuid,uuid,text,boolean) from public,anon;
grant execute on function public.set_site_member_permission(uuid,uuid,text,boolean) to authenticated;
