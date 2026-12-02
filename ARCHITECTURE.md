# Architecture RENOVA

## Application en place

- Flutter/Material 3, interface française adaptative.
- `lib/core/config` : URL et clé publique passées à la compilation.
- `lib/core/theme` et `lib/core/feedback` : thème partagé et retours français centralisés.
- `lib/features/authentication` : dépôt Supabase Auth, page, gate de session et onboarding.
- `lib/features/projects/data` : dépôt typé pour organisations, projets et chantiers.
- `lib/features/projects/presentation` : parcours de consultation et création.
- `lib/features/projects/presentation/site_tasks_page.dart` : tâches de chantier avec lecture/écriture soumise aux permissions PostgreSQL.
- `lib/features/owner_portal` : rapports officiels versionnés, accusés de réception et observations.
- `lib/features/calculators` : moteur de 24 formules BTP et outil de conversions.
- `supabase/migrations` : historique SQL.
- `supabase/functions` : fonctions Deno.

L’application démarre en mode configuration si la clé publishable n’est pas injectée; elle ne simule pas de session. Après authentification, les créations et lectures passent par Supabase avec le JWT de l’utilisateur et restent soumises à RLS.

## Organisation cible

Les domaines restants doivent être ajoutés par fonctionnalité avec couches présentation, logique métier et données séparées. PostgreSQL est la source d’autorité des permissions. Les actions sensibles multi-table doivent passer par RPC transactionnelles ou fonctions Edge et produire des traces d’audit.

La migration `202612020002_site_tasks.sql` ajoute les tâches planifiées, l’accès RLS, la mise à jour automatique des dates et l’immuabilité du créateur. La migration doit encore être appliquée et testée sur une instance PostgreSQL/Supabase locale.
