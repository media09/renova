-- Organization members who have reports.publish may publish reports on sites
-- where they also hold an active site membership.
create or replace function public.has_site_permission(p_site_id uuid, p_permission text)
returns boolean
language sql
stable
security definer
set search_path to ''
as $function$
  select exists (
    select 1
    from public.site_members sm
    where sm.site_id = p_site_id
      and sm.user_id = (select auth.uid())
      and sm.status = 'active'
      and (
        exists (
          select 1
          from public.site_member_permissions p
          where p.site_id = p_site_id
            and p.user_id = sm.user_id
            and p.permission_key = p_permission
        )
        or (
          p_permission = 'reports.publish'
          and exists (
            select 1
            from public.construction_sites s
            where s.id = p_site_id
              and public.has_organization_permission(s.organization_id, p_permission)
          )
        )
      )
  )
$function$;
