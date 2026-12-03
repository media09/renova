# Configuration des notifications push RENOVA

## État de l'intégration

- Android : configuration Firebase native, FCM Flutter, demande de permission après connexion, affichage local des notifications reçues lorsque l'application est ouverte et enregistrement/renouvellement du jeton par compte.
- Supabase : table privée `user_push_tokens` avec politiques RLS par utilisateur.
- Envoi serveur : Edge Function `send-push-notification` déployée. Elle transmet les notifications de `user_notifications` à FCM et supprime les jetons explicitement invalidés par FCM.
- iOS : non activé à ce stade. L'application iOS doit être enregistrée dans Firebase et recevoir son fichier `GoogleService-Info.plist` et une clé APNs avant l'activation.

## 1. Secrets Firebase à enregistrer dans Supabase

Dans le projet Supabase RENOVA, ouvrir **Project Settings → Edge Functions → Secrets** et ajouter :

| Nom | Valeur |
| --- | --- |
| `FIREBASE_PROJECT_ID` | `renova-00` |
| `FIREBASE_CLIENT_EMAIL` | Champ `client_email` du compte de service Firebase |
| `FIREBASE_PRIVATE_KEY` | Champ `private_key` du compte de service Firebase |
| `RENOVA_PUSH_WEBHOOK_SECRET` | Une valeur aléatoire longue, conservée confidentiellement |

Pour obtenir le compte de service : Firebase Console → Project settings → Service accounts → Generate new private key. Activez l'API Firebase Cloud Messaging si elle ne l'est pas déjà.

**Ne jamais committer le fichier de compte de service, ne pas mettre la clé privée dans Flutter ou dans GitHub, et ne pas la transmettre dans une conversation.** Copier uniquement les valeurs nécessaires directement dans les secrets Supabase. La clé privée peut être enregistrée avec ses retours à la ligne réels ou avec les séquences `\n`.

## 2. Webhook de base de données

Dans Supabase → Database → Webhooks, créer un webhook :

- Table : `public.user_notifications`
- Événement : `INSERT`
- Type : HTTP Request / POST vers :

`https://qfbrvvoblxcsryrdiinz.supabase.co/functions/v1/send-push-notification`

En-têtes :

- `Content-Type: application/json`
- `x-renova-push-secret: même valeur que RENOVA_PUSH_WEBHOOK_SECRET`

La fonction est volontairement déployée sans vérification JWT afin de recevoir le webhook, mais refuse toute requête sans le secret partagé. Ne pas exposer ce secret dans le client mobile.

## 3. Configuration iOS à effectuer avant l'activation iPhone

1. Firebase Console → ajouter une application iOS au projet `renova-00`.
2. Identifiant du bundle relevé dans le projet Xcode : `com.renova.app`.
3. Télécharger `GoogleService-Info.plist` et l'ajouter à `ios/Runner` dans le projet Xcode.
4. Dans Firebase → Cloud Messaging, téléverser la clé d'authentification APNs issue du compte Apple Developer.
5. Compléter l'initialisation Firebase iOS et les capacités Push Notifications / Background Modes avant de déclarer iOS prêt.

## 4. Vérification après configuration

- Installer un APK Android construit depuis la branche mobile.
- Se connecter avec un compte RENOVA et accepter les notifications.
- Vérifier qu'un enregistrement apparaît dans `user_push_tokens` pour le compte connecté.
- Insérer une notification de test dans `user_notifications` avec le même `user_id`.
- Vérifier la réception en premier plan, en arrière-plan et après fermeture de l'application.
- Vérifier qu'un utilisateur ne reçoit jamais les notifications d'un autre compte.

Les tests réels sur appareils restent nécessaires. Un déploiement actif de l'Edge Function ne signifie pas que FCM envoie déjà : les secrets et le webhook ci-dessus doivent être configurés.
