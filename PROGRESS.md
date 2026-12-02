# Progression RENOVA

## Travail réalisé pendant la reprise directe

- Création de la branche `renova/build-foundation` et de la PR brouillon #1; la branche principale n'a pas été écrasée.
- Déploiement de 10 migrations sur le projet Supabase.
- Vérification live : 41 tables publiques, RLS activé sur les 41, 4 buckets privés.
- Déploiement de 2 Edge Functions actives avec vérification JWT.
- Schéma métier ajouté : clients, fournisseurs, matériaux, entrepôts, mouvements de stock, devis, factures, paiements, achats, dépenses, employés, feuilles de travail, documents, notifications, préférences, jetons push et abonnements.
- Sécurité : intégrité organisation/chantier des tâches, idempotence comptable, contrôle des brouillons, garde des données financières/RH/confidentielles, révocation des fonctions de déclencheur, consolidation des politiques SELECT.
- Notifications in-app déclenchées à la publication d'un rapport et à la création d'une observation sur rapport publié.
- Tests transactionnels live réussis : séparation des organisations, rejet d'une tâche inter-tenant, idempotence d'une écriture, notification d'un membre. Toutes les données de test ont été annulées par rollback.
- Espace Flutter Gestion : sélection d'organisation, clients, fournisseurs, entrepôts, matériaux, dépenses, personnel; consultation des devis, factures, achats, stocks, documents et notifications.
- Accusé de lecture des notifications in-app.
- Workflow GitHub Actions Android présent sur la branche principale et la branche de travail : analyse, tests et build release avec clé publishable publique.

## Validation encore en attente

- Pas de run GitHub Actions visible; pas d'APK artefact récupéré.
- Pas de flutter analyze / flutter test après les derniers changements, Flutter/Dart absents de cet environnement.
- Suite pgTAP ajoutée mais non exécutée en bloc.
- Pas encore de tests manuels d'auth, invitations, portail propriétaire, permissions et modules métier depuis un appareil réel.
- FCM, synchronisation hors ligne, génération PDF et signature Android non terminés.

## Reprise exacte

1. Déclencher le workflow Android depuis GitHub Actions (vérifier que Actions est activé) et corriger les erreurs.
2. Compléter les opérations devis/factures/paiements et achats/stock.
3. Finaliser interface comptable et états financiers.
4. Ajouter upload/visualisation documents, jalons/médias, FCM et hors ligne.
5. Terminer les autres modules, tests et recette APK avant de clôturer.
