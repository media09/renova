-- Tender preparation, itemized estimates and secure tender attachments.
create table if not exists public.tenders (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 created_by uuid not null references auth.users(id),
 reference text not null,
 title text not null check(length(trim(title))>=3),
 client_name text not null,
 client_contact text,
 project_location text,
 description text,
 technical_methodology text,
 payment_terms text,
 estimated_duration_days integer check(estimated_duration_days is null or estimated_duration_days>0),
 submission_deadline date,
 currency_code char(3) not null default 'XAF',
 direct_cost numeric(16,2) not null default 0 check(direct_cost>=0),
 overhead_amount numeric(16,2) not null default 0 check(overhead_amount>=0),
 contingency_amount numeric(16,2) not null default 0 check(contingency_amount>=0),
 profit_amount numeric(16,2) not null default 0 check(profit_amount>=0),
 proposed_total numeric(16,2) not null default 0 check(proposed_total>=0),
 status text not null default 'draft' check(status in ('draft','submitted','won','lost','cancelled')),
 decision_notes text, awarded_at timestamptz,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 unique(organization_id,reference)
);
create table if not exists public.tender_items (
 id uuid primary key default gen_random_uuid(),
 tender_id uuid not null references public.tenders(id) on delete cascade,
 lot_name text not null default 'Travaux', position integer not null default 0,
 description text not null check(length(trim(description))>=2),
 unit text not null default 'forfait',
 quantity numeric(16,3) not null default 1 check(quantity>0),
 unit_price numeric(16,2) not null default 0 check(unit_price>=0),
 cost_type text not null default 'materials' check(cost_type in ('materials','labor','equipment','transport','other')),
 created_at timestamptz not null default now()
);
create table if not exists public.tender_documents (
 id uuid primary key default gen_random_uuid(),
 tender_id uuid not null references public.tenders(id) on delete cascade,
 storage_path text not null unique, title text not null,
 category text not null default 'technical' check(category in ('technical','administrative','financial','plan','photo','other')),
 mime_type text, file_size bigint check(file_size is null or file_size>=0),
 uploaded_by uuid not null references auth.users(id), created_at timestamptz not null default now()
);
create index if not exists tenders_org_created_idx on public.tenders(organization_id,created_at desc);
create index if not exists tender_items_parent_idx on public.tender_items(tender_id,position);
alter table public.tenders enable row level security;
alter table public.tender_items enable row level security;
alter table public.tender_documents enable row level security;
drop policy if exists tenders_read_org on public.tenders;
create policy tenders_read_org on public.tenders for select to authenticated using(public.is_organization_member(organization_id));
drop policy if exists tenders_insert_manage on public.tenders;
create policy tenders_insert_manage on public.tenders for insert to authenticated with check(public.has_organization_permission(organization_id,'projects.manage') and created_by=(select auth.uid()));
drop policy if exists tenders_update_manage on public.tenders;
create policy tenders_update_manage on public.tenders for update to authenticated using(public.has_organization_permission(organization_id,'projects.manage')) with check(public.has_organization_permission(organization_id,'projects.manage'));
drop policy if exists tenders_delete_manage on public.tenders;
create policy tenders_delete_manage on public.tenders for delete to authenticated using(public.has_organization_permission(organization_id,'projects.manage'));
drop policy if exists tender_items_read on public.tender_items;
create policy tender_items_read on public.tender_items for select to authenticated using(exists(select 1 from public.tenders t where t.id=tender_id and public.is_organization_member(t.organization_id)));
drop policy if exists tender_items_manage on public.tender_items;
create policy tender_items_manage on public.tender_items for all to authenticated using(exists(select 1 from public.tenders t where t.id=tender_id and public.has_organization_permission(t.organization_id,'projects.manage'))) with check(exists(select 1 from public.tenders t where t.id=tender_id and public.has_organization_permission(t.organization_id,'projects.manage')));
drop policy if exists tender_documents_read on public.tender_documents;
create policy tender_documents_read on public.tender_documents for select to authenticated using(exists(select 1 from public.tenders t where t.id=tender_id and public.has_organization_permission(t.organization_id,'documents.read')));
drop policy if exists tender_documents_manage on public.tender_documents;
create policy tender_documents_manage on public.tender_documents for all to authenticated using(exists(select 1 from public.tenders t where t.id=tender_id and public.has_organization_permission(t.organization_id,'projects.manage'))) with check(uploaded_by=(select auth.uid()) and exists(select 1 from public.tenders t where t.id=tender_id and public.has_organization_permission(t.organization_id,'projects.manage')));
grant select,insert,update,delete on public.tenders,public.tender_items,public.tender_documents to authenticated;

create or replace function public.refresh_tender_financial_totals()
returns trigger language plpgsql security definer set search_path=''
as $$
declare v_tender_id uuid;
begin
 if tg_op='DELETE' then v_tender_id:=old.tender_id; else v_tender_id:=new.tender_id; end if;
 update public.tenders t set
  direct_cost=coalesce((select sum(i.quantity*i.unit_price) from public.tender_items i where i.tender_id=v_tender_id),0),
  proposed_total=coalesce((select sum(i.quantity*i.unit_price) from public.tender_items i where i.tender_id=v_tender_id),0)+t.overhead_amount+t.contingency_amount+t.profit_amount,
  updated_at=now() where t.id=v_tender_id;
 if tg_op='DELETE' then return old; else return new; end if;
end $$;
revoke all on function public.refresh_tender_financial_totals() from public,anon,authenticated;
drop trigger if exists tender_items_refresh_totals on public.tender_items;
create trigger tender_items_refresh_totals after insert or update or delete on public.tender_items for each row execute function public.refresh_tender_financial_totals();

create or replace function public.update_tender_status(p_tender_id uuid,p_status text,p_decision_notes text default null)
returns void language plpgsql security definer set search_path=''
as $$
declare v_org uuid; v_old text;
begin
 if (select auth.uid()) is null then raise exception 'Authentification requise.' using errcode='42501'; end if;
 if p_status not in ('submitted','won','lost','cancelled') then raise exception 'Statut non valide.' using errcode='22023'; end if;
 select organization_id,status into v_org,v_old from public.tenders where id=p_tender_id for update;
 if v_org is null or not public.has_organization_permission(v_org,'projects.manage') then raise exception 'Permission insuffisante.' using errcode='42501'; end if;
 if v_old='draft' and p_status not in ('submitted','cancelled') then raise exception 'Soumettez le dossier avant de saisir la décision du client.' using errcode='55000'; end if;
 update public.tenders set status=p_status,decision_notes=p_decision_notes,awarded_at=case when p_status='won' then now() else awarded_at end,updated_at=now() where id=p_tender_id;
end $$;
revoke all on function public.update_tender_status(uuid,text,text) from public,anon;
grant execute on function public.update_tender_status(uuid,text,text) to authenticated;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('renova-tender-documents','renova-tender-documents',false,52428800,array['image/jpeg','image/png','image/webp','application/pdf','application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document','application/vnd.ms-excel','application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'])
on conflict(id) do update set public=false,file_size_limit=excluded.file_size_limit,allowed_mime_types=excluded.allowed_mime_types;
drop policy if exists tender_files_read on storage.objects;
create policy tender_files_read on storage.objects for select to authenticated using(bucket_id='renova-tender-documents' and (storage.foldername(name))[1] ~* '^[0-9a-f-]{36}$' and (storage.foldername(name))[2] ~* '^[0-9a-f-]{36}$' and exists(select 1 from public.tenders t where t.organization_id::text=(storage.foldername(name))[1] and t.id::text=(storage.foldername(name))[2] and public.has_organization_permission(t.organization_id,'documents.read')));
drop policy if exists tender_files_insert on storage.objects;
create policy tender_files_insert on storage.objects for insert to authenticated with check(bucket_id='renova-tender-documents' and (storage.foldername(name))[1] ~* '^[0-9a-f-]{36}$' and (storage.foldername(name))[2] ~* '^[0-9a-f-]{36}$' and exists(select 1 from public.tenders t where t.organization_id::text=(storage.foldername(name))[1] and t.id::text=(storage.foldername(name))[2] and public.has_organization_permission(t.organization_id,'projects.manage')));
drop policy if exists tender_files_delete on storage.objects;
create policy tender_files_delete on storage.objects for delete to authenticated using(bucket_id='renova-tender-documents' and (storage.foldername(name))[1] ~* '^[0-9a-f-]{36}$' and (storage.foldername(name))[2] ~* '^[0-9a-f-]{36}$' and exists(select 1 from public.tenders t where t.organization_id::text=(storage.foldername(name))[1] and t.id::text=(storage.foldername(name))[2] and public.has_organization_permission(t.organization_id,'projects.manage')));

create or replace function public.publish_site_milestone_report_version(p_report_version_id uuid,p_milestone_id uuid,p_progress_percent numeric default null)
returns void language plpgsql security definer set search_path=''
as $$
declare v_site_id uuid; v_report_id uuid;
begin
 if (select auth.uid()) is null then raise exception 'Authentification requise.' using errcode='42501'; end if;
 if p_progress_percent is not null and (p_progress_percent<0 or p_progress_percent>100) then raise exception 'Le progrès doit être compris entre 0 et 100 pour cent.' using errcode='22023'; end if;
 select r.id,r.site_id into v_report_id,v_site_id from public.site_report_versions v join public.site_reports r on r.id=v.report_id where v.id=p_report_version_id and v.status='draft' for update of v;
 if v_site_id is null or not public.has_site_permission(v_site_id,'reports.publish') then raise exception 'Vous ne pouvez pas publier ce rapport.' using errcode='42501'; end if;
 perform 1 from public.site_milestones m where m.id=p_milestone_id and m.site_id=v_site_id for update;
 if not found then raise exception 'Le jalon ne correspond pas à ce chantier.' using errcode='22023'; end if;
 update public.site_reports set milestone_id=p_milestone_id where id=v_report_id;
 update public.site_report_versions set status='published',published_by=(select auth.uid()),published_at=now() where id=p_report_version_id and status='draft';
 if not found then raise exception 'Cette version est déjà publiée ou n’existe plus.' using errcode='55000'; end if;
 update public.site_milestones set status='submitted',progress_percent=coalesce(p_progress_percent,progress_percent) where id=p_milestone_id;
end $$;
revoke all on function public.publish_site_milestone_report_version(uuid,uuid,numeric) from public,anon;
grant execute on function public.publish_site_milestone_report_version(uuid,uuid,numeric) to authenticated;


-- Winning an offer creates the execution project and initial construction site.
alter table public.tenders
 add column if not exists project_id uuid references public.projects(id) on delete set null;
alter table public.tenders
 add column if not exists site_id uuid references public.construction_sites(id) on delete set null;

create or replace function public.update_tender_status(
 p_tender_id uuid,p_status text,p_decision_notes text default null
) returns void
language plpgsql security definer set search_path=''
as $$
declare
 v_org uuid; v_old text; v_title text; v_desc text; v_location text;
 v_budget numeric; v_project uuid; v_site uuid; v_user uuid;
begin
 v_user:=(select auth.uid());
 if v_user is null then raise exception 'Authentification requise.' using errcode='42501'; end if;
 if p_status not in ('submitted','won','lost','cancelled') then raise exception 'Statut non valide.' using errcode='22023'; end if;
 select organization_id,status,title,description,project_location,proposed_total,project_id,site_id
 into v_org,v_old,v_title,v_desc,v_location,v_budget,v_project,v_site
 from public.tenders where id=p_tender_id for update;
 if v_org is null or not public.has_organization_permission(v_org,'projects.manage') then
  raise exception 'Permission insuffisante.' using errcode='42501';
 end if;
 if v_old='draft' and p_status not in ('submitted','cancelled') then
  raise exception 'Soumettez le dossier avant de saisir la décision du client.' using errcode='55000';
 end if;
 if p_status='won' and v_project is null then
  insert into public.projects(organization_id,name,description,status,currency_code,budget,created_by)
  values(v_org,v_title,coalesce(v_desc,'Marché remporté - dossier de soumission RENOVA'),'planning','XAF',v_budget,v_user)
  returning id into v_project;
  insert into public.construction_sites(organization_id,project_id,name,address,city,status,created_by)
  values(v_org,v_project,v_title,v_location,v_location,'active',v_user)
  returning id into v_site;
 end if;
 update public.tenders set status=p_status,decision_notes=p_decision_notes,
  awarded_at=case when p_status='won' then coalesce(awarded_at,now()) else awarded_at end,
  project_id=coalesce(project_id,v_project),site_id=coalesce(site_id,v_site),updated_at=now()
 where id=p_tender_id;
end $$;
revoke all on function public.update_tender_status(uuid,text,text) from public,anon;
grant execute on function public.update_tender_status(uuid,text,text) to authenticated;
