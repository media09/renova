with legacy as (
  select
    t.id as task_id,
    t.site_id,
    t.organization_id,
    t.assigned_to as user_id,
    coalesce(t.created_by,s.created_by) as assigned_by,
    coalesce(t.created_at,now()) as assigned_at,
    coalesce(t.updated_at,t.created_at,now()) as updated_at,
    case
      when t.status='done' then 'completed'
      when t.status='in_progress' then 'in_progress'
      when t.status='blocked' then 'blocked'
      else 'pending'
    end as response_status
  from public.site_tasks t
  join public.construction_sites s on s.id=t.site_id
  join public.site_members sm on sm.site_id=t.site_id and sm.user_id=t.assigned_to and sm.status='active'
  where t.assigned_to is not null
), inserted as (
  insert into public.site_task_assignments(
    task_id,site_id,organization_id,user_id,assigned_by,assigned_at,updated_at,
    response_status,response_note,acknowledged_at,started_at,blocked_at,completed_at
  )
  select
    task_id,site_id,organization_id,user_id,assigned_by,assigned_at,updated_at,
    response_status,
    case when response_status in ('blocked','completed','in_progress') then 'Statut migré depuis l’ancien suivi des tâches.' else null end,
    case when response_status<>'pending' then assigned_at else null end,
    case when response_status in ('in_progress','completed') then assigned_at else null end,
    case when response_status='blocked' then updated_at else null end,
    case when response_status='completed' then updated_at else null end
  from legacy
  on conflict(task_id,user_id) do nothing
  returning id,task_id,site_id,user_id,assigned_by,response_status
), events as (
  insert into public.site_task_assignment_events(assignment_id,task_id,site_id,user_id,actor_id,event_type,note)
  select id,task_id,site_id,user_id,assigned_by,'legacy_assignment_migrated',
    'Affectation historique convertie vers le suivi individuel RENOVA.'
  from inserted
  returning assignment_id
)
select count(*) as migrated_assignments from inserted;
