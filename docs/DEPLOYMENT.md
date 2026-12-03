# RENOVA — Déploiement et livraison

## Android

Le workflow **RENOVA Android APK** compile l'APK Release et publie l'artefact `renova-android-release-apk` dans l'exécution GitHub Actions correspondante.

1. Ouvrir l'exécution du workflow sur la branche `renova/build-release`.
2. Télécharger l'artefact `renova-android-release-apk`.
3. Décompresser l'archive et installer l'APK sur un appareil Android.
4. Avant publication Play Store, configurer une vraie clé de signature Release et les secrets GitHub associés. Ne pas publier un APK signé avec une clé de test.

## Web

Le workflow **RENOVA Web and iOS builds** publie `renova-web-release`. L'archive contient le contenu de `build/web`.

- Déployer le contenu de l'archive à la racine du domaine ou sous un chemin configuré avec `--base-href`.
- Configurer le serveur pour renvoyer `index.html` sur les routes de l'application Flutter.
- Conserver HTTPS.
- Les pages publiques de devis sont servies séparément par la fonction Edge `quotation-share`; elles ne dépendent pas de l'hébergement du client Flutter.

## iOS

Le workflow compile `Runner.app` en Release avec `--no-codesign`. Cet artefact confirme la compilation iOS, mais n'est pas un IPA distribuable.

Pour TestFlight ou l'App Store, il faut :
- un compte Apple Developer actif;
- l'identifiant de bundle définitif;
- un certificat de distribution et un profil de provisioning;
- les secrets/signatures configurés dans GitHub Actions ou Xcode;
- une compilation signée et un test sur appareil réel.

## Supabase et sécurité

- Le client Flutter reçoit uniquement l'URL Supabase et la clé publishable.
- La clé service-role reste exclusivement côté serveur (fonctions Edge).
- Les migrations de `supabase/migrations` doivent être appliquées avant la livraison.
- Les fonctions `quotation-share` et `create-site-invitation` doivent être déployées avec leurs paramètres de vérification JWT respectifs.
- Vérifier les règles RLS, les buckets privés et les permissions des rôles avant toute mise en production.

## Checklist avant production

- [ ] Configurer la signature Android Release et sauvegarder la clé hors du dépôt.
- [ ] Déployer la version Web sur le domaine choisi et vérifier les routes profondes.
- [ ] Configurer la signature iOS et valider TestFlight.
- [ ] Configurer les notifications push et leurs secrets serveur si elles sont activées.
- [ ] Tester les parcours avec des comptes de rôles différents.
- [ ] Tester les liens publics de devis, leur expiration, leur révocation et les réponses clients.
- [ ] Tester les invitations de chantier avec un compte externe sans accès à l'organisation.
- [ ] Vérifier les sauvegardes et la procédure de restauration Supabase.
