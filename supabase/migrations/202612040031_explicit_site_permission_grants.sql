create or replace function public.has_site_permission(p_site_id uuid,p_permission text)
returns boolean language sql stable security definer set search_path=''
as $function$
  select exists (
    select 1 from public.site_members sm
    where sm.site_id=p_site_id and sm.user_id=(select auth.uid()) and sm.status='active'
      and exists (
        select 1 from public.site_member_permissions p
        where p.site_id=p_site_id and p.user_id=sm.user_id and p.permission_key=p_permission
      )
  )
$function$;
revoke all on function public.has_site_permission(uuid,text) from public,anon;
grant execute on function public.has_site_permission(uuid,text) to authenticated;

create or replace function public.grant_default_site_member_permissions()
returns trigger language plpgsql security definer set search_path=''
as $function$
declare
  v_granter uuid;
  v_invitation_permissions text[]:='{}';
  v_permissions text[]:=array['chat.read','chat.post']::text[];
begin
  if new.status<>'active' then return new; end if;
  select coalesce(i.invited_by,s.created_by),coalesce(i.permission_keys,'{}')
    into v_granter,v_invitation_permissions
  from public.construction_sites s
  left join lateral (
    select si.invited_by,si.permission_keys
    from public.site_invitations si
    join auth.users u on lower(u.email)=lower(si.invited_email)
    where si.site_id=new.site_id and u.id=new.user_id
      and si.accepted_at is null and si.declined_at is null and si.revoked_at is null
      and si.expires_at>now()
    order by si.created_at desc limit 1
  ) i on true
  where s.id=new.site_id;
  if v_granter is null then
    select created_by into v_granter from public.construction_sites where id=new.site_id;
  end if;
  if new.can_view_finances then v_permissions:=array_append(v_permissions,'finance.read'); end if;
  if new.can_view_documents then v_permissions:=array_append(v_permissions,'documents.read'); end if;
  if new.can_post_observations then v_permissions:=array_append(v_permissions,'observations.create'); end if;
  if new.role_key in ('engineer','architect','project_manager','site_supervisor','contractor') then
    v_permissions:=array_append(v_permissions,'tasks.manage');
  end if;
  if new.can_post_observations and new.role_key in ('engineer','architect','project_manager','site_supervisor','contractor') then
    v_permissions:=array_append(v_permissions,'reports.publish');
  end if;
  if new.can_post_observations and new.role_key in ('project_manager','site_supervisor','contractor') then
    v_permissions:=array_append(v_permissions,'sites.manage');
  end if;
  v_permissions:=v_permissions||coalesce(v_invitation_permissions,'{}');
  insert into public.site_member_permissions(site_id,user_id,permission_key,granted_by)
    select new.site_id,new.user_id,p,v_granter from unnest(v_permissions) p
    on conflict(site_id,user_id,permission_key) do nothing;
  return new;
end;
$function$;
revoke all on function public.grant_default_site_member_permissions() from public,anon,authenticated;

create or replace function public.set_site_member_permission(
  p_site_id uuid,p_user_id uuid,p_permission_key text,p_granted boolean
) returns void language plpgsql security definer set search_path=''
as $function$
declare v_org uuid;
begin
  if not public.is_site_primary_admin(p_site_id) then
    raise exception 'Seul le responsable principal peut modifier les permissions.' using errcode='42501';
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
    update public.site_members set can_view_finances=p_granted where site_id=p_site_id and user_id=p_user_id and status='active';
  elsif p_permission_key='documents.read' then
    update public.site_members set can_view_documents=p_granted where site_id=p_site_id and user_id=p_user_id and status='active';
  elsif p_permission_key='observations.create' then
    update public.site_members set can_post_observations=p_granted where site_id=p_site_id and user_id=p_user_id and status='active';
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
revoke all on function public.set_site_member_permission(uuid,uuid,text,boolean) from public,anon;
grant execute on function public.set_site_member_permission(uuid,uuid,text,boolean) to authenticated;

create or replace function public.set_site_member_role(p_site_id uuid,p_user_id uuid,p_role_key text)
returns void language plpgsql security definer set search_path=''
as $function$
declare v_org uuid; v_can_post boolean;
begin
  if not public.is_site_primary_admin(p_site_id) then
    raise exception 'Seul le responsable principal peut modifier les rôles.' using errcode='42501';
  end if;
  if p_role_key not in ('engineer','architect','project_manager','site_supervisor','mason','artisan',
    'contractor','technician','supplier','owner','client','member','laborer') then
    raise exception 'Rôle de chantier invalide.' using errcode='22023';
  end if;
  if exists(select 1 from public.construction_sites where id=p_site_id and created_by=p_user_id) then
    raise exception 'Le rôle du responsable principal ne peut pas être modifié.' using errcode='42501';
  end if;
  update public.site_members set role_key=p_role_key
    where site_id=p_site_id and user_id=p_user_id and status='active'
    returning can_post_observations into v_can_post;
  if not found then raise exception 'Membre actif introuvable.' using errcode='P0002'; end if;
  delete from public.site_member_permissions
    where site_id=p_site_id and user_id=p_user_id
      and permission_key in ('tasks.manage','sites.manage','reports.publish');
  if p_role_key in ('engineer','architect','project_manager','site_supervisor','contractor') then
    insert into public.site_member_permissions(site_id,user_id,permission_key,granted_by)
      values(p_site_id,p_user_id,'tasks.manage',(select auth.uid()))
      on conflict(site_id,user_id,permission_key) do nothing;
  end if;
  if v_can_post and p_role_key in ('engineer','architect','project_manager','site_supervisor','contractor') then
    insert into public.site_member_permissions(site_id,user_id,permission_key,granted_by)
      values(p_site_id,p_user_id,'reports.publish',(select auth.uid()))
      on conflict(site_id,user_id,permission_key) do nothing;
  end if;
  if v_can_post and p_role_key in ('project_manager','site_supervisor','contractor') then
    insert into public.site_member_permissions(site_id,user_id,permission_key,granted_by)
      values(p_site_id,p_user_id,'sites.manage',(select auth.uid()))
      on conflict(site_id,user_id,permission_key) do nothing;
  end if;
  select organization_id into v_org from public.construction_sites where id=p_site_id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_org,(select auth.uid()),'site.member_role_changed','site_member',p_user_id,
      jsonb_build_object('site_id',p_site_id,'role_key',p_role_key));
  insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
    values(p_user_id,v_org,'site_role_changed','Rôle de chantier modifié',
      'Votre rôle sur un chantier a été modifié.',
      jsonb_build_object('site_id',p_site_id,'role_key',p_role_key));
end;
$function$;
revoke all on function public.set_site_member_role(uuid,uuid,text) from public,anon;
grant execute on function public.set_site_member_role(uuid,uuid,text) to authenticated;

insert into public.site_member_permissions(site_id,user_id,permission_key,granted_by)
select sm.site_id,sm.user_id,permission_key,s.created_by
from public.site_members sm
join public.construction_sites s on s.id=sm.site_id
cross join lateral unnest(
  array['chat.read','chat.post']::text[]
  || case when sm.can_view_finances then array['finance.read']::text[] else '{}'::text[] end
  || case when sm.can_view_documents then array['documents.read']::text[] else '{}'::text[] end
  || case when sm.can_post_observations then array['observations.create']::text[] else '{}'::text[] end
  || case when sm.role_key in ('engineer','architect','project_manager','site_supervisor','contractor') then array['tasks.manage']::text[] else '{}'::text[] end
  || case when sm.can_post_observations and sm.role_key in ('engineer','architect','project_manager','site_supervisor','contractor') then array['reports.publish']::text[] else '{}'::text[] end
  || case when sm.can_post_observations and sm.role_key in ('project_manager','site_supervisor','contractor') then array['sites.manage']::text[] else '{}'::text[] end
) as perms(permission_key)
where sm.status='active'
on conflict(site_id,user_id,permission_key) do nothing;
