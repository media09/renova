-- Regression checks for report photo upload and owner-visible published media.
do $$
declare
  v_insert text;
  v_read text;
  v_media text;
begin
  select with_check into v_insert
  from pg_policies
  where schemaname='storage' and tablename='objects'
    and policyname='site_report_storage_insert';
  select qual into v_read
  from pg_policies
  where schemaname='storage' and tablename='objects'
    and policyname='site_report_storage_read';
  select qual into v_media
  from pg_policies
  where schemaname='public' and tablename='site_report_media'
    and policyname='report_media_read_site';

  if v_insert is null
     or position('objects.name' in v_insert)=0
     or position('foldername(s.name)' in v_insert)>0 then
    raise exception 'La politique d’envoi des photos ne vérifie pas le chemin du fichier.';
  end if;
  if v_read is null
     or position('objects.name' in v_read)=0
     or position('site_report_media' in v_read)=0 then
    raise exception 'La politique de lecture des photos ne rattache pas le fichier à un rapport.';
  end if;
  if v_media is null
     or position('documents.read' in v_media)>0
     or position('is_site_member' in v_media)=0 then
    raise exception 'Les propriétaires ne peuvent pas consulter les photos publiées avec leur accès chantier.';
  end if;
end
$$;
