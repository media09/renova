-- Explicit grants for the core PostgREST API.
grant select,insert,update,delete on public.clients,public.projects,public.project_members,
 public.construction_sites,public.site_members,public.site_invitations,public.site_milestones,
 public.site_reports,public.site_report_versions,public.site_report_media,public.site_observations,
 public.site_report_acknowledgements,public.site_tasks to authenticated;
grant select on public.audit_logs to authenticated;
grant usage,select on all sequences in schema public to authenticated;
grant select,insert,update,delete on public.ledger_accounts to authenticated;
grant select on public.journal_entries,public.journal_entry_lines to authenticated;
