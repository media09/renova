# État du projet RENOVA

Mise à jour : 2 décembre 2026

## État général

Développement actif. RENOVA n’est pas terminé ni prêt pour la production. Le workspace est un squelette Flutter sans dépôt Git initialisé et sans accès au tableau de bord Supabase.

## Fonctionnalités implémentées dans le code

- Base Flutter adaptative en français, navigation mobile/ordinateur et thèmes clair/sombre.
- Configuration Supabase par `--dart-define-from-file`; la clé publishable n’est pas présente dans le dépôt.
- Écrans Supabase Auth : connexion, inscription par métier, récupération, vérification e-mail, réinitialisation et déconnexion.
- Profil et onboarding progressif reliés à `profiles`.
- Parcours organisation → projets → chantiers avec lectures/écritures réelles soumises à RLS.
- Invitation propriétaire : réglage des accès finances/documents/observations, lien partageable, acceptation via Edge et lien profond Web/Android/iOS.
- Catalogue de 25 outils (formules paramétrées et convertisseur), dont le calcul géométrique de volume de béton.
- Migration initiale multi-tenant pour profils, organisations, adhésions, permissions, projets, sites, invitations, jalons, rapports versionnés, observations, média, stockage privé et audit.
- Migration de tâches de chantier : échéances, priorités, affectation, statuts, règles RLS et horodatage d’achèvement.
- Écran de planning des tâches avec création et suivi des statuts par chantier.
- Fondation comptable en partie double : plan de comptes par organisation, journal, lignes équilibrées, posting transactionnel et politiques RLS.
- Fonctions Edge Deno de création et acceptation d’invitation sans clé privilégiée côté Flutter.

## Vérifications

- Dart 3.12.0; `supabase_flutter` 2.18.3 et `app_links` 7.2.2 résolus.
- `flutter analyze` : aucune anomalie au dernier passage.
- `flutter test` : 11 tests réussis après le portail de rapports; relancer après le module planning.
- `deno check` sur les deux fonctions Edge : réussi.
- `flutter build web --dart-define-from-file=.env.example.json` : réussi avant l’intégration du planning; reconstruire après libération d’espace disque.
- `flutter build apk --debug --dart-define-from-file=.env.example.json` : échec sur la machine faute d’espace disque pendant `compressDebugAssets`; les échecs Kotlin additionnels touchent les caches incrémentaux après ce manque d’espace.
- `flutter analyze` : aucune anomalie après le module planning.
- Tests pgTAP écrits, non exécutés : Docker et serveur Supabase/Postgres local absents.

## Blocages d’intégration réelle

- Clé publishable Supabase manquante.
- Paramètres Auth/URL de redirection, e-mail transactionnel et secret d’URL publique d’invitation à configurer dans le projet.
- Migration SQL et tests pgTAP non exécutés faute de Docker/Supabase local. Aucune conformité runtime des politiques n’est revendiquée.

## Modules encore à construire

Vérification technique indépendante des formules; dépendances et vues Gantt pour les tâches; jalons et médias; tableau de bord propriétaire complet et interface comptable; DQE/BPU/devis/factures/reçus/paiements; stock/achats/fournisseurs; documents et bibliothèque technique; répertoire/marketplace; employés/présences/paie; notifications; analytiques interactives; abonnements/administration; synchronisation hors ligne; PDF; tests d’intégration et RLS; configuration iOS, signature Android et validation de déploiement.

## Reprise exacte

1. Libérer de l’espace disque, puis refaire les builds Android/Web après la migration tâches.
2. Installer/activer Docker et le CLI Supabase; démarrer le stack local, appliquer la migration, corriger le SQL et exécuter `supabase db test`.
3. Ajouter les dépendances de tâches, les jalons interactifs et les médias aux rapports.
4. Construire l’interface comptable et les flux DQE/devis/factures/paiements, puis stock, documents, workforce, marketplace, notifications, analytics et administration.
