# État fonctionnel par domaine

| Domaine | État réel au 2 décembre 2026 |
| --- | --- |
| Thème/navigation | Fondation responsive, thèmes clair/sombre, espace Gestion |
| Tableau de bord | Indicateurs réels par organisation; tableaux de bord spécialisés par rôle à approfondir |
| Authentification | Écrans et appels Supabase Auth présents; parcours réel à tester |
| Profil/onboarding | Écran relié à la table de profil |
| Organisations | Création/lecture initiales, rôles et permissions |
| Projets/chantiers | Création/lecture initiales, multi-tenant RLS |
| Invitation propriétaire | Deux Edge Functions déployées, invitations avec permissions, acceptation et lien profond |
| Calculatrices BTP | Catalogue de 25 outils; formules paramétrées, tests présents, validation technique requise |
| Rapports/propriétaire | Rapports versionnés, observations, réponses, accusés et notifications |
| Jalons | Pondération, progression globale, création et rapports liés aux jalons |
| Tâches | Création, statuts, échéances et RLS; dépendances/Gantt à faire |
| Comptabilité | Plan de comptes, journal, posting équilibré/idempotent, balance générale, compte de résultat, bilan et trésorerie |
| Ventes | Devis BTP détaillés (périmètre, durée, localisation, conditions, exclusions), PDF enrichis, partage public sans compte (lien expirant, instantané immuable), acceptation/refus/demande de modification avec notifications; conversion du devis accepté en projet + chantier; factures et paiements comptabilisés |
| Clients/fournisseurs/matériaux/entrepôts | Premières listes et créations Flutter |
| Stocks | Soldes par dépôt, réceptions, sorties, ajustements et transferts transactionnels |
| Achats | Commandes multi-articles, soumission, approbation et réception qui alimente le stock |
| Personnel | Dossiers employés, affectations chantier, feuilles de temps et validation; paie et conformité sociale à faire |
| Documents | Import privé, métadonnées, accès signé; versions avancées et annotations à faire |
| Portail propriétaire | Rapports, jalons, observations, réponses et documents partagés non confidentiels |
| Notifications | Tables, préférences, tokens et déclencheurs in-app; FCM à faire |
| Abonnements | Table et plans configurables; facturation et contrôle des droits à faire |
| Marketplace | Annonces, recherche, demandes acheteur/vendeur; modération et images à faire |
| Bibliothèque technique | Articles, catégories, sources et favoris; corpus initial et validation éditoriale à alimenter |
| Hors ligne/analytics/admin | À faire |
| APK Android | Workflow de build ajouté; aucun artefact release vérifié |

Les modules dont les workflows ne sont pas terminés ne doivent pas être présentés comme prêts à l'exploitation.
