-- Correctly bind every chat attachment to the exact message, conversation and site.
drop policy if exists site_message_attachments_insert on public.site_message_attachments;
create policy site_message_attachments_insert
on public.site_message_attachments
for insert to authenticated
with check (
  uploaded_by = (select auth.uid())
  and public.can_access_site_conversation(site_message_attachments.conversation_id)
  and public.has_site_permission(site_message_attachments.site_id, 'chat.post')
  and exists (
    select 1
    from public.site_messages as message
    where message.id = site_message_attachments.message_id
      and message.conversation_id = site_message_attachments.conversation_id
      and message.site_id = site_message_attachments.site_id
      and message.sender_id = (select auth.uid())
  )
);

-- Realtime is used by the mobile collaboration and task screens.
do $$
declare
  v_table text;
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    raise exception 'La publication supabase_realtime est introuvable.';
  end if;
  foreach v_table in array array[
    'site_messages',
    'site_message_attachments',
    'site_conversations',
    'site_tasks',
    'site_task_assignments'
  ]
  loop
    if to_regclass(format('public.%I', v_table)) is not null
       and not exists (
         select 1 from pg_publication_tables
         where pubname = 'supabase_realtime'
           and schemaname = 'public'
           and tablename = v_table
       ) then
      execute format('alter publication supabase_realtime add table public.%I', v_table);
    end if;
  end loop;
end $$;
