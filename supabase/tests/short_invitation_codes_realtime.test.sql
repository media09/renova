-- Regression checks for compact invitation codes and owner realtime feeds.
do $$
declare
  v_definition text;
  v_table text;
begin
  select pg_get_functiondef('public.create_site_invitation_v2(uuid,text,text,text,text,timestamptz,boolean,boolean,boolean,text[])'::regprocedure)
    into v_definition;
  if position('length(coalesce(p_invitation_code' in v_definition)=0
     or position('<> 10' in v_definition)=0
     or position('^[A-HJ-NP-Z2-9]{10}$' in v_definition)=0 then
    raise exception 'La validation serveur des codes à 10 caractères est absente.';
  end if;
  foreach v_table in array array['site_members','site_reports','site_report_versions','site_milestones','construction_sites'] loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname='supabase_realtime' and schemaname='public' and tablename=v_table
    ) then
      raise exception 'La table % manque dans supabase_realtime.',v_table;
    end if;
  end loop;
end;
$$;
