-- RENOVA multi-tenant identity, organization and site foundation.
-- Apply with Supabase CLI after reviewing the target project.

begin;

create extension if not exists pgcrypto with schema extensions;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  professional_category text not null default 'other'
    check (professional_category in ('engineer','architect','mason','artisan','contractor','company','site_manager','project_manager','supplier','owner','other')),
  phone text,
  city text,
  country_code char(2) not null default 'CM',
  professional_description text,
  avatar_path text,
  onboarding_completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) between 2 and 160),
  legal_name text,
  registration_number text,
  organization_type text not null default 'company' check (organization_type in ('company','independent','association','supplier')),
  email text,
  phone text,
  address text,
  city text,
  country_code char(2) not null default 'CM',
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (id, created_by)
);

create table if not exists public.organization_members (
  organization_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role_key text not null check (role_key in ('owner','admin','project_manager','engineer','accountant','site_supervisor','procurement','member','client')),
  status text not null default 'active' check (status in ('active','suspended','revoked')),
  joined_at timestamptz not null default now(),
  revoked_at timestamptz,
  primary key (organization_id, user_id),
  check ((status = 'revoked') = (revoked_at is not null))
);

create table if not exists public.organization_role_permissions (
  role_key text not null check (role_key in ('owner','admin','project_manager','engineer','accountant','site_supervisor','procurement','member','client')),
  permission_key text not null,
  primary key (role_key, permission_key)
);

insert into public.organization_role_permissions(role_key, permission_key) values
  ('owner','organization.manage'), ('owner','members.manage'), ('owner','members.read'), ('owner','projects.manage'), ('owner','sites.manage'), ('owner','reports.publish'), ('owner','finance.read'), ('owner','finance.manage'), ('owner','documents.manage'), ('owner','inventory.manage'),
  ('admin','organization.manage'), ('admin','members.manage'), ('admin','members.read'), ('admin','projects.manage'), ('admin','sites.manage'), ('admin','reports.publish'), ('admin','finance.read'), ('admin','finance.manage'), ('admin','documents.manage'), ('admin','inventory.manage'),
  ('project_manager','members.read'), ('project_manager','projects.manage'), ('project_manager','sites.manage'), ('project_manager','finance.read'), ('project_manager','documents.manage'), ('project_manager','inventory.manage'),
  ('engineer','members.read'), ('engineer','projects.read'), ('engineer','sites.read'), ('engineer','reports.publish'), ('engineer','documents.manage'),
  ('accountant','members.read'), ('accountant','projects.read'), ('accountant','finance.read'), ('accountant','finance.manage'),
  ('site_supervisor','projects.read'), ('site_supervisor','sites.read'), ('site_supervisor','documents.manage'),
  ('procurement','projects.read'), ('procurement','inventory.manage'), ('procurement','finance.read'),
  ('member','projects.read'), ('member','sites.read'),
  ('client','projects.read'), ('client','sites.read')
on conflict do nothing;

create table if not exists public.organization_member_permission_overrides (
  organization_id uuid not null,
  user_id uuid not null,
  permission_key text not null,
  is_allowed boolean not null,
  updated_by uuid not null references auth.users(id),
  updated_at timestamptz not null default now(),
  primary key (organization_id, user_id, permission_key),
  foreign key (organization_id, user_id) references public.organization_members(organization_id, user_id) on delete cascade
);

create table if not exists public.clients (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  display_name text not null,
  email text,
  phone text,
  address text,
  created_at timestamptz not null default now(),
  unique (id, organization_id)
);

create table if not exists public.projects (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  client_id uuid,
  name text not null check (length(trim(name)) between 2 and 180),
  description text,
  status text not null default 'planning' check (status in ('planning','active','on_hold','completed','cancelled')),
  currency_code char(3) not null default 'XAF',
  budget numeric(18,2) check (budget is null or budget >= 0),
  starts_on date,
  expected_ends_on date,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (client_id, organization_id) references public.clients(id, organization_id) on delete restrict,
  unique (id, organization_id),
  check (expected_ends_on is null or starts_on is null or expected_ends_on >= starts_on)
);

create table if not exists public.project_members (
  project_id uuid not null,
  organization_id uuid not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  role_key text not null,
  status text not null default 'active' check (status in ('active','revoked')),
  created_at timestamptz not null default now(),
  primary key (project_id, user_id),
  foreign key (project_id, organization_id) references public.projects(id, organization_id) on delete cascade,
  foreign key (organization_id, user_id) references public.organization_members(organization_id, user_id) on delete cascade
);

create table if not exists public.construction_sites (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  project_id uuid not null,
  name text not null,
  address text,
  city text,
  latitude numeric(9,6),
  longitude numeric(9,6),
  status text not null default 'active' check (status in ('planned','active','paused','completed','archived')),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (project_id, organization_id) references public.projects(id, organization_id) on delete cascade,
  unique (id, organization_id)
);

create table if not exists public.site_members (
  site_id uuid not null,
  organization_id uuid not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  role_key text not null check (role_key in ('engineer','project_manager','site_supervisor','owner','client','member')),
  status text not null default 'active' check (status in ('active','revoked')),
  can_view_finances boolean not null default false,
  can_view_documents boolean not null default true,
  can_post_observations boolean not null default false,
  joined_at timestamptz not null default now(),
  revoked_at timestamptz,
  primary key (site_id, user_id),
  foreign key (site_id, organization_id) references public.construction_sites(id, organization_id) on delete cascade,
  check ((status = 'revoked') = (revoked_at is not null))
);

create table if not exists public.site_invitations (
  id uuid primary key default gen_random_uuid(),
  site_id uuid not null,
  organization_id uuid not null,
  invited_email text not null,
  role_key text not null check (role_key in ('owner','client','member')),
  can_view_finances boolean not null default false,
  can_view_documents boolean not null default true,
  can_post_observations boolean not null default true,
  token_hash text not null unique,
  invited_by uuid not null references auth.users(id),
  expires_at timestamptz not null,
  accepted_at timestamptz,
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  foreign key (site_id, organization_id) references public.construction_sites(id, organization_id) on delete cascade,
  check (expires_at > created_at)
);

create table if not exists public.site_milestones (
  id uuid primary key default gen_random_uuid(),
  site_id uuid not null,
  organization_id uuid not null,
  title text not null,
  description text,
  status text not null default 'pending' check (status in ('pending','in_progress','completed','blocked')),
  progress_percent numeric(5,2) not null default 0 check (progress_percent between 0 and 100),
  starts_on date,
  due_on date,
  completed_at timestamptz,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  foreign key (site_id, organization_id) references public.construction_sites(id, organization_id) on delete cascade,
  check (due_on is null or starts_on is null or due_on >= starts_on)
);

create table if not exists public.site_reports (
  id uuid primary key default gen_random_uuid(),
  site_id uuid not null,
  organization_id uuid not null,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  foreign key (site_id, organization_id) references public.construction_sites(id, organization_id) on delete cascade,
  unique (id, site_id)
);

create table if not exists public.site_report_versions (
  id uuid primary key default gen_random_uuid(),
  report_id uuid not null references public.site_reports(id) on delete cascade,
  version_number integer not null check (version_number > 0),
  title text not null,
  body text not null,
  progress_percent numeric(5,2) check (progress_percent between 0 and 100),
  status text not null default 'draft' check (status in ('draft','published')),
  published_by uuid references auth.users(id),
  published_at timestamptz,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  unique (report_id, version_number),
  check ((status = 'published') = (published_at is not null and published_by is not null))
);

create table if not exists public.site_report_media (
  id uuid primary key default gen_random_uuid(),
  report_version_id uuid not null references public.site_report_versions(id) on delete cascade,
  storage_path text not null unique,
  media_type text not null check (media_type in ('photo','video','document')),
  caption text,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.site_observations (
  id uuid primary key default gen_random_uuid(),
  report_version_id uuid not null references public.site_report_versions(id) on delete cascade,
  author_id uuid not null references auth.users(id),
  body text not null check (length(trim(body)) > 0),
  created_at timestamptz not null default now()
);

create table if not exists public.site_report_acknowledgements (
  id uuid primary key default gen_random_uuid(),
  report_version_id uuid not null references public.site_report_versions(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  acknowledged_at timestamptz not null default now(),
  unique (report_version_id, user_id)
);

create table if not exists public.audit_logs (
  id bigint generated always as identity primary key,
  organization_id uuid references public.organizations(id) on delete set null,
  actor_id uuid references auth.users(id) on delete set null,
  action text not null,
  entity_type text not null,
  entity_id uuid,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists organization_members_user_active_idx on public.organization_members(user_id, organization_id) where status = 'active';
create index if not exists projects_org_status_idx on public.projects(organization_id, status, created_at desc);
create index if not exists project_members_user_idx on public.project_members(user_id, project_id) where status = 'active';
create index if not exists sites_org_project_status_idx on public.construction_sites(organization_id, project_id, status);
create index if not exists site_members_user_active_idx on public.site_members(user_id, site_id) where status = 'active';
create index if not exists site_invitations_site_expiry_idx on public.site_invitations(site_id, expires_at) where accepted_at is null and revoked_at is null;
create index if not exists site_report_versions_published_idx on public.site_report_versions(report_id, published_at desc) where status = 'published';
create index if not exists audit_logs_org_created_idx on public.audit_logs(organization_id, created_at desc);

create or replace function public.is_organization_member(p_organization_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$ select exists (select 1 from public.organization_members m where m.organization_id = p_organization_id and m.user_id = (select auth.uid()) and m.status = 'active') $$;

create or replace function public.has_organization_permission(p_organization_id uuid, p_permission text)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.organization_members m
    left join public.organization_role_permissions rp on rp.role_key = m.role_key and rp.permission_key = p_permission
    left join public.organization_member_permission_overrides o on o.organization_id = m.organization_id and o.user_id = m.user_id and o.permission_key = p_permission
    where m.organization_id = p_organization_id and m.user_id = (select auth.uid()) and m.status = 'active'
      and coalesce(o.is_allowed, rp.permission_key is not null)
  )
$$;

create or replace function public.is_site_member(p_site_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.site_members sm
    where sm.site_id = p_site_id and sm.user_id = (select auth.uid()) and sm.status = 'active'
      and (sm.role_key in ('owner','client') or exists (
        select 1 from public.organization_members om
        where om.organization_id = sm.organization_id and om.user_id = sm.user_id and om.status = 'active'
      ))
  )
$$;

create or replace function public.has_site_permission(p_site_id uuid, p_permission text)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.site_members sm
    join public.construction_sites s on s.id = sm.site_id
    where sm.site_id = p_site_id and sm.user_id = (select auth.uid()) and sm.status = 'active'
      and (sm.role_key in ('owner','client') or exists (select 1 from public.organization_members om where om.organization_id = sm.organization_id and om.user_id = sm.user_id and om.status = 'active'))
      and (
        (p_permission = 'reports.publish' and sm.role_key = 'engineer' and exists (select 1 from public.organization_members om where om.organization_id = sm.organization_id and om.user_id = sm.user_id and om.status = 'active'))
        or (p_permission = 'finance.read' and sm.can_view_finances)
        or (p_permission = 'documents.read' and sm.can_view_documents)
        or (p_permission = 'observations.create' and sm.can_post_observations)
        or (p_permission = 'sites.manage' and public.has_organization_permission(s.organization_id, 'sites.manage'))
      )
  )
$$;

create or replace function public.handle_new_auth_user()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.profiles(id, full_name)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'full_name', ''))
  on conflict (id) do nothing;
  return new;
end
$$;

drop trigger if exists on_auth_user_created_renova on auth.users;
create trigger on_auth_user_created_renova after insert on auth.users for each row execute function public.handle_new_auth_user();

create or replace function public.handle_new_organization()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.organization_members(organization_id, user_id, role_key)
  values (new.id, new.created_by, 'owner');
  return new;
end
$$;

drop trigger if exists on_organization_created_renova on public.organizations;
create trigger on_organization_created_renova after insert on public.organizations for each row execute function public.handle_new_organization();

create or replace function public.prevent_creator_change()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if new.created_by is distinct from old.created_by then
    raise exception 'Le créateur initial ne peut pas être modifié.' using errcode = '55000';
  end if;
  return new;
end
$$;
drop trigger if exists organizations_creator_immutable on public.organizations;
create trigger organizations_creator_immutable before update on public.organizations for each row execute function public.prevent_creator_change();
drop trigger if exists projects_creator_immutable on public.projects;
create trigger projects_creator_immutable before update on public.projects for each row execute function public.prevent_creator_change();
drop trigger if exists sites_creator_immutable on public.construction_sites;
create trigger sites_creator_immutable before update on public.construction_sites for each row execute function public.prevent_creator_change();

create or replace function public.add_site_creator_membership()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare v_org_role text; v_site_role text;
begin
  select m.role_key into v_org_role from public.organization_members m
  where m.organization_id = new.organization_id and m.user_id = new.created_by and m.status = 'active';
  if v_org_role is null then raise exception 'Le créateur du chantier doit être membre actif de l’organisation.' using errcode = '42501'; end if;
  v_site_role := case
    when v_org_role = 'engineer' then 'engineer'
    when v_org_role = 'site_supervisor' then 'site_supervisor'
    when v_org_role in ('owner','admin','project_manager') then 'project_manager'
    else 'member'
  end;
  insert into public.site_members(site_id, organization_id, user_id, role_key, can_view_finances, can_view_documents)
  values (new.id, new.organization_id, new.created_by, v_site_role,
    public.has_organization_permission(new.organization_id, 'finance.read'),
    public.has_organization_permission(new.organization_id, 'documents.manage'));
  return new;
end
$$;
drop trigger if exists add_site_creator_membership on public.construction_sites;
create trigger add_site_creator_membership after insert on public.construction_sites for each row execute function public.add_site_creator_membership();

create or replace function public.prevent_published_report_mutation()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if new.report_id is distinct from old.report_id
     or new.version_number is distinct from old.version_number
     or new.created_by is distinct from old.created_by
     or new.created_at is distinct from old.created_at then
    raise exception 'L’identité et le numéro d’une version sont immuables.' using errcode = '55000';
  end if;
  if old.status = 'published' then
    raise exception 'Une version publiée est immuable; créez une nouvelle version.' using errcode = '55000';
  end if;
  if new.status = 'published' and (new.published_by is distinct from (select auth.uid()) or not public.has_site_permission((select r.site_id from public.site_reports r where r.id = new.report_id), 'reports.publish')) then
    raise exception 'Seul un ingénieur ou chef de projet autorisé peut publier un rapport.' using errcode = '42501';
  end if;
  return new;
end
$$;

drop trigger if exists protect_published_report_versions on public.site_report_versions;
create trigger protect_published_report_versions before update on public.site_report_versions for each row execute function public.prevent_published_report_mutation();

create or replace function public.validate_site_report_version_insert()
returns trigger language plpgsql set search_path = ''
as $$
declare
  v_site_id uuid;
  v_next_version integer;
begin
  select r.site_id into v_site_id from public.site_reports r where r.id = new.report_id for update;
  if v_site_id is null or not public.has_site_permission(v_site_id, 'reports.publish') then
    raise exception 'Seul un ingénieur autorisé peut préparer un rapport.' using errcode = '42501';
  end if;
  select coalesce(max(v.version_number), 0) + 1 into v_next_version
  from public.site_report_versions v where v.report_id = new.report_id;
  if new.version_number <> v_next_version then
    raise exception 'Le numéro de version doit suivre la dernière version enregistrée.' using errcode = '23514';
  end if;
  if new.status <> 'draft' or new.published_at is not null or new.published_by is not null or new.created_by is distinct from (select auth.uid()) then
    raise exception 'Une nouvelle version doit être un brouillon créé par le membre connecté.' using errcode = '42501';
  end if;
  return new;
end
$$;
drop trigger if exists validate_site_report_version on public.site_report_versions;
create trigger validate_site_report_version before insert on public.site_report_versions for each row execute function public.validate_site_report_version_insert();

create or replace function public.validate_site_membership()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if new.role_key not in ('owner','client') and not exists (
    select 1 from public.organization_members om
    where om.organization_id = new.organization_id and om.user_id = new.user_id and om.status = 'active'
  ) then
    raise exception 'Les membres internes doivent avoir une adhésion active à l’organisation.' using errcode = '23514';
  end if;
  return new;
end
$$;
drop trigger if exists validate_site_membership_role on public.site_members;
create trigger validate_site_membership_role before insert or update on public.site_members for each row execute function public.validate_site_membership();

create or replace function public.revoke_internal_site_memberships()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if new.status <> 'active' and old.status = 'active' then
    update public.site_members set status = 'revoked', revoked_at = now()
    where organization_id = new.organization_id and user_id = new.user_id
      and role_key not in ('owner','client') and status = 'active';
  end if;
  return new;
end
$$;
drop trigger if exists revoke_site_members_on_org_revocation on public.organization_members;
create trigger revoke_site_members_on_org_revocation after update of status on public.organization_members for each row execute function public.revoke_internal_site_memberships();

create or replace function public.audit_site_report_publication()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare v_org_id uuid;
begin
  select r.organization_id into v_org_id from public.site_reports r where r.id = new.report_id;
  insert into public.audit_logs(organization_id, actor_id, action, entity_type, entity_id, metadata)
  values (v_org_id, new.published_by, 'site.report_published', 'site_report_version', new.id, jsonb_build_object('version', new.version_number));
  return new;
end
$$;
drop trigger if exists audit_site_report_published on public.site_report_versions;
create trigger audit_site_report_published after update of status on public.site_report_versions for each row when (old.status = 'draft' and new.status = 'published') execute function public.audit_site_report_publication();

create or replace function public.prevent_audit_log_mutation()
returns trigger language plpgsql set search_path = ''
as $$ begin raise exception 'Le journal d’audit est en lecture seule.' using errcode = '55000'; end $$;
drop trigger if exists audit_logs_immutable on public.audit_logs;
create trigger audit_logs_immutable before update or delete on public.audit_logs for each row execute function public.prevent_audit_log_mutation();

create or replace function public.create_site_invitation(
  p_site_id uuid,
  p_invited_email text,
  p_role_key text,
  p_token_hash text,
  p_expires_at timestamptz,
  p_can_view_finances boolean default false,
  p_can_view_documents boolean default true,
  p_can_post_observations boolean default true
)
returns table(invitation_id uuid, expires_at timestamptz)
language plpgsql security definer set search_path = ''
as $$
declare
  v_organization_id uuid;
  v_id uuid;
begin
  if (select auth.uid()) is null then raise exception 'Authentification requise.' using errcode = '42501'; end if;
  if p_role_key not in ('owner','client') then raise exception 'Rôle d’invitation invalide.' using errcode = '22023'; end if;
  if p_expires_at <= now() or p_expires_at > now() + interval '14 days' then raise exception 'La durée de validité est invalide.' using errcode = '22023'; end if;
  if p_token_hash !~ '^[0-9a-f]{64}$' then raise exception 'Jeton d’invitation invalide.' using errcode = '22023'; end if;
  select s.organization_id into v_organization_id from public.construction_sites s where s.id = p_site_id;
  if v_organization_id is null or not public.has_organization_permission(v_organization_id, 'sites.manage') then
    raise exception 'Vous ne pouvez pas inviter de membre sur ce chantier.' using errcode = '42501';
  end if;
  insert into public.site_invitations(site_id, organization_id, invited_email, role_key, can_view_finances, can_view_documents, can_post_observations, token_hash, invited_by, expires_at)
  values (p_site_id, v_organization_id, lower(trim(p_invited_email)), p_role_key, p_can_view_finances, p_can_view_documents, p_can_post_observations, p_token_hash, (select auth.uid()), p_expires_at)
  returning id into v_id;
  insert into public.audit_logs(organization_id, actor_id, action, entity_type, entity_id)
  values (v_organization_id, (select auth.uid()), 'site.invitation_created', 'site_invitation', v_id);
  return query select v_id, p_expires_at;
end
$$;

create or replace function public.accept_site_invitation(p_token_hash text)
returns table(site_id uuid, role_key text)
language plpgsql security definer set search_path = ''
as $$
declare
  v_invitation public.site_invitations%rowtype;
  v_user_email text;
begin
  if (select auth.uid()) is null then raise exception 'Authentification requise.' using errcode = '42501'; end if;
  if p_token_hash !~ '^[0-9a-f]{64}$' then raise exception 'Invitation invalide ou expirée.' using errcode = '22023'; end if;
  select lower(u.email) into v_user_email from auth.users u where u.id = (select auth.uid());
  select i.* into v_invitation from public.site_invitations i where i.token_hash = p_token_hash for update;
  if not found or v_invitation.accepted_at is not null or v_invitation.revoked_at is not null or v_invitation.expires_at <= now() then
    raise exception 'Invitation invalide ou expirée.' using errcode = '22023';
  end if;
  if v_user_email is null or v_user_email <> lower(v_invitation.invited_email) then
    raise exception 'Connectez-vous avec l’adresse e-mail à laquelle l’invitation a été envoyée.' using errcode = '42501';
  end if;
  if exists (select 1 from public.site_members sm where sm.site_id = v_invitation.site_id and sm.user_id = (select auth.uid()) and sm.status = 'active') then
    raise exception 'Ce compte a déjà accès au chantier.' using errcode = '23505';
  end if;
  insert into public.site_members(site_id, organization_id, user_id, role_key, can_view_finances, can_view_documents, can_post_observations)
  values (v_invitation.site_id, v_invitation.organization_id, (select auth.uid()), v_invitation.role_key, v_invitation.can_view_finances, v_invitation.can_view_documents, v_invitation.can_post_observations)
  on conflict (site_id, user_id) do update set
    role_key = excluded.role_key, status = 'active', revoked_at = null,
    can_view_finances = excluded.can_view_finances,
    can_view_documents = excluded.can_view_documents,
    can_post_observations = excluded.can_post_observations,
    joined_at = now();
  update public.site_invitations set accepted_at = now() where id = v_invitation.id;
  insert into public.audit_logs(organization_id, actor_id, action, entity_type, entity_id)
  values (v_invitation.organization_id, (select auth.uid()), 'site.invitation_accepted', 'site_invitation', v_invitation.id);
  return query select v_invitation.site_id, v_invitation.role_key;
end
$$;

create or replace function public.revoke_site_invitation(p_invitation_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_invitation public.site_invitations%rowtype;
begin
  select i.* into v_invitation from public.site_invitations i where i.id = p_invitation_id for update;
  if not found or not public.has_organization_permission(v_invitation.organization_id, 'sites.manage') then
    raise exception 'Invitation introuvable ou accès refusé.' using errcode = '42501';
  end if;
  if v_invitation.accepted_at is not null then raise exception 'Une invitation acceptée ne peut pas être annulée.' using errcode = '55000'; end if;
  update public.site_invitations set revoked_at = now() where id = p_invitation_id and revoked_at is null;
  insert into public.audit_logs(organization_id, actor_id, action, entity_type, entity_id)
  values (v_invitation.organization_id, (select auth.uid()), 'site.invitation_revoked', 'site_invitation', p_invitation_id);
end
$$;

create or replace function public.create_site_report_draft(
  p_site_id uuid,
  p_title text,
  p_body text,
  p_progress_percent numeric default null
)
returns table(report_id uuid, report_version_id uuid, version_number integer)
language plpgsql security definer set search_path = ''
as $$
declare
  v_organization_id uuid;
  v_report_id uuid := gen_random_uuid();
  v_version_id uuid := gen_random_uuid();
begin
  if (select auth.uid()) is null then raise exception 'Authentification requise.' using errcode = '42501'; end if;
  if length(trim(coalesce(p_title, ''))) < 2 or length(trim(coalesce(p_body, ''))) = 0 then
    raise exception 'Le titre et le contenu du rapport sont obligatoires.' using errcode = '22023';
  end if;
  if p_progress_percent is not null and (p_progress_percent < 0 or p_progress_percent > 100) then
    raise exception 'Le progrès doit être compris entre 0 et 100 pour cent.' using errcode = '22023';
  end if;
  select s.organization_id into v_organization_id from public.construction_sites s where s.id = p_site_id;
  if v_organization_id is null or not public.has_site_permission(p_site_id, 'reports.publish') then
    raise exception 'Seul un ingénieur autorisé peut créer un rapport.' using errcode = '42501';
  end if;
  insert into public.site_reports(id, site_id, organization_id, created_by)
  values (v_report_id, p_site_id, v_organization_id, (select auth.uid()));
  insert into public.site_report_versions(id, report_id, version_number, title, body, progress_percent, status, created_by)
  values (v_version_id, v_report_id, 1, trim(p_title), p_body, p_progress_percent, 'draft', (select auth.uid()));
  return query select v_report_id, v_version_id, 1;
end
$$;

create or replace function public.publish_site_report_version(p_report_version_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_site_id uuid;
begin
  select r.site_id into v_site_id
  from public.site_report_versions v join public.site_reports r on r.id = v.report_id
  where v.id = p_report_version_id for update of v;
  if v_site_id is null or not public.has_site_permission(v_site_id, 'reports.publish') then
    raise exception 'Vous ne pouvez pas publier ce rapport.' using errcode = '42501';
  end if;
  update public.site_report_versions
  set status = 'published', published_by = (select auth.uid()), published_at = now()
  where id = p_report_version_id and status = 'draft';
  if not found then raise exception 'Cette version est déjà publiée ou n’existe plus.' using errcode = '55000'; end if;
end
$$;

create or replace function public.create_and_publish_site_report(
  p_site_id uuid,
  p_title text,
  p_body text,
  p_progress_percent numeric default null
)
returns table(report_id uuid, report_version_id uuid, version_number integer)
language plpgsql security definer set search_path = ''
as $$
declare v_created record;
begin
  select * into v_created from public.create_site_report_draft(p_site_id, p_title, p_body, p_progress_percent);
  perform public.publish_site_report_version(v_created.report_version_id);
  return query select v_created.report_id, v_created.report_version_id, v_created.version_number;
end
$$;

create or replace function public.acknowledge_site_report(p_report_version_id uuid)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare v_site_id uuid; v_ack_id uuid;
begin
  select r.site_id into v_site_id
  from public.site_report_versions v join public.site_reports r on r.id = v.report_id
  where v.id = p_report_version_id and v.status = 'published';
  if v_site_id is null or not public.is_site_member(v_site_id) then
    raise exception 'Ce rapport publié n’est pas accessible à votre compte.' using errcode = '42501';
  end if;
  insert into public.site_report_acknowledgements(report_version_id, user_id)
  values (p_report_version_id, (select auth.uid()))
  on conflict (report_version_id, user_id) do update set acknowledged_at = excluded.acknowledged_at
  returning id into v_ack_id;
  return v_ack_id;
end
$$;

alter table public.profiles enable row level security;
alter table public.organizations enable row level security;
alter table public.organization_members enable row level security;
alter table public.organization_role_permissions enable row level security;
alter table public.organization_member_permission_overrides enable row level security;
alter table public.clients enable row level security;
alter table public.projects enable row level security;
alter table public.project_members enable row level security;
alter table public.construction_sites enable row level security;
alter table public.site_members enable row level security;
alter table public.site_invitations enable row level security;
alter table public.site_milestones enable row level security;
alter table public.site_reports enable row level security;
alter table public.site_report_versions enable row level security;
alter table public.site_report_media enable row level security;
alter table public.site_observations enable row level security;
alter table public.site_report_acknowledgements enable row level security;
alter table public.audit_logs enable row level security;

insert into storage.buckets(id, name, public, file_size_limit, allowed_mime_types)
values ('construction-site-reports', 'construction-site-reports', false, 20971520,
        array['image/jpeg','image/png','image/webp','video/mp4','video/quicktime','application/pdf'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

create policy profiles_select_self on public.profiles for select to authenticated using (id = (select auth.uid()));
create policy profiles_update_self on public.profiles for update to authenticated using (id = (select auth.uid())) with check (id = (select auth.uid()));

create policy organizations_select_member on public.organizations for select to authenticated using (public.is_organization_member(id));
create policy organizations_insert_creator on public.organizations for insert to authenticated with check (created_by = (select auth.uid()));
create policy organizations_update_admin on public.organizations for update to authenticated using (public.has_organization_permission(id, 'organization.manage')) with check (public.has_organization_permission(id, 'organization.manage'));

create policy organization_members_select_self_or_manager on public.organization_members for select to authenticated using (user_id = (select auth.uid()) or public.has_organization_permission(organization_id, 'members.read'));
create policy organization_members_insert_manage on public.organization_members for insert to authenticated with check (public.has_organization_permission(organization_id, 'members.manage') and role_key <> 'owner' and user_id <> (select auth.uid()));
create policy organization_members_update_manage on public.organization_members for update to authenticated using (public.has_organization_permission(organization_id, 'members.manage') and role_key <> 'owner' and user_id <> (select auth.uid())) with check (public.has_organization_permission(organization_id, 'members.manage') and role_key <> 'owner' and user_id <> (select auth.uid()));
create policy organization_members_delete_manage on public.organization_members for delete to authenticated using (public.has_organization_permission(organization_id, 'members.manage') and role_key <> 'owner' and user_id <> (select auth.uid()));
create policy organization_role_permissions_read on public.organization_role_permissions for select to authenticated using (true);
create policy member_permission_overrides_read on public.organization_member_permission_overrides for select to authenticated using (user_id = (select auth.uid()) or public.has_organization_permission(organization_id, 'members.manage'));
create policy member_permission_overrides_manage on public.organization_member_permission_overrides for all to authenticated using (public.has_organization_permission(organization_id, 'members.manage')) with check (public.has_organization_permission(organization_id, 'members.manage'));

create policy clients_org_read on public.clients for select to authenticated using (public.is_organization_member(organization_id));
create policy clients_org_manage on public.clients for all to authenticated using (public.has_organization_permission(organization_id, 'projects.manage')) with check (public.has_organization_permission(organization_id, 'projects.manage'));
create policy projects_org_read on public.projects for select to authenticated using (public.is_organization_member(organization_id));
create policy projects_org_insert on public.projects for insert to authenticated with check (created_by = (select auth.uid()) and public.has_organization_permission(organization_id, 'projects.manage'));
create policy projects_org_update on public.projects for update to authenticated using (public.has_organization_permission(organization_id, 'projects.manage')) with check (public.has_organization_permission(organization_id, 'projects.manage'));
create policy project_members_read on public.project_members for select to authenticated using (user_id = (select auth.uid()) or public.has_organization_permission(organization_id, 'members.read'));
create policy project_members_manage on public.project_members for all to authenticated using (public.has_organization_permission(organization_id, 'members.manage')) with check (public.has_organization_permission(organization_id, 'members.manage'));

create policy sites_read_org_or_site_member on public.construction_sites for select to authenticated using (public.is_organization_member(organization_id) or public.is_site_member(id));
create policy sites_insert_org on public.construction_sites for insert to authenticated with check (created_by = (select auth.uid()) and public.has_organization_permission(organization_id, 'sites.manage'));
create policy sites_update_org on public.construction_sites for update to authenticated using (public.has_organization_permission(organization_id, 'sites.manage')) with check (public.has_organization_permission(organization_id, 'sites.manage'));
create policy site_members_read on public.site_members for select to authenticated using (user_id = (select auth.uid()) or public.has_organization_permission(organization_id, 'members.read'));
create policy site_members_manage on public.site_members for all to authenticated using (public.has_organization_permission(organization_id, 'members.manage')) with check (public.has_organization_permission(organization_id, 'members.manage'));
create policy site_invitations_read_manage on public.site_invitations for select to authenticated using (public.has_organization_permission(organization_id, 'sites.manage'));
create policy site_invitations_create_manage on public.site_invitations for insert to authenticated with check (public.has_organization_permission(organization_id, 'sites.manage') and invited_by = (select auth.uid()));
create policy site_invitations_revoke_manage on public.site_invitations for update to authenticated using (public.has_organization_permission(organization_id, 'sites.manage')) with check (public.has_organization_permission(organization_id, 'sites.manage'));

create policy milestones_read_site on public.site_milestones for select to authenticated using (public.is_organization_member(organization_id) or public.is_site_member(site_id));
create policy milestones_manage_site on public.site_milestones for all to authenticated using (public.has_site_permission(site_id, 'sites.manage')) with check (public.has_site_permission(site_id, 'sites.manage'));
create policy reports_read_site on public.site_reports for select to authenticated using (public.is_site_member(site_id) or public.is_organization_member(organization_id));
create policy reports_create_engineer on public.site_reports for insert to authenticated with check (created_by = (select auth.uid()) and public.has_site_permission(site_id, 'reports.publish'));
create policy report_versions_read_site on public.site_report_versions for select to authenticated using (exists (select 1 from public.site_reports r where r.id = report_id and (public.is_organization_member(r.organization_id) or (public.is_site_member(r.site_id) and (status = 'published' or public.has_site_permission(r.site_id, 'reports.publish'))))));
create policy report_versions_create_draft on public.site_report_versions for insert to authenticated with check (created_by = (select auth.uid()) and status = 'draft' and published_at is null and published_by is null and exists (select 1 from public.site_reports r where r.id = report_id and public.has_site_permission(r.site_id, 'reports.publish')));
create policy report_versions_publish_engineer on public.site_report_versions for update to authenticated using (status = 'draft' and exists (select 1 from public.site_reports r where r.id = report_id and public.has_site_permission(r.site_id, 'reports.publish'))) with check (exists (select 1 from public.site_reports r where r.id = report_id and public.has_site_permission(r.site_id, 'reports.publish')) and (status = 'draft' or (status = 'published' and published_by = (select auth.uid()) and published_at is not null)));
create policy report_media_read_site on public.site_report_media for select to authenticated using (exists (select 1 from public.site_report_versions v join public.site_reports r on r.id = v.report_id where v.id = report_version_id and public.has_site_permission(r.site_id, 'documents.read') and (v.status = 'published' or public.has_site_permission(r.site_id, 'reports.publish'))));
create policy report_media_create_engineer on public.site_report_media for insert to authenticated with check (created_by = (select auth.uid()) and exists (select 1 from public.site_report_versions v join public.site_reports r on r.id = v.report_id where v.id = report_version_id and v.status = 'draft' and public.has_site_permission(r.site_id, 'reports.publish')));
create policy observations_read_site on public.site_observations for select to authenticated using (exists (select 1 from public.site_report_versions v join public.site_reports r on r.id = v.report_id where v.id = report_version_id and (public.is_organization_member(r.organization_id) or (v.status = 'published' and public.is_site_member(r.site_id)))));
create policy observations_create_authorized_member on public.site_observations for insert to authenticated with check (author_id = (select auth.uid()) and exists (select 1 from public.site_report_versions v join public.site_reports r on r.id = v.report_id where v.id = report_version_id and v.status = 'published' and public.has_site_permission(r.site_id, 'observations.create')));
create policy audit_logs_read_managers on public.audit_logs for select to authenticated using (organization_id is not null and public.has_organization_permission(organization_id, 'organization.manage'));
create policy report_acknowledgements_read_site on public.site_report_acknowledgements for select to authenticated using (user_id = (select auth.uid()) or exists (select 1 from public.site_report_versions v join public.site_reports r on r.id = v.report_id where v.id = report_version_id and public.has_site_permission(r.site_id, 'reports.publish')));
create policy report_acknowledgements_insert_self on public.site_report_acknowledgements for insert to authenticated with check (user_id = (select auth.uid()) and exists (select 1 from public.site_report_versions v join public.site_reports r on r.id = v.report_id where v.id = report_version_id and v.status = 'published' and public.is_site_member(r.site_id)));

create policy site_report_storage_read on storage.objects for select to authenticated
using (bucket_id = 'construction-site-reports'
  and (storage.foldername(name))[2] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  and exists (select 1 from public.construction_sites s where s.id::text = (storage.foldername(name))[2]
    and s.organization_id::text = (storage.foldername(name))[1]
    and public.has_site_permission(s.id, 'documents.read')));
create policy site_report_storage_insert on storage.objects for insert to authenticated
with check (bucket_id = 'construction-site-reports'
  and (storage.foldername(name))[2] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  and exists (select 1 from public.construction_sites s where s.id::text = (storage.foldername(name))[2]
    and s.organization_id::text = (storage.foldername(name))[1]
    and public.has_site_permission(s.id, 'reports.publish')));

revoke all on function public.is_organization_member(uuid) from public, anon;
revoke all on function public.has_organization_permission(uuid, text) from public, anon;
revoke all on function public.is_site_member(uuid) from public, anon;
revoke all on function public.has_site_permission(uuid, text) from public, anon;
revoke all on function public.create_site_invitation(uuid, text, text, text, timestamptz, boolean, boolean, boolean) from public, anon;
revoke all on function public.accept_site_invitation(text) from public, anon;
revoke all on function public.revoke_site_invitation(uuid) from public, anon;
revoke all on function public.create_site_report_draft(uuid, text, text, numeric) from public, anon;
revoke all on function public.publish_site_report_version(uuid) from public, anon;
revoke all on function public.create_and_publish_site_report(uuid, text, text, numeric) from public, anon;
revoke all on function public.acknowledge_site_report(uuid) from public, anon;
grant execute on function public.is_organization_member(uuid) to authenticated;
grant execute on function public.has_organization_permission(uuid, text) to authenticated;
grant execute on function public.is_site_member(uuid) to authenticated;
grant execute on function public.has_site_permission(uuid, text) to authenticated;
grant execute on function public.create_site_invitation(uuid, text, text, text, timestamptz, boolean, boolean, boolean) to authenticated;
grant execute on function public.accept_site_invitation(text) to authenticated;
grant execute on function public.revoke_site_invitation(uuid) to authenticated;
grant execute on function public.create_site_report_draft(uuid, text, text, numeric) to authenticated;
grant execute on function public.publish_site_report_version(uuid) to authenticated;
grant execute on function public.create_and_publish_site_report(uuid, text, text, numeric) to authenticated;
grant execute on function public.acknowledge_site_report(uuid) to authenticated;

grant select, update on public.profiles to authenticated;
grant select, insert, update on public.organizations to authenticated;
grant select, insert, update on public.organization_members to authenticated;
grant select on public.organization_role_permissions to authenticated;
grant select, insert, update, delete on public.organization_member_permission_overrides to authenticated;
grant select, insert, update, delete on public.clients, public.projects, public.project_members, public.construction_sites, public.site_members, public.site_milestones to authenticated;
grant select, insert, update on public.site_invitations to authenticated;
grant select on public.site_reports to authenticated;
grant select on public.site_report_versions to authenticated;
grant select, insert on public.site_report_media, public.site_observations to authenticated;
grant select, insert on public.site_report_acknowledgements to authenticated;
grant select on public.audit_logs to authenticated;

commit;
