create or replace function public.accept_site_invitation(p_token_hash text)
returns table(site_id uuid,role_key text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_invitation public.site_invitations%rowtype;
  v_user_email text;
begin
  if (select auth.uid()) is null then raise exception 'Authentification requise.' using errcode='42501'; end if;
  if p_token_hash !~ '^[0-9a-f]{64}$' then raise exception 'Invitation invalide ou expirée.' using errcode='22023'; end if;

  select lower(u.email) into v_user_email from auth.users u where u.id=(select auth.uid());
  select i.* into v_invitation from public.site_invitations i where i.token_hash=p_token_hash for update;
  if not found or v_invitation.accepted_at is not null or v_invitation.revoked_at is not null or v_invitation.expires_at<=now() then
    raise exception 'Invitation invalide ou expirée.' using errcode='22023';
  end if;
  if v_user_email is null or v_user_email<>lower(v_invitation.invited_email) then
    raise exception 'Connectez-vous avec l’adresse e-mail à laquelle l’invitation a été envoyée.' using errcode='42501';
  end if;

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

  update public.site_invitations set accepted_at=now() where id=v_invitation.id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id)
  values(v_invitation.organization_id,(select auth.uid()),'site.invitation_accepted','site_invitation',v_invitation.id);

  return query select v_invitation.site_id,v_invitation.role_key;
end;
$$;
revoke all on function public.accept_site_invitation(text) from public,anon;
grant execute on function public.accept_site_invitation(text) to authenticated;
