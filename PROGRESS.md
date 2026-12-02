# Progression RENOVA

## Travail réalisé pendant la reprise directe

- Branche `renova/build-release` créée depuis le dernier `main`; PR brouillon #2 ouverte.
- 30 migrations déployées sur Supabase.
- Vérification live : 49 tables publiques, RLS sur les 45, 4 buckets privés.
- Deux Edge Functions actives avec vérification JWT.
- Schéma métier : clients, fournisseurs, matériaux, entrepôts, mouvements/soldes stock, devis, factures, paiements, commandes/réceptions, dépenses, employés, feuilles de travail, documents, notifications, préférences, jetons push et abonnements.
- Sécurité : intégrité organisation/chantier, idempotence comptable et stock, rejet des montants non finis, contrôle des écritures, des achats et paiements par RPC, garde des données financières/RH/confidentielles, fonctions trigger non exécutables par API, politiques SELECT consolidées.
- Notifications in-app après publication de rapport, observation et réponse technique.
- Progression pondérée des jalons, calcul du taux global uniquement lorsque les poids actifs totalisent 100 %.
- Tests backend transactionnels réussis : séparation organisations, rejet tâche inter-tenant, idempotence comptable, rejet NaN, notification rapport, stock atomique, achat/réception, devis/facture/paiement avec journaux équilibrés, pondération jalons, échanges d'observations et affectations/feuilles de temps.
- Tableau de bord Flutter avec indicateurs réels par organisation.
- Espace Gestion : clients, fournisseurs, entrepôts, matériaux, dépenses et personnel.
- Workforce : dossiers employés, affectations aux chantiers, feuilles de temps et validation.
- Comptabilité : plan de comptes, journal, posting RPC, balance, compte de résultat, bilan et trésorerie.
- Stocks : soldes, réceptions, sorties, ajustements, transferts.
- Achats : commandes multi-articles, soumission, approbation, réception en entrepôt.
- Ventes : devis multi-lignes, acceptation, conversion facture, émission et paiements.
- PDFs devis/factures.
- Documents : import vers buckets privés, accès signé, portail propriétaire pour documents partagés.
- Marketplace : annonces, recherche, demandes et réponses vendeurs.
- Bibliothèque technique : articles, références et favoris.
- Portail propriétaire : jalons, progression, rapports liés, observations et réponses.
- Notifications in-app et accusé de lecture.
- Workflow GitHub Actions Android présent sur `main`; tests de navigation et tests SQL ajoutés.

## Validation encore en attente

- GitHub Actions run #182 réussi : analyse, tests et build APK release. Artefact ZIP récupéré; APK de 56 Mo extrait et vérifié.
- `flutter analyze` et `flutter test` passent sur le commit CI; APK release construit avec succès.
- pgTAP ajouté mais pas exécuté en bloc; extension non installée.
- Pas de recette manuelle auth, invitations, portail propriétaire, comptabilité, ventes, achats, stocks et documents sur appareil réel.
- Paie, états financiers, PDF rapports, FCM, synchronisation hors ligne, signature Android et publication restent à faire.

## Reprise exacte

1. Activer/déclencher GitHub Actions et construire l'APK Android; corriger toute erreur de compilation.
2. Compléter grand livre détaillé, rapprochement et clôture.
3. Ajouter PDF rapports, upload/preview avancé et versionnage des documents.
4. Terminer RH, modération marketplace, analytics et administration.
5. FCM, hors ligne, recette Android/iOS/Web et publication.
