create or replace function public.record_public_quotation_response(
  p_share_id uuid,
  p_status text,
  p_name text,
  p_email text default null,
  p_message text default null
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_share public.quotation_share_links%rowtype;
  v_quote public.quotations%rowtype;
  v_title text;
  v_body text;
begin
  if coalesce(current_setting('request.jwt.claim.role', true), '') <> 'service_role' then
    raise exception 'service_role_required' using errcode = '42501';
  end if;
  if p_status not in ('accepted','changes_requested','rejected')
     or length(trim(coalesce(p_name,''))) < 2
     or length(trim(coalesce(p_name,''))) > 120
     or length(coalesce(p_email,'')) > 254
     or length(coalesce(p_message,'')) > 2000 then
    raise exception 'quotation_response_invalid' using errcode = '22023';
  end if;

  -- Lock order is always quotation first, then share link, matching revision creation.
  select * into v_share from public.quotation_share_links where id=p_share_id;
  if not found or v_share.revoked_at is not null or v_share.expires_at<=now() then
    raise exception 'quotation_share_unavailable' using errcode='P0002';
  end if;

  select * into v_quote from public.quotations
  where id=v_share.quotation_id and organization_id=v_share.organization_id
  for update;
  if not found then raise exception 'quotation_not_found' using errcode='P0002'; end if;

  select * into v_share from public.quotation_share_links where id=p_share_id for update;
  if not found or v_share.revoked_at is not null or v_share.expires_at<=now() then
    raise exception 'quotation_share_unavailable' using errcode='P0002';
  end if;
  if v_share.response_status<>'pending' then
    raise exception 'quotation_response_already_recorded' using errcode='55000';
  end if;

  if p_status='accepted' then
    if v_quote.status='sent' then
      update public.quotations set status='accepted',updated_at=now() where id=v_quote.id;
    elsif v_quote.status<>'accepted' then
      raise exception 'quotation_no_longer_accepting_responses' using errcode='55000';
    end if;
  elsif p_status='rejected' and v_quote.status='sent' then
    update public.quotations set status='rejected',updated_at=now() where id=v_quote.id;
  elsif p_status='rejected' and v_quote.status<>'rejected' then
    raise exception 'quotation_no_longer_accepting_responses' using errcode='55000';
  elsif p_status='changes_requested' and v_quote.status not in ('sent','accepted') then
    raise exception 'quotation_no_longer_accepting_responses' using errcode='55000';
  end if;

  update public.quotation_share_links
  set response_status=p_status,
      respondent_name=trim(p_name),
      respondent_email=nullif(lower(trim(coalesce(p_email,''))),''),
      response_message=nullif(trim(coalesce(p_message,'')),''),
      responded_at=now()
  where id=v_share.id;

  v_title:=case p_status
    when 'accepted' then 'Devis accepté par le client'
    when 'rejected' then 'Devis refusé par le client'
    else 'Modification demandée sur un devis' end;
  v_body:=case p_status
    when 'accepted' then trim(p_name)||' a accepté le devis '||v_quote.number||'.'
    when 'rejected' then trim(p_name)||' a refusé le devis '||v_quote.number||'.'
    else trim(p_name)||' demande une modification du devis '||v_quote.number||'.' end;

  insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
  select om.user_id,v_share.organization_id,'quotation_response',v_title,v_body,
    jsonb_build_object('quotation_id',v_quote.id,'response_status',p_status,'share_id',v_share.id)
  from public.organization_members om
  where om.organization_id=v_share.organization_id and om.status='active';

  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
  values(v_share.organization_id,null,'quotation.public_response','quotation',v_quote.id,
    jsonb_build_object('share_id',v_share.id,'response_status',p_status,'respondent_name',trim(p_name)));

  return jsonb_build_object('quotation_id',v_quote.id,'response_status',p_status,
    'quotation_status',case when p_status='accepted' then 'accepted' when p_status='rejected' then 'rejected' else v_quote.status end);
end;
$$;
revoke all on function public.record_public_quotation_response(uuid,text,text,text,text) from public,anon,authenticated;
grant execute on function public.record_public_quotation_response(uuid,text,text,text,text) to service_role;
