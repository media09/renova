create or replace function public.get_or_create_site_general_conversation(p_site_id uuid)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare v_org uuid; v_id uuid;
begin
  if not public.is_site_member(p_site_id) or not public.has_site_permission(p_site_id,'chat.read') then raise exception 'Permission de lecture des discussions requise.' using errcode='42501'; end if;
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
  if not public.is_site_member(p_site_id) or not public.has_site_permission(p_site_id,'chat.post') then raise exception 'Permission de création de discussion requise.' using errcode='42501'; end if;
  if cardinality(coalesce(p_user_ids,'{}'))<1 or cardinality(p_user_ids)>20 then
    raise exception 'Sélectionnez entre 1 et 20 participants.' using errcode='22023';
  end if;
  if exists(select 1 from unnest(p_user_ids) u where not exists(
    select 1 from public.site_members sm where sm.site_id=p_site_id and sm.user_id=u and sm.status='active'
  )) then raise exception 'Tous les participants doivent être membres du chantier.' using errcode='23514'; end if;
  if exists(select 1 from unnest(p_user_ids) u where not exists(
    select 1 from public.site_member_permissions mp where mp.site_id=p_site_id and mp.user_id=u and mp.permission_key='chat.read'
  )) then raise exception 'Un ou plusieurs participants ne disposent pas de l’accès aux discussions.' using errcode='42501'; end if;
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



revoke all on function public.get_or_create_site_general_conversation(uuid) from public,anon;
grant execute on function public.get_or_create_site_general_conversation(uuid) to authenticated;
revoke all on function public.create_site_private_conversation(uuid,uuid[],text) from public,anon;
grant execute on function public.create_site_private_conversation(uuid,uuid[],text) to authenticated;
