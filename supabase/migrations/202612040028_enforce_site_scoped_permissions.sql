create or replace function public.has_site_permission(p_site_id uuid,p_permission text)
returns boolean language sql stable security definer set search_path=''
as $function$
  select exists (
    select 1
    from public.site_members sm
    join public.construction_sites s on s.id=sm.site_id and s.organization_id=sm.organization_id
    where sm.site_id=p_site_id and sm.user_id=(select auth.uid()) and sm.status='active'
      and (
        (p_permission='finance.read' and sm.can_view_finances)
        or (p_permission='documents.read' and sm.can_view_documents)
        or (p_permission='observations.create' and sm.can_post_observations)
        or (p_permission='reports.publish' and sm.role_key in ('engineer','architect','project_manager','site_supervisor','contractor') and sm.can_post_observations)
        or (p_permission='sites.manage' and sm.role_key in ('project_manager','site_supervisor','contractor') and sm.can_post_observations)
        or (p_permission='tasks.manage' and sm.role_key in ('engineer','architect','project_manager','site_supervisor','contractor'))
        or exists (
          select 1 from public.site_member_permissions p
          where p.site_id=p_site_id and p.user_id=sm.user_id and p.permission_key=p_permission
        )
      )
  )
$function$;
revoke all on function public.has_site_permission(uuid,text) from public,anon;
grant execute on function public.has_site_permission(uuid,text) to authenticated;
