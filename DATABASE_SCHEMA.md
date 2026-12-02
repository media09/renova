# Schéma de données

La migration `supabase/migrations/202612020001_core_tenancy.sql` crée le socle :

- `profiles`, `organizations`, `organization_members`, `organization_role_permissions`, `organization_member_permission_overrides`.
- `clients`, `projects`, `project_members`, `construction_sites`, `site_members`, `site_invitations`.
- `site_milestones`, `site_reports`, `site_report_versions`, `site_report_media`, `site_observations`.
- `audit_logs` en lecture seule pour les clients.

La migration `202612020002_site_tasks.sql` ajoute les tâches planifiées avec échéance, priorité, affectation, suivi et politiques RLS. La migration `202612020003_double_entry_accounting.sql` ajoute un plan de comptes et un journal à débits/crédits équilibrés, avec écriture transactionnelle par RPC.

Les relations organisation/projet/chantier portent les clés de tenant et les clés étrangères composites évitent les associations entre tenants incohérents. Les montants et mesures précises sont en `NUMERIC`; les dates métier emploient `DATE`/`TIMESTAMPTZ`. Un bucket privé `construction-site-reports` limite les types MIME et la taille.

Ce n’est pas encore le schéma complet du produit : DQE/BPU, factures, paiements, mouvements de stock, approvisionnement, main-d’œuvre, documents génériques, marketplace, notifications, abonnements et administration restent à ajouter dans des migrations suivantes.
