drop trigger if exists quotation_revision_immutable on public.quotation_revisions;
create trigger quotation_revision_immutable
before update on public.quotation_revisions
for each row execute function public.guard_quotation_revision_immutability();
