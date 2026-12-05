create or replace function public.has_site_permission(p_site_id uuid,p_permission text)
returns boolean language sql stable security definer set search_path=''
as $function$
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
        or exists (
          select 1 from public.site_member_permissions p
          where p.site_id=p_site_id and p.user_id=sm.user_id and p.permission_key=p_permission
        )
      )
  )
$function$;

create or replace function public.grant_default_site_member_permissions()
returns trigger language plpgsql security definer set search_path=''
as $function$
declare v_granter uuid; v_invitation_permissions text[]:='{}';
begin
  if new.status<>'active' then return new; end if;
  select coalesce(i.invited_by,s.created_by),coalesce(i.permission_keys,'{}')
    into v_granter,v_invitation_permissions
  from public.construction_sites s
  left join lateral (
    select si.invited_by,si.permission_keys
    from public.site_invitations si
    join auth.users u on lower(u.email)=lower(si.invited_email)
    where si.site_id=new.site_id and u.id=new.user_id
      and si.accepted_at is null and si.declined_at is null and si.revoked_at is null
      and si.expires_at>now()
    order by si.created_at desc limit 1
  ) i on true
  where s.id=new.site_id;
  if v_granter is null then
    select created_by into v_granter from public.construction_sites where id=new.site_id;
  end if;
  insert into public.site_member_permissions(site_id,user_id,permission_key,granted_by)
  select new.site_id,new.user_id,permission_key,v_granter
  from unnest(array['chat.read','chat.post']::text[]||coalesce(v_invitation_permissions,'{}')) permission_key
  on conflict(site_id,user_id,permission_key) do nothing;
  return new;
end;
$function$;
drop trigger if exists grant_default_site_member_permissions on public.site_members;
create trigger grant_default_site_member_permissions
after insert on public.site_members
for each row execute function public.grant_default_site_member_permissions();

insert into public.site_member_permissions(site_id,user_id,permission_key,granted_by)
select sm.site_id,sm.user_id,permission_key,s.created_by
from public.site_members sm
join public.construction_sites s on s.id=sm.site_id
cross join unnest(array['chat.read','chat.post']::text[]) permission_key
where sm.status='active'
on conflict(site_id,user_id,permission_key) do nothing;

create or replace function public.can_access_site_conversation(p_conversation_id uuid)
returns boolean language sql stable security definer set search_path=''
as $function$
  select exists(
    select 1 from public.site_conversations c
    where c.id=p_conversation_id
      and public.is_site_member(c.site_id)
      and public.has_site_permission(c.site_id,'chat.read')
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
$function$;

revoke all on function public.grant_default_site_member_permissions() from public,anon,authenticated;
revoke all on function public.has_site_permission(uuid,text) from public,anon;
grant execute on function public.has_site_permission(uuid,text) to authenticated;
revoke all on function public.can_access_site_conversation(uuid) from public,anon;
grant execute on function public.can_access_site_conversation(uuid) to authenticated;
