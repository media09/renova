alter table public.site_tasks add column if not exists starts_on date;
alter table public.site_tasks
  drop constraint if exists site_tasks_date_order_check;
alter table public.site_tasks
  add constraint site_tasks_date_order_check
  check (starts_on is null or due_on is null or starts_on<=due_on);
