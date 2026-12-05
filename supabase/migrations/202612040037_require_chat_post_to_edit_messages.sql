drop policy if exists site_messages_update on public.site_messages;
create policy site_messages_update on public.site_messages
for update to authenticated
using (
  sender_id=(select auth.uid())
  and public.can_access_site_conversation(conversation_id)
  and public.has_site_permission(site_id,'chat.post')
)
with check (
  sender_id=(select auth.uid())
  and public.can_access_site_conversation(conversation_id)
  and public.has_site_permission(site_id,'chat.post')
);
