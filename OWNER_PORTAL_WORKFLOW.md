# Parcours propriétaire

## Contrat de sécurité initial dans la migration

Un responsable crée une invitation à une adresse précise, avec rôle propriétaire ou client et permissions documents/finances/observations. Le jeton non devinable n’est conservé qu’en SHA-256, expire sous 14 jours au plus, et ne peut être accepté qu’avec une session dont l’adresse e-mail correspond. L’acceptation crée une adhésion explicite au chantier et écrit l’audit. Le rôle propriétaire ne peut pas publier un rapport. Seules les versions publiées sont visibles au propriétaire; elles sont immuables. L’observation se fait dans une table séparée.

Les fonctions Edge `create-site-invitation` et `accept-site-invitation`, les RPC SQL, l’écran de réglage/partage et l’acceptation dans Flutter par lien profond Web/iOS/Android sont créés. La connexion live et les tests de la migration restent à réaliser. L’envoi e-mail transactionnel reste à configurer; l’application affiche et copie le lien que le responsable transmet.
