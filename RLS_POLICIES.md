# Politiques RLS

La première migration applique des règles aux 17 tables applicatives et au bucket privé.

- Profils : lecture/modification par le propriétaire du profil.
- Organisations et projets : lecture des adhésions actives; création/gestion selon permission.
- Membres : lecture personnelle ou gestion par un rôle habilité; un administrateur ne peut ni se promouvoir propriétaire ni modifier le propriétaire.
- Chantiers : accès au tenant ou adhésion active explicite au chantier.
- Propriétaires/clients invités : voient le chantier autorisé, les documents selon permission, et les rapports publiés. La finance est filtrée par un booléen dédié.
- Publications : seuls ingénieurs/chefs de projet du tenant avec adhésion active peuvent préparer/publier.
- Versions publiées : immuables; nouvelle version séquentielle pour corriger.
- Observations : ajout par un membre autorisé sur une version publiée; pas de modification du rapport officiel.
- Journal et Storage : journal non modifiable; stockage privé autorisé par adhésion et permission.

`supabase/tests/core_rls.test.sql` vérifie l’existence/RLS des tables; `supabase/tests/tenancy_security.test.sql` couvre l’isolement, la révocation et l’escalade de rôle. Ils doivent être exécutés avec `supabase db test` après installation de Docker et initialisation locale.
