# Déploiement RENOVA

## Prérequis locaux

- Flutter stable compatible avec Dart 3.12 ou supérieur.
- Android SDK et outils de build.
- Supabase CLI.
- Accès au projet Supabase RENOVA.

## Développement Flutter

```bash
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=SUPABASE_URL=https://qfbrvvoblxcsryrdiinz.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

Ne jamais utiliser la clé `service_role` dans les variables de compilation Flutter.

## Migrations Supabase

Les 30 migrations versionnées dans `supabase/migrations` ont été appliquées au projet RENOVA. Pour un environnement local propre :

```bash
supabase start
supabase db reset
supabase test db
```

Pour relier le dépôt au projet distant, vérifier le project-ref et les migrations avant tout push. Ne jamais lancer `db reset` sur la base distante. Les changements de schéma doivent être ajoutés sous forme de nouvelles migrations versionnées.

## Edge Functions

Les Edge Functions `create-site-invitation` et `accept-site-invitation` sont déployées avec vérification JWT. Vérifier les secrets d'environnement gérés par Supabase avant redéploiement. L'envoi e-mail transactionnel des invitations doit encore être configuré; le responsable peut copier et transmettre le lien.

## Construire un APK de test

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release --dart-define=SUPABASE_URL=https://qfbrvvoblxcsryrdiinz.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

Fichier attendu : `build/app/outputs/flutter-apk/app-release.apk`.

Le workflow GitHub Actions `.github/workflows/android-apk.yml` exécute automatiquement l'analyse, les tests et le build sur PR/push. L'artefact porte le nom `renova-android-release-apk`. Workflow #182 réussi le 2 décembre 2026 : analyse Dart, tests Flutter et APK release généré. L'artefact est disponible dans GitHub Actions.

## Signature et publication

Le build de test ne constitue pas une version Play Store signée avec une clé de production. Avant publication :
1. Générer une clé de signature dédiée hors du dépôt.
2. Stocker les secrets de signature dans GitHub Actions Secrets.
3. Configurer le signingConfig release sans committer le keystore.
4. Vérifier permissions, icône, versionCode, versionName, politique de confidentialité et tests sur appareils.
5. Produire et vérifier l'AAB signé pour Play Store.

## iOS et Web

Les builds iOS nécessitent Xcode, certificats et profils Apple. Le Web nécessite une origine autorisée dans Supabase Auth, une configuration d'hébergement HTTPS et les URLs de redirection. Ces parcours ne sont pas encore validés.
