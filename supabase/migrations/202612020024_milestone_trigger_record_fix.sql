create or replace function public.on_site_milestone_progress_change() returns trigger
language plpgsql security definer set search_path=''
as $$
begin
 if tg_op='DELETE' then
  perform public.recalculate_site_progress(old.site_id);
  return old;
 end if;
 perform public.recalculate_site_progress(new.site_id);
 return new;
end $$;
revoke all on function public.on_site_milestone_progress_change() from public,anon,authenticated;