create or replace function public.set_site_member_permission(
  p_site_id uuid,p_user_id uuid,p_permission_key text,p_granted boolean
) returns void language plpgsql security definer set search_path=''
as $function$
declare v_org uuid;
begin
  if not public.is_site_primary_admin(p_site_id) then
    raise exception 'Seul le responsable principal peut modifier les permissions.' using errcode='42501';
  end if;
  if not exists(select 1 from public.site_members where site_id=p_site_id and user_id=p_user_id and status='active') then
    raise exception 'Membre actif introuvable.' using errcode='P0002';
  end if;
  if p_permission_key not in (
    'members.manage','members.read','sites.manage','tasks.manage','teams.manage',
    'reports.publish','observations.create','documents.read','documents.manage',
    'finance.read','finance.create','finance.update','finance.approve',
    'chat.read','chat.post'
  ) then
    raise exception 'Permission de chantier invalide.' using errcode='22023';
  end if;
  if exists(select 1 from public.construction_sites where id=p_site_id and created_by=p_user_id) then
    raise exception 'Le responsable principal possède déjà les droits de gestion du chantier.' using errcode='42501';
  end if;
  if p_permission_key='finance.read' then
    update public.site_members set can_view_finances=p_granted where site_id=p_site_id and user_id=p_user_id;
  elsif p_permission_key='documents.read' then
    update public.site_members set can_view_documents=p_granted where site_id=p_site_id and user_id=p_user_id;
  elsif p_permission_key='observations.create' then
    update public.site_members set can_post_observations=p_granted where site_id=p_site_id and user_id=p_user_id;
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
      on conflict(site_id,user_id,permission_key) do update set granted_by=excluded.granted_by;
  else
    delete from public.site_member_permissions
      where site_id=p_site_id and user_id=p_user_id and permission_key=p_permission_key;
  end if;
  select organization_id into v_org from public.construction_sites where id=p_site_id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_org,(select auth.uid()),case when p_granted then 'site.permission_granted' else 'site.permission_revoked' end,
      'site_member',p_user_id,jsonb_build_object('site_id',p_site_id,'permission',p_permission_key));
  insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
    values(p_user_id,v_org,'site_permissions_changed','Permissions de chantier modifiées',
      'Vos permissions sur un chantier ont été modifiées.',
      jsonb_build_object('site_id',p_site_id,'permission',p_permission_key,'granted',p_granted));
end;
$function$;
drop trigger if exists grant_default_site_member_permissions on public.site_members;
create trigger grant_default_site_member_permissions
after insert or update of status on public.site_members
for each row execute function public.grant_default_site_member_permissions();
revoke all on function public.set_site_member_permission(uuid,uuid,text,boolean) from public,anon;
grant execute on function public.set_site_member_permission(uuid,uuid,text,boolean) to authenticated;
