# Déploiement

## Développement local

1. Installer Flutter/Dart et Docker.
2. Installer la CLI Supabase, lancer `supabase start`, puis `supabase db reset` et `supabase db test`.
3. Copier `.env.example.json` vers `.env.json` et y mettre la clé publishable réelle.
4. Lancer `flutter pub get`, `flutter analyze`, `flutter test` et `flutter run --dart-define-from-file=.env.json`.
5. Démarrer les Edge Functions avec le CLI et configurer l’URL/clé publique côté environnement Supabase.

## Android/iOS/Web

Les schémas d’URL natifs `renova://auth-callback` sont ajoutés. Enregistrer les URLs de redirection dans Supabase Auth. La version Web doit ajouter son origine au Redirect URLs et définir l’URL publique pour les invitations.

Android, iOS et Web conservent les plateformes Flutter générées, mais les builds de diffusion, signatures, identifiants définitifs, liens universels, e-mails et tests d’appareil n’ont pas encore été préparés/validés. Ne pas déployer avant l’application et les tests de la migration RLS.
