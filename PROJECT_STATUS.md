# État du projet RENOVA

Mise à jour : 2 décembre 2026 — branche `renova/build-release`, PR brouillon #2.

## État général

Développement actif. RENOVA n'est pas terminé ni prêt pour la production. Le socle Supabase est déployé sur le projet RENOVA; le code Flutter et les migrations sont dans une branche basée sur le dernier `main`.

## Vérifications du projet Supabase live

- 44 tables publiques; RLS activé sur les 44.
- 21 migrations enregistrées et déployées.
- 4 buckets Storage privés.
- 2 Edge Functions actives avec vérification JWT : création et acceptation d'invitation propriétaire.
- Notifications in-app générées après publication d'un rapport et après observation sur un rapport publié.
- Préférences de notification et jetons de terminaux enregistrables; FCM n'est pas encore branché.
- Tables métier pour clients, fournisseurs, matériaux, entrepôts, stocks, achats/réceptions, devis, factures, paiements, dépenses, employés, temps de travail, documents et abonnements.

## Code Flutter présent dans la branche

- Authentification Supabase et onboarding français.
- Organisations, projets, chantiers, portail propriétaire, invitations, rapports versionnés, observations et accusés de réception.
- Tâches de chantier et catalogue de 25 outils BTP.
- Espace Gestion avec sélection d'organisation et premières opérations clients, fournisseurs, entrepôts, matériaux, dépenses et personnel.
- Comptabilité : plan de comptes, journal, détail débit/crédit et création d'écritures équilibrées via RPC.
- Stocks : soldes par matériau/entrepôt, réceptions, sorties, ajustements et transferts atomiques.
- Achats : commandes multi-articles, soumission, approbation et réception qui alimente automatiquement le stock.
- Ventes : création de devis multi-lignes, envoi/acceptation, conversion en facture, émission avec écriture comptable et enregistrement des paiements.
- Notifications in-app et accusé de lecture.
- Workflow GitHub Actions Android sur `main`; aucun run ni APK artefact n'a encore été récupéré.

## Tests backend exécutés dans des transactions annulées

- RLS inter-tenant : 1 projet visible dans l'organisation propre et 0 dans l'organisation étrangère.
- Une tâche qui référence un chantier d'une autre organisation est rejetée par la clé étrangère composite.
- Retry d'écriture comptable : même identifiant, aucun doublon; montants NaN/infini rejetés.
- Publication d'un rapport : notification créée pour un autre membre du chantier.
- Stock : réception idempotente, transfert atomique entre dépôts, soldes cohérents, sortie supérieure au solde rejetée.
- Achats : création, soumission, approbation, réception, mise à jour du stock et retry sans double réception.
- Ventes : devis multi-lignes, arrondis cohérents, facture émise, paiements idempotents et deux écritures comptables équilibrées.
- Toutes les données de test ont été annulées par rollback.

## Alertes et limites connues

- Supabase Advisor ne signale plus de fonction SECURITY DEFINER accessible à anon. Les RPC SECURITY DEFINER accessibles aux utilisateurs authentifiés restent intentionnelles et doivent rester soumises à leurs contrôles d'autorisation.
- Les politiques SELECT permissives multiples ont été consolidées.
- La suite pgTAP complète n'a pas encore été exécutée.
- Flutter/Dart n'étant pas disponibles dans l'environnement courant, `flutter analyze`, `flutter test` et la compilation n'ont pas été exécutés après les derniers changements.
- Aucun APK release n'est encore disponible. Le workflow existe sur la branche principale, mais aucun run n'est visible depuis la connexion GitHub utilisée.

## Travail restant avant une première version fiable

- PDF professionnels pour devis, factures, rapports et exports.
- Grand livre, balance, bilan, compte de résultat, trésorerie, rapprochement et clôture.
- Upload/preview/versionnement des documents et plans.
- Jalons pondérés, médias et réponses aux observations.
- Workforce complet : affectations, présences, avances et paie.
- Marketplace, bibliothèque technique, analytics, abonnements et administration.
- FCM, synchronisation hors ligne, tests multi-utilisateurs, recette manuelle Android/iOS/Web.
- Signature Android et publication.

## Prochaine étape vérifiable

1. Déclencher le workflow Android dans GitHub Actions, corriger analyse/tests/build et récupérer l'APK.
2. Compléter les états financiers et les exports PDF.
3. Terminer les documents, ressources humaines, marketplace et administration.
4. Ne déclarer RENOVA terminé qu'après tests de bout en bout et APK installé/vérifié.
