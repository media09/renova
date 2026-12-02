# Progression RENOVA

## Travail réalisé pendant la reprise directe

- Branche `renova/build-release` créée depuis le dernier `main`; PR brouillon #2 ouverte.
- 21 migrations déployées sur Supabase.
- Vérification live : 44 tables publiques, RLS sur les 44, 4 buckets privés.
- Deux Edge Functions actives avec vérification JWT.
- Schéma métier : clients, fournisseurs, matériaux, entrepôts, mouvements/soldes stock, devis, factures, paiements, commandes/réceptions, dépenses, employés, feuilles de travail, documents, notifications, préférences, jetons push et abonnements.
- Sécurité : intégrité organisation/chantier, idempotence comptable et stock, rejet des montants non finis, contrôles de brouillons, garde des données financières/RH/confidentielles, fonctions trigger non exécutables par API, politiques SELECT consolidées.
- Notifications in-app après publication de rapport et observation.
- Tests backend transactionnels réussis : séparation organisations, rejet tâche inter-tenant, idempotence comptable, rejet NaN, notification rapport, stock atomique, achat/réception, devis/facture/paiement avec journaux équilibrés. Toutes les données de test ont été annulées.
- Espace Flutter Gestion : clients, fournisseurs, entrepôts, matériaux, dépenses, personnel.
- Comptabilité : plan de comptes, journal, détail débit/crédit et posting RPC.
- Stocks : soldes, réceptions, sorties, ajustements, transferts.
- Achats : commandes multi-articles, soumission, approbation, réception en entrepôt.
- Ventes : devis multi-lignes, acceptation, conversion facture, émission et paiements.
- Notifications in-app et accusé de lecture.
- Workflow GitHub Actions Android présent sur `main`; tests de navigation et SQL ajoutés.

## Validation encore en attente

- Aucun run GitHub Actions visible; aucun APK artefact récupéré.
- Pas de flutter analyze / flutter test après les derniers changements; Flutter/Dart ne sont pas disponibles dans l'environnement courant.
- pgTAP ajouté mais pas exécuté en bloc.
- Pas de recette manuelle auth, invitations, portail propriétaire, comptabilité, ventes, achats et stocks sur appareil réel.
- PDF, FCM, synchronisation hors ligne, signature Android et publication restent à faire.

## Reprise exacte

1. Lancer le workflow Android depuis GitHub Actions et corriger les erreurs de compilation.
2. Compléter grand livre, états financiers et exports PDF.
3. Ajouter upload/preview documents, jalons/médias, FCM et hors ligne.
4. Terminer RH, marketplace, bibliothèque technique, analytics et administration.
5. Finir les autres domaines et la recette avant de clore RENOVA.
