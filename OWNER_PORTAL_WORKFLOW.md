# Parcours propriétaire RENOVA

## Invitation et accès

Une seule adresse e-mail correspond à un seul compte RENOVA.

### Destinataire possédant déjà un compte

1. Le responsable principal ou un administrateur délégué autorisé saisit l'adresse e-mail et choisit le rôle/les permissions dans le périmètre accordé.
2. RENOVA crée une invitation liée au chantier et au compte.
3. Le destinataire reçoit une notification RENOVA et retrouve l'invitation dans son espace.
4. Il consulte le nom du chantier, sa ville/adresse, le responsable, le rôle, les permissions, le statut du chantier et la date d'expiration.
5. Il accepte ou refuse. L'adhésion n'est activée qu'après acceptation.

### Destinataire sans compte

1. Le responsable crée l'invitation et copie le code généré.
2. Le destinataire crée son compte RENOVA normalement avec l'adresse e-mail exacte de l'invitation.
3. Après connexion, il ouvre la rubrique centrale **Rejoindre un chantier** et saisit le code.
4. RENOVA affiche les mêmes informations de prévisualisation avant acceptation ou refus.

Le code est aléatoire, stocké sous forme hashée, lié à l'adresse e-mail et au chantier, à usage unique et valable sept jours. L'acceptation exige une session dont l'adresse e-mail correspond. Le statut du chantier est revérifié côté serveur à la prévisualisation et à l'acceptation.

Les Edge Functions `create-site-invitation`, `preview-site-invitation` et `accept-site-invitation` sont déployées. L'envoi d'e-mail transactionnel reste à configurer; le code peut être transmis par le responsable via le moyen de son choix.

## Accès du propriétaire

- Le propriétaire ne voit que les chantiers auxquels il est membre actif.
- Il consulte les rapports officiels publiés, leur version, les jalons, l'avancement pondéré et les documents non confidentiels partagés.
- Les documents confidentiels restent réservés aux utilisateurs autorisés à gérer les documents.
- Les données financières sont privées par défaut. La visibilité n'est accordée que par permission explicite au niveau du chantier.
- Le propriétaire ne peut pas modifier un rapport officiel, changer les pourcentages techniques, modifier les jalons, publier ou altérer les écritures comptables.
- Les droits de discussion et d'observation sont attribués par chantier et peuvent être révoqués.

## Cycle de vie du chantier

Les statuts sont planifié, actif, en pause, terminé et archivé. Seul le responsable principal peut clôturer ou rouvrir un chantier. Une invitation en attente ne peut plus être acceptée si le chantier est en pause, terminé ou archivé.

La clôture ne supprime aucune donnée. Les rapports, photos, documents, tâches, messages et historiques sont conservés avec accès contrôlé. Le propriétaire conserve l'accès aux informations historiques selon les permissions qui lui restent attribuées.

## Jalons et avancement

Chaque jalon possède une pondération et un pourcentage d'avancement. Les poids des jalons actifs doivent totaliser exactement 100 % avant que le taux global du chantier soit calculé. Le calcul est effectué côté base : somme(poids × progression) / 100.

Les responsables autorisés créent les jalons et définissent leurs poids. Les ingénieurs autorisés mettent à jour la progression et publient un rapport lié à un jalon.

## Rapports et observations

Les rapports publiés sont versionnés et immuables. Une correction passe par une nouvelle version. La publication déclenche une notification in-app.

Le propriétaire peut :
- lire le rapport;
- accuser réception de sa consultation;
- ajouter une observation sur une version publiée, si cette permission lui est accordée;
- consulter la réponse de l'équipe technique;
- ouvrir les documents non confidentiels partagés sur son chantier.

L'accusé de réception est distinct d'une approbation technique, d'une certification, d'une acceptation contractuelle ou d'une réception définitive.

Les réponses aux observations sont enregistrées côté serveur et déclenchent une notification au propriétaire auteur. Les observations restent attachées à la version du rapport sur laquelle elles ont été créées.

## États de jalon

`not_started`, `in_progress`, `pending_submission`, `submitted`, `under_review`, `observation_requested`, `revision_required`, `acknowledged`, `completed`, `delayed`, `cancelled`.

Les transitions sont contrôlées côté PostgreSQL. Les poids ne peuvent pas dépasser 100 % au total. Le propriétaire ne peut pas effectuer les transitions techniques.
