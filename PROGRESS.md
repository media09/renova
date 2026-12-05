# Progression RENOVA

## Travail réalisé

- 5 décembre 2026 : ajout du module `professional_workbench_records` dans Supabase, avec RLS CRUD par propriétaire; les éléments Academy, Materials Lab, Simulator, Plan Intelligence, Challenge et Career sont désormais persistés dans le compte utilisateur au lieu de rester uniquement en mémoire.
- Le Workbench charge ses éléments au démarrage, enregistre les résultats et permet leur suppression; le client Supabase authentifié est injecté depuis l'espace Outils.
- Le nouveau schéma a été appliqué sur Supabase; 65 tables publiques sur 65 ont RLS activé; 137 migrations sont enregistrées; 7 buckets Storage restent privés.
- Une première analyse CI du changement a révélé une référence `widget` hors contexte dans la navigation; corrigée sur le commit `06da219`. Les workflows Android/iOS de ce commit sont relancés et doivent encore terminer.

## Travail réalisé

- Développement poursuivi directement sur `renova/mobile-finalization`; PR #5 reste ouverte.
- Supabase live : 64 tables publiques avec RLS sur les 64, 136 migrations et 7 buckets privés.
- Cinq Edge Functions actives, dont création/aperçu/acceptation d'invitation et dispatch push.
- Trigger PostgreSQL de dispatch push installé; secret Vault `renova_push_webhook_secret` présent.
- Cycle de vie chantier complet avec contrôle primaire, motif, audit, notification et conservation des données.
- Invitations comptes existants/nouveaux : code à usage unique lié à l'e-mail, 7 jours, aperçu, acceptation/refus, révocation, historique et blocage sur chantier fermé.
- Permissions site-scoped, administrateurs secondaires limités, mutations via RPC, RLS renforcée et retrait sans suppression du compte.
- Équipes, chefs d'équipe uniques, manœuvres et historique.
- Affectations de tâches par personne, équipe ou rôle; accusé de réception, transitions individuelles, refus/clarification/blocage motivés, preuves, rappels et historique.
- Discussions générales, équipes et privées; réponses, mentions, recherche, fichiers et permissions de lecture/écriture.
- Permissions financières distinctes pour lecture, création, modification et approbation des dépenses; audit des opérations.
- Notifications in-app et push avec deep links vers invitations, tâches et conversations.
- Documentation de déploiement, sécurité, collaboration et notifications mise à jour.

## Tests techniques effectués

- Transactions SQL ciblées pour statuts de chantier, restrictions d'invitation et rôles délégués.
- Vérification des transitions de réponse aux tâches.
- Vérification du retrait d'un membre, du nettoyage des équipes et du blocage des affectations en cours.
- Vérification des permissions financières site-scoped et des écritures de dépenses.
- Vérification de l'historique individuel, du répertoire des membres et des permissions chat.
- Vérification d'affectation par rôle et de l'absence de doublons.
- Les transactions de test ont été annulées; aucune donnée de test n'a été conservée.

## Validation encore en attente

- Les workflows Android/iOS du dernier commit `06da219` doivent terminer avec succès (en cours au dernier contrôle).
- Aucun test réel de push Android sur un appareil n'a encore été confirmé; les secrets Firebase côté Edge Function et le jeton FCM doivent être validés.
- iOS push attend `GoogleService-Info.plist`, la capacité Push Notifications et la clé APNs.
- Les tests manuels multi-comptes et la validation terrain des calculs BTP restent nécessaires.
- L'extension pgTAP est installée; des tests SQL ciblés ont été lancés. Certains anciens scripts nécessitent un contexte Auth simulé correct et un cas de visibilité budgétaire a échoué; ces résultats doivent être corrigés et rejoués avant validation complète.
- La signature Android/iOS de production, la publication et le Web restent hors périmètre de cette étape.
