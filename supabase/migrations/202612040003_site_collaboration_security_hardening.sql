-- Harden helper RPC privileges and preserve task assignment history when a team is removed.
revoke all on function public.is_site_primary_admin(uuid) from public,anon;
revoke all on function public.can_manage_site_members(uuid) from public,anon;
grant execute on function public.is_site_primary_admin(uuid) to authenticated;
grant execute on function public.can_manage_site_members(uuid) to authenticated;

alter table public.site_task_assignments
  drop constraint if exists site_task_assignments_team_id_site_id_fkey;
alter table public.site_task_assignments
  add constraint site_task_assignments_team_id_site_id_fkey
  foreign key(team_id,site_id) references public.site_teams(id,site_id) on delete restrict;

-- Prevent a team with task history from being physically deleted.
create or replace function public.protect_site_team_history()
returns trigger language plpgsql set search_path = ''
as $function$
begin
  if exists(select 1 from public.site_task_assignments a where a.team_id=old.id) then
    raise exception 'Cette équipe possède un historique d’affectations et ne peut pas être supprimée.'
      using errcode='55000';
  end if;
  return old;
end;
$function$;
drop trigger if exists site_team_history_guard on public.site_teams;
create trigger site_team_history_guard before delete on public.site_teams
for each row execute function public.protect_site_team_history();
revoke all on function public.protect_site_team_history() from public,anon,authenticated;
