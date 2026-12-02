# Sécurité

## Implémenté dans la première migration

- Aucune clé service-role dans le client Flutter. Seule la publishable key est prévue comme variable de compilation.
- RLS activé sur les 17 tables métier du socle.
- Fonctions de vérification de rôle `SECURITY DEFINER` avec `search_path = ''`, noms de table qualifiés et exécution refusée à `anon`.
- Les rôles applicatifs sont des adhésions par organisation/chantier, jamais un rôle global pris dans les métadonnées client.
- Les utilisateurs externes ne peuvent pas s’attribuer le rôle propriétaire d’une organisation.
- Les propriétaires ne voient les versions de rapport publiées que lorsqu’ils sont membres actifs du chantier.
- Les rapports publiés sont immuables; la révision passe par une nouvelle version séquentielle.
- Les observations des propriétaires sont limitées aux rapports publiés et restent distinctes du contenu d’ingénierie.
- L’accès financier du propriétaire dépend de `site_members.can_view_finances`.
- La révocation d’une adhésion interne bloque l’accès au chantier et révoque ses adhésions internes.
- Bucket de rapports privé et politiques d’accès par chantier.
- Invitations avec jeton aléatoire, stockage du hash, contrôle d’adresse e-mail, expiration maximale de 14 jours et audit.

## Limites non levées

La migration n’a pas encore été appliquée ni auditée sur un serveur Postgres. Les tests pgTAP sont écrits mais non exécutés. D’autres tables et politiques métier restent à implémenter. Les règles de taille MIME du bucket doivent être renforcées côté serveur lors des uploads; les politiques seules ne valident pas le contenu réel d’un fichier.
