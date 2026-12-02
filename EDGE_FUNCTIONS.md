# Fonctions Edge

## `create-site-invitation`

Vérifie le JWT Supabase, valide e-mail/chantier/rôle, crée un jeton aléatoire de 256 bits, ne stocke que son SHA-256 et appelle la fonction SQL de création contrôlée. Retourne au responsable l’URL à partager et son expiration. L’envoi transactionnel d’e-mail et la route cliente de réception restent à implémenter/configurer.

## `accept-site-invitation`

Vérifie la session, le format du jeton et transmet son hash à une fonction SQL transactionnelle. PostgreSQL impose l’adresse e-mail, l’expiration, l’absence de révocation et l’idempotence de l’adhésion; l’acceptation crée l’accès et journalise l’action.

Les deux fonctions utilisent `SUPABASE_URL` et `SUPABASE_ANON_KEY` de l’environnement Supabase et le JWT de l’utilisateur. Elles n’embarquent pas la clé service-role. Exécution locale : `deno check supabase/functions/create-site-invitation/index.ts supabase/functions/accept-site-invitation/index.ts`.
