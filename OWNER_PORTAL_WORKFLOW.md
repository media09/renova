# Parcours propriétaire RENOVA

## Invitation et accès

Un membre interne autorisé invite un propriétaire ou client à une adresse e-mail précise. Le jeton d'invitation est aléatoire, stocké sous forme hashée, expirant et à usage unique. L'acceptation exige une session dont l'adresse e-mail correspond. Les Edge Functions `create-site-invitation` et `accept-site-invitation` sont déployées avec vérification JWT.

L'envoi d'e-mail transactionnel reste à configurer. Le responsable peut copier et transmettre le lien d'invitation.

## Accès du propriétaire

- Le propriétaire ne voit que les chantiers auxquels il est membre actif.
- Il consulte les rapports officiels publiés, leur version, les jalons, l'avancement pondéré et les documents non confidentiels partagés.
- Les documents confidentiels restent réservés aux utilisateurs autorisés à gérer les documents.
- Les données financières sont privées par défaut. La visibilité n'est accordée que par permission explicite au niveau du chantier.
- Le propriétaire ne peut pas modifier un rapport officiel, changer les pourcentages techniques, modifier les jalons, publier ou altérer les écritures comptables.

## Jalons et avancement

Chaque jalon possède une pondération et un pourcentage d'avancement. Les poids des jalons actifs doivent totaliser exactement 100 % avant que le taux global du chantier soit calculé. Le calcul est effectué côté base : somme(poids × progression) / 100.

Les responsables autorisés créent les jalons et définissent leurs poids. Les ingénieurs autorisés mettent à jour la progression et publient un rapport lié à un jalon.

## Rapports et observations

Les rapports publiés sont versionnés et immuables. Une correction passe par une nouvelle version. La publication déclenche une notification in-app.

Le propriétaire peut :
- lire le rapport;
- accuser réception de sa consultation;
- ajouter une observation sur une version publiée;
- consulter la réponse de l'équipe technique;
- ouvrir les documents non confidentiels partagés sur son chantier.

L'accusé de réception est distinct d'une approbation technique, d'une certification, d'une acceptation contractuelle ou d'une réception définitive.

Les réponses aux observations sont enregistrées côté serveur et déclenchent une notification au propriétaire auteur. Les observations restent attachées à la version du rapport sur laquelle elles ont été créées.

## États de jalon

`not_started`, `in_progress`, `pending_submission`, `submitted`, `under_review`, `observation_requested`, `revision_required`, `acknowledged`, `completed`, `delayed`, `cancelled`.

Les transitions sont contrôlées côté PostgreSQL. Les poids ne peuvent pas dépasser 100 % au total. Le propriétaire ne peut pas effectuer les transitions techniques.
