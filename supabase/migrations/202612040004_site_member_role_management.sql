create or replace function public.set_site_member_role(p_site_id uuid,p_user_id uuid,p_role_key text)
returns void language plpgsql security definer set search_path = ''
as $function$
declare v_org uuid;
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
    where site_id=p_site_id and user_id=p_user_id and status='active';
  if not found then raise exception 'Membre actif introuvable.' using errcode='P0002'; end if;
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
