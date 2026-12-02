# Progression RENOVA

## Travail réalisé pendant la reprise directe

- Branche `renova/build-release` créée depuis le dernier `main`; PR brouillon #2 ouverte. La PR #1 obsolète est fermée.
- 12 migrations déployées sur Supabase.
- Vérification live : 41 tables publiques, RLS sur les 41, 4 buckets privés.
- Deux Edge Functions actives avec vérification JWT.
- Schéma métier : clients, fournisseurs, matériaux, entrepôts, mouvements de stock, devis, factures, paiements, achats, dépenses, employés, feuilles de travail, documents, notifications, préférences, jetons push et abonnements.
- Sécurité : intégrité organisation/chantier des tâches, idempotence comptable, rejet des montants non finis, contrôle des brouillons, garde des données financières/RH/confidentielles, fonctions trigger non exécutables par l'API, politiques SELECT consolidées.
- Notifications in-app après publication de rapport et après observation.
- Tests backend transactionnels réussis : séparation des organisations, rejet tâche inter-tenant, idempotence comptable, rejet NaN, notification après publication. Toutes les données de test sont annulées.
- Espace Flutter Gestion : sélection d'organisation, création/listes clients, fournisseurs, entrepôts, matériaux, dépenses, personnel; consultation des devis, factures, achats, stocks, documents et notifications.
- Interface Flutter de comptabilité : plan de comptes, journal, détails débit/crédit et posting transactionnel par RPC.
- Accusé de lecture des notifications in-app.
- Workflow GitHub Actions Android présent sur `main` et la branche de travail; test de navigation ajouté.

## Validation encore en attente

- Aucun run GitHub Actions visible; aucun APK artefact récupéré.
- Pas de flutter analyze / flutter test après les derniers changements; Flutter/Dart ne sont pas disponibles dans l'environnement courant.
- pgTAP ajouté mais pas exécuté en bloc.
- Pas encore de recette manuelle auth, invitations, portail propriétaire, comptabilité et modules métier sur appareil réel.
- FCM, synchronisation hors ligne, génération PDF, signature Android et publication restent à faire.

## Reprise exacte

1. Lancer le workflow Android depuis GitHub Actions et corriger les erreurs de compilation.
2. Terminer les flux devis/factures/paiements et achats/réceptions/stock.
3. Compléter grand livre, balance et états financiers.
4. Ajouter upload/preview documents, jalons/médias, FCM et hors ligne.
5. Finir les autres domaines et la recette avant de clore RENOVA.
