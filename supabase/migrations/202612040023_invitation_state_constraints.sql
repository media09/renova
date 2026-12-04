alter table public.site_invitations
  add constraint site_invitations_single_terminal_state_check
  check (num_nonnulls(accepted_at,declined_at,revoked_at)<=1);

create index if not exists site_invitations_pending_lookup_idx
  on public.site_invitations(site_id,lower(invited_email),expires_at)
  where accepted_at is null and declined_at is null and revoked_at is null;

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
    'contractor','technician','supplier','owner','client','member','laborer') then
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
    raise exception '%', 'Ce chantier n’accepte plus de nouveaux membres (statut : '||v_site.status||').'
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
  perform pg_advisory_xact_lock(hashtextextended(p_site_id::text||':'||lower(trim(p_invited_email)),0));
  if v_user_id is not null and exists(
    select 1 from public.site_members sm where sm.site_id=p_site_id and sm.user_id=v_user_id and sm.status='active'
  ) then raise exception 'Cette personne est déjà membre de ce chantier.' using errcode='55000'; end if;
  if exists(
    select 1 from public.site_invitations i
    where i.site_id=p_site_id and lower(i.invited_email)=lower(trim(p_invited_email))
      and i.accepted_at is null and i.revoked_at is null and i.expires_at>now()
  ) then raise exception 'Une invitation est déjà en attente pour cette adresse.' using errcode='23505'; end if;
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
      jsonb_build_object('site_id',p_site_id,'invitation_id',v_id,
        'role_key',p_role_key,'can_view_finances',p_can_view_finances,
        'can_view_documents',p_can_view_documents,'can_post_observations',p_can_post_observations,
        'permission_keys',coalesce(p_permission_keys,'{}'),'expires_at',p_expires_at));
  end if;
  return query select v_id,p_expires_at,v_user_id is not null;
end;
$$;



revoke all on function public.create_site_invitation_v2(uuid,text,text,text,text,timestamptz,boolean,boolean,boolean,text[]) from public,anon;
grant execute on function public.create_site_invitation_v2(uuid,text,text,text,text,timestamptz,boolean,boolean,boolean,text[]) to authenticated;
