alter table public.site_task_assignments
  add column if not exists last_reminded_at timestamptz;

create or replace function public.remind_site_task_assignees(p_task_id uuid)
returns integer language plpgsql security definer set search_path = ''
as $function$
declare v_task public.site_tasks%rowtype; v_count integer;
begin
  if (select auth.uid()) is null then raise exception 'Authentification requise.' using errcode='42501'; end if;
  select * into v_task from public.site_tasks where id=p_task_id for update;
  if not found then raise exception 'Tâche introuvable.' using errcode='P0002'; end if;
  if not public.has_site_permission(v_task.site_id,'tasks.manage') then
    raise exception 'Permission de gestion des tâches requise.' using errcode='42501';
  end if;
  with reminded as (
    update public.site_task_assignments a
      set last_reminded_at=now(),updated_at=now()
    where a.task_id=p_task_id and a.response_status='pending'
      and (a.last_reminded_at is null or a.last_reminded_at<now()-interval '30 minutes')
    returning a.user_id,a.id
  )
  insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
    select r.user_id,v_task.organization_id,'task_reminder','Rappel : tâche en attente',
      'Merci de confirmer la réception de la tâche « '||v_task.title||' ».',
      jsonb_build_object('site_id',v_task.site_id,'task_id',p_task_id,'assignment_id',r.id)
    from reminded r where r.user_id<>(select auth.uid());
  get diagnostics v_count = row_count;
  return v_count;
end;
$function$;
revoke all on function public.remind_site_task_assignees(uuid) from public,anon;
grant execute on function public.remind_site_task_assignees(uuid) to authenticated;

create or replace function public.validate_site_message_integrity()
returns trigger language plpgsql security definer set search_path = ''
as $function$
declare v_site uuid; v_team uuid; v_type text;
begin
  select c.site_id,c.team_id,c.conversation_type into v_site,v_team,v_type
    from public.site_conversations c where c.id=new.conversation_id;
  if v_site is null or v_site<>new.site_id then
    raise exception 'La conversation et le chantier ne correspondent pas.' using errcode='23514';
  end if;
  if new.reply_to is not null and not exists(
    select 1 from public.site_messages m where m.id=new.reply_to and m.conversation_id=new.conversation_id
  ) then raise exception 'Le message cité doit appartenir à la même conversation.' using errcode='23514'; end if;
  if exists(select 1 from unnest(coalesce(new.mentioned_user_ids,'{}')) u where not exists(
    select 1 from public.site_members sm where sm.site_id=v_site and sm.user_id=u and sm.status='active'
  )) then raise exception 'Une mention cible une personne qui ne fait pas partie du chantier.' using errcode='23514'; end if;
  if v_type='team' and exists(select 1 from unnest(coalesce(new.mentioned_user_ids,'{}')) u where not exists(
    select 1 from public.site_team_members tm where tm.team_id=v_team and tm.user_id=u
  )) then raise exception 'Une mention dans ce canal doit viser un membre de l’équipe.' using errcode='23514'; end if;
  return new;
end;
$function$;
drop trigger if exists site_messages_integrity on public.site_messages;
create trigger site_messages_integrity before insert or update on public.site_messages
for each row execute function public.validate_site_message_integrity();
revoke all on function public.validate_site_message_integrity() from public,anon,authenticated;

create or replace function public.validate_site_message_attachment()
returns trigger language plpgsql security definer set search_path = ''
as $function$
declare v_site uuid; v_conversation uuid;
begin
  select m.site_id,m.conversation_id into v_site,v_conversation
    from public.site_messages m where m.id=new.message_id;
  if v_site is null or v_site<>new.site_id or v_conversation<>new.conversation_id then
    raise exception 'Le fichier doit être lié au message et à la conversation correspondants.' using errcode='23514';
  end if;
  if new.uploaded_by is distinct from (select auth.uid()) then
    raise exception 'Vous ne pouvez joindre qu’un fichier que vous avez envoyé.' using errcode='42501';
  end if;
  if new.storage_path not like new.site_id::text||'/'||new.conversation_id::text||'/'||new.uploaded_by::text||'/%' then
    raise exception 'Chemin de stockage du fichier invalide.' using errcode='23514';
  end if;
  return new;
end;
$function$;
drop trigger if exists site_message_attachments_integrity on public.site_message_attachments;
create trigger site_message_attachments_integrity before insert or update on public.site_message_attachments
for each row execute function public.validate_site_message_attachment();
revoke all on function public.validate_site_message_attachment() from public,anon,authenticated;

revoke insert on public.site_messages from authenticated;
grant select,update on public.site_messages to authenticated;

create or replace function public.send_site_message(
  p_conversation_id uuid,p_body text,p_reply_to uuid default null,p_mentions uuid[] default '{}'
) returns uuid language plpgsql security definer set search_path = ''
as $function$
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
      select cm.user_id from public.site_conversation_members cm where cm.conversation_id=p_conversation_id
      union
      select tm.user_id from public.site_team_members tm where v_type='team' and tm.team_id=v_team
      union
      select sm.user_id from public.site_members sm where v_type='general' and sm.site_id=v_site and sm.status='active'
    ) recipients
    where recipients.user_id<>v_user;
  update public.site_conversations set updated_at=now() where id=p_conversation_id;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_org,v_user,'site.message_sent','site_message',v_id,
      jsonb_build_object('site_id',v_site,'conversation_id',p_conversation_id,'has_mentions',cardinality(coalesce(p_mentions,'{}'))>0));
  return v_id;
end;
$function$;
revoke all on function public.send_site_message(uuid,text,uuid,uuid[]) from public,anon;
grant execute on function public.send_site_message(uuid,text,uuid,uuid[]) to authenticated;
