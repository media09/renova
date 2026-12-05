CREATE OR REPLACE FUNCTION public.send_site_message(p_conversation_id uuid, p_body text, p_reply_to uuid DEFAULT NULL::uuid, p_mentions uuid[] DEFAULT '{}'::uuid[])
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_site uuid; v_org uuid; v_id uuid; v_user uuid:=(select auth.uid());
  v_type text; v_team uuid;
begin
  if v_user is null then raise exception 'Authentification requise.' using errcode='42501'; end if;
  if length(trim(coalesce(p_body,''))) not between 1 and 10000 then raise exception 'Message vide ou trop long.' using errcode='22023'; end if;
  select site_id,organization_id,conversation_type,team_id into v_site,v_org,v_type,v_team
    from public.site_conversations where id=p_conversation_id and public.can_access_site_conversation(id);
  if v_site is null or not public.has_site_permission(v_site,'chat.post') then
    raise exception 'Vous ne pouvez pas écrire dans cette discussion.' using errcode='42501';
  end if;
  if p_reply_to is not null and not exists(select 1 from public.site_messages where id=p_reply_to and conversation_id=p_conversation_id) then
    raise exception 'Message de réponse introuvable dans cette discussion.' using errcode='22023';
  end if;
  if exists(select 1 from unnest(coalesce(p_mentions,'{}')) m where not exists(
    select 1 from public.site_members sm where sm.site_id=v_site and sm.user_id=m and sm.status='active'
  )) then raise exception 'Une mention concerne une personne non membre.' using errcode='22023'; end if;
  if v_type='team' and exists(select 1 from unnest(coalesce(p_mentions,'{}')) m where not exists(
    select 1 from public.site_team_members tm where tm.team_id=v_team and tm.user_id=m
  )) then raise exception 'Une mention concerne une personne hors de cette équipe.' using errcode='22023'; end if;
  insert into public.site_messages(conversation_id,site_id,sender_id,body,reply_to,mentioned_user_ids)
    values(p_conversation_id,v_site,v_user,trim(p_body),p_reply_to,coalesce(p_mentions,'{}')) returning id into v_id;
  insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
    select distinct recipients.user_id,v_org,
      case when recipients.user_id=any(coalesce(p_mentions,'{}')) then 'chat_mention' else 'chat_message' end,
      case when recipients.user_id=any(coalesce(p_mentions,'{}')) then 'Vous avez été mentionné' else 'Nouveau message' end,
      'Un nouveau message est disponible dans une discussion de chantier.',
      jsonb_build_object('site_id',v_site,'conversation_id',p_conversation_id,'message_id',v_id)
    from (
      select cm.user_id
      from public.site_conversation_members cm
      join public.site_members sm on sm.site_id=v_site and sm.user_id=cm.user_id and sm.status='active'
      join public.site_member_permissions mp on mp.site_id=v_site and mp.user_id=cm.user_id and mp.permission_key='chat.read'
      where cm.conversation_id=p_conversation_id
      union
      select tm.user_id
      from public.site_team_members tm
      join public.site_members sm on sm.site_id=v_site and sm.user_id=tm.user_id and sm.status='active'
      join public.site_member_permissions mp on mp.site_id=v_site and mp.user_id=tm.user_id and mp.permission_key='chat.read'
      where v_type='team' and tm.team_id=v_team
      union
      select sm.user_id
      from public.site_members sm
      join public.site_member_permissions mp on mp.site_id=v_site and mp.user_id=sm.user_id and mp.permission_key='chat.read'
      where v_type='general' and sm.site_id=v_site and sm.status='active'
    ) recipients
    where recipients.user_id<>v_user;
  update public.site_conversations set updated_at=now() where id=p_conversation_id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_org,v_user,'site.message_sent','site_message',v_id,
      jsonb_build_object('site_id',v_site,'conversation_id',p_conversation_id,'has_mentions',cardinality(coalesce(p_mentions,'{}'))>0));
  return v_id;
end;
$function$
;
revoke all on function public.send_site_message(uuid,text,uuid,uuid[]) from public,anon;
grant execute on function public.send_site_message(uuid,text,uuid,uuid[]) to authenticated;
