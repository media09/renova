create or replace function public.set_site_lifecycle(
  p_site_id uuid,
  p_status text,
  p_reason text
) returns public.construction_sites
language plpgsql security definer set search_path = ''
as $$
declare v_site public.construction_sites%rowtype; v_previous_status text;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentification requise.' using errcode='42501';
  end if;
  if p_status not in ('planned','active','paused','completed','archived') then
    raise exception 'Statut de chantier invalide.' using errcode='22023';
  end if;
  if length(trim(coalesce(p_reason,''))) < 5 then
    raise exception 'Indiquez un motif d’au moins 5 caractères.' using errcode='22023';
  end if;
  select * into v_site from public.construction_sites
  where id=p_site_id for update;
  if not found then raise exception 'Chantier introuvable.' using errcode='P0002'; end if;
  v_previous_status:=v_site.status;
  if v_site.created_by is distinct from (select auth.uid()) then
    raise exception 'Seul le responsable principal peut clôturer ou rouvrir ce chantier.'
      using errcode='42501';
  end if;
  if v_site.status=p_status then
    raise exception 'Le chantier possède déjà ce statut.' using errcode='55000';
  end if;
  if v_site.status='completed' and p_status<>'active' then
    raise exception 'Un chantier terminé ne peut être rouvert qu’en statut En cours.'
      using errcode='55000';
  end if;
  if v_site.status='archived' then
    raise exception 'Un chantier archivé ne peut pas être réactivé.' using errcode='55000';
  end if;
  if p_status='completed' and v_site.status not in ('planned','active','paused') then
    raise exception 'Transition de clôture non autorisée.' using errcode='55000';
  end if;
  if v_site.status='completed' and p_status='active' then
    perform set_config('renova.site_lifecycle_rpc','on',true);
    update public.construction_sites
      set status='active', reopened_at=now(), reopened_by=(select auth.uid()),
          lifecycle_updated_at=now(), updated_at=now()
      where id=p_site_id returning * into v_site;
    insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
      values(v_site.organization_id,(select auth.uid()),'site.reopened','construction_site',p_site_id,
        jsonb_build_object('reason',trim(p_reason),'previous_status','completed','new_status','active'));
    insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
      select sm.user_id,v_site.organization_id,'site_reopened','Chantier réouvert',
        'Le chantier « '||v_site.name||' » a été réouvert.',
        jsonb_build_object('site_id',p_site_id,'status','active')
      from public.site_members sm where sm.site_id=p_site_id and sm.status='active'
        and sm.user_id<>(select auth.uid());
    return v_site;
  end if;
  if p_status='completed' then
    perform set_config('renova.site_lifecycle_rpc','on',true);
    update public.construction_sites
      set status='completed',completed_at=now(),completed_by=(select auth.uid()),
          completion_note=trim(p_reason),lifecycle_updated_at=now(),updated_at=now()
      where id=p_site_id returning * into v_site;
    insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
      values(v_site.organization_id,(select auth.uid()),'site.completed','construction_site',p_site_id,
        jsonb_build_object('reason',trim(p_reason),'previous_status',v_previous_status,'new_status','completed'));
    insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
      select sm.user_id,v_site.organization_id,'site_completed','Chantier terminé',
        'Le chantier « '||v_site.name||' » a été déclaré terminé.',
        jsonb_build_object('site_id',p_site_id,'status','completed')
      from public.site_members sm where sm.site_id=p_site_id and sm.status='active'
        and sm.user_id<>(select auth.uid());
    return v_site;
  end if;
  if (v_site.status,p_status) not in (('planned','active'),('planned','paused'),('active','paused'),('paused','active'),('active','archived'),('paused','archived'),('planned','archived')) then
    raise exception 'Transition de statut non autorisée.' using errcode='55000';
  end if;
  perform set_config('renova.site_lifecycle_rpc','on',true);
  update public.construction_sites
    set status=p_status,lifecycle_updated_at=now(),updated_at=now()
    where id=p_site_id returning * into v_site;
  insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata)
    values(v_site.organization_id,(select auth.uid()),'site.status_changed','construction_site',p_site_id,
      jsonb_build_object('reason',trim(p_reason),'previous_status',v_previous_status,'new_status',p_status));
  insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
    select sm.user_id,v_site.organization_id,'site_status_changed','Statut du chantier modifié',
      'Le chantier « '||v_site.name||' » est maintenant au statut « '||p_status||' ».',
      jsonb_build_object('site_id',p_site_id,'status',p_status)
    from public.site_members sm where sm.site_id=p_site_id and sm.status='active'
      and sm.user_id<>(select auth.uid());
  return v_site;
end;
$$;

revoke all on function public.set_site_lifecycle(uuid,text,text) from public,anon;
grant execute on function public.set_site_lifecycle(uuid,text,text) to authenticated;
