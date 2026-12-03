# État fonctionnel par domaine

| Domaine | État réel au 3 décembre 2026 |
| --- | --- |
| Thème/navigation | Fondation responsive, thèmes clair/sombre, espace Gestion |
| Tableau de bord | Indicateurs réels par organisation; orientation métier et permissions financières par rôle |
| Authentification | Écrans modernes, inscription par métier, appels Supabase Auth; parcours réel multi-rôles à tester |
| Profil/onboarding | Écran relié à la table de profil |
| Organisations | Création/lecture initiales, rôles et permissions |
| Projets/chantiers | Création/lecture initiales, multi-tenant RLS |
| Invitation propriétaire | Invitations par e-mail, rôles professionnels, acceptation corrigée, permissions site-only et lien profond |
| Calculatrices BTP | Catalogue de 25 outils; formules paramétrées, tests présents, validation technique requise |
| Rapports/propriétaire | Rapports versionnés, observations, réponses, accusés et notifications |
| Jalons | Pondération, progression globale, création et rapports liés aux jalons |
| Tâches | Création, statuts, échéances et RLS; dépendances/Gantt à faire |
| Comptabilité | Plan de comptes, journal, posting équilibré/idempotent, balance générale, compte de résultat, bilan et trésorerie |
| Ventes | Devis BTP détaillés, quantités issues des calculateurs, édition des brouillons, historique immuable et révisions numérotées, PDF enrichis, partage public sans compte (lien expirant, instantané immuable), acceptation/refus/demande de modification avec notifications; conversion du devis accepté en projet + chantier; factures et paiements comptabilisés |
| Clients/fournisseurs/matériaux/entrepôts | Premières listes et créations Flutter |
| Stocks | Soldes par dépôt, réceptions, sorties, ajustements et transferts transactionnels |
| Achats | Commandes multi-articles, soumission, approbation et réception qui alimente le stock |
| Personnel | Dossiers employés, affectations chantier, feuilles de temps et validation; paie et conformité sociale à faire |
| Documents | Import privé, métadonnées et accès signé; versions avancées, annotations et prévisualisation technique à approfondir |
| Portail propriétaire | Rapports, jalons, observations, documents partagés, suivi financier contrôlé et invitations des membres du chantier |
| Notifications | Notifications in-app et temps réel; FCM Android intégré côté Flutter, jetons protégés par RLS et Edge Function d'envoi déployée; secrets Firebase et webhook à configurer, iOS en attente |
| Abonnements | Table et plans configurables; facturation récurrente, webhooks et contrôle des droits à faire |
| Marketplace | Annonces, recherche et demandes acheteur/vendeur; modération, images et vérification des fournisseurs à faire |
| Bibliothèque technique | Articles, catégories, sources et favoris; corpus initial et validation éditoriale à alimenter |
| Hors ligne/analytics/admin | Synchronisation hors ligne, tableaux analytiques avancés et console de modération à faire |
| APK Android | APK release en cours de build sur le dernier commit; Web release compilé et artefact publié; iOS release non signé compilé sur le commit précédent, nouveau build en file |

Les modules dont les workflows ne sont pas terminés ne doivent pas être présentés comme prêts à l'exploitation.
