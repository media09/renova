drop policy if exists site_messages_insert on public.site_messages;
create policy site_messages_insert on public.site_messages for insert to authenticated with check (false);
drop policy if exists site_messages_update on public.site_messages;
create policy site_messages_update on public.site_messages for update to authenticated using (false) with check (false);
