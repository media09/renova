drop policy if exists site_conversation_members_read on public.site_conversation_members;
create policy site_conversation_members_read on public.site_conversation_members
for select to authenticated
using (
  public.is_site_member(site_id)
  and (user_id=(select auth.uid()) or public.can_access_site_conversation(conversation_id))
);
