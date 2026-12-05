-- Short, easy-to-share invitation codes and owner-facing realtime updates.
create or replace function public.create_site_invitation_v2(
  p_site_id uuid,
  p_invited_email text,
  p_role_key text,
  p_token_hash text,
  p_invitation_code text,
  p_expires_at timestamp with time zone,
  p_can_view_finances boolean default false,
  p_can_view_documents boolean default true,
  p_can_post_observations boolean default true,
  p_permission_keys text[] default '{}'::text[]
)
returns table(invitation_id uuid, expires_at timestamp with time zone, existing_account boolean)
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_site public.construction_sites%rowtype;
  v_id uuid;
  v_user_id uuid;
  v_actor uuid := (select auth.uid());
  v_is_primary boolean;
  v_allowed text[] := array[
    'members.manage','members.read','sites.manage','tasks.manage','teams.manage',
    'reports.publish','observations.create','documents.read','documents.manage',
    'finance.read','finance.create','finance.update','finance.approve','chat.read','chat.post'
  ];
begin
  if v_actor is null then
    raise exception 'Authentification requise.' using errcode='42501';
  end if;
  if p_role_key not in (
    'engineer','architect','project_manager','site_supervisor','mason','artisan',
    'contractor','technician','supplier','owner','client','member','laborer'
  ) then
    raise exception 'Rôle d’invitation invalide.' using errcode='22023';
  end if;
  if p_expires_at <= now() or p_expires_at > now() + interval '7 days' then
    raise exception 'Une invitation est valable au maximum 7 jours.' using errcode='22023';
  end if;
  if p_token_hash !~ '^[0-9a-f]{64}$'
     or length(coalesce(p_invitation_code,'')) <> 10
     or p_invitation_code !~ '^[A-HJ-NP-Z2-9]{10}$' then
    raise exception 'Le code doit contenir exactement 10 caractères valides.' using errcode='22023';
  end if;
  if p_invited_email !~* '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' then
    raise exception 'Adresse e-mail invalide.' using errcode='22023';
  end if;
  if exists (
    select 1 from unnest(coalesce(p_permission_keys,'{}')) k
    where not (k = any(v_allowed))
  ) then
    raise exception 'Une permission demandée est invalide.' using errcode='22023';
  end if;

  select * into v_site from public.construction_sites where id=p_site_id for update;
  if not found then raise exception 'Chantier introuvable.' using errcode='P0002'; end if;
  if v_site.status not in ('planned','active') then
    raise exception '%', 'Ce chantier n’accepte plus de nouveaux membres (statut : '||v_site.status||').'
      using errcode='55000';
  end if;
  v_is_primary := v_site.created_by = v_actor;
  if not v_is_primary and not public.can_manage_site_members(p_site_id) then
    raise exception 'Seul le responsable principal ou un administrateur délégué peut inviter.'
      using errcode='42501';
  end if;
  if not v_is_primary and (p_can_view_finances or cardinality(coalesce(p_permission_keys,'{}')) > 0) then
    raise exception 'Un administrateur délégué ne peut pas accorder de droits financiers ou administratifs supplémentaires.'
      using errcode='42501';
  end if;
  if not v_is_primary and (p_role_key not in ('member','laborer','client') or p_can_post_observations) then
    raise exception 'Un administrateur délégué ne peut inviter que des membres, clients ou manœuvres sans permissions élevées.'
      using errcode='42501';
  end if;
  if lower(trim(p_invited_email)) = (select lower(email) from auth.users where id=v_actor) then
    raise exception 'Vous ne pouvez pas vous inviter vous-même.' using errcode='42501';
  end if;

  select id into v_user_id
  from auth.users
  where lower(email)=lower(trim(p_invited_email))
  limit 1;

  perform pg_advisory_xact_lock(
    hashtextextended(p_site_id::text||':'||lower(trim(p_invited_email)),0)
  );

  if v_user_id is not null and exists (
    select 1 from public.site_members sm
    where sm.site_id=p_site_id and sm.user_id=v_user_id and sm.status='active'
  ) then
    raise exception 'Cette personne est déjà membre de ce chantier.' using errcode='55000';
  end if;
  if exists (
    select 1 from public.site_invitations i
    where i.site_id=p_site_id
      and lower(i.invited_email)=lower(trim(p_invited_email))
      and i.accepted_at is null
      and i.revoked_at is null
      and i.expires_at>now()
  ) then
    raise exception 'Une invitation est déjà en attente pour cette adresse.' using errcode='23505';
  end if;

  insert into public.site_invitations(
    site_id,organization_id,invited_email,role_key,requires_code,
    can_view_finances,can_view_documents,can_post_observations,
    token_hash,invited_by,expires_at,permission_keys
  )
  values(
    p_site_id,v_site.organization_id,lower(trim(p_invited_email)),p_role_key,
    v_user_id is null,p_can_view_finances,p_can_view_documents,p_can_post_observations,
    p_token_hash,v_actor,p_expires_at,coalesce(p_permission_keys,'{}')
  )
  returning id into v_id;

  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
  values(
    v_site.organization_id,v_actor,'site.invitation_created','site_invitation',v_id,
    jsonb_build_object(
      'email',lower(trim(p_invited_email)),
      'role',p_role_key,
      'expires_at',p_expires_at,
      'permissions',coalesce(p_permission_keys,'{}')
    )
  );

  if v_user_id is not null then
    insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
    values(
      v_user_id,v_site.organization_id,'site_invitation',
      'Invitation à rejoindre un chantier',
      'Vous êtes invité à rejoindre « '||v_site.name||' ». ',
      jsonb_build_object(
        'site_id',p_site_id,
        'invitation_id',v_id,
        'role_key',p_role_key,
        'can_view_finances',p_can_view_finances,
        'can_view_documents',p_can_view_documents,
        'can_post_observations',p_can_post_observations,
        'permission_keys',coalesce(p_permission_keys,'{}'),
        'expires_at',p_expires_at
      )
    );
  end if;

  return query select v_id,p_expires_at,v_user_id is not null;
end;
$function$;

-- Owner screens must receive invitation acceptance and published site updates immediately.
do $$
declare
  v_table text;
begin
  foreach v_table in array array[
    'site_members',
    'site_reports',
    'site_report_versions',
    'site_milestones',
    'construction_sites'
  ] loop
    if not exists (
      select 1
      from pg_publication_tables
      where pubname='supabase_realtime'
        and schemaname='public'
        and tablename=v_table
    ) then
      execute format('alter publication supabase_realtime add table public.%I',v_table);
    end if;
  end loop;
end;
$$;
