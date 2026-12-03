-- Weighted milestone progress and traceable owner observation responses.
alter table public.construction_sites add column overall_progress_percent numeric(5,2) check(overall_progress_percent is null or overall_progress_percent between 0 and 100);
alter table public.site_milestones add column weight_percent numeric(5,2) not null default 0 check(weight_percent between 0 and 100);
alter table public.site_milestones add constraint site_milestones_id_site_org_unique unique(id,site_id,organization_id);
alter table public.site_reports add column milestone_id uuid;
alter table public.site_reports add constraint site_reports_milestone_site_fk
 foreign key(milestone_id,site_id,organization_id) references public.site_milestones(id,site_id,organization_id);
alter table public.site_milestones drop constraint if exists site_milestones_status_check;
update public.site_milestones set status='not_started' where status='pending';
alter table public.site_milestones add constraint site_milestones_status_check
 check(status in ('not_started','in_progress','pending_submission','submitted','under_review','observation_requested','revision_required','acknowledged','completed','delayed','cancelled'));
alter table public.site_observations add column status text not null default 'open' check(status in ('open','responded','resolved'));
alter table public.site_observations add column response_body text;
alter table public.site_observations add column responded_by uuid references auth.users(id);
alter table public.site_observations add column responded_at timestamptz;
alter table public.site_observations add constraint site_observations_response_consistency
 check((status='open' and response_body is null and responded_by is null and responded_at is null)
  or (status in ('responded','resolved') and response_body is not null and responded_by is not null and responded_at is not null));

create function public.recalculate_site_progress(p_site_id uuid) returns numeric
language plpgsql security definer set search_path=''
as $$
declare v_weight numeric; v_progress numeric;
begin
 select coalesce(sum(weight_percent),0),case when coalesce(sum(weight_percent),0)=100
  then sum(weight_percent*progress_percent)/100 else null end
 into v_weight,v_progress from public.site_milestones
 where site_id=p_site_id and status<>'cancelled';
 update public.construction_sites set overall_progress_percent=v_progress where id=p_site_id;
 return v_progress;
end $$;

create function public.on_site_milestone_progress_change() returns trigger
language plpgsql security definer set search_path=''
as $$
begin
 perform public.recalculate_site_progress(coalesce(new.site_id,old.site_id));
 return coalesce(new,old);
end $$;
create trigger site_milestone_progress_recalculation
after insert or update of weight_percent,progress_percent,status or delete on public.site_milestones
for each row execute function public.on_site_milestone_progress_change();

create function public.create_site_milestone(
 p_site_id uuid,p_title text,p_weight_percent numeric,p_due_on date default null,
 p_starts_on date default null,p_description text default null
) returns uuid language plpgsql security definer set search_path=''
as $$
declare v_org uuid; v_id uuid; v_weight numeric;
begin
 if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
 select organization_id into v_org from public.construction_sites where id=p_site_id;
 if v_org is null or not public.has_organization_permission(v_org,'sites.manage') then raise exception 'site_management_permission_required' using errcode='42501'; end if;
 if length(trim(coalesce(p_title,'')))<3 or p_weight_percent is null or p_weight_percent<0 or p_weight_percent>100 then raise exception 'milestone_details_invalid' using errcode='22023'; end if;
 if p_starts_on is not null and p_due_on is not null and p_due_on<p_starts_on then raise exception 'milestone_due_date_before_start' using errcode='22023'; end if;
 select coalesce(sum(weight_percent),0) into v_weight from public.site_milestones where site_id=p_site_id and status<>'cancelled';
 if v_weight+p_weight_percent>100 then raise exception 'milestone_weights_exceed_100_percent' using errcode='23514'; end if;
 insert into public.site_milestones(site_id,organization_id,title,description,status,progress_percent,weight_percent,starts_on,due_on,created_by)
 values(p_site_id,v_org,trim(p_title),p_description,'not_started',0,p_weight_percent,p_starts_on,p_due_on,(select auth.uid())) returning id into v_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
 values(v_org,(select auth.uid()),'site.milestone_created','site_milestone',v_id,jsonb_build_object('weight_percent',p_weight_percent));
 return v_id;
end $$;

create function public.update_site_milestone(
 p_milestone_id uuid,p_status text default null,p_progress_percent numeric default null,
 p_weight_percent numeric default null,p_due_on date default null
) returns void language plpgsql security definer set search_path=''
as $$
declare v_m public.site_milestones%rowtype; v_weight numeric; v_allowed boolean;
begin
 select * into v_m from public.site_milestones where id=p_milestone_id for update;
 if not found or not public.has_organization_permission(v_m.organization_id,'sites.manage') then raise exception 'milestone_not_found_or_forbidden' using errcode='42501'; end if;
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
  status=coalesce(p_status,status),
  progress_percent=coalesce(p_progress_percent,progress_percent),
  weight_percent=coalesce(p_weight_percent,weight_percent),
  due_on=coalesce(p_due_on,due_on),
  completed_at=case when coalesce(p_status,status)='completed' then now() when p_status is not null and p_status<>'completed' then null else completed_at end
 where id=p_milestone_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
 values(v_m.organization_id,(select auth.uid()),'site.milestone_updated','site_milestone',p_milestone_id,jsonb_build_object('status',p_status,'progress_percent',p_progress_percent,'weight_percent',p_weight_percent));
end $$;

create function public.publish_milestone_report(
 p_milestone_id uuid,p_title text,p_body text,p_progress_percent numeric default null
) returns table(report_id uuid,report_version_id uuid,version_number integer)
language plpgsql security definer set search_path=''
as $$
declare v_m public.site_milestones%rowtype; v_created record;
begin
 select * into v_m from public.site_milestones where id=p_milestone_id for update;
 if not found or not public.has_site_permission(v_m.site_id,'reports.publish') then raise exception 'milestone_report_publish_forbidden' using errcode='42501'; end if;
 if v_m.status not in ('in_progress','pending_submission','revision_required','delayed') then raise exception 'milestone_not_ready_for_report' using errcode='55000'; end if;
 select * into v_created from public.create_site_report_draft(v_m.site_id,p_title,p_body,p_progress_percent);
 update public.site_reports set milestone_id=p_milestone_id where id=v_created.report_id;
 perform public.publish_site_report_version(v_created.report_version_id);
 update public.site_milestones set status='submitted',progress_percent=coalesce(p_progress_percent,progress_percent) where id=p_milestone_id;
 return query select v_created.report_id,v_created.report_version_id,v_created.version_number;
end $$;

create function public.respond_to_site_observation(p_observation_id uuid,p_response_body text)
returns void language plpgsql security definer set search_path=''
as $$
declare v_observation public.site_observations%rowtype; v_site_id uuid;
begin
 select o.* into v_observation from public.site_observations o where o.id=p_observation_id for update;
 if not found then raise exception 'observation_not_found' using errcode='P0002'; end if;
 select r.site_id into v_site_id from public.site_report_versions v join public.site_reports r on r.id=v.report_id where v.id=v_observation.report_version_id;
 if not public.has_site_permission(v_site_id,'reports.publish') then raise exception 'observation_response_forbidden' using errcode='42501'; end if;
 if length(trim(coalesce(p_response_body,'')))<2 then raise exception 'observation_response_required' using errcode='22023'; end if;
 if v_observation.status<>'open' then raise exception 'observation_already_answered' using errcode='55000'; end if;
 update public.site_observations set status='responded',response_body=trim(p_response_body),responded_by=(select auth.uid()),responded_at=now() where id=p_observation_id;
end $$;

create function public.notify_observation_author_response() returns trigger
language plpgsql security definer set search_path=''
as $$
declare v_org uuid; v_site uuid;
begin
 if old.response_body is null and new.response_body is not null then
  select r.organization_id,r.site_id into v_org,v_site from public.site_report_versions v join public.site_reports r on r.id=v.report_id where v.id=new.report_version_id;
  insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
  values(new.author_id,v_org,'site_observation_response','Réponse à votre observation',
   'Un membre technique a répondu à votre observation de chantier.',
   jsonb_build_object('site_id',v_site,'report_version_id',new.report_version_id,'observation_id',new.id));
 end if;
 return new;
end $$;
create trigger notify_owner_after_observation_response after update of response_body on public.site_observations
for each row execute function public.notify_observation_author_response();

revoke all on function public.recalculate_site_progress(uuid) from public,anon,authenticated;
revoke all on function public.on_site_milestone_progress_change() from public,anon,authenticated;
revoke all on function public.notify_observation_author_response() from public,anon,authenticated;
revoke all on function public.create_site_milestone(uuid,text,numeric,date,date,text) from public,anon;
revoke all on function public.update_site_milestone(uuid,text,numeric,numeric,date) from public,anon;
revoke all on function public.publish_milestone_report(uuid,text,text,numeric) from public,anon;
revoke all on function public.respond_to_site_observation(uuid,text) from public,anon;
grant execute on function public.create_site_milestone(uuid,text,numeric,date,date,text) to authenticated;
grant execute on function public.update_site_milestone(uuid,text,numeric,numeric,date) to authenticated;
grant execute on function public.publish_milestone_report(uuid,text,text,numeric) to authenticated;
grant execute on function public.respond_to_site_observation(uuid,text) to authenticated;
