revoke all on function public.create_site_invitation(uuid,text,text,text,timestamptz,boolean,boolean,boolean) from public,anon,authenticated;
revoke all on function public.claim_site_task(uuid) from public,anon,authenticated;
revoke all on function public.release_site_task(uuid) from public,anon,authenticated;
revoke all on function public.set_my_site_task_status(uuid,text) from public,anon,authenticated;
