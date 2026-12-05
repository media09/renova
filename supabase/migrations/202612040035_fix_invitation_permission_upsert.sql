CREATE OR REPLACE FUNCTION public.accept_site_invitation_by_id(p_invitation_id uuid)
 RETURNS TABLE(site_id uuid, role_key text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_inv public.site_invitations%rowtype; v_site public.construction_sites%rowtype; v_email text;
  v_existing public.site_members%rowtype; v_permission text;
begin
  if (select auth.uid()) is null then raise exception 'Authentification requise.' using errcode='42501'; end if;
  select lower(email) into v_email from auth.users where id=(select auth.uid());
  select s.* into v_site from public.construction_sites s
    join public.site_invitations i on i.site_id=s.id
    where i.id=p_invitation_id for update of s;
  if not found then raise exception 'Invitation introuvable.' using errcode='P0002'; end if;
  select * into v_inv from public.site_invitations where id=p_invitation_id for update;
  if v_inv.accepted_at is not null or v_inv.declined_at is not null or v_inv.revoked_at is not null or v_inv.expires_at<=now()
     or lower(v_inv.invited_email) is distinct from v_email then
    raise exception 'Invitation invalide, expirée ou destinée à une autre adresse.' using errcode='42501';
  end if;
  if v_site.status not in ('planned','active') then raise exception 'Ce chantier est fermé aux nouvelles adhésions.' using errcode='55000'; end if;
  select sm.* into v_existing from public.site_members sm where sm.site_id=v_site.id and sm.user_id=(select auth.uid()) for update;
  if found and v_existing.status='active' then raise exception 'Vous êtes déjà membre de ce chantier.' using errcode='55000'; end if;
  insert into public.site_members(site_id,organization_id,user_id,role_key,can_view_finances,can_view_documents,can_post_observations)
  values(v_site.id,v_site.organization_id,(select auth.uid()),v_inv.role_key,v_inv.can_view_finances,v_inv.can_view_documents,v_inv.can_post_observations)
  on conflict on constraint site_members_pkey do update set role_key=excluded.role_key,status='active',
    revoked_at=null,can_view_finances=excluded.can_view_finances,can_view_documents=excluded.can_view_documents,
    can_post_observations=excluded.can_post_observations,joined_at=now();
  foreach v_permission in array v_inv.permission_keys loop
    insert into public.site_member_permissions(site_id,user_id,permission_key,granted_by)
    values(v_site.id,(select auth.uid()),v_permission,v_inv.invited_by)
    on conflict on constraint site_member_permissions_pkey do update set granted_by=excluded.granted_by,created_at=now();
  end loop;
  update public.site_invitations set accepted_at=now() where id=v_inv.id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_site.organization_id,(select auth.uid()),'site.invitation_accepted','site_invitation',v_inv.id,
      jsonb_build_object('site_id',v_site.id,'role_key',v_inv.role_key));
  return query select v_site.id,v_inv.role_key;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.accept_site_invitation(p_token_hash text)
 RETURNS TABLE(site_id uuid, role_key text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_invitation public.site_invitations%rowtype; v_site public.construction_sites%rowtype;
  v_email text; v_existing public.site_members%rowtype; v_permission text;
begin
  if (select auth.uid()) is null then raise exception 'Authentification requise.' using errcode='42501'; end if;
  if p_token_hash !~ '^[0-9a-f]{64}$' then raise exception 'Invitation invalide ou expirée.' using errcode='22023'; end if;
  select lower(email) into v_email from auth.users where id=(select auth.uid());
  -- Read site id first, then lock site before invitation to serialize with lifecycle changes.
  select s.* into v_site from public.construction_sites s
    where s.id=(select i.site_id from public.site_invitations i where i.token_hash=p_token_hash)
    for update;
  if not found then raise exception 'Invitation invalide ou expirée.' using errcode='P0002'; end if;
  select i.* into v_invitation from public.site_invitations i
    where i.token_hash=p_token_hash for update;
  if not found or v_invitation.accepted_at is not null or v_invitation.declined_at is not null or v_invitation.revoked_at is not null
     or v_invitation.expires_at<=now() then
    raise exception 'Invitation invalide ou expirée.' using errcode='P0002';
  end if;
  if v_email is null or v_email<>lower(v_invitation.invited_email) then
    raise exception 'Connectez-vous avec l’adresse e-mail invitée.' using errcode='42501';
  end if;
  if v_site.status not in ('planned','active') then
    raise exception 'Ce chantier est fermé aux nouvelles adhésions.' using errcode='55000';
  end if;
  select sm.* into v_existing from public.site_members sm
    where sm.site_id=v_site.id and sm.user_id=(select auth.uid()) for update;
  if found and v_existing.status='active' then
    raise exception 'Vous êtes déjà membre de ce chantier.' using errcode='55000';
  end if;
  insert into public.site_members(site_id,organization_id,user_id,role_key,
    can_view_finances,can_view_documents,can_post_observations)
  values(v_site.id,v_site.organization_id,(select auth.uid()),v_invitation.role_key,
    v_invitation.can_view_finances,v_invitation.can_view_documents,v_invitation.can_post_observations)
  on conflict on constraint site_members_pkey do update set role_key=excluded.role_key,status='active',
    revoked_at=null,can_view_finances=excluded.can_view_finances,
    can_view_documents=excluded.can_view_documents,can_post_observations=excluded.can_post_observations,
    joined_at=now();
  foreach v_permission in array v_invitation.permission_keys loop
    insert into public.site_member_permissions(site_id,user_id,permission_key,granted_by)
    values(v_site.id,(select auth.uid()),v_permission,v_invitation.invited_by)
    on conflict on constraint site_member_permissions_pkey do update set granted_by=excluded.granted_by,created_at=now();
  end loop;
  update public.site_invitations set accepted_at=now() where id=v_invitation.id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_site.organization_id,(select auth.uid()),'site.invitation_accepted','site_invitation',
      v_invitation.id,jsonb_build_object('site_id',v_site.id,'role_key',v_invitation.role_key));
  return query select v_site.id,v_invitation.role_key;
end;
$function$
;
revoke all on function public.accept_site_invitation_by_id(uuid) from public,anon;
grant execute on function public.accept_site_invitation_by_id(uuid) to authenticated;
revoke all on function public.accept_site_invitation(text) from public,anon;
grant execute on function public.accept_site_invitation(text) to authenticated;
