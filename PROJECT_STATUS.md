# État du projet RENOVA

Mise à jour : 2 décembre 2026 — branche `renova/build-release-ci`, PR brouillon #3.

## État général

Développement actif. RENOVA n'est pas terminé ni prêt pour la production. Le socle Supabase est déployé sur le projet RENOVA; le code Flutter et les migrations sont conservés dans une branche basée sur le dernier `main`.

## Vérifications du projet Supabase live

- 49 tables publiques; RLS activé sur les 49.
- 30 migrations enregistrées et déployées.
- 4 buckets Storage privés.
- 2 Edge Functions actives avec vérification JWT : création et acceptation d'invitation propriétaire.
- Notifications in-app générées après publication d'un rapport, observation et réponse technique.
- Préférences de notification et jetons de terminaux enregistrables; FCM n'est pas encore branché.
- Tables métier pour clients, fournisseurs, matériaux, entrepôts, stocks, achats/réceptions, devis, factures, paiements, dépenses, employés, affectations chantier, feuilles de temps, documents et abonnements.
- Progression pondérée des chantiers : le taux global n'est publié que lorsque les poids actifs totalisent exactement 100 %.

## Code Flutter présent dans la branche

- Authentification Supabase et onboarding français.
- Organisations, projets, chantiers, portail propriétaire, invitations, rapports versionnés, observations, réponses et accusés de réception.
- Portail propriétaire avec documents partagés non confidentiels.
- Jalons pondérés : création par gestionnaire autorisé, suivi du pourcentage par ingénieur, rapports officiels liés aux jalons.
- Tâches de chantier et catalogue de 25 outils BTP.
- Tableau de bord avec indicateurs réels par organisation (projets, chantiers, tâches, factures, dépenses et notifications).
- Espace Gestion avec premières opérations clients, fournisseurs, entrepôts, matériaux, dépenses et personnel.
- Personnel : création de dossiers employés, affectations aux chantiers, feuilles de temps et validation des heures.
- Comptabilité : plan de comptes, journal, détails débit/crédit, balance générale, compte de résultat, bilan et trésorerie via RPC.
- Stocks : soldes par matériau/entrepôt, réceptions, sorties, ajustements et transferts atomiques.
- Achats : commandes multi-articles, soumission, approbation et réception qui alimente automatiquement le stock.
- Ventes : devis multi-lignes, envoi/acceptation, conversion en facture, émission comptabilisée et paiements comptabilisés.
- Génération/aperçu PDF des devis et factures.
- Documents : import privé, métadonnées, accès signé et lecture des documents partagés.
- Marché BTP : annonces publiées, recherche, demandes acheteur/vendeur et notifications.
- Bibliothèque technique : guides, catégories, mots-clés, sources et favoris.
- Notifications in-app et accusé de lecture.
- Workflow GitHub Actions #182 réussi : analyse, tests et APK release généré; artefact téléchargé et vérifié (56 Mo, signature debug).

## Tests backend exécutés dans des transactions annulées

- RLS inter-tenant : 1 projet visible dans l'organisation propre et 0 dans l'organisation étrangère.
- Une tâche qui référence un chantier d'une autre organisation est rejetée par la clé étrangère composite.
- Retry d'écriture comptable : même identifiant, aucun doublon; montants NaN/infini rejetés.
- Publication d'un rapport : notification créée pour un autre membre du chantier.
- Stock : réception idempotente, transfert atomique entre dépôts, soldes cohérents, sortie supérieure au solde rejetée.
- Achats : création, soumission, approbation, réception, mise à jour du stock et retry sans double réception.
- Ventes : devis multi-lignes, arrondis cohérents, facture émise, paiements idempotents et deux écritures comptables équilibrées.
- Chantiers : pondérations, calcul global, publication de rapport lié à un jalon, observation propriétaire, réponse ingénieur et notifications.
- Personnel : création employé, affectation chantier, saisie et validation d'heures.
- Toutes les données de test ont été annulées par rollback.

## Alertes et limites connues

- Supabase Advisor ne signale plus de fonction SECURITY DEFINER accessible à anon. Les RPC SECURITY DEFINER accessibles aux utilisateurs authentifiés restent intentionnelles et doivent rester soumises à leurs contrôles d'autorisation.
- Les politiques SELECT permissives multiples ont été consolidées.
- La suite pgTAP complète n'a pas encore été exécutée (l'extension pgTAP n'est pas installée dans le projet).
- Validation CI #182 : `flutter analyze`, `flutter test` et `flutter build apk --release` réussis.
- Premier APK de test généré et vérifié : artefact #15649330877, 56 Mo. Build release signé avec la clé debug; signature de production et recette sur appareil restent à faire.

## Travail restant avant une première version fiable

- Grand livre détaillé, rapprochement et clôture comptable.
- PDF professionnels pour rapports, commandes, exports et états financiers.
- Upload/preview/versionnement avancé des plans et documents.
- Jalons : transitions complètes d'approbation et clôture, pièces jointes et calendrier.
- Workforce avancé : présence détaillée, avances, paie et conformité sociale.
- Modération marketplace, médias d'annonces, analytics, abonnements et administration.
- FCM, synchronisation hors ligne, tests multi-utilisateurs, recette manuelle Android/iOS/Web.
- Signature Android et publication.

## Prochaine étape vérifiable

1. Installer l'APK sur plusieurs appareils Android et corriger les retours de recette.
2. Terminer paie, FCM, hors ligne, modération marketplace, abonnements, analytics et administration.
3. Compléter les exports PDF, GED avancée, rapprochement/clôture comptable et workflows RH.
4. Configurer la signature de production, tester Android/iOS/Web et préparer la publication Play Store.
