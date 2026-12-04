create or replace function public.site_member_work_history(p_site_id uuid,p_user_id uuid)
returns table(task_id uuid,task_title text,response_status text,response_note text,
  assigned_at timestamptz,acknowledged_at timestamptz,started_at timestamptz,
  refused_at timestamptz,blocked_at timestamptz,completed_at timestamptz,evidence_path text)
language plpgsql stable security definer set search_path = ''
as $function$
begin
  if not public.is_site_member(p_site_id) then
    raise exception 'Vous devez être membre du chantier.' using errcode='42501';
  end if;
  if p_user_id<>(select auth.uid()) and not (
    public.can_manage_site_members(p_site_id) or public.has_site_permission(p_site_id,'tasks.manage')
  ) then
    raise exception 'Vous ne pouvez consulter que votre propre historique de travail.' using errcode='42501';
  end if;
  return query
    select t.id,t.title,a.response_status,a.response_note,a.assigned_at,a.acknowledged_at,
      a.started_at,a.refused_at,a.blocked_at,a.completed_at,a.evidence_path
    from public.site_task_assignments a
    join public.site_tasks t on t.id=a.task_id
    where a.site_id=p_site_id and a.user_id=p_user_id
    order by a.assigned_at desc;
end;
$function$;
revoke all on function public.site_member_work_history(uuid,uuid) from public,anon;
grant execute on function public.site_member_work_history(uuid,uuid) to authenticated;
