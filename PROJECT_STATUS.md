# État du projet RENOVA

Mise à jour : 4 décembre 2026 — branche `renova/mobile-finalization`, PR #5.

## État général

Le développement mobile reste actif. Les nouvelles fonctionnalités de collaboration des chantiers ont été implémentées dans Flutter et Supabase. RENOVA n'est pas encore déclaré prêt pour la production : les workflows Android/iOS du dernier commit doivent réussir et les tests sur appareils réels restent à faire.

## État Supabase live vérifié

- 64 tables publiques; RLS activé sur les 64.
- 126 migrations enregistrées dans le projet.
- 7 buckets Storage privés.
- 5 Edge Functions actives : `quotation-share`, `create-site-invitation`, `preview-site-invitation`, `accept-site-invitation`, `send-push-notification`.
- Trigger `dispatch_renova_push_notification` installé sur `public.user_notifications`.
- Secret Vault `renova_push_webhook_secret` présent.
- Les migrations métier couvrent clients, fournisseurs, matériaux, entrepôts, stocks, achats/réceptions, devis, factures, paiements, dépenses, employés, affectations chantier, feuilles de temps, documents, abonnements et collaboration.
- Les données de chantier sont isolées par adhésion et permissions site-scoped.

## Fonctionnalités de collaboration implémentées

- Cycle de vie planifié / actif / pause / terminé / archivé; clôture et réouverture réservées au responsable principal, avec motif, audit et notification.
- Invitations pour comptes existants et nouveaux comptes; code unique lié à l'e-mail, expiration 7 jours, aperçu avant acceptation, refus, révocation, historique et contrôle du statut du chantier au moment de l'acceptation.
- Rôles et permissions par chantier; administrateurs secondaires limités; journal d'audit; retrait d'un membre sans supprimer son compte ni ses autres adhésions.
- Équipes et manœuvres, chef d'équipe unique, ajout/retrait des membres et historique individuel.
- Tâches affectables à des personnes, équipes ou rôles; réponses individuelles, accusé de réception distinct de l'achèvement, refus/clarification/blocage motivés, preuves, rappels et statistiques.
- Discussions générales, canaux d'équipe, conversations privées, réponses, mentions, recherche et pièces jointes.
- Permissions financières séparées; opérations de dépenses contrôlées et auditées.
- Notifications in-app et push, avec routage vers l'invitation, la tâche ou la conversation concernée.

## Plateformes et notifications

- Android : `google-services.json` présent; service FCM Flutter intégré.
- Supabase : fonction d'envoi active, trigger PostgreSQL et secret Vault vérifiés. Les secrets Firebase côté Edge Function et la réception FCM réelle doivent encore être validés sur appareil.
- iOS : le code et `UIBackgroundModes=remote-notification` sont présents, mais `ios/Runner/GoogleService-Info.plist`, la capacité Push Notifications et la clé APNs restent à configurer.
- Les workflows Android APK et iOS unsigned build sont lancés sur les derniers commits; vérifier le résultat du dernier run avant livraison.
- La signature Play Store / TestFlight et le travail Web dédié sont reportés.

## Modules existants

- Authentification et onboarding français.
- Organisations, projets, chantiers et portail propriétaire.
- 25 calculateurs BTP.
- Comptabilité, devis, factures, paiements, achats, stocks, personnel, documents, marketplace et bibliothèque technique.

## Vérifications restantes

- Réussite de `flutter analyze`, des tests Flutter et des builds Android/iOS sur le dernier commit.
- Tests réels multi-comptes sur Android : invitation, adhésion, permissions, équipe, tâche, discussion, fichier et push.
- Ajouter la configuration Firebase/APNs iOS puis tester sur iPhone.
- Vérifier les secrets Firebase dans Edge Functions Secrets.
- Revue de sécurité des avertissements Supabase Advisor, validation antivirus/MIME des fichiers et revue de sécurité indépendante.
- Tests métier des calculateurs BTP par des professionnels.
- Signature de production et publication.
