# Configuration des notifications push RENOVA

## État de l'intégration

- Flutter : FCM, notifications locales en premier plan, jeton par compte, renouvellement et suppression à la déconnexion.
- Android : `google-services.json` est présent dans `android/app/`.
- Supabase : table privée `user_push_tokens` et politiques RLS par utilisateur.
- Dispatch : le trigger `dispatch_renova_push_notification` est installé sur `public.user_notifications`.
- Vault : le secret `renova_push_webhook_secret` est présent dans Supabase Vault.
- Edge Function : `send-push-notification` est déployée sans JWT, mais protégée par le secret partagé.
- iOS : le code Flutter et le mode d'arrière-plan sont prêts. Le fichier `ios/Runner/GoogleService-Info.plist`, la capacité Push Notifications et la clé APNs restent à configurer.

Aucun webhook manuel supplémentaire dans l'écran Database → Webhooks n'est nécessaire : le trigger PostgreSQL appelle directement l'Edge Function via `pg_net`.

## 1. Secrets Firebase côté Edge Functions

Dans Supabase → Project Settings → Edge Functions → Secrets, vérifier la présence de :

| Nom | Valeur |
| --- | --- |
| `FIREBASE_PROJECT_ID` | `renova-00` |
| `FIREBASE_CLIENT_EMAIL` | Champ `client_email` du compte de service Firebase |
| `FIREBASE_PRIVATE_KEY` | Champ `private_key` du compte de service Firebase |
| `RENOVA_PUSH_WEBHOOK_SECRET` | Même valeur que le secret stocké dans Vault |

Pour obtenir le compte de service : Firebase Console → Project settings → Service accounts → Generate new private key. Activez l'API Firebase Cloud Messaging si elle ne l'est pas déjà.

**Ne jamais committer le fichier de compte de service, ne pas mettre la clé privée dans Flutter ou dans GitHub, et ne pas transmettre cette clé dans une conversation.** Copier les valeurs directement dans les secrets Supabase.

## 2. Secret du webhook dans Supabase Vault

Le trigger lit le secret portant exactement le nom :

`renova_push_webhook_secret`

Ce nom est en minuscules. Sa valeur doit être identique à `RENOVA_PUSH_WEBHOOK_SECRET` dans les secrets Edge Functions. Le nom du secret Vault a été vérifié dans le projet RENOVA.

Le trigger envoie un POST vers :

`https://qfbrvvoblxcsryrdiinz.supabase.co/functions/v1/send-push-notification`

avec l'en-tête `x-renova-push-secret`. Ne jamais exposer cette valeur dans l'application mobile.

## 3. Configuration iOS à effectuer avant l'activation iPhone

1. Firebase Console → ajouter une application iOS au projet `renova-00`.
2. Utiliser l'identifiant de bundle configuré dans la cible Runner.
3. Télécharger `GoogleService-Info.plist` et l'ajouter à `ios/Runner` dans le projet Xcode.
4. Dans Firebase → Cloud Messaging, téléverser la clé d'authentification APNs issue du compte Apple Developer.
5. Activer la capacité Push Notifications et vérifier Background Modes → Remote notifications.
6. Compiler, installer sur iPhone et autoriser les notifications.

Ne jamais committer de clé privée APNs.

## 4. Vérification sur appareil Android

- Installer un APK construit depuis la branche mobile.
- Se connecter avec un compte RENOVA et accepter les notifications.
- Vérifier qu'un enregistrement apparaît dans `user_push_tokens` pour le compte connecté.
- Créer une notification de test dans `user_notifications` pour ce même `user_id`.
- Vérifier la réception en premier plan, en arrière-plan et après fermeture de l'application.
- Vérifier que l'ouverture de la notification mène à la bonne invitation, tâche ou conversation.
- Vérifier qu'un utilisateur ne reçoit jamais les notifications d'un autre compte.

La présence du trigger, du secret Vault et de l'Edge Function ne remplace pas le test sur un appareil réel. Les secrets Firebase doivent être vérifiés et un jeton FCM réel doit être enregistré avant de déclarer l'envoi Android validé.
