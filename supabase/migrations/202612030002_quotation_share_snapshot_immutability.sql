create or replace function public.guard_quotation_share_link_immutability()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.organization_id is distinct from old.organization_id
     or new.quotation_id is distinct from old.quotation_id
     or new.token_hash is distinct from old.token_hash
     or new.snapshot is distinct from old.snapshot
     or new.created_by is distinct from old.created_by
     or new.created_at is distinct from old.created_at then
    raise exception 'quotation_share_snapshot_is_immutable' using errcode = '55000';
  end if;

  if old.response_status <> 'pending'
     and new.response_status is distinct from old.response_status then
    raise exception 'quotation_share_response_is_final' using errcode = '55000';
  end if;

  if new.response_status <> old.response_status
     and new.response_status <> 'pending'
     and (new.respondent_name is null or new.responded_at is null) then
    raise exception 'quotation_share_response_metadata_required' using errcode = '23514';
  end if;

  return new;
end;
$$;

create trigger quotation_share_link_immutability
before update on public.quotation_share_links
for each row execute function public.guard_quotation_share_link_immutability();

revoke all on function public.guard_quotation_share_link_immutability() from public, anon, authenticated;
