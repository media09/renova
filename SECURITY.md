# Sécurité RENOVA

## Contrôles du chantier

- Permissions, rôles et adhésions strictement liés à un chantier.
- Responsable principal identifié par le créateur du chantier; seul ce responsable peut clôturer ou rouvrir.
- Invitations par code aléatoire à usage unique, stocké sous forme hashée, lié à l'e-mail et expirant après sept jours.
- Vérification du statut du chantier à la création, à la prévisualisation et à l'acceptation de l'invitation.
- Mutations sensibles de membres, invitations, permissions et équipes via RPC auditées; écritures directes client bloquées par RLS.
- Retrait d'un membre limité au chantier concerné; compte RENOVA et autres adhésions préservés.
- RLS des conversations, messages et fichiers vérifie l'adhésion, la conversation, l'équipe et les permissions de lecture/écriture.
- Affectations de tâches individuelles vérifiées côté serveur; les transitions de statut et les motifs de refus/blocage sont contrôlés.
- Preuves de tâches et pièces jointes de discussion conservées dans des buckets privés.

## Permissions financières

- Lecture financière de chantier séparée.
- Création, modification et approbation des dépenses séparées.
- Changement de statut d'une dépense réservé à la permission d'approbation.
- Les opérations financières de chantier sont journalisées.
- Les rôles financiers de l'organisation restent distincts des permissions d'un chantier.

## Notifications

- Les jetons FCM sont stockés dans `user_push_tokens` avec RLS par utilisateur.
- L'Edge Function d'envoi est protégée par un secret de webhook côté serveur.
- Les secrets Firebase et les clés privées ne doivent jamais être placés dans Flutter ou Git.
- La configuration iOS exige un fichier Firebase propre à l'application et une clé APNs; elle n'est pas encore complète.

## Vérification

Des transactions de test ont vérifié le cycle de vie, les invitations, les restrictions de rôles délégués, les transitions de tâches, le retrait d'un membre, les permissions financières, l'historique individuel, les équipes et les permissions de discussion. Les transactions de test ont été annulées.

L'audit Supabase signale encore des fonctions `SECURITY DEFINER` accessibles aux utilisateurs authentifiés. Elles sont nécessaires aux RPC et helpers RLS, mais chacune doit conserver une vérification explicite de l'identité, de l'adhésion et de la permission. Les avertissements ne doivent pas être supprimés aveuglément.

## Limites restantes

- La suite pgTAP n'a pas été exécutée en bloc.
- Les tests réels Android/iOS, une revue de sécurité indépendante et un test de charge restent nécessaires.
- La validation serveur du contenu réel des fichiers (signature MIME, antivirus, contenu malveillant) doit être renforcée avant production.
- La protection contre les mots de passe compromis doit être revue dans les paramètres Auth Supabase.
