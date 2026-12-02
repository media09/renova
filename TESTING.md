# Tests et qualité

## Exécuté

- `flutter analyze` : aucune anomalie au dernier passage.
- `flutter test` : 7 tests réussis, comprenant l’écran de configuration Supabase, la traduction d’erreurs, le parcours du calculateur et les conversions/formules.
- Deno : vérification de `create-site-invitation` réussie avant ajout de `accept-site-invitation`; relancer la vérification des deux fonctions.

## Tests présents mais non exécutés

Les tests pgTAP de `supabase/tests` vérifient la structure RLS, l’isolement entre organisations, l’escalade de rôle et la révocation. Ils nécessitent le moteur Supabase local.

## À ajouter

Tests d’intégration Auth et onboarding, invitations multi-identités, droits propriétaires, rapports versionnés, Storage, comptabilité équilibrée/idempotente, stocks, synchronisation hors ligne et génération PDF. La migration SQL n’ayant pas encore été appliquée, aucune conformité RLS en exécution n’est revendiquée.
