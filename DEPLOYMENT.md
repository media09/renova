# Déploiement RENOVA

La livraison active concerne Flutter Android/iOS. Le travail Web est reporté jusqu'à validation complète du mobile.

## Source de vérité

- Branche : `renova/mobile-finalization`
- Pull request : #5
- Projet Supabase : `qfbrvvoblxcsryrdiinz`
- État Supabase vérifié : 64 tables publiques, RLS sur les 64, 112 migrations et 7 buckets privés.
- Les Edge Functions actives et les workflows de build sont documentés dans `docs/DEPLOYMENT.md`.

## Vérifications avant livraison

1. Vérifier le dernier run GitHub Actions Android APK et installer l'artefact sur appareil.
2. Vérifier le dernier build iOS non signé.
3. Tester les parcours multi-rôles : invitations, permissions, membres, équipes, tâches, finances et discussions.
4. Tester le push Android sur appareil réel.
5. Ajouter `GoogleService-Info.plist`, la capacité Push Notifications et la clé APNs avant le push iOS.
6. Configurer les signatures de production avant Play Store ou TestFlight.

Consulter :
- `docs/DEPLOYMENT.md` pour les builds et la livraison mobile.
- `docs/PUSH_NOTIFICATIONS_SETUP.md` pour FCM, Vault et APNs.
- `docs/SITE_COLLABORATION_IMPLEMENTATION.md` pour les règles de chantier et les permissions.

Ne jamais committer une clé service-role, une clé privée Firebase, une clé APNs ou un keystore Android.
