create or replace function public.site_task_dashboard(p_site_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path=''
as $function$
declare v_result jsonb;
begin
  if (select auth.uid()) is null or not public.is_site_member(p_site_id) then
    raise exception 'Vous devez être membre actif de ce chantier.' using errcode='42501';
  end if;
  if not public.has_site_permission(p_site_id,'tasks.manage') then
    raise exception 'Permission de supervision des tâches requise.' using errcode='42501';
  end if;

  select jsonb_build_object(
    'tasks',jsonb_build_object(
      'total',count(*),
      'open',count(*) filter(where t.status<>'done'),
      'completed',count(*) filter(where t.status='done'),
      'overdue',count(*) filter(where t.status<>'done' and t.due_on<timezone('Africa/Douala',now())::date)
    ),
    'assignments',(
      select jsonb_build_object(
        'total',count(*),
        'pending',count(*) filter(where a.response_status='pending'),
        'acknowledged',count(*) filter(where a.response_status='acknowledged'),
        'clarification_requested',count(*) filter(where a.response_status='clarification_requested'),
        'in_progress',count(*) filter(where a.response_status='in_progress'),
        'blocked',count(*) filter(where a.response_status='blocked'),
        'refused',count(*) filter(where a.response_status='refused'),
        'completed',count(*) filter(where a.response_status='completed')
      )
      from public.site_task_assignments a where a.site_id=p_site_id
    ),
    'nonresponders',coalesce((
      select jsonb_agg(to_jsonb(x) order by x.assigned_at asc)
      from (
        select a.id as assignment_id,a.task_id,t.title as task_title,a.user_id,
          coalesce(nullif(trim(p.full_name),''),'Membre RENOVA') as member_name,
          a.assigned_at,t.due_on
        from public.site_task_assignments a
        join public.site_tasks t on t.id=a.task_id
        left join public.profiles p on p.id=a.user_id
        where a.site_id=p_site_id and a.response_status='pending'
        order by a.assigned_at asc
        limit 50
      ) x
    ),'[]'::jsonb),
    'workers',coalesce((
      select jsonb_agg(to_jsonb(x) order by x.assigned_count desc,x.member_name)
      from (
        select a.user_id,coalesce(nullif(trim(p.full_name),''),'Membre RENOVA') as member_name,
          coalesce(sm.role_key,'former_member') as role_key,
          count(*) as assigned_count,
          count(*) filter(where a.response_status='completed') as completed_count,
          count(*) filter(where a.response_status='pending') as pending_count,
          count(*) filter(where a.response_status='blocked') as blocked_count,
          count(*) filter(where a.response_status='refused') as refused_count,
          round(100.0*count(*) filter(where a.response_status='completed')/nullif(count(*),0),1) as completion_rate
        from public.site_task_assignments a
        left join public.profiles p on p.id=a.user_id
        left join public.site_members sm on sm.site_id=a.site_id and sm.user_id=a.user_id
        where a.site_id=p_site_id
        group by a.user_id,p.full_name,sm.role_key
      ) x
    ),'[]'::jsonb)
  ) into v_result
  from public.site_tasks t where t.site_id=p_site_id;

  return coalesce(v_result,jsonb_build_object(
    'tasks',jsonb_build_object('total',0,'open',0,'completed',0,'overdue',0),
    'assignments',jsonb_build_object('total',0,'pending',0,'acknowledged',0,'clarification_requested',0,'in_progress',0,'blocked',0,'refused',0,'completed',0),
    'nonresponders','[]'::jsonb,'workers','[]'::jsonb
  ));
end;
$function$;

revoke all on function public.site_task_dashboard(uuid) from public,anon;
grant execute on function public.site_task_dashboard(uuid) to authenticated;
