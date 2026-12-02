# Progression RENOVA

## Travail réalisé pendant la reprise directe

- Création de la branche `renova/build-foundation`; la branche principale n'a pas été écrasée.
- Déploiement direct du socle Supabase sur le projet RENOVA.
- 8 migrations enregistrées sur le projet : multi-tenant/RLS, tâches, comptabilité, idempotence, modules métier, durcissement, privilèges et intégrité des entrepôts.
- Vérification live : 39 tables publiques recensées, RLS activé sur chacune.
- Déploiement de `create-site-invitation` et `accept-site-invitation`, toutes deux actives avec vérification JWT.
- Correction du message PL/pgSQL qui empêchait l'installation de la première migration.
- Correction de l'intégrité tenant des tâches par clé étrangère composite.
- Ajout de l'idempotence des écritures comptables par source organisation/type/identifiant.
- Révocation des permissions API sur les fonctions de déclencheur.
- Durcissement de la visibilité des brouillons de rapports, données financières, RH et documents confidentiels.
- Ajout des tables métier fournisseurs, matériaux, entrepôts, stocks, devis, factures, paiements, achats, dépenses, employés, temps de travail, documents, notifications et abonnements.
- Ajout dans Flutter d'un premier espace Gestion avec sélection d'organisation et listes réelles fournisseurs, matériaux, dépenses et personnel.
- Ajout d'une entrée Gestion dans la navigation principale.
- Ajout du workflow GitHub Actions pour analyse, tests et APK release.

## État des validations

- Vérifié côté Supabase : 39 tables, RLS sur chacune, 8 migrations et 2 Edge Functions actives.
- Supabase Advisor : plus d'alerte de fonctions SECURITY DEFINER accessibles à anon; il reste des alertes sur les RPC SECURITY DEFINER authentifiées (fonctions métier) et les politiques SELECT permissives multiples.
- Pas d'exécution pgTAP confirmée.
- Pas d'analyse Flutter ou de tests après les nouveaux fichiers, car Flutter/Dart ne sont pas disponibles dans l'environnement courant.
- Aucun run GitHub Actions ni artefact APK n'a été récupéré à ce stade.

## Reprise

- Lancer le workflow Android et corriger toutes les erreurs de compilation.
- Ajouter les workflows métier manquants : clients, devis/lignes, factures/paiements, achats/réceptions, inventaire, documents, rapports et notifications.
- Terminer l'interface comptable et les états financiers.
- Compléter sécurité RLS et tests multi-utilisateurs.
- Vérifier manuellement le premier APK avant de le présenter comme livrable.
