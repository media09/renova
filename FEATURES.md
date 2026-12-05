# État fonctionnel par domaine — RENOVA mobile

| Domaine | État réel |
| --- | --- |
| Authentification et profils | Parcours Flutter reliés à Supabase Auth; validation multi-rôles réelle encore nécessaire |
| Organisations et projets | Gestion existante; les accès de chantier sont maintenant isolés par site |
| Cycle de vie des chantiers | Statuts planifié, actif, pause, terminé et archivé; clôture/réouverture réservées au responsable principal |
| Invitations | Invitation compte existant par notification; code unique lié à l'e-mail pour nouveau compte; expiration 7 jours; acceptation/refus, historique et vérification du statut serveur |
| Membres et permissions | Rôles, permissions individuelles par chantier, administrateurs secondaires limités, journal d'audit et retrait sans suppression du compte |
| Équipes | Création, membres, chef d'équipe unique et historique; modifications via RPC contrôlées |
| Manœuvres | Rôle dédié, intégration aux équipes et affectations de tâches |
| Tâches de chantier | Affectation aux personnes, équipes ou rôles; réponse individuelle, transitions validées côté serveur, rappels, preuves et historique |
| Discussions | Canal général, canaux d'équipe, conversations privées, réponses, mentions, recherche et pièces jointes; permissions lecture/écriture |
| Portail propriétaire | Rapports publiés, jalons, observations, documents partagés et visibilité financière contrôlée |
| Finances de chantier | Accès lecture distinct; permissions de création, modification et approbation des dépenses séparées et auditées |
| Calculatrices BTP | Catalogue de 25 outils; formules paramétrées, tests présents, validation technique requise |
| Comptabilité, devis et factures | Plan comptable, écritures équilibrées, devis détaillés, révisions, factures et paiements; recette métier réelle requise |
| Achats et stocks | Commandes, réceptions et mouvements transactionnels; tests métier complémentaires requis |
| Workbench professionnel (Academy, Materials Lab, Simulator, Plan Intelligence, Challenge, Career) | Enregistrement personnel Supabase avec RLS propriétaire, chargement, ajout et suppression; validation fonctionnelle CI en cours |
| Personnel | Dossiers, affectations chantier et feuilles de temps; paie et conformité sociale à faire |
| Documents | Stockage privé et liens signés; vérification antivirus et inspection réelle des fichiers à renforcer |
| Notifications | Notifications in-app et temps réel; FCM Android, jetons protégés, Edge Function et dispatch de notifications déployés; push iOS en attente du fichier Firebase et de la clé APNs |
| Web | Travail dédié volontairement reporté jusqu'à validation complète du mobile |

Les compilations et tests CI du commit `06da219` doivent réussir avant de déclarer le mobile build-verified. Les tests réels sur appareils et la validation technique des calculs restent indispensables.
