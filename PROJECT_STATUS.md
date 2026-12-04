# État du projet RENOVA

Mise à jour : 4 décembre 2026 — branche `renova/mobile-finalization`, PR #5.

## État général

Développement actif. RENOVA n'est pas terminé ni prêt pour la production. Le socle Supabase est déployé sur le projet RENOVA; le code Flutter et les migrations sont conservés dans une branche basée sur le dernier `main`.

## Vérifications du projet Supabase live

- 49 tables publiques; RLS activé sur les 45.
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
- CI GitHub Actions : le run Android #384 sur le commit c655e224 a réussi (analyse Dart, tests Flutter, build APK release et publication d'artefact). L'artefact APK correspondant est 15825180834. Un nouveau contrôle Android/iOS est en cours sur le commit de correction de navigation 54a1f1d.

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
- Vérification CI : flutter analyze, flutter test et le build APK release ont réussi sur c655e224; le commit plus récent 54a1f1d attend encore son propre résultat CI.
- Un APK release est disponible comme artefact GitHub Actions pour le commit c655e224 (run #384). Il ne doit pas être présenté comme l'APK du commit 54a1f1d tant que le nouveau run n'a pas réussi.

## Travail restant avant une première version fiable

- Grand livre détaillé, rapprochement et clôture comptable.
- PDF professionnels pour rapports, commandes, exports et états financiers.
- Upload/preview/versionnement avancé des plans et documents.
- Jalons : transitions complètes d'approbation et clôture, pièces jointes et calendrier.
- Workforce avancé : présence détaillée, avances, paie et conformité sociale.
- Modération marketplace, médias d'annonces, analytics, abonnements et administration.
- FCM Android : SDK Flutter intégré, affichage en premier plan, enregistrement/renouvellement des jetons et Edge Function d'envoi déployée. Secrets Firebase et webhook de base de données encore à configurer; iOS attend l'enregistrement Firebase et la clé APNs.
- Synchronisation hors ligne, tests multi-utilisateurs et recette manuelle Android/iOS/Web restent à réaliser.
- Signature Android et publication.

## Prochaine étape vérifiable

1. Activer/déclencher le workflow Android dans GitHub Actions, corriger analyse/tests/build et récupérer l'APK.
2. Compléter les états financiers et les exports PDF.
3. Terminer les documents, ressources humaines, marketplace et administration.
4. Ne déclarer RENOVA terminé qu'après tests de bout en bout et APK installé/vérifié.


## Mise à jour — 3 décembre 2026

Le flux de partage public des devis est maintenant implémenté dans la branche et déployé sur Supabase :

- liens de partage aléatoires à forte entropie, empreinte SHA-256 seule stockée en base, expiration 30 jours;
- page publique HTML responsive sans connexion RENOVA, avec devis figé, détail des lignes et réponse client;
- réponse client atomique : acceptation, refus ou demande de modification, changement d'état du devis, notifications et audit;
- instantané protégé contre la modification, lien révocable, suivi des consultations et réponses dans l'espace commercial;
- conversion idempotente d'un devis accepté en projet et chantier, avec reprise du client et du budget;
- données de contact personnelles minimisées dans la vue publique;
- thème architectural renforcé et illustration animée de chantier sur l'écran d'authentification;
- migrations et fonction Edge `quotation-share` actives sur Supabase; tests transactionnels SQL de réponse, notification, immutabilité et conversion exécutés avec rollback.

La série de vérifications Android a produit un APK avec succès au run #198 (commit `fe69ed1`), mais la version finale incluant le suivi/révocation des liens et le nouveau visuel d'authentification attend encore son propre run CI. RENOVA reste en développement : les autres domaines métier, les tests réels multi-rôles, l'hébergement public du portail et la recette Android/iOS/Web doivent encore être terminés avant toute déclaration de disponibilité en production.


### Autres évolutions du 3 décembre

- Profils professionnels élargis : architecte, maçon, artisan, entrepreneur, technicien et fournisseur.
- Invitation d'un professionnel sur un chantier avec rôle et droits granulaires; correction de l'acceptation des invitations.
- Accès des membres invités limité au chantier, sans adhésion automatique à toute l'organisation.
- Tableau de bord et navigation des modules filtrés par rôle/permissions; visibilité financière vérifiée par `finance.read`.
- Devis détaillé et informations techniques transférés à la création du projet; chantier initial en statut planifié.
- Compilation Flutter Web réussie et artefact Web publié. Compilation iOS non signée en cours; APK Android de la dernière série en cours de construction.


## Mise à jour — 4 décembre 2026 (contrôle mobile)

- Contrôle de navigation : ARCHITECT et LAB étaient associés aux index 6 et 7, alors que la barre de navigation Android ne proposait que les index 0 à 5. Les deux modules étaient donc inaccessibles depuis le menu principal sur téléphone.
- Correction committée : ajout d'un espace « Outils » (index 6), accessible dans la barre de navigation mobile et le menu latéral. ARCHITECT et LAB s'ouvrent depuis cet espace sans surcharger la navigation principale.
- Le run Android #384 et le run iOS associés au commit c655e224 ont réussi. L'APK artefact de ce commit est disponible sous l'ID 15825180834.
- Nouveau contrôle CI déclenché sur le commit 54a1f1d pour vérifier la correction de navigation. Résultat en attente au moment de cette mise à jour.
- Limite fonctionnelle confirmée : ARCHITECT reste un générateur de rectangles schématiques, pas l'éditeur architectural complet demandé. LAB ne couvre actuellement qu'un cas de poutre simplement appuyée. Les phases PLAN INTELLIGENCE, MATERIALS LAB, SIMULATOR et ACADEMY ne sont pas encore livrées comme parcours complets. SITE INTELLIGENCE, KNOWLEDGE, CHALLENGE et CAREER nécessitent encore un audit d'écart détaillé.
- La réussite de CI ne constitue pas une recette utilisateur sur appareil réel ni une validation professionnelle des calculs et plans.
