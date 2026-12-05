# RENOVA — Construire mieux. Gérer intelligemment.

RENOVA est une application Flutter multiplateforme destinée aux professionnels du BTP. L'interface est en français; le backend utilise Supabase (PostgreSQL, Auth, RLS, Storage, Realtime et Edge Functions).

## Plateformes
- Android, iOS et Web depuis une base Flutter commune.
- Interface responsive, thèmes clair/sombre.
- Un APK Android de test a été produit par GitHub Actions (artefact du commit `3fdbd8e`); un nouveau build est en cours après les derniers correctifs du Workbench.

## Configuration locale

Le projet Supabase RENOVA utilise l'URL :

`https://qfbrvvoblxcsryrdiinz.supabase.co`

La clé publishable est injectée à la compilation. Ne jamais embarquer une clé `service_role` dans Flutter, Android, iOS ou Web.

```bash
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
flutter build apk --release --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

La clé publishable est destinée au client; la sécurité dépend des politiques RLS et des contrôles d'autorisation côté serveur. Les secrets privés restent dans Supabase.

## Modules actuellement présents

- Authentification, profil et onboarding.
- Organisations, projets, chantiers, tâches et portail propriétaire.
- Calculatrices BTP.
- Rapports versionnés, jalons pondérés, observations et réponses.
- Comptabilité double entrée et journal.
- Devis, factures et paiements avec écritures comptables.
- Achats, réceptions et gestion de stock par entrepôt.
- Documents privés, PDFs commerciaux, affectations RH et feuilles de temps.
- Notifications in-app, marché BTP et bibliothèque technique.

Consulter `FEATURES.md`, `PROJECT_STATUS.md` et `PROGRESS.md` pour distinguer les fonctions présentes de celles qui restent à terminer.

## Supabase

- Migrations versionnées dans `supabase/migrations`; 137 migrations enregistrées dans Supabase au 5 décembre 2026.
- 65 tables publiques; RLS activé sur toutes.
- 7 buckets privés.
- 5 Edge Functions actives, dont invitations propriétaire et dispatch push.
- Tests SQL dans `supabase/tests`; les scénarios transactionnels manuels ont été vérifiés avec rollback. La suite pgTAP complète reste à exécuter.

## Android

Le workflow `.github/workflows/android-apk.yml` exécute `flutter analyze`, `flutter test`, construit l'APK release et publie l'artefact `renova-android-release-apk`. Aucun run ni APK vérifié n'est encore disponible depuis la connexion GitHub actuelle.

Pour une publication Play Store, configurer une clé de signature Android dédiée et les secrets de déploiement. L'APK de test ne doit pas être considéré comme une version Play Store prête.

## Sécurité

RLS, permissions organisation/chantier, journalisation et RPC transactionnelles sont utilisés pour protéger les données. Aucun secret `service_role` ne doit être stocké dans le client.
