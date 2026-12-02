# RENOVA — Construire mieux. Gérer intelligemment.

RENOVA est une application Flutter multiplateforme dédiée aux métiers du BTP. L'interface utilisateur est en français et le socle de données est Supabase.

## Configuration
Le projet Supabase de RENOVA est configuré par défaut avec son URL publique. La clé publishable doit être fournie à la compilation, jamais écrite dans le code source.

```bash
flutter pub get
flutter run --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
flutter build apk --release --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

Ne jamais embarquer une clé service_role dans une application mobile ou web.

## Développement
- Branche de travail : `renova/build-foundation`
- Schéma SQL versionné dans `supabase/migrations`
- Tests Flutter : `flutter test`
- Analyse statique : `flutter analyze`
- APK : `build/app/outputs/flutter-apk/app-release.apk`

## État du projet
Consulter [PROJECT_STATUS.md](PROJECT_STATUS.md) et [PROGRESS.md](PROGRESS.md). Le schéma Supabase est déployé par migrations versionnées. Les modules métier et la validation de bout en bout restent en cours : ne pas présenter le projet comme prêt pour la production tant que les critères de recette ne sont pas validés.

## Sécurité
RLS activé sur les tables métier. Les données comptables et RH sont protégées par permissions explicites. Les fonctions privilégiées valident les autorisations côté PostgreSQL. Les clés privées et secrets ne doivent jamais être stockés dans Flutter.
