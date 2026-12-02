# Progression RENOVA

## Travail réalisé pendant la reprise directe

- Branche `renova/build-release` créée depuis le dernier `main`; PR brouillon #2 ouverte.
- 18 migrations déployées sur Supabase.
- Vérification live : 44 tables publiques, RLS sur les 44, 4 buckets privés.
- Deux Edge Functions actives avec vérification JWT.
- Schéma métier : clients, fournisseurs, matériaux, entrepôts, mouvements/soldes de stock, devis, factures, paiements, commandes/réceptions, dépenses, employés, feuilles de travail, documents, notifications, préférences, jetons push et abonnements.
- Sécurité : intégrité organisation/chantier, idempotence comptable et stock, rejet montants non finis, contrôle des brouillons, garde données financières/RH/confidentielles, fonctions trigger non exécutables par API, politiques SELECT consolidées.
- Notifications in-app après publication de rapport et observation.
- Tests backend transactionnels réussis : séparation organisations, rejet tâche inter-tenant, idempotence comptable, rejet NaN, notification après publication, réception/transfert stock atomiques, rejet stock négatif, commande fournisseur jusqu'à réception et stock.
- Espace Flutter Gestion : sélection d'organisation, clients, fournisseurs, entrepôts, matériaux, dépenses, personnel.
- Interface comptable : plan de comptes, journal, détails débit/crédit et posting par RPC.
- Interface stocks : consultation soldes, réception, sortie, ajustement et transfert entre dépôts.
- Interface achats : commandes multi-articles, soumission, approbation, réception en entrepôt.
- Centre de notifications in-app et accusé de lecture.
- Workflow GitHub Actions Android présent sur `main`; tests de navigation et tests SQL ajoutés.

## Validation encore en attente

- Aucun run GitHub Actions visible; aucun APK artefact récupéré.
- Pas de flutter analyze / flutter test après les derniers changements; Flutter/Dart ne sont pas disponibles dans l'environnement courant.
- pgTAP ajouté mais pas exécuté en bloc.
- Pas de recette manuelle auth, invitations, portail propriétaire, comptabilité, stock et achats sur appareil réel.
- FCM, synchronisation hors ligne, génération PDF, signature Android et publication restent à faire.

## Reprise exacte

1. Lancer le workflow Android depuis GitHub Actions et corriger les erreurs de compilation.
2. Terminer devis/factures/paiements et comptabilisation.
3. Compléter grand livre, balance et états financiers.
4. Ajouter upload/preview documents, jalons/médias, FCM et hors ligne.
5. Finir les autres domaines et la recette avant de clore RENOVA.
