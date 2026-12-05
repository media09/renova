-- Regression checks for chat attachment ownership and mobile Realtime publication.
do $$
declare
  v_check text;
  v_table text;
begin
  select pg_get_expr(polwithcheck, polrelid)
    into v_check
  from pg_policy
  where polname = 'site_message_attachments_insert'
    and polrelid = 'public.site_message_attachments'::regclass;

  if v_check is null
     or position('site_message_attachments.conversation_id' in v_check) = 0
     or position('site_message_attachments.site_id' in v_check) = 0
     or position('message.conversation_id' in v_check) = 0
     or position('message.site_id' in v_check) = 0 then
    raise exception 'La politique des pièces jointes ne lie pas explicitement message, conversation et chantier.';
  end if;

  foreach v_table in array array[
    'site_messages','site_message_attachments','site_conversations',
    'site_tasks','site_task_assignments'
  ]
  loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname='supabase_realtime' and schemaname='public' and tablename=v_table
    ) then
      raise exception 'La table % manque dans supabase_realtime.', v_table;
    end if;
  end loop;
end $$;
