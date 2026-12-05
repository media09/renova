alter table public.site_invitations add column if not exists requires_code boolean not null default false;
update public.site_invitations i
set requires_code = not exists (
  select 1 from public.user_notifications n
  where n.category='site_invitation' and n.payload->>'invitation_id'=i.id::text
)
where i.accepted_at is null and i.declined_at is null and i.revoked_at is null;

CREATE OR REPLACE FUNCTION public.create_site_invitation_v2(p_site_id uuid, p_invited_email text, p_role_key text, p_token_hash text, p_invitation_code text, p_expires_at timestamp with time zone, p_can_view_finances boolean DEFAULT false, p_can_view_documents boolean DEFAULT true, p_can_post_observations boolean DEFAULT true, p_permission_keys text[] DEFAULT '{}'::text[])
 RETURNS TABLE(invitation_id uuid, expires_at timestamp with time zone, existing_account boolean)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
  if not v_is_primary and (p_role_key not in ('member','laborer','client') or p_can_post_observations) then
    raise exception 'Un administrateur délégué ne peut inviter que des membres, clients ou manœuvres sans permissions élevées.'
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
  insert into public.site_invitations(site_id,organization_id,invited_email,role_key,requires_code,
    can_view_finances,can_view_documents,can_post_observations,token_hash,invited_by,expires_at,permission_keys)
  values(p_site_id,v_site.organization_id,lower(trim(p_invited_email)),p_role_key,
    p_can_view_finances,p_can_view_documents,p_can_post_observations,v_user_id is null,p_token_hash,v_actor,p_expires_at,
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
$function$
;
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
  if v_inv.requires_code then raise exception 'Cette invitation doit être acceptée avec son code.' using errcode='42501'; end if;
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
CREATE OR REPLACE FUNCTION public.my_site_invitations()
 RETURNS TABLE(invitation_id uuid, site_id uuid, site_name text, site_address text, site_city text, inviter_name text, role_key text, can_view_finances boolean, can_view_documents boolean, can_post_observations boolean, permission_keys text[], expires_at timestamp with time zone, site_status text)
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select i.id,s.id,s.name,s.address,s.city,coalesce(p.full_name,'Responsable du chantier'),
    i.role_key,i.can_view_finances,i.can_view_documents,i.can_post_observations,
    i.permission_keys,i.expires_at,s.status
  from public.site_invitations i
  join public.construction_sites s on s.id=i.site_id
  left join public.profiles p on p.id=i.invited_by
  where lower(i.invited_email)=(select lower(email) from auth.users where id=(select auth.uid()))
    and not i.requires_code and i.accepted_at is null and i.declined_at is null and i.revoked_at is null and i.expires_at>now()
    and s.status in ('planned','active')
  order by i.created_at desc
$function$
;
CREATE OR REPLACE FUNCTION public.my_site_invitation_history()
 RETURNS TABLE(invitation_id uuid, site_id uuid, site_name text, role_key text, created_at timestamp with time zone, expires_at timestamp with time zone, accepted_at timestamp with time zone, declined_at timestamp with time zone, revoked_at timestamp with time zone, site_status text, invitation_status text)
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select i.id,s.id,s.name,i.role_key,i.created_at,i.expires_at,i.accepted_at,i.declined_at,i.revoked_at,s.status,
    case when i.accepted_at is not null then 'accepted'
      when i.declined_at is not null then 'declined'
      when i.revoked_at is not null then 'revoked'
      when i.expires_at<=now() then 'expired'
      when s.status not in ('planned','active') then 'closed'
      else 'pending' end
  from public.site_invitations i
  join public.construction_sites s on s.id=i.site_id
  where lower(i.invited_email)=(select lower(email) from auth.users where id=(select auth.uid())) and not i.requires_code
  order by i.created_at desc limit 100
$function$
;

drop policy if exists site_invitations_read_manage on public.site_invitations;
drop policy if exists site_invitations_read_recipient on public.site_invitations;

revoke all on function public.create_site_invitation_v2(uuid,text,text,text,text,timestamptz,boolean,boolean,boolean,text[]) from public,anon;
grant execute on function public.create_site_invitation_v2(uuid,text,text,text,text,timestamptz,boolean,boolean,boolean,text[]) to authenticated;
revoke all on function public.accept_site_invitation_by_id(uuid) from public,anon;
grant execute on function public.accept_site_invitation_by_id(uuid) to authenticated;
revoke all on function public.my_site_invitations() from public,anon;
grant execute on function public.my_site_invitations() to authenticated;
revoke all on function public.my_site_invitation_history() from public,anon;
grant execute on function public.my_site_invitation_history() to authenticated;
