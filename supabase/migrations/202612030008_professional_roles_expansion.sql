alter table public.organization_members drop constraint if exists organization_members_role_key_check;
alter table public.organization_members add constraint organization_members_role_key_check
check (role_key in ('owner','admin','project_manager','engineer','architect','accountant','site_supervisor','procurement','mason','artisan','contractor','technician','supplier','member','client'));

alter table public.organization_role_permissions drop constraint if exists organization_role_permissions_role_key_check;
alter table public.organization_role_permissions add constraint organization_role_permissions_role_key_check
check (role_key in ('owner','admin','project_manager','engineer','architect','accountant','site_supervisor','procurement','mason','artisan','contractor','technician','supplier','member','client'));

alter table public.site_members drop constraint if exists site_members_role_key_check;
alter table public.site_members add constraint site_members_role_key_check
check (role_key in ('engineer','architect','project_manager','site_supervisor','mason','artisan','contractor','technician','supplier','owner','client','member'));

alter table public.site_invitations drop constraint if exists site_invitations_role_key_check;
alter table public.site_invitations add constraint site_invitations_role_key_check
check (role_key in ('engineer','architect','project_manager','site_supervisor','mason','artisan','contractor','technician','supplier','owner','client','member'));

insert into public.organization_role_permissions(role_key,permission_key) values
 ('architect','members.read'),('architect','projects.read'),('architect','sites.read'),('architect','reports.publish'),('architect','documents.manage'),
 ('mason','projects.read'),('mason','sites.read'),
 ('artisan','projects.read'),('artisan','sites.read'),('artisan','documents.manage'),
 ('contractor','members.read'),('contractor','projects.manage'),('contractor','sites.manage'),('contractor','reports.publish'),('contractor','documents.manage'),('contractor','inventory.manage'),('contractor','finance.read'),
 ('technician','projects.read'),('technician','sites.read'),('technician','documents.manage'),
 ('supplier','projects.read'),('supplier','inventory.manage')
on conflict do nothing;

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
declare v_organization_id uuid; v_id uuid;
begin
  if (select auth.uid()) is null then raise exception 'Authentification requise.' using errcode='42501'; end if;
  if p_role_key not in ('engineer','architect','project_manager','site_supervisor','mason','artisan','contractor','technician','supplier','owner','client','member') then
    raise exception 'Rôle d’invitation invalide.' using errcode='22023';
  end if;
  if p_expires_at<=now() or p_expires_at>now()+interval '14 days' then raise exception 'La durée de validité est invalide.' using errcode='22023'; end if;
  if p_token_hash !~ '^[0-9a-f]{64}$' then raise exception 'Jeton d’invitation invalide.' using errcode='22023'; end if;
  if p_invited_email !~* '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' then raise exception 'Adresse e-mail invalide.' using errcode='22023'; end if;
  select s.organization_id into v_organization_id from public.construction_sites s where s.id=p_site_id;
  if v_organization_id is null or not public.has_organization_permission(v_organization_id,'sites.manage') then
    raise exception 'Vous ne pouvez pas inviter de membre sur ce chantier.' using errcode='42501';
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
