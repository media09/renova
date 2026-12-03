create or replace function public.create_site_invitation(
  p_site_id uuid,
  p_invited_email text,
  p_role_key text,
  p_token_hash text,
  p_expires_at timestamptz,
  p_can_view_finances boolean default false,
  p_can_view_documents boolean default true,
  p_can_post_observations boolean default true
) returns table(invitation_id uuid,expires_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_organization_id uuid;
  v_id uuid;
  v_actor_email text;
  v_is_org_manager boolean;
begin
  if (select auth.uid()) is null then raise exception 'Authentification requise.' using errcode='42501'; end if;
  if p_role_key not in ('engineer','architect','project_manager','site_supervisor','mason','artisan','contractor','technician','supplier','owner','client','member') then
    raise exception 'Rôle d’invitation invalide.' using errcode='22023';
  end if;
  if p_expires_at<=now() or p_expires_at>now()+interval '14 days' then raise exception 'La durée de validité est invalide.' using errcode='22023'; end if;
  if p_token_hash !~ '^[0-9a-f]{64}$' then raise exception 'Jeton d’invitation invalide.' using errcode='22023'; end if;
  if p_invited_email !~* '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' then raise exception 'Adresse e-mail invalide.' using errcode='22023'; end if;

  select s.organization_id into v_organization_id from public.construction_sites s where s.id=p_site_id;
  if v_organization_id is null then raise exception 'Chantier introuvable.' using errcode='P0002'; end if;
  v_is_org_manager:=public.has_organization_permission(v_organization_id,'sites.manage');
  if not v_is_org_manager and not public.has_site_permission(p_site_id,'sites.manage') then
    raise exception 'Vous ne pouvez pas inviter de membre sur ce chantier.' using errcode='42501';
  end if;

  if not v_is_org_manager then
    select lower(u.email) into v_actor_email from auth.users u where u.id=(select auth.uid());
    if lower(trim(p_invited_email))=coalesce(v_actor_email,'') then
      raise exception 'Vous ne pouvez pas vous inviter vous-même.' using errcode='42501';
    end if;
    if p_can_view_finances then
      raise exception 'Seul un responsable de l’organisation peut accorder l’accès financier.' using errcode='42501';
    end if;
  end if;

  insert into public.site_invitations(site_id,organization_id,invited_email,role_key,can_view_finances,can_view_documents,can_post_observations,token_hash,invited_by,expires_at)
  values(p_site_id,v_organization_id,lower(trim(p_invited_email)),p_role_key,p_can_view_finances,p_can_view_documents,p_can_post_observations,p_token_hash,(select auth.uid()),p_expires_at)
  returning id into v_id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id)
  values(v_organization_id,(select auth.uid()),'site.invitation_created','site_invitation',v_id);
  return query select v_id,p_expires_at;
end;
$$;
revoke all on function public.create_site_invitation(uuid,text,text,text,timestamptz,boolean,boolean,boolean) from public,anon;
grant execute on function public.create_site_invitation(uuid,text,text,text,timestamptz,boolean,boolean,boolean) to authenticated;

create or replace function public.accept_site_invitation(p_token_hash text)
returns table(site_id uuid,role_key text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_invitation public.site_invitations%rowtype;
  v_existing public.site_members%rowtype;
  v_user_email text;
begin
  if (select auth.uid()) is null then raise exception 'Authentification requise.' using errcode='42501'; end if;
  if p_token_hash !~ '^[0-9a-f]{64}$' then raise exception 'Invitation invalide ou expirée.' using errcode='22023'; end if;

  select lower(u.email) into v_user_email from auth.users u where u.id=(select auth.uid());
  select i.* into v_invitation from public.site_invitations i where i.token_hash=p_token_hash for update;
  if not found or v_invitation.accepted_at is not null or v_invitation.revoked_at is not null or v_invitation.expires_at<=now() then
    raise exception 'Invitation invalide ou expirée.' using errcode='P0002';
  end if;
  if v_user_email is null or v_user_email<>lower(v_invitation.invited_email) then
    raise exception 'Connectez-vous avec l’adresse e-mail à laquelle l’invitation a été envoyée.' using errcode='42501';
  end if;

  select sm.* into v_existing from public.site_members sm
  where sm.site_id=v_invitation.site_id and sm.user_id=(select auth.uid()) for update;
  if found and v_existing.status='active' then
    if v_existing.role_key<>v_invitation.role_key
       or v_existing.can_view_finances<>v_invitation.can_view_finances
       or v_existing.can_view_documents<>v_invitation.can_view_documents
       or v_existing.can_post_observations<>v_invitation.can_post_observations then
      raise exception 'Vous êtes déjà membre de ce chantier. Un responsable doit modifier vos droits.' using errcode='55000';
    end if;
  else
    insert into public.site_members(
      site_id,organization_id,user_id,role_key,can_view_finances,can_view_documents,can_post_observations
    ) values (
      v_invitation.site_id,v_invitation.organization_id,(select auth.uid()),v_invitation.role_key,
      v_invitation.can_view_finances,v_invitation.can_view_documents,v_invitation.can_post_observations
    )
    on conflict on constraint site_members_pkey do update set
      role_key=excluded.role_key,
      status='active',
      revoked_at=null,
      can_view_finances=excluded.can_view_finances,
      can_view_documents=excluded.can_view_documents,
      can_post_observations=excluded.can_post_observations,
      joined_at=now();
  end if;

  update public.site_invitations set accepted_at=now() where id=v_invitation.id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id)
  values(v_invitation.organization_id,(select auth.uid()),'site.invitation_accepted','site_invitation',v_invitation.id);

  return query select v_invitation.site_id,v_invitation.role_key;
end;
$$;
revoke all on function public.accept_site_invitation(text) from public,anon;
grant execute on function public.accept_site_invitation(text) to authenticated;
