# État du projet RENOVA

Mise à jour : 2 décembre 2026 — branche de travail `renova/build-foundation`.

## État général

Développement actif. RENOVA n'est pas terminé et ne doit pas encore être utilisé en production. Le socle Supabase a maintenant été déployé directement sur le projet RENOVA. Une branche de travail séparée conserve les changements Flutter et SQL.

## Éléments vérifiés sur le projet Supabase live

- 39 tables dans le schéma public; RLS activé sur les 39.
- 8 migrations déployées : multi-tenant, intégrité des tâches, comptabilité double entrée, idempotence comptable, modules métier, durcissement RLS, privilèges API, intégrité des entrepôts.
- 2 Edge Functions actives avec JWT obligatoire : création et acceptation d'invitation propriétaire.
- Plan de comptes et écritures comptables de base.
- Tables métier pour clients, fournisseurs, matériaux, entrepôts, mouvements de stock, devis, factures, paiements, commandes d'achat, dépenses, employés, feuilles de travail, documents, notifications et abonnements.
- Aucune donnée d'organisation métier n'a été créée par ces migrations; les tables sont vides par défaut.

## Code Flutter actuellement présent

- Authentification Supabase et onboarding français.
- Organisations, projets, chantiers et accès multi-tenant.
- Portail propriétaire, invitation, rapports versionnés, observations et accusés de réception.
- Tâches de chantier.
- Catalogue de 25 outils BTP.
- Nouvel espace de gestion d'entreprise avec sélection d'organisation et premières listes réelles pour fournisseurs, matériaux, dépenses et personnel; les autres sections sont actuellement des vues de consultation.
- Navigation responsive et thèmes clair/sombre.
- Pipeline GitHub Actions pour lancer analyse, tests et build APK Android. Il n'a pas encore produit d'artefact vérifié.

## Sécurité et points à surveiller

- RLS activé sur toutes les tables publiques recensées.
- L'intégrité organisation/chantier des tâches est imposée par clé étrangère composite.
- Les fonctions de déclencheur ne sont plus exécutables par les rôles API.
- Les fonctions RPC SECURITY DEFINER accessibles aux utilisateurs authentifiés restent intentionnelles et doivent être auditées fonction par fonction.
- L'analyse Supabase signale encore des politiques permissives multiples à optimiser; elles ne signifient pas à elles seules une fuite de données, mais doivent être consolidées.
- Les tests pgTAP n'ont pas été exécutés contre une instance locale.
- Les parcours métier et permissions doivent être testés avec plusieurs comptes réels.

## APK Android

Le workflow `.github/workflows/android-apk.yml` est ajouté. Il injecte la clé publishable publique du projet au build et publie l'APK comme artefact GitHub Actions. Aucun run de workflow ni APK n'a encore été confirmé. L'environnement de cette session ne dispose pas de Flutter/Dart installés, donc je ne peux pas prétendre avoir compilé l'APK localement.

## Modules restant à terminer avant une première version fiable

- CRUD complet clients, devis, lignes de devis, factures, paiements et génération PDF.
- Réception/consommation/transfert/valorisation de stock et workflow achats.
- Téléversement sécurisé, versionnement et visualisation de documents.
- Jalons pondérés, médias, réponses aux observations et notifications serveur.
- Interface comptable, grand livre, balance, états financiers, rapprochement et clôture.
- Gestion des équipes, présences, paie et restrictions RH complètes.
- Marketplace, bibliothèque technique, analytics, abonnements et administration.
- Synchronisation hors ligne, FCM, paramètres de notifications.
- Tests RLS multi-tenant, tests intégration et validation manuelle Android/iOS/Web.
- Signature Android et recette de publication.

## Prochaine étape vérifiable

1. Exécuter le workflow Android et résoudre les erreurs d'analyse/compilation.
2. Ajouter les écrans de création et les workflows métier au-dessus des tables déjà déployées.
3. Compléter les migrations et tests RLS.
4. Ne marquer une fonction comme terminée qu'après test réel sur Supabase et dans Flutter.
