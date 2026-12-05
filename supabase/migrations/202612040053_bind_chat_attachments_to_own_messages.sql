drop policy if exists site_message_attachments_insert on public.site_message_attachments;
create policy site_message_attachments_insert on public.site_message_attachments
for insert to authenticated
with check (
  uploaded_by=(select auth.uid())
  and public.can_access_site_conversation(conversation_id)
  and public.has_site_permission(site_id,'chat.post')
  and exists (
    select 1 from public.site_messages m
    where m.id=message_id
      and m.conversation_id=conversation_id
      and m.site_id=site_id
      and m.sender_id=(select auth.uid())
  )
);
