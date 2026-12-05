# RENOVA — Déploiement et livraison mobile

## Android

Le workflow **RENOVA Android APK** construit l'APK Release sur la branche `renova/mobile-finalization` et publie l'artefact `renova-android-release-apk`.

1. Ouvrir le dernier run réussi du workflow sur la branche `renova/mobile-finalization`.
2. Télécharger l'artefact `renova-android-release-apk`.
3. Décompresser l'archive et installer l'APK sur un appareil Android.
4. Avant publication Play Store, configurer une vraie clé de signature Release et les secrets GitHub associés. Ne pas publier un APK signé avec une clé de test.

Le fichier `android/app/google-services.json` est présent dans la branche. Le service Flutter enregistre le jeton FCM du compte connecté, gère son renouvellement et retire le jeton lors de la déconnexion.

## iOS

Le workflow **RENOVA iOS build** compile `Runner.app` en Release avec `--no-codesign`. Cet artefact confirme la compilation iOS, mais n'est pas un IPA distribuable.

Pour TestFlight ou l'App Store, il faut :
- un compte Apple Developer actif;
- l'identifiant de bundle définitif;
- un certificat de distribution et un profil de provisioning;
- les secrets/signatures configurés dans GitHub Actions ou Xcode;
- une compilation signée et un test sur appareil réel.

### Notifications iOS

Le code Flutter et le mode d'arrière-plan `remote-notification` sont prêts, mais le dépôt ne contient pas encore `ios/Runner/GoogleService-Info.plist`. Avant d'activer/tester les push iOS, enregistrer l'application iOS dans Firebase, ajouter le fichier correspondant, activer la capacité Push Notifications dans la cible Xcode et téléverser une clé APNs dans Firebase.

## Web

Le travail Web dédié est volontairement reporté jusqu'à la validation du mobile. Ne pas utiliser un ancien artefact Web comme preuve de livraison de cette branche.

## Supabase et sécurité

- Le client Flutter reçoit uniquement l'URL Supabase et la clé publishable.
- La clé service-role reste exclusivement côté serveur (fonctions Edge).
- Les migrations `supabase/migrations` de cette branche, versions `202612040002` à `202612040063` pour la collaboration et les notifications, doivent être appliquées avant livraison.
- Les fonctions Edge `quotation-share`, `create-site-invitation`, `preview-site-invitation` et `send-push-notification` doivent être déployées avec leurs paramètres de vérification JWT respectifs.
- L'acceptation et le refus d'invitation utilisent les RPC sécurisées du projet.
- Vérifier les règles RLS, les buckets privés et les permissions des rôles avant toute mise en production.

## Checklist avant production

- [ ] Confirmer le dernier run Android réussi et installer l'APK sur un appareil.
- [ ] Tester les notifications Android en premier plan, arrière-plan et après fermeture.
- [ ] Configurer la signature Android Release et sauvegarder la clé hors du dépôt.
- [ ] Ajouter `GoogleService-Info.plist`, la clé APNs et les capacités iOS, puis tester sur iPhone.
- [ ] Configurer la signature iOS et valider TestFlight.
- [ ] Tester les invitations avec un compte existant et un nouvel e-mail.
- [ ] Tester les statuts de chantier, permissions, équipes, tâches, pièces jointes et discussions avec plusieurs rôles.
- [ ] Tester la révocation d'un membre et confirmer que son compte et ses autres chantiers restent intacts.
- [ ] Vérifier les sauvegardes et la procédure de restauration Supabase.
