# RENOVA — Construire mieux. Gérer intelligemment.

RENOVA est une application Flutter multiplateforme destinée aux professionnels du BTP. L'interface est en français; le backend utilise Supabase (PostgreSQL, Auth, RLS, Storage, Realtime et Edge Functions).

## Plateformes
- Android, iOS et Web depuis une base Flutter commune.
- Interface responsive, thèmes clair/sombre.
- Le premier APK Android est encore en attente de compilation et de vérification.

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

- 30 migrations versionnées dans `supabase/migrations`.
- 49 tables publiques; RLS activé sur toutes.
- 4 buckets privés.
- 2 Edge Functions d'invitation propriétaire.
- Tests SQL dans `supabase/tests`; les scénarios transactionnels manuels ont été vérifiés avec rollback. La suite pgTAP complète reste à exécuter.

## Android

Le workflow `.github/workflows/android-apk.yml` exécute `flutter analyze`, `flutter test`, construit l'APK release et publie l'artefact `renova-android-release-apk`. Le premier APK de test a été généré avec succès (workflow #182) et l'artefact GitHub a été vérifié. Il est signé avec la clé debug et n'est pas destiné à Play Store.

Pour une publication Play Store, configurer une clé de signature Android dédiée et les secrets de déploiement. L'APK de test ne doit pas être considéré comme une version Play Store prête.

## Sécurité

RLS, permissions organisation/chantier, journalisation et RPC transactionnelles sont utilisés pour protéger les données. Aucun secret `service_role` ne doit être stocké dans le client.
