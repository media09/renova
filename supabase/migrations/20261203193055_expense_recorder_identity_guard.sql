-- Ensure every manually recorded expense is attributed to the authenticated actor.
-- Finance managers may record expenses only for organizations they can manage.
drop policy if exists expenses_insert_org on public.expenses;

create policy expenses_insert_org
on public.expenses
for insert
to authenticated
with check (
  recorded_by = (select auth.uid())
  and public.has_organization_permission(organization_id, 'finance.manage')
);
