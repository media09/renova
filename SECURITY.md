# Sécurité RENOVA

## État live vérifié

- RLS activé sur les 49 tables publiques.
- 4 buckets Storage privés avec politiques d'accès par organisation/chantier.
- Aucun problème de sévérité critique retourné par Supabase Advisor lors du dernier audit.
- Les avertissements restants concernent des fonctions `SECURITY DEFINER` exécutables par `authenticated`. Ces fonctions servent les opérations RPC et les helpers RLS; elles doivent conserver les contrôles explicites d'identité, d'organisation, de chantier et de permission.
- Aucune clé `service_role` ne doit être embarquée dans Flutter.

## Contrôles implémentés

- Isolation multi-tenant par organisation et chantier.
- Permissions distinctes pour rapports, documents, finances, achats, stocks et gestion.
- Invitations propriétaire avec jeton aléatoire, stockage hashé, expiration et contrôle de l'adresse e-mail.
- Rapports officiels versionnés et immuables; observations distinctes et réponses techniques auditées.
- Visibilité financière propriétaire contrôlée explicitement; accès non accordé par défaut.
- Écritures comptables équilibrées, corrections par journal, idempotence des opérations.
- Réceptions et transferts de stock transactionnels, contrôle du stock disponible et idempotence.
- Affectations de personnel et feuilles de temps via RPC autorisées, avec validation et journalisation.
- Annonces, demandes marketplace et réponses vendeurs avec isolation des organisations; articles techniques publiés visibles aux utilisateurs authentifiés.
- Commandes, factures et paiements créés via RPC validées; écritures comptables générées dans la même transaction.
- Documents privés avec liens signés temporaires.
- Fonctions trigger révoquées aux rôles API; fonctions RPC sensibles vérifient l'utilisateur et les permissions.

## Tests de sécurité exécutés

- Isolation RLS entre deux organisations.
- Rejet d'une tâche associant un chantier à une autre organisation.
- Idempotence comptable et rejet de montants non finis.
- Stock négatif rejeté et transferts atomiques.
- Workflow achat/réception et mise à jour du stock.
- Facturation/paiements et écritures équilibrées.
- Accès owner/engineer, publication rapport, observations et réponse.
Les scénarios ont été exécutés dans des transactions annulées; aucune donnée de test n'a été conservée.

## Limites restantes

- La suite pgTAP n'a pas été exécutée en bloc; l'extension n'est pas installée dans le projet.
- Les avertissements Advisor sur les RPC `SECURITY DEFINER` authentifiées doivent être revus à chaque nouvelle fonction. Ils ne doivent pas être supprimés aveuglément : les helpers appelés depuis les politiques RLS ont besoin de leurs droits d'exécution.
- Le contrôle du contenu réel des fichiers (signature MIME, antivirus, détection de contenu malveillant) doit être renforcé côté serveur. Le type MIME fourni par le client ne constitue pas une validation de sécurité.
- Tests manuels Android/iOS/Web, revue de sécurité indépendante et test de charge restent nécessaires avant production.
