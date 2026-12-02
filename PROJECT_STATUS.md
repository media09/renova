# État du projet RENOVA

Mise à jour : 2 décembre 2026 — branche `renova/build-release`, PR brouillon #2.

## État général

Développement actif. RENOVA n'est pas terminé et n'est pas prêt pour la production. Le socle Supabase est déployé sur le projet RENOVA; le code Flutter et les migrations sont dans une branche de travail basée sur la version actuelle de `main`.

## Vérifications du projet Supabase live

- 41 tables publiques; RLS activé sur les 41.
- 12 migrations enregistrées et déployées.
- 4 buckets Storage privés.
- 2 Edge Functions actives avec vérification JWT : création et acceptation d'invitation propriétaire.
- Notifications in-app générées après publication d'un rapport et après observation sur un rapport publié.
- Préférences de notification et jetons de terminaux enregistrables; Firebase Cloud Messaging n'est pas encore branché.
- Tables métier pour clients, fournisseurs, matériaux, entrepôts, stocks, devis, factures, paiements, achats, dépenses, employés, temps de travail, documents et abonnements.

## Code Flutter présent dans la branche

- Authentification Supabase et onboarding français.
- Organisations, projets, chantiers, portail propriétaire, invitations, rapports versionnés, observations et accusés de réception.
- Tâches de chantier.
- Catalogue de 25 outils BTP.
- Espace Gestion avec sélection d'organisation et premières opérations clients, fournisseurs, entrepôts, matériaux, dépenses et personnel.
- Interface comptable avec plan de comptes, journal, détail des lignes et création d'écritures équilibrées via RPC sécurisé et identifiant d'idempotence.
- Centre de notifications in-app et accusé de lecture.
- Navigation responsive et thèmes clair/sombre.
- Workflow GitHub Actions Android présent sur `main`; aucun run ni APK artefact n'a encore été récupéré.

## Tests backend exécutés dans des transactions annulées

- RLS inter-tenant : 1 projet visible dans l'organisation propre et 0 dans l'organisation étrangère.
- Une tâche qui référence un chantier d'une autre organisation est rejetée par la clé étrangère composite.
- Le retry d'une écriture comptable renvoie le même identifiant et ne crée pas de doublon.
- Les montants NaN/infini sont rejetés par la fonction comptable.
- La publication d'un rapport génère une notification pour un autre membre du chantier.
- Toutes les données de test ont été annulées par rollback.

## Alertes et limites connues

- Supabase Advisor ne signale plus de fonction SECURITY DEFINER accessible à anon. Il reste 12 avertissements pour des RPC SECURITY DEFINER accessibles aux utilisateurs authentifiés; ces RPC sont intentionnelles et protégées par les contrôles d'autorisation.
- Les politiques SELECT permissives multiples ont été consolidées.
- La suite pgTAP complète n'a pas encore été exécutée.
- Flutter/Dart n'étant pas disponibles dans l'environnement courant, `flutter analyze`, `flutter test` et la compilation n'ont pas été exécutés après les derniers changements.
- Aucun APK release n'est encore disponible. Le workflow existe sur la branche principale, mais aucun run n'est visible depuis la connexion GitHub utilisée.

## Travail restant avant une première version fiable

- CRUD complet devis/lignes, factures, paiements, achats/réceptions, stocks/transferts et valorisation.
- Grand livre, balance, états financiers, rapprochement et clôture.
- Upload/preview/versionnement des documents, plans et PDF.
- Jalons pondérés, médias et réponses aux observations.
- Workforce complet : affectations, présences, avances et paie.
- Marketplace, bibliothèque technique, analytics, abonnements et administration.
- FCM, synchronisation hors ligne, tests multi-utilisateurs, recette manuelle Android/iOS/Web.
- Signature Android et publication.

## Prochaine étape vérifiable

1. Déclencher le workflow Android dans GitHub Actions, corriger analyse/tests/build et récupérer l'APK.
2. Compléter les workflows devis/factures/paiements et achats/stocks.
3. Compléter les états comptables et les documents.
4. Ne déclarer RENOVA terminé qu'après tests de bout en bout et APK installé/vérifié.
