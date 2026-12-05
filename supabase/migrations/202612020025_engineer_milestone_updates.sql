create or replace function public.update_site_milestone(
 p_milestone_id uuid,p_status text default null,p_progress_percent numeric default null,
 p_weight_percent numeric default null,p_due_on date default null
) returns void language plpgsql security definer set search_path=''
as $$
declare v_m public.site_milestones%rowtype; v_weight numeric; v_allowed boolean;
begin
 select * into v_m from public.site_milestones where id=p_milestone_id for update;
 if not found or not (public.has_organization_permission(v_m.organization_id,'sites.manage') or public.has_site_permission(v_m.site_id,'reports.publish')) then
  raise exception 'milestone_not_found_or_forbidden' using errcode='42501';
 end if;
 if p_weight_percent is not null and not public.has_organization_permission(v_m.organization_id,'sites.manage') then
  raise exception 'milestone_weight_change_forbidden' using errcode='42501';
 end if;
 if p_progress_percent is not null and (p_progress_percent<0 or p_progress_percent>100 or p_progress_percent in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric)) then raise exception 'milestone_progress_invalid' using errcode='22023'; end if;
 if p_weight_percent is not null then
  if p_weight_percent<0 or p_weight_percent>100 then raise exception 'milestone_weight_invalid' using errcode='22023'; end if;
  select coalesce(sum(weight_percent),0) into v_weight from public.site_milestones where site_id=v_m.site_id and id<>p_milestone_id and status<>'cancelled';
  if p_status is distinct from 'cancelled' and v_weight+p_weight_percent>100 then raise exception 'milestone_weights_exceed_100_percent' using errcode='23514'; end if;
 end if;
 if p_status is not null then
  v_allowed:=p_status=v_m.status
   or (v_m.status='not_started' and p_status='in_progress')
   or (v_m.status='in_progress' and p_status in ('pending_submission','submitted','delayed','cancelled'))
   or (v_m.status='pending_submission' and p_status in ('submitted','in_progress','cancelled'))
   or (v_m.status='submitted' and p_status in ('under_review','observation_requested','revision_required','acknowledged','cancelled'))
   or (v_m.status='under_review' and p_status in ('observation_requested','revision_required','acknowledged','cancelled'))
   or (v_m.status='observation_requested' and p_status in ('revision_required','acknowledged','cancelled'))
   or (v_m.status='revision_required' and p_status in ('in_progress','submitted','cancelled'))
   or (v_m.status='acknowledged' and p_status in ('completed','in_progress','cancelled'))
   or (v_m.status='delayed' and p_status in ('in_progress','submitted','cancelled'));
  if not v_allowed then raise exception 'milestone_status_transition_invalid' using errcode='55000'; end if;
 end if;
 update public.site_milestones set
  status=coalesce(p_status,status),progress_percent=coalesce(p_progress_percent,progress_percent),
  weight_percent=coalesce(p_weight_percent,weight_percent),due_on=coalesce(p_due_on,due_on),
  completed_at=case when coalesce(p_status,status)='completed' then now() when p_status is not null and p_status<>'completed' then null else completed_at end
 where id=p_milestone_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
 values(v_m.organization_id,(select auth.uid()),'site.milestone_updated','site_milestone',p_milestone_id,
 jsonb_build_object('status',p_status,'progress_percent',p_progress_percent,'weight_percent',p_weight_percent));
end $$;