-- RENOVA: chantier lifecycle, secure invitations, site permissions,
-- teams, individual task accountability, and site conversations.
-- All authorization is enforced in PostgreSQL; Flutter is only a client.

alter table public.construction_sites
  add column if not exists completed_at timestamptz,
  add column if not exists completed_by uuid references auth.users(id) on delete set null,
  add column if not exists completion_note text,
  add column if not exists reopened_at timestamptz,
  add column if not exists reopened_by uuid references auth.users(id) on delete set null,
  add column if not exists lifecycle_updated_at timestamptz;

create or replace function public.validate_site_membership()
returns trigger language plpgsql security definer set search_path = ''
as $function$
begin
  if not exists(select 1 from public.construction_sites s where s.id=new.site_id and s.organization_id=new.organization_id) then
    raise exception 'Le membre doit être associé au chantier de la même organisation.' using errcode='23503';
  end if;
  if new.role_key not in ('engineer','architect','project_manager','site_supervisor','mason','artisan',
    'contractor','technician','supplier','owner','client','member','laborer') then
    raise exception 'Rôle de chantier invalide.' using errcode='22023';
  end if;
  return new;
end;
$function$;
revoke all on function public.validate_site_membership() from public,anon,authenticated;

create table if not exists public.site_member_permissions (
  site_id uuid not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  permission_key text not null check (permission_key in (
    'members.manage','members.read','sites.manage','tasks.manage','teams.manage',
    'reports.publish','observations.create','documents.read','documents.manage',
    'finance.read','finance.create','finance.update','finance.approve',
    'chat.read','chat.post'
  )),
  granted_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  primary key(site_id,user_id,permission_key),
  foreign key(site_id,user_id) references public.site_members(site_id,user_id) on delete cascade
);
create index if not exists site_member_permissions_user_idx
  on public.site_member_permissions(user_id,site_id);
alter table public.site_member_permissions enable row level security;

create or replace function public.is_site_primary_admin(p_site_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.construction_sites s
    where s.id=p_site_id and s.created_by=(select auth.uid())
  )
$$;

create or replace function public.can_manage_site_members(p_site_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select public.is_site_primary_admin(p_site_id)
    or exists (
      select 1 from public.site_member_permissions p
      join public.site_members sm on sm.site_id=p.site_id and sm.user_id=p.user_id and sm.status='active'
      where p.site_id=p_site_id and p.user_id=(select auth.uid())
        and p.permission_key='members.manage'
    )
$$;

create or replace function public.has_site_permission(p_site_id uuid,p_permission text)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1
    from public.site_members sm
    join public.construction_sites s on s.id=sm.site_id and s.organization_id=sm.organization_id
    where sm.site_id=p_site_id and sm.user_id=(select auth.uid()) and sm.status='active'
      and (
        public.has_organization_permission(s.organization_id,p_permission)
        or (p_permission='finance.read' and sm.can_view_finances)
        or (p_permission='documents.read' and sm.can_view_documents)
        or (p_permission='observations.create' and sm.can_post_observations)
        or (p_permission='reports.publish' and sm.role_key in ('engineer','architect','project_manager','site_supervisor','contractor') and sm.can_post_observations)
        or (p_permission='sites.manage' and sm.role_key in ('project_manager','site_supervisor','contractor') and sm.can_post_observations)
        or (p_permission='tasks.manage' and sm.role_key in ('engineer','architect','project_manager','site_supervisor','contractor'))
        or p_permission in ('chat.read','chat.post')
        or exists (
          select 1 from public.site_member_permissions p
          where p.site_id=p_site_id and p.user_id=sm.user_id and p.permission_key=p_permission
        )
      )
  )
$$;

drop policy if exists site_member_permissions_read on public.site_member_permissions;
create policy site_member_permissions_read on public.site_member_permissions
for select to authenticated
using (user_id=(select auth.uid()) or public.can_manage_site_members(site_id));
drop policy if exists site_member_permissions_manage on public.site_member_permissions;
create policy site_member_permissions_manage on public.site_member_permissions
for all to authenticated
using (public.is_site_primary_admin(site_id))
with check (public.is_site_primary_admin(site_id));
grant select,insert,update,delete on public.site_member_permissions to authenticated;

-- Status changes are possible only through the primary-admin RPC below.
create or replace function public.guard_site_lifecycle_update()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if new.status is distinct from old.status then
    if current_setting('renova.site_lifecycle_rpc',true) is distinct from 'on'
       or (select auth.uid()) is null
       or new.created_by is distinct from (select auth.uid()) then
      raise exception 'Seul le responsable principal peut modifier le statut du chantier.'
        using errcode='42501';
    end if;
  end if;
  return new;
end;
$$;
drop trigger if exists construction_sites_lifecycle_guard on public.construction_sites;
create trigger construction_sites_lifecycle_guard
before update of status on public.construction_sites
for each row execute function public.guard_site_lifecycle_update();

create or replace function public.set_site_lifecycle(
  p_site_id uuid,
  p_status text,
  p_reason text
) returns public.construction_sites
language plpgsql security definer set search_path = ''
as $$
declare v_site public.construction_sites%rowtype;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentification requise.' using errcode='42501';
  end if;
  if p_status not in ('planned','active','paused','completed','archived') then
    raise exception 'Statut de chantier invalide.' using errcode='22023';
  end if;
  if length(trim(coalesce(p_reason,''))) < 5 then
    raise exception 'Indiquez un motif d’au moins 5 caractères.' using errcode='22023';
  end if;
  select * into v_site from public.construction_sites
  where id=p_site_id for update;
  if not found then raise exception 'Chantier introuvable.' using errcode='P0002'; end if;
  if v_site.created_by is distinct from (select auth.uid()) then
    raise exception 'Seul le responsable principal peut clôturer ou rouvrir ce chantier.'
      using errcode='42501';
  end if;
  if v_site.status=p_status then
    raise exception 'Le chantier possède déjà ce statut.' using errcode='55000';
  end if;
  if v_site.status='completed' and p_status<>'active' then
    raise exception 'Un chantier terminé ne peut être rouvert qu’en statut En cours.'
      using errcode='55000';
  end if;
  if v_site.status='archived' then
    raise exception 'Un chantier archivé ne peut pas être réactivé.' using errcode='55000';
  end if;
  if p_status='completed' and v_site.status not in ('planned','active','paused') then
    raise exception 'Transition de clôture non autorisée.' using errcode='55000';
  end if;
  if v_site.status='completed' and p_status='active' then
    perform set_config('renova.site_lifecycle_rpc','on',true);
    update public.construction_sites
      set status='active', reopened_at=now(), reopened_by=(select auth.uid()),
          lifecycle_updated_at=now(), updated_at=now()
      where id=p_site_id returning * into v_site;
    insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
      values(v_site.organization_id,(select auth.uid()),'site.reopened','construction_site',p_site_id,
        jsonb_build_object('reason',trim(p_reason),'previous_status','completed','new_status','active'));
    insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
      select sm.user_id,v_site.organization_id,'site_reopened','Chantier réouvert',
        'Le chantier « '||v_site.name||' » a été réouvert.',
        jsonb_build_object('site_id',p_site_id,'status','active')
      from public.site_members sm where sm.site_id=p_site_id and sm.status='active'
        and sm.user_id<>(select auth.uid());
    return v_site;
  end if;
  if p_status='completed' then
    perform set_config('renova.site_lifecycle_rpc','on',true);
    update public.construction_sites
      set status='completed',completed_at=now(),completed_by=(select auth.uid()),
          completion_note=trim(p_reason),lifecycle_updated_at=now(),updated_at=now()
      where id=p_site_id returning * into v_site;
    insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
      values(v_site.organization_id,(select auth.uid()),'site.completed','construction_site',p_site_id,
        jsonb_build_object('reason',trim(p_reason),'previous_status',v_site.status,'new_status','completed'));
    insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
      select sm.user_id,v_site.organization_id,'site_completed','Chantier terminé',
        'Le chantier « '||v_site.name||' » a été déclaré terminé.',
        jsonb_build_object('site_id',p_site_id,'status','completed')
      from public.site_members sm where sm.site_id=p_site_id and sm.status='active'
        and sm.user_id<>(select auth.uid());
    return v_site;
  end if;
  if (v_site.status,p_status) not in (('planned','active'),('planned','paused'),('active','paused'),('paused','active'),('active','archived'),('paused','archived'),('planned','archived')) then
    raise exception 'Transition de statut non autorisée.' using errcode='55000';
  end if;
  perform set_config('renova.site_lifecycle_rpc','on',true);
  update public.construction_sites
    set status=p_status,lifecycle_updated_at=now(),updated_at=now()
    where id=p_site_id returning * into v_site;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_site.organization_id,(select auth.uid()),'site.status_changed','construction_site',p_site_id,
      jsonb_build_object('reason',trim(p_reason),'new_status',p_status));
  return v_site;
end;
$$;
revoke all on function public.set_site_lifecycle(uuid,text,text) from public,anon;
grant execute on function public.set_site_lifecycle(uuid,text,text) to authenticated;
revoke all on function public.guard_site_lifecycle_update() from public,anon,authenticated;

-- Secure invitation creation, preview and acceptance. Codes are hashed at rest.
alter table public.site_invitations
  add column if not exists permission_keys text[] not null default '{}';

alter table public.site_members drop constraint if exists site_members_role_key_check;
alter table public.site_members add constraint site_members_role_key_check
  check (role_key in ('engineer','architect','project_manager','site_supervisor','mason','artisan',
    'contractor','technician','supplier','owner','client','member','laborer'));

create or replace function public.create_site_invitation_v2(
  p_site_id uuid,p_invited_email text,p_role_key text,p_token_hash text,
  p_invitation_code text,p_expires_at timestamptz,
  p_can_view_finances boolean default false,p_can_view_documents boolean default true,
  p_can_post_observations boolean default true,p_permission_keys text[] default '{}'
) returns table(invitation_id uuid,expires_at timestamptz,existing_account boolean)
language plpgsql security definer set search_path = ''
as $$
declare v_site public.construction_sites%rowtype; v_id uuid; v_user_id uuid;
  v_actor uuid := (select auth.uid()); v_is_primary boolean;
  v_allowed text[] := array['members.manage','members.read','sites.manage','tasks.manage','teams.manage',
    'reports.publish','observations.create','documents.read','documents.manage','finance.read',
    'finance.create','finance.update','finance.approve','chat.read','chat.post'];
begin
  if v_actor is null then raise exception 'Authentification requise.' using errcode='42501'; end if;
  if p_role_key not in ('engineer','architect','project_manager','site_supervisor','mason','artisan',
    'contractor','technician','supplier','owner','client','member','laborer','laborer') then
    raise exception 'Rôle d’invitation invalide.' using errcode='22023';
  end if;
  if p_expires_at<=now() or p_expires_at>now()+interval '7 days' then
    raise exception 'Une invitation est valable au maximum 7 jours.' using errcode='22023';
  end if;
  if p_token_hash !~ '^[0-9a-f]{64}$' or length(coalesce(p_invitation_code,'')) not between 32 and 64 then
    raise exception 'Code d’invitation invalide.' using errcode='22023';
  end if;
  if p_invited_email !~* '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' then
    raise exception 'Adresse e-mail invalide.' using errcode='22023';
  end if;
  if exists (select 1 from unnest(coalesce(p_permission_keys,'{}')) k where not (k=any(v_allowed))) then
    raise exception 'Une permission demandée est invalide.' using errcode='22023';
  end if;
  select * into v_site from public.construction_sites where id=p_site_id for update;
  if not found then raise exception 'Chantier introuvable.' using errcode='P0002'; end if;
  if v_site.status not in ('planned','active') then
    raise exception 'Ce chantier n’accepte plus de nouveaux membres (statut : '||v_site.status||').'
      using errcode='55000';
  end if;
  v_is_primary := v_site.created_by=v_actor;
  if not v_is_primary and not public.can_manage_site_members(p_site_id) then
    raise exception 'Seul le responsable principal ou un administrateur délégué peut inviter.'
      using errcode='42501';
  end if;
  if not v_is_primary and (p_can_view_finances or cardinality(coalesce(p_permission_keys,'{}'))>0) then
    raise exception 'Un administrateur délégué ne peut pas accorder de droits financiers ou administratifs supplémentaires.'
      using errcode='42501';
  end if;
  if lower(trim(p_invited_email))=(select lower(email) from auth.users where id=v_actor) then
    raise exception 'Vous ne pouvez pas vous inviter vous-même.' using errcode='42501';
  end if;
  select id into v_user_id from auth.users where lower(email)=lower(trim(p_invited_email)) limit 1;
  insert into public.site_invitations(site_id,organization_id,invited_email,role_key,
    can_view_finances,can_view_documents,can_post_observations,token_hash,invited_by,expires_at,permission_keys)
  values(p_site_id,v_site.organization_id,lower(trim(p_invited_email)),p_role_key,
    p_can_view_finances,p_can_view_documents,p_can_post_observations,p_token_hash,v_actor,p_expires_at,
    coalesce(p_permission_keys,'{}')) returning id into v_id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_site.organization_id,v_actor,'site.invitation_created','site_invitation',v_id,
      jsonb_build_object('email',lower(trim(p_invited_email)),'role',p_role_key,'expires_at',p_expires_at,
        'permissions',coalesce(p_permission_keys,'{}')));
  if v_user_id is not null then
    insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
    values(v_user_id,v_site.organization_id,'site_invitation','Invitation à rejoindre un chantier',
      'Vous êtes invité à rejoindre « '||v_site.name||' ».',
      jsonb_build_object('site_id',p_site_id,'invitation_id',v_id,'invitation_code',p_invitation_code,
        'role_key',p_role_key,'can_view_finances',p_can_view_finances,
        'can_view_documents',p_can_view_documents,'can_post_observations',p_can_post_observations,
        'permission_keys',coalesce(p_permission_keys,'{}'),'expires_at',p_expires_at));
  end if;
  return query select v_id,p_expires_at,v_user_id is not null;
end;
$$;

create or replace function public.preview_site_invitation(p_token_hash text)
returns table(invitation_id uuid,site_id uuid,site_name text,site_address text,site_city text,
  site_status text,inviter_name text,role_key text,can_view_finances boolean,
  can_view_documents boolean,can_post_observations boolean,permission_keys text[],expires_at timestamptz)
language plpgsql security definer set search_path = ''
as $$
declare v_email text;
begin
  if (select auth.uid()) is null then raise exception 'Authentification requise.' using errcode='42501'; end if;
  if p_token_hash !~ '^[0-9a-f]{64}$' then raise exception 'Code invalide ou expiré.' using errcode='22023'; end if;
  select lower(email) into v_email from auth.users where id=(select auth.uid());
  return query
  select i.id,s.id,s.name,s.address,s.city,s.status,coalesce(p.full_name,'Responsable du chantier'),
    i.role_key,i.can_view_finances,i.can_view_documents,i.can_post_observations,i.permission_keys,i.expires_at
  from public.site_invitations i
  join public.construction_sites s on s.id=i.site_id
  left join public.profiles p on p.id=i.invited_by
  where i.token_hash=p_token_hash and lower(i.invited_email)=v_email
    and i.accepted_at is null and i.revoked_at is null and i.expires_at>now()
    and s.status in ('planned','active');
  if not found then raise exception 'Invitation invalide, expirée, révoquée ou chantier fermé.' using errcode='P0002'; end if;
end;
$$;

create or replace function public.accept_site_invitation(p_token_hash text)
returns table(site_id uuid,role_key text)
language plpgsql security definer set search_path = ''
as $$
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
  if not found or v_invitation.accepted_at is not null or v_invitation.revoked_at is not null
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
    on conflict(site_id,user_id,permission_key) do update set granted_by=excluded.granted_by,created_at=now();
  end loop;
  update public.site_invitations set accepted_at=now() where id=v_invitation.id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_site.organization_id,(select auth.uid()),'site.invitation_accepted','site_invitation',
      v_invitation.id,jsonb_build_object('site_id',v_site.id,'role_key',v_invitation.role_key));
  return query select v_site.id,v_invitation.role_key;
end;
$$;

create or replace function public.revoke_site_invitation(p_invitation_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_inv public.site_invitations%rowtype;
begin
  select * into v_inv from public.site_invitations where id=p_invitation_id for update;
  if not found or not public.can_manage_site_members(v_inv.site_id) then
    raise exception 'Invitation introuvable ou accès refusé.' using errcode='42501';
  end if;
  if v_inv.accepted_at is not null then raise exception 'Une invitation acceptée ne peut pas être annulée.' using errcode='55000'; end if;
  update public.site_invitations set revoked_at=now() where id=p_invitation_id and revoked_at is null;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id)
    values(v_inv.organization_id,(select auth.uid()),'site.invitation_revoked','site_invitation',p_invitation_id);
end;
$$;


create or replace function public.accept_site_invitation_by_id(p_invitation_id uuid)
returns table(site_id uuid,role_key text)
language plpgsql security definer set search_path = ''
as $function$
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
  if v_inv.accepted_at is not null or v_inv.revoked_at is not null or v_inv.expires_at<=now()
     or lower(v_inv.invited_email) is distinct from v_email then
    raise exception 'Invitation invalide, expirée ou destinée à une autre adresse.' using errcode='42501';
  end if;
  if v_site.status not in ('planned','active') then raise exception 'Ce chantier est fermé aux nouvelles adhésions.' using errcode='55000'; end if;
  select * into v_existing from public.site_members where site_id=v_site.id and user_id=(select auth.uid()) for update;
  if found and v_existing.status='active' then raise exception 'Vous êtes déjà membre de ce chantier.' using errcode='55000'; end if;
  insert into public.site_members(site_id,organization_id,user_id,role_key,can_view_finances,can_view_documents,can_post_observations)
  values(v_site.id,v_site.organization_id,(select auth.uid()),v_inv.role_key,v_inv.can_view_finances,v_inv.can_view_documents,v_inv.can_post_observations)
  on conflict on constraint site_members_pkey do update set role_key=excluded.role_key,status='active',
    revoked_at=null,can_view_finances=excluded.can_view_finances,can_view_documents=excluded.can_view_documents,
    can_post_observations=excluded.can_post_observations,joined_at=now();
  foreach v_permission in array v_inv.permission_keys loop
    insert into public.site_member_permissions(site_id,user_id,permission_key,granted_by)
    values(v_site.id,(select auth.uid()),v_permission,v_inv.invited_by)
    on conflict(site_id,user_id,permission_key) do update set granted_by=excluded.granted_by,created_at=now();
  end loop;
  update public.site_invitations set accepted_at=now() where id=v_inv.id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_site.organization_id,(select auth.uid()),'site.invitation_accepted','site_invitation',v_inv.id,
      jsonb_build_object('site_id',v_site.id,'role_key',v_inv.role_key));
  return query select v_site.id,v_inv.role_key;
end;
$function$;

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

create or replace function public.remove_site_member(p_site_id uuid,p_user_id uuid,p_reason text)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_org uuid;
begin
  if not public.can_manage_site_members(p_site_id) then
    raise exception 'Vous ne pouvez pas retirer ce membre.' using errcode='42501';
  end if;
  if exists(select 1 from public.construction_sites where id=p_site_id and created_by=p_user_id) then
    raise exception 'Le responsable principal ne peut pas être retiré.' using errcode='42501';
  end if;
  if length(trim(coalesce(p_reason,'')))<3 then raise exception 'Indiquez un motif.' using errcode='22023'; end if;
  update public.site_members set status='revoked',revoked_at=now()
    where site_id=p_site_id and user_id=p_user_id and status='active';
  delete from public.site_member_permissions where site_id=p_site_id and user_id=p_user_id;
  select organization_id into v_org from public.construction_sites where id=p_site_id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_org,(select auth.uid()),'site.member_removed','site_member',p_user_id,
      jsonb_build_object('site_id',p_site_id,'reason',trim(p_reason)));
  insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
    values(p_user_id,v_org,'site_access_revoked','Accès au chantier retiré',
      'Votre accès à un chantier a été retiré.',jsonb_build_object('site_id',p_site_id));
end;
$$;


create or replace function public.my_site_invitations()
returns table(invitation_id uuid,site_id uuid,site_name text,site_address text,site_city text,
  inviter_name text,role_key text,can_view_finances boolean,can_view_documents boolean,
  can_post_observations boolean,permission_keys text[],expires_at timestamptz)
language sql security definer set search_path = ''
as $function$
  select i.id,s.id,s.name,s.address,s.city,coalesce(p.full_name,'Responsable du chantier'),
    i.role_key,i.can_view_finances,i.can_view_documents,i.can_post_observations,
    i.permission_keys,i.expires_at
  from public.site_invitations i
  join public.construction_sites s on s.id=i.site_id
  left join public.profiles p on p.id=i.invited_by
  where lower(i.invited_email)=(select lower(email) from auth.users where id=(select auth.uid()))
    and i.accepted_at is null and i.revoked_at is null and i.expires_at>now()
    and s.status in ('planned','active')
  order by i.created_at desc
$function$;

-- Teams and individual assignment records.
create table if not exists public.site_teams (
  id uuid primary key default gen_random_uuid(),
  site_id uuid not null,
  organization_id uuid not null,
  name text not null check(length(trim(name)) between 2 and 100),
  description text,
  leader_user_id uuid references auth.users(id) on delete set null,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(id,site_id),
  foreign key(site_id,organization_id) references public.construction_sites(id,organization_id) on delete cascade
);
create table if not exists public.site_team_members (
  team_id uuid not null,
  site_id uuid not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  team_role text not null default 'member' check(team_role in ('leader','member')),
  added_by uuid not null references auth.users(id),
  joined_at timestamptz not null default now(),
  primary key(team_id,user_id),
  foreign key(team_id,site_id) references public.site_teams(id,site_id) on delete cascade,
  foreign key(site_id,user_id) references public.site_members(site_id,user_id) on delete cascade
);
create index if not exists site_team_members_user_idx on public.site_team_members(user_id,site_id);
alter table public.site_teams enable row level security;
alter table public.site_team_members enable row level security;

create or replace function public.create_site_team(p_site_id uuid,p_name text,p_description text default null)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare v_org uuid; v_id uuid;
begin
  if not public.has_site_permission(p_site_id,'teams.manage') and not public.is_site_primary_admin(p_site_id) then
    raise exception 'Permission de gestion des équipes requise.' using errcode='42501';
  end if;
  select organization_id into v_org from public.construction_sites where id=p_site_id and status in ('planned','active');
  if v_org is null then raise exception 'Le chantier est fermé.' using errcode='55000'; end if;
  insert into public.site_teams(site_id,organization_id,name,description,created_by)
    values(p_site_id,v_org,trim(p_name),nullif(trim(p_description),''),(select auth.uid())) returning id into v_id;
  insert into public.site_conversations(site_id,organization_id,conversation_type,team_id,title,created_by)
    values(p_site_id,v_org,'team',v_id,trim(p_name),(select auth.uid()));
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_org,(select auth.uid()),'site.team_created','site_team',v_id,jsonb_build_object('site_id',p_site_id));
  return v_id;
end;
$$;

create or replace function public.set_site_team_member(p_team_id uuid,p_user_id uuid,p_added boolean,p_team_role text default 'member')
returns void language plpgsql security definer set search_path = ''
as $$
declare v_team public.site_teams%rowtype;
begin
  select * into v_team from public.site_teams where id=p_team_id;
  if not found or (not public.has_site_permission(v_team.site_id,'teams.manage') and not public.is_site_primary_admin(v_team.site_id)) then
    raise exception 'Gestion de cette équipe non autorisée.' using errcode='42501';
  end if;
  if p_added then
    if not exists(select 1 from public.site_members where site_id=v_team.site_id and user_id=p_user_id and status='active') then
      raise exception 'La personne doit d’abord être membre actif du chantier.' using errcode='23514';
    end if;
    if p_team_role not in ('leader','member') then raise exception 'Rôle d’équipe invalide.' using errcode='22023'; end if;
    insert into public.site_team_members(team_id,site_id,user_id,team_role,added_by)
      values(p_team_id,v_team.site_id,p_user_id,p_team_role,(select auth.uid()))
      on conflict(team_id,user_id) do update set team_role=excluded.team_role,added_by=excluded.added_by;
  else
    delete from public.site_team_members where team_id=p_team_id and user_id=p_user_id;
  end if;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_team.organization_id,(select auth.uid()),case when p_added then 'site.team_member_added' else 'site.team_member_removed' end,
      'site_team',p_team_id,jsonb_build_object('user_id',p_user_id));
end;
$$;

drop policy if exists site_teams_read on public.site_teams;
create policy site_teams_read on public.site_teams for select to authenticated
using (public.is_site_member(site_id));
drop policy if exists site_teams_manage on public.site_teams;
create policy site_teams_manage on public.site_teams for all to authenticated
using (public.has_site_permission(site_id,'teams.manage') or public.is_site_primary_admin(site_id))
with check (public.has_site_permission(site_id,'teams.manage') or public.is_site_primary_admin(site_id));
drop policy if exists site_team_members_read on public.site_team_members;
create policy site_team_members_read on public.site_team_members for select to authenticated
using (public.is_site_member(site_id));
drop policy if exists site_team_members_manage on public.site_team_members;
create policy site_team_members_manage on public.site_team_members for all to authenticated
using (public.has_site_permission(site_id,'teams.manage') or public.is_site_primary_admin(site_id))
with check (public.has_site_permission(site_id,'teams.manage') or public.is_site_primary_admin(site_id));
grant select,insert,update,delete on public.site_teams,public.site_team_members to authenticated;

create table if not exists public.site_task_assignments (
  id uuid primary key default gen_random_uuid(),
  task_id uuid not null references public.site_tasks(id) on delete cascade,
  site_id uuid not null,
  organization_id uuid not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  team_id uuid,
  assigned_by uuid not null references auth.users(id),
  response_status text not null default 'pending'
    check(response_status in ('pending','acknowledged','refused','clarification_requested','in_progress','blocked','completed')),
  response_note text,
  evidence_path text,
  assigned_at timestamptz not null default now(),
  acknowledged_at timestamptz,
  started_at timestamptz,
  refused_at timestamptz,
  blocked_at timestamptz,
  completed_at timestamptz,
  updated_at timestamptz not null default now(),
  unique(task_id,user_id),
  foreign key(site_id,organization_id) references public.construction_sites(id,organization_id) on delete cascade,
  foreign key(team_id,site_id) references public.site_teams(id,site_id) on delete cascade
);
create index if not exists site_task_assignments_user_status_idx on public.site_task_assignments(user_id,response_status,assigned_at desc);
create index if not exists site_task_assignments_site_task_idx on public.site_task_assignments(site_id,task_id);
create table if not exists public.site_task_assignment_events (
  id bigint generated always as identity primary key,
  assignment_id uuid not null references public.site_task_assignments(id) on delete cascade,
  task_id uuid not null references public.site_tasks(id) on delete cascade,
  site_id uuid not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  actor_id uuid not null references auth.users(id),
  event_type text not null,
  note text,
  created_at timestamptz not null default now()
);
create index if not exists site_task_assignment_events_assignment_idx on public.site_task_assignment_events(assignment_id,created_at);
alter table public.site_task_assignments enable row level security;
alter table public.site_task_assignment_events enable row level security;

drop policy if exists site_task_assignments_read on public.site_task_assignments;
create policy site_task_assignments_read on public.site_task_assignments for select to authenticated
using (user_id=(select auth.uid()) or public.has_site_permission(site_id,'tasks.manage'));
drop policy if exists site_task_assignment_events_read on public.site_task_assignment_events;
create policy site_task_assignment_events_read on public.site_task_assignment_events for select to authenticated
using (user_id=(select auth.uid()) or public.has_site_permission(site_id,'tasks.manage'));
grant select on public.site_task_assignments,public.site_task_assignment_events to authenticated;

create or replace function public.assign_site_task(p_task_id uuid,p_user_ids uuid[] default '{}',p_team_ids uuid[] default '{}')
returns integer language plpgsql security definer set search_path = ''
as $$
declare v_task public.site_tasks%rowtype; v_count integer;
begin
  select * into v_task from public.site_tasks where id=p_task_id for update;
  if not found then raise exception 'Tâche introuvable.' using errcode='P0002'; end if;
  if not public.has_site_permission(v_task.site_id,'tasks.manage') then
    raise exception 'Permission de gestion des tâches requise.' using errcode='42501';
  end if;
  if (select status from public.construction_sites where id=v_task.site_id) not in ('planned','active') then
    raise exception 'Le chantier est fermé aux nouvelles affectations.' using errcode='55000';
  end if;
  if exists (
    select 1 from unnest(coalesce(p_user_ids,'{}')) u
    where not exists(select 1 from public.site_members sm where sm.site_id=v_task.site_id and sm.user_id=u and sm.status='active')
  ) then raise exception 'Chaque personne affectée doit être membre actif du chantier.' using errcode='23514'; end if;
  if exists (
    select 1 from unnest(coalesce(p_team_ids,'{}')) t
    where not exists(select 1 from public.site_teams st where st.id=t and st.site_id=v_task.site_id)
  ) then raise exception 'Une équipe ne correspond pas à ce chantier.' using errcode='23514'; end if;
  insert into public.site_task_assignments(task_id,site_id,organization_id,user_id,team_id,assigned_by)
  select v_task.id,v_task.site_id,v_task.organization_id,rec.user_id,rec.team_id,(select auth.uid())
  from (
    select distinct x.user_id,null::uuid as team_id from unnest(coalesce(p_user_ids,'{}')) x(user_id)
    union
    select distinct tm.user_id,tm.team_id from public.site_team_members tm
      where tm.site_id=v_task.site_id and tm.team_id=any(coalesce(p_team_ids,'{}'))
  ) rec
  on conflict(task_id,user_id) do nothing;
  get diagnostics v_count = row_count;
  insert into public.site_task_assignment_events(assignment_id,task_id,site_id,user_id,actor_id,event_type)
    select a.id,a.task_id,a.site_id,a.user_id,(select auth.uid()),'assigned'
    from public.site_task_assignments a
    where a.task_id=v_task.id and a.assigned_by=(select auth.uid())
      and a.assigned_at=now()
      and a.response_status='pending';
  insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
    select a.user_id,v_task.organization_id,'task_assigned','Nouvelle tâche attribuée',
      'La tâche « '||v_task.title||' » vous a été attribuée.',
      jsonb_build_object('site_id',v_task.site_id,'task_id',v_task.id,'assignment_id',a.id)
    from public.site_task_assignments a
    where a.task_id=v_task.id and a.assigned_by=(select auth.uid())
      and a.assigned_at>=now()-interval '2 minutes' and a.response_status='pending'
      and a.user_id<>(select auth.uid());
  return v_count;
end;
$$;

create or replace function public.respond_site_task(
  p_assignment_id uuid,p_response_status text,p_note text default null,p_evidence_path text default null
) returns void language plpgsql security definer set search_path = ''
as $$
declare v_assignment public.site_task_assignments%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'Authentification requise.' using errcode='42501'; end if;
  if p_response_status not in ('acknowledged','refused','clarification_requested','in_progress','blocked','completed') then
    raise exception 'Réponse à la tâche invalide.' using errcode='22023';
  end if;
  if p_response_status in ('refused','clarification_requested','blocked') and length(trim(coalesce(p_note,'')))<3 then
    raise exception 'Un motif est obligatoire pour ce statut.' using errcode='22023';
  end if;
  select * into v_assignment from public.site_task_assignments where id=p_assignment_id for update;
  if not found or v_assignment.user_id is distinct from (select auth.uid()) then
    raise exception 'Cette affectation ne vous appartient pas.' using errcode='42501';
  end if;
  if not exists(select 1 from public.site_members where site_id=v_assignment.site_id and user_id=(select auth.uid()) and status='active') then
    raise exception 'Votre accès à ce chantier n’est plus actif.' using errcode='42501';
  end if;
  update public.site_task_assignments set response_status=p_response_status,
    response_note=case when p_note is null then response_note else trim(p_note) end,
    evidence_path=coalesce(p_evidence_path,evidence_path),
    acknowledged_at=case when p_response_status='acknowledged' then coalesce(acknowledged_at,now()) else acknowledged_at end,
    started_at=case when p_response_status='in_progress' then coalesce(started_at,now()) else started_at end,
    refused_at=case when p_response_status='refused' then now() else refused_at end,
    blocked_at=case when p_response_status='blocked' then now() else blocked_at end,
    completed_at=case when p_response_status='completed' then now() else completed_at end,
    updated_at=now()
  where id=p_assignment_id;
  insert into public.site_task_assignment_events(assignment_id,task_id,site_id,user_id,actor_id,event_type,note)
    values(p_assignment_id,v_assignment.task_id,v_assignment.site_id,v_assignment.user_id,
      (select auth.uid()),p_response_status,nullif(trim(coalesce(p_note,'')),''));
  insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
    select v_assignment.assigned_by,t.organization_id,'task_response','Réponse à une tâche',
      'Un membre a répondu à la tâche « '||t.title||' ».',
      jsonb_build_object('site_id',t.site_id,'task_id',t.id,'assignment_id',p_assignment_id,'status',p_response_status)
    from public.site_tasks t where t.id=v_assignment.task_id
      and v_assignment.assigned_by<>(select auth.uid());
end;
$$;

-- Conversations unify general site channels, team channels, direct and group chats.
create table if not exists public.site_conversations (
  id uuid primary key default gen_random_uuid(),
  site_id uuid not null,
  organization_id uuid not null,
  conversation_type text not null check(conversation_type in ('general','team','direct','group')),
  team_id uuid,
  title text,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key(site_id,organization_id) references public.construction_sites(id,organization_id) on delete cascade,
  foreign key(team_id,site_id) references public.site_teams(id,site_id) on delete cascade,
  check((conversation_type='team' and team_id is not null) or (conversation_type<>'team' and team_id is null))
);
create unique index if not exists site_conversations_one_general_idx on public.site_conversations(site_id) where conversation_type='general';
create table if not exists public.site_conversation_members (
  conversation_id uuid not null references public.site_conversations(id) on delete cascade,
  site_id uuid not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  added_by uuid not null references auth.users(id),
  joined_at timestamptz not null default now(),
  primary key(conversation_id,user_id)
);
create table if not exists public.site_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.site_conversations(id) on delete cascade,
  site_id uuid not null,
  sender_id uuid not null references auth.users(id),
  body text not null check(length(trim(body)) between 1 and 10000),
  reply_to uuid references public.site_messages(id) on delete set null,
  mentioned_user_ids uuid[] not null default '{}',
  created_at timestamptz not null default now(),
  edited_at timestamptz,
  deleted_at timestamptz
);
create index if not exists site_messages_conversation_created_idx on public.site_messages(conversation_id,created_at desc);
create table if not exists public.site_message_attachments (
  id uuid primary key default gen_random_uuid(),
  message_id uuid not null references public.site_messages(id) on delete cascade,
  conversation_id uuid not null references public.site_conversations(id) on delete cascade,
  site_id uuid not null,
  storage_path text not null,
  file_name text not null,
  mime_type text not null,
  file_size_bytes bigint not null check(file_size_bytes between 1 and 26214400),
  uploaded_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);
alter table public.site_conversations enable row level security;
alter table public.site_conversation_members enable row level security;
alter table public.site_messages enable row level security;
alter table public.site_message_attachments enable row level security;

create or replace function public.can_access_site_conversation(p_conversation_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists(
    select 1 from public.site_conversations c
    where c.id=p_conversation_id
      and public.is_site_member(c.site_id)
      and (
        c.conversation_type='general'
        or (c.conversation_type='team' and exists(
          select 1 from public.site_team_members tm
          where tm.team_id=c.team_id and tm.user_id=(select auth.uid())
        ))
        or (c.conversation_type in ('direct','group') and exists(
          select 1 from public.site_conversation_members cm
          where cm.conversation_id=c.id and cm.user_id=(select auth.uid())
        ))
      )
  )
$$;

drop policy if exists site_conversations_read on public.site_conversations;
create policy site_conversations_read on public.site_conversations for select to authenticated
using (public.can_access_site_conversation(id));
drop policy if exists site_conversations_create on public.site_conversations;
create policy site_conversations_create on public.site_conversations for insert to authenticated
with check (public.is_site_member(site_id) and created_by=(select auth.uid())
  and (conversation_type='general' or public.has_site_permission(site_id,'chat.post') or public.is_site_primary_admin(site_id)));
drop policy if exists site_conversation_members_read on public.site_conversation_members;
create policy site_conversation_members_read on public.site_conversation_members for select to authenticated
using (user_id=(select auth.uid()) or public.can_access_site_conversation(conversation_id));
drop policy if exists site_messages_read on public.site_messages;
create policy site_messages_read on public.site_messages for select to authenticated
using (public.can_access_site_conversation(conversation_id));
drop policy if exists site_messages_insert on public.site_messages;
create policy site_messages_insert on public.site_messages for insert to authenticated
with check (sender_id=(select auth.uid()) and public.can_access_site_conversation(conversation_id)
  and public.has_site_permission(site_id,'chat.post'));
drop policy if exists site_messages_update on public.site_messages;
create policy site_messages_update on public.site_messages for update to authenticated
using (sender_id=(select auth.uid()) and public.can_access_site_conversation(conversation_id))
with check (sender_id=(select auth.uid()) and public.can_access_site_conversation(conversation_id));
drop policy if exists site_message_attachments_read on public.site_message_attachments;
create policy site_message_attachments_read on public.site_message_attachments for select to authenticated
using (public.can_access_site_conversation(conversation_id));
drop policy if exists site_message_attachments_insert on public.site_message_attachments;
create policy site_message_attachments_insert on public.site_message_attachments for insert to authenticated
with check (uploaded_by=(select auth.uid()) and public.can_access_site_conversation(conversation_id)
  and public.has_site_permission(site_id,'chat.post'));
grant select,insert,update on public.site_conversations,public.site_conversation_members,public.site_messages,public.site_message_attachments to authenticated;

create or replace function public.get_or_create_site_general_conversation(p_site_id uuid)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare v_org uuid; v_id uuid;
begin
  if not public.is_site_member(p_site_id) then raise exception 'Accès au chantier requis.' using errcode='42501'; end if;
  select organization_id into v_org from public.construction_sites where id=p_site_id;
  insert into public.site_conversations(site_id,organization_id,conversation_type,title,created_by)
    values(p_site_id,v_org,'general','Discussion générale',(select auth.uid()))
    on conflict(site_id) where conversation_type='general' do update set title=excluded.title
    returning id into v_id;
  return v_id;
end;
$$;

create or replace function public.create_site_private_conversation(
  p_site_id uuid,p_user_ids uuid[],p_title text default null
) returns uuid language plpgsql security definer set search_path = ''
as $$
declare v_org uuid; v_id uuid; v_user uuid;
begin
  if not public.is_site_member(p_site_id) then raise exception 'Accès au chantier requis.' using errcode='42501'; end if;
  if cardinality(coalesce(p_user_ids,'{}'))<1 or cardinality(p_user_ids)>20 then
    raise exception 'Sélectionnez entre 1 et 20 participants.' using errcode='22023';
  end if;
  if exists(select 1 from unnest(p_user_ids) u where not exists(
    select 1 from public.site_members sm where sm.site_id=p_site_id and sm.user_id=u and sm.status='active'
  )) then raise exception 'Tous les participants doivent être membres du chantier.' using errcode='23514'; end if;
  select organization_id into v_org from public.construction_sites where id=p_site_id;
  insert into public.site_conversations(site_id,organization_id,conversation_type,title,created_by)
    values(p_site_id,v_org,case when cardinality(p_user_ids)=1 then 'direct' else 'group' end,
      nullif(trim(p_title),''),(select auth.uid())) returning id into v_id;
  insert into public.site_conversation_members(conversation_id,site_id,user_id,added_by)
    select v_id,p_site_id,u,(select auth.uid()) from (
      select distinct x as u from unnest(array_append(p_user_ids,(select auth.uid()))) x
    ) q;
  return v_id;
end;
$$;

create or replace function public.send_site_message(
  p_conversation_id uuid,p_body text,p_reply_to uuid default null,p_mentions uuid[] default '{}'
) returns uuid language plpgsql security definer set search_path = ''
as $$
declare v_site uuid; v_org uuid; v_id uuid; v_user uuid:=(select auth.uid());
begin
  if v_user is null then raise exception 'Authentification requise.' using errcode='42501'; end if;
  if length(trim(coalesce(p_body,''))) not between 1 and 10000 then raise exception 'Message vide ou trop long.' using errcode='22023'; end if;
  select site_id,organization_id into v_site,v_org from public.site_conversations
    where id=p_conversation_id and public.can_access_site_conversation(id);
  if v_site is null or not public.has_site_permission(v_site,'chat.post') then
    raise exception 'Vous ne pouvez pas écrire dans cette discussion.' using errcode='42501';
  end if;
  if p_reply_to is not null and not exists(select 1 from public.site_messages where id=p_reply_to and conversation_id=p_conversation_id) then
    raise exception 'Message de réponse introuvable dans cette discussion.' using errcode='22023';
  end if;
  if exists(select 1 from unnest(coalesce(p_mentions,'{}')) m where not exists(
    select 1 from public.site_members sm where sm.site_id=v_site and sm.user_id=m and sm.status='active'
  )) then raise exception 'Une mention concerne une personne non membre.' using errcode='22023'; end if;
  insert into public.site_messages(conversation_id,site_id,sender_id,body,reply_to,mentioned_user_ids)
    values(p_conversation_id,v_site,v_user,trim(p_body),p_reply_to,coalesce(p_mentions,'{}')) returning id into v_id;
  insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
    select cm.user_id,v_org,case when cm.user_id=any(coalesce(p_mentions,'{}')) then 'chat_mention' else 'chat_message' end,
      case when cm.user_id=any(coalesce(p_mentions,'{}')) then 'Vous avez été mentionné' else 'Nouveau message' end,
      'Un nouveau message est disponible dans une discussion de chantier.',
      jsonb_build_object('site_id',v_site,'conversation_id',p_conversation_id,'message_id',v_id)
    from public.site_conversation_members cm
    where cm.conversation_id=p_conversation_id and cm.user_id<>v_user;
  if (select conversation_type from public.site_conversations where id=p_conversation_id)='general' then
    insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
      select sm.user_id,v_org,'chat_message','Nouveau message sur le chantier',
        'Un nouveau message a été publié dans la discussion générale.',
        jsonb_build_object('site_id',v_site,'conversation_id',p_conversation_id,'message_id',v_id)
      from public.site_members sm where sm.site_id=v_site and sm.status='active' and sm.user_id<>v_user;
  end if;
  update public.site_conversations set updated_at=now() where id=p_conversation_id;
  return v_id;
end;
$$;


-- Private attachments bucket. Object path: site_id/conversation_id/user_id/file.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('site-chat-files','site-chat-files',false,26214400,
  array['image/jpeg','image/png','image/webp','application/pdf','application/msword',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/vnd.ms-excel','application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'audio/mpeg','audio/mp4','audio/ogg','audio/webm'])
on conflict(id) do update set public=false,file_size_limit=26214400,
  allowed_mime_types=excluded.allowed_mime_types;

drop policy if exists site_chat_files_read on storage.objects;
create policy site_chat_files_read on storage.objects for select to authenticated
using (bucket_id='site-chat-files'
  and public.can_access_site_conversation(((storage.foldername(name))[2])::uuid));
drop policy if exists site_chat_files_insert on storage.objects;
create policy site_chat_files_insert on storage.objects for insert to authenticated
with check (bucket_id='site-chat-files'
  and (storage.foldername(name))[3]=(select auth.uid())::text
  and public.can_access_site_conversation(((storage.foldername(name))[2])::uuid)
  and exists(select 1 from public.site_conversations c
    where c.id=((storage.foldername(name))[2])::uuid
      and public.has_site_permission(c.site_id,'chat.post')));

-- Keep SECURITY DEFINER RPCs callable only by authenticated clients.
revoke all on function public.my_site_invitations() from public,anon;
grant execute on function public.my_site_invitations() to authenticated;
revoke all on function public.create_site_invitation_v2(uuid,text,text,text,text,timestamptz,boolean,boolean,boolean,text[]) from public,anon;
revoke all on function public.preview_site_invitation(text) from public,anon;
revoke all on function public.accept_site_invitation_by_id(uuid) from public,anon;
revoke all on function public.accept_site_invitation(text) from public,anon;
revoke all on function public.revoke_site_invitation(uuid) from public,anon;
revoke all on function public.set_site_member_permission(uuid,uuid,text,boolean) from public,anon;
revoke all on function public.remove_site_member(uuid,uuid,text) from public,anon;
revoke all on function public.create_site_team(uuid,text,text) from public,anon;
revoke all on function public.set_site_team_member(uuid,uuid,boolean,text) from public,anon;
revoke all on function public.assign_site_task(uuid,uuid[],uuid[]) from public,anon;
revoke all on function public.respond_site_task(uuid,text,text,text) from public,anon;
revoke all on function public.can_access_site_conversation(uuid) from public,anon;
revoke all on function public.get_or_create_site_general_conversation(uuid) from public,anon;
revoke all on function public.create_site_private_conversation(uuid,uuid[],text) from public,anon;
revoke all on function public.send_site_message(uuid,text,uuid,uuid[]) from public,anon;
grant execute on function public.create_site_invitation_v2(uuid,text,text,text,text,timestamptz,boolean,boolean,boolean,text[]) to authenticated;
grant execute on function public.preview_site_invitation(text) to authenticated;
grant execute on function public.accept_site_invitation_by_id(uuid) to authenticated;
grant execute on function public.accept_site_invitation(text) to authenticated;
grant execute on function public.revoke_site_invitation(uuid) to authenticated;
grant execute on function public.set_site_member_permission(uuid,uuid,text,boolean) to authenticated;
grant execute on function public.remove_site_member(uuid,uuid,text) to authenticated;
grant execute on function public.create_site_team(uuid,text,text) to authenticated;
grant execute on function public.set_site_team_member(uuid,uuid,boolean,text) to authenticated;
grant execute on function public.assign_site_task(uuid,uuid[],uuid[]) to authenticated;
grant execute on function public.respond_site_task(uuid,text,text,text) to authenticated;
grant execute on function public.can_access_site_conversation(uuid) to authenticated;
grant execute on function public.get_or_create_site_general_conversation(uuid) to authenticated;
grant execute on function public.create_site_private_conversation(uuid,uuid[],text) to authenticated;
grant execute on function public.send_site_message(uuid,text,uuid,uuid[]) to authenticated;
