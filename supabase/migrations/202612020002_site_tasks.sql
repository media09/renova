create table if not exists public.site_tasks (
  id uuid primary key default gen_random_uuid(),
  site_id uuid not null,
  organization_id uuid not null,
  title text not null check (length(trim(title)) between 3 and 180),
  description text,
  status text not null default 'todo' check (status in ('todo','in_progress','blocked','done')),
  priority text not null default 'normal' check (priority in ('low','normal','high','urgent')),
  starts_on date,
  due_on date,
  assigned_to uuid references auth.users(id) on delete set null,
  created_by uuid not null references auth.users(id),
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (due_on is null or starts_on is null or due_on >= starts_on),
  foreign key (site_id, organization_id) references public.construction_sites(id, organization_id) on delete cascade
);

create index if not exists site_tasks_site_schedule_idx on public.site_tasks(site_id, starts_on, due_on);
create index if not exists site_tasks_assignee_idx on public.site_tasks(assigned_to, status);
alter table public.site_tasks enable row level security;
create policy site_tasks_read on public.site_tasks for select to authenticated
  using (public.is_organization_member(organization_id) or public.is_site_member(site_id));
create policy site_tasks_create on public.site_tasks for insert to authenticated
  with check (public.has_site_permission(site_id, 'sites.manage') and created_by = (select auth.uid()));
create policy site_tasks_update on public.site_tasks for update to authenticated
  using (public.has_site_permission(site_id, 'sites.manage'))
  with check (public.has_site_permission(site_id, 'sites.manage'));
create policy site_tasks_delete on public.site_tasks for delete to authenticated
  using (public.has_site_permission(site_id, 'sites.manage'));
grant select, insert, update, delete on public.site_tasks to authenticated;

create or replace function public.set_site_task_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  if new.status = 'done' and old.status <> 'done' then new.completed_at := now(); end if;
  if new.status <> 'done' then new.completed_at := null; end if;
  return new;
end;
$$;
create trigger site_tasks_updated_at before update on public.site_tasks
for each row execute function public.set_site_task_updated_at();

create or replace function public.protect_site_task_creator()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.created_by <> old.created_by then
    raise exception 'task_creator_immutable' using errcode = '42501';
  end if;
  return new;
end;
$$;
create trigger site_tasks_creator_immutable before update on public.site_tasks
for each row execute function public.protect_site_task_creator();
