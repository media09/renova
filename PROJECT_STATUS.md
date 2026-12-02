# État du projet RENOVA

Mise à jour : 2 décembre 2026 — branche `renova/build-foundation`.

## État général

Développement actif. RENOVA n'est pas terminé ni prêt pour la production. Le socle Supabase est déployé directement sur le projet RENOVA. Les modifications Flutter et SQL sont conservées dans une branche distincte et une PR brouillon.

## Vérifications du projet Supabase live

- 41 tables publiques; RLS activé sur les 41.
- 10 migrations enregistrées et déployées.
- 4 buckets Storage privés.
- 2 Edge Functions actives avec vérification JWT obligatoire : création et acceptation d'invitation propriétaire.
- Notifications in-app générées automatiquement après publication d'un rapport et après observation sur un rapport publié.
- Préférences de notifications et jetons de terminaux enregistrables; FCM n'est pas encore intégré à l'application.
- Fondations métier : clients, fournisseurs, matériaux, entrepôts, stocks, devis, factures, paiements, commandes, dépenses, personnel, heures, documents, abonnements.
- Les migrations n'ont pas créé de données métier réelles; les tables restent vides en attendant l'utilisation.

## Code Flutter présent

- Authentification Supabase et onboarding en français.
- Organisations, projets, chantiers et accès multi-tenant.
- Portail propriétaire, invitations, rapports versionnés, observations et accusés de réception.
- Tâches de chantier.
- Catalogue de 25 outils BTP.
- Espace Gestion avec sélection d'organisation et premières opérations réelles : création/liste de clients, fournisseurs, entrepôts, matériaux, dépenses et collaborateurs.
- Centre de notifications in-app en lecture et accusé de lecture.
- Navigation responsive et thèmes clair/sombre.
- Workflow GitHub Actions configuré pour analyse, tests et APK release; aucun run ni artefact n'a encore été récupéré.

## Tests backend exécutés dans des transactions annulées

- RLS : un utilisateur voit 1 projet de son organisation et 0 projet d'une autre organisation.
- Intégrité des tâches : une tâche associée à un chantier d'une autre organisation est rejetée par la clé étrangère composite.
- Comptabilité : un retry avec la même source renvoie le même identifiant d'écriture et ne crée pas de doublon.
- Notifications : la publication d'un rapport crée bien une notification pour un autre membre du chantier.
- Ces tests ponctuels ne remplacent pas encore toute la suite pgTAP automatisée.

## Alertes et limites connues

- Supabase Advisor ne signale plus de fonctions SECURITY DEFINER accessibles à anon. Il conserve des avertissements sur 12 RPC SECURITY DEFINER volontairement accessibles aux utilisateurs authentifiés; chacune doit rester protégée par ses contrôles d'autorisation.
- Les politiques SELECT permissives multiples ont été consolidées; relancer les Advisors après les prochains changements.
- Les tests pgTAP complets n'ont pas encore été exécutés.
- Le code Flutter n'a pas encore été analysé/compilé après les derniers changements, faute de Flutter/Dart dans l'environnement courant.
- Aucun APK release n'est encore disponible. Le workflow CI est prêt mais aucune exécution n'est visible; vérifier que GitHub Actions est activé pour le dépôt et déclencher le workflow.

## Travail restant avant une première version fiable

- CRUD complet clients, devis/lignes, factures, paiements, achats/réceptions, stocks/transferts et valorisation.
- Interface comptable, journal, grand livre, balance, états financiers, rapprochement et clôture.
- Upload/preview/versionnement des documents et rapports PDF.
- Jalons pondérés, médias, réponses aux observations et notifications push FCM.
- Workforce complet : présences, affectations, avances, paie et restrictions RH.
- Marketplace, bibliothèque technique, analytics, abonnements et administration.
- Synchronisation hors ligne, tests Flutter, tests RLS multi-utilisateurs, recette manuelle Android/iOS/Web.
- Signature Android et publication.

## Prochaine étape vérifiable

1. Exécuter GitHub Actions et produire/télécharger l'APK release.
2. Corriger toutes les erreurs d'analyse et de compilation.
3. Continuer les workflows métier et la validation des permissions.
4. Ne déclarer l'application terminée qu'après tests de bout en bout et APK installé/vérifié.
