# Progression RENOVA

## Travail réalisé pendant la reprise directe

- Branche `renova/build-release` créée depuis le dernier `main`; PR brouillon #2 ouverte.
- 30 migrations déployées sur Supabase.
- Vérification live : 49 tables publiques, RLS sur les 45, 4 buckets privés.
- Deux Edge Functions actives avec vérification JWT.
- Schéma métier : clients, fournisseurs, matériaux, entrepôts, mouvements/soldes stock, devis, factures, paiements, commandes/réceptions, dépenses, employés, feuilles de travail, documents, notifications, préférences, jetons push et abonnements.
- Sécurité : intégrité organisation/chantier, idempotence comptable et stock, rejet des montants non finis, contrôle des écritures, des achats et paiements par RPC, garde des données financières/RH/confidentielles, fonctions trigger non exécutables par API, politiques SELECT consolidées.
- Notifications in-app après publication de rapport, observation et réponse technique.
- Progression pondérée des jalons, calcul du taux global uniquement lorsque les poids actifs totalisent 100 %.
- Tests backend transactionnels réussis : séparation organisations, rejet tâche inter-tenant, idempotence comptable, rejet NaN, notification rapport, stock atomique, achat/réception, devis/facture/paiement avec journaux équilibrés, pondération jalons, échanges d'observations et affectations/feuilles de temps.
- Tableau de bord Flutter avec indicateurs réels par organisation.
- Espace Gestion : clients, fournisseurs, entrepôts, matériaux, dépenses et personnel.
- Workforce : dossiers employés, affectations aux chantiers, feuilles de temps et validation.
- Comptabilité : plan de comptes, journal, posting RPC, balance, compte de résultat, bilan et trésorerie.
- Stocks : soldes, réceptions, sorties, ajustements, transferts.
- Achats : commandes multi-articles, soumission, approbation, réception en entrepôt.
- Ventes : devis multi-lignes, acceptation, conversion facture, émission et paiements.
- PDFs devis/factures.
- Documents : import vers buckets privés, accès signé, portail propriétaire pour documents partagés.
- Marketplace : annonces, recherche, demandes et réponses vendeurs.
- Bibliothèque technique : articles, références et favoris.
- Portail propriétaire : jalons, progression, rapports liés, observations et réponses.
- Notifications in-app et accusé de lecture.
- Workflow GitHub Actions Android présent sur `main`; tests de navigation et tests SQL ajoutés.

## Validation encore en attente

- Aucun run GitHub Actions visible; aucun APK artefact récupéré.
- Pas de flutter analyze / flutter test après les derniers changements; Flutter/Dart ne sont pas disponibles dans l'environnement courant.
- pgTAP ajouté mais pas exécuté en bloc; extension non installée.
- Pas de recette manuelle auth, invitations, portail propriétaire, comptabilité, ventes, achats, stocks et documents sur appareil réel.
- Paie, synchronisation hors ligne, signature Android et publication restent à faire.
- Notifications push : configuration Android Firebase/Gradle et dépendances Flutter ajoutées; permission demandée après connexion; affichage local des messages en premier plan; jetons stockés dans `user_push_tokens` avec RLS; Edge Function `send-push-notification` déployée. Les secrets du compte de service Firebase et le webhook `user_notifications` restent à configurer; iOS n'est pas encore enregistré auprès de Firebase.

## Reprise exacte

1. Activer/déclencher GitHub Actions et construire l'APK Android; corriger toute erreur de compilation.
2. Compléter grand livre détaillé, rapprochement et clôture.
3. Ajouter PDF rapports, upload/preview avancé et versionnage des documents.
4. Terminer RH, modération marketplace, analytics et administration.
5. FCM, hors ligne, recette Android/iOS/Web et publication.


## 3 décembre 2026 — partage public des devis et conversion en projet

- Ajout de liens de consultation de devis sans compte client : jeton aléatoire de 256 bits, empreinte SHA-256 stockée en base, expiration à 30 jours et accès contrôlé côté serveur.
- La page publique affiche un instantané du devis (professionnel, client, lignes, montants et conditions) et permet au client d'accepter, de refuser ou de demander une modification sans installer RENOVA.
- Les réponses sont enregistrées dans une transaction serveur : verrouillage du partage, contrôle de l'expiration, mise à jour de l'état du devis, notifications aux membres de l'organisation et journal d'audit.
- L'instantané, le jeton, le devis associé et le créateur sont protégés contre toute modification après création.
- Le professionnel peut copier le lien depuis l'espace Devis et le transmettre notamment par WhatsApp; l'espace commercial affiche ensuite les consultations et la réponse du client et permet de révoquer un lien encore actif.
- Un devis accepté peut être transformé en projet et chantier en reprenant le client et le budget du devis. La conversion est idempotente et vérifie les permissions projets/chantiers.
- Nouvelle identité visuelle : bleu architectural profond, or plus lumineux, accent émeraude, surfaces plus contrastées, typographie plus affirmée.
- Migration déployée sur Supabase et fonction Edge `quotation-share` active. Tests SQL de garde d'accès du RPC de réponse et présence du trigger d'immutabilité exécutés.
- CI Android : l'analyse Dart et les tests du run #198 sont en cours; APK non encore validé pour cette série de modifications.


## Devis BTP détaillé — extension du 3 décembre

- Le formulaire de devis capture désormais le nom et la nature du projet, sa localisation, la durée estimée, le périmètre technique, les postes chiffrés, les modalités de paiement, les exclusions, les hypothèses et les conditions de garantie/réception.
- Les champs structurés sont stockés dans `quotations` via une RPC qui n'autorise leur modification que sur un devis brouillon et pour un membre autorisé.
- Les PDF et la page publique du devis intègrent ces informations afin que le propriétaire comprenne le contenu, le calendrier et les limites de la proposition avant de répondre.
- Les migrations et la fonction Edge ont été appliquées/déployées. L'analyse Dart et les tests du run #203 sont passés; sa génération APK était encore en cours au dernier contrôle. La nouvelle extension du formulaire et du PDF attend son propre run CI.


## Tableau de bord par rôle — 3 décembre

- Ajout d'un bloc d'orientation selon le rôle d'organisation (direction, comptabilité, approvisionnement, supervision de chantier, ingénierie/gestion de projet, client).
- Les indicateurs financiers du tableau de bord ne sont plus chargés ni affichés pour les rôles sans la permission `finance.read`; la décision est vérifiée côté Supabase avant même de demander les factures et dépenses.
- Les rôles comptable, direction, approvisionnement et gestion de projet conservent les indicateurs financiers uniquement si la matrice de permissions le permet.


## Liaison du propriétaire au chantier — 3 décembre

- Ajout d'une action d'invitation depuis le portail du chantier pour le propriétaire.
- L'invitation est adressée à une adresse e-mail précise, expire après 7 jours et accorde un rôle propriétaire limité au chantier : documents et observations autorisés, finances désactivées par défaut.
- Après connexion ou création de son compte avec la même adresse, le propriétaire peut accepter l'invitation et son compte est associé au chantier via `site_members`.
- Le professionnel peut copier le lien et le transmettre par WhatsApp ou e-mail. Le propriétaire n'a toujours pas besoin de compte pour consulter le devis public; le compte est requis uniquement pour accéder au suivi privé du chantier.


## Accès aux modules par rôle — 3 décembre

- L'espace Gestion ne présente désormais que les modules pour lesquels le membre possède effectivement la permission correspondante dans son organisation.
- Les autorisations sont récupérées depuis la matrice Supabase à chaque changement d'organisation; les vérifications serveur restent en place lors de l'ouverture du module et les règles RLS continuent de protéger les données.
- Les modules publics/communs (marché BTP, bibliothèque technique, notifications) restent accessibles sans permission organisationnelle spécifique.


## Profils métiers et accès invités au chantier — 3 décembre

- Extension de la matrice des rôles aux architectes, maçons, artisans, entrepreneurs, techniciens et fournisseurs, en plus des rôles ingénieur, chef de chantier et gestionnaire de projet.
- Le formulaire d'invitation au chantier permet maintenant de choisir le rôle du destinataire.
- Un professionnel invité peut accéder au chantier qui lui a été attribué sans recevoir automatiquement un accès à toute l'organisation. Les droits sont limités au chantier et aux options documents, observations et finances.
- Les rôles ingénieur/architecte peuvent publier les rapports selon leur accès; les chefs de chantier, gestionnaires de projet et entrepreneurs peuvent gérer les opérations du chantier attribué. Les finances restent fermées par défaut.
- Les fonctions RLS et les contrôles site ont été ajustés; tests transactionnels avec rollback validant l'accès site-only, la permission documents/observations et le refus d'accès financier.


- Le test d'acceptation d'invitation a également révélé et corrigé une ambiguïté SQL dans le conflit de clé primaire de `accept_site_invitation`. Le test transactionnel couvre désormais la création, l'acceptation avec la bonne adresse e-mail et l'accès limité au chantier d'un architecte externe.


- La conversion d'un devis accepté crée maintenant un chantier en statut « planifié » (et non déjà actif), tout en transférant le périmètre technique, la durée, la localisation et les conditions du devis dans la fiche projet.


## Vérification multi-plateforme

- Ajout d'un workflow GitHub Actions distinct pour compiler Flutter Web en release et iOS en release non signé (sans certificat Apple).
- Les artefacts Web et iOS seront publiés séparément après compilation. Cette vérification prouve la compatibilité de compilation; la distribution iOS signée nécessitera ensuite les certificats et profils Apple du propriétaire du compte développeur.


- Les trois suites SQL transactionnelles `quotation_sharing.test.sql`, `quotation_details.test.sql` et `site_invited_roles.test.sql` ont été exécutées directement sur le projet Supabase; toutes ont terminé sans erreur et ont annulé leurs données de test.


## Révisions commerciales et édition des brouillons — 3 décembre

- Un devis brouillon peut être modifié avec ses postes, quantités, remises, taxes et conditions techniques.
- Chaque modification conserve un instantané immuable de la version précédente dans `quotation_revisions`.
- Depuis un devis envoyé, accepté, refusé ou expiré, le professionnel peut créer une nouvelle révision numérotée (R2, R3…), qui repart en brouillon et reprend les lignes et les conditions.
- La version précédente passe au statut « remplacée » et ses liens publics encore en attente sont révoqués; les anciennes réponses et instantanés restent conservés.
- Création et édition sont maintenant atomiques côté base; le calcul des remises est harmonisé entre devis, PDF et portail public.
- Tests transactionnels des révisions, snapshots, remises et montants exécutés avec rollback.


- Le verrouillage des réponses publiques et de la création des révisions utilise maintenant le même ordre (devis puis lien de partage), afin d'éviter les interblocages lors d'une réponse client simultanée à une révision.


- Le test d'atomicité vérifie aussi qu'une modification invalide (champ technique trop long) annule entièrement le changement de lignes, le recalcul et l'instantané intermédiaire : aucune mise à jour partielle n'est conservée.


- Le contrôle de catégorie professionnelle du profil Supabase a été étendu pour accepter aussi « technicien », en cohérence avec le nouveau choix proposé à l'inscription. Une mise à jour transactionnelle de profil a été testée puis annulée.


- L'invitation au chantier permet maintenant d'accorder explicitement l'accès aux finances. Cette option reste désactivée par défaut et doit être activée volontairement par le responsable du chantier.


## Renforcement des permissions RLS — 3 décembre

- Les devis, factures, paiements, dépenses et comptes comptables ne sont plus lisibles par le simple fait d'appartenir à une organisation : la permission `finance.read` est exigée.
- Les achats, stocks, fournisseurs, matériaux et entrepôts sont limités aux permissions d'inventaire.
- Les données RH et les abonnements d'organisation sont limités à leurs permissions dédiées.
- Les projets, clients, chantiers et documents utilisent des permissions fonctionnelles; les membres externes restent limités à leurs chantiers.
- Les documents confidentiels disposent d'une permission séparée `documents.confidential.read`; gérer des documents ne donne plus automatiquement accès aux pièces confidentielles.
- Tests RLS exécutés avec de vrais changements de rôle dans une transaction : un ingénieur ne lit pas les devis financiers, un comptable les lit; un technicien ne lit que les documents non confidentiels, tandis qu'un architecte autorisé voit les deux catégories.


- Le commutateur d'accès financier des invitations est maintenant réellement appliqué par RLS : il ouvre au propriétaire uniquement le budget du projet et les dépenses, devis, factures, lignes et paiements liés au chantier attribué. Désactivé, ces données restent invisibles. Le test couvre les deux états.


- Les chefs de chantier, gestionnaires de projet et entrepreneurs invités avec permission de gestion peuvent également inviter d'autres professionnels sur leur chantier, sans obtenir pour autant l'accès à toute l'organisation. Le test vérifie ce scénario après retrait de l'adhésion organisationnelle.


- Les invitations site-only sont protégées contre l'auto-invitation et l'élévation de privilèges : un chef de chantier externe peut inviter d'autres professionnels, mais ne peut ni s'accorder les finances, ni modifier son propre rôle via une invitation, ni remplacer les droits d'un membre déjà actif. Tests de non-escalade exécutés avec rollback.


- Une suite `role_read_policies.test.sql` couvre désormais les lectures croisées : ingénieur sans accès aux finances ni au stock, comptable avec accès financier, technicien sans accès aux documents confidentiels, approvisionneur avec accès inventaire.


- La conversion devis → facture conserve maintenant le détail des remises (montant brut, remise, taxes, total net) dans la facture et son PDF. Le RPC reste idempotent; un test transactionnel vérifie les montants et la relance sans doublon.


- Le portail propriétaire affiche désormais, uniquement lorsque l'accès financier a été accordé, le budget prévu, les dépenses enregistrées, le montant facturé, les paiements reçus, le reste à payer, le budget restant et les dernières dépenses.


- Les calculatrices BTP peuvent maintenant transférer leurs quantités positives directement dans un nouveau brouillon de devis. Chaque résultat devient un poste prérempli avec son unité et sa quantité; le professionnel complète les prix unitaires et les remises. Le calculateur de volume de béton est également relié à ce flux.


- Un test de parcours complet valide maintenant la chaîne devis détaillé → lien public → acceptation du client → facture avec remise → création idempotente du projet et du chantier planifié. Le test est exécuté dans une transaction annulée.


- La planification des tâches dispose maintenant d'une date de début et d'une échéance cohérente, ainsi que d'une vue chronologique de type Gantt simplifié, avec barres colorées selon l'état des tâches. La vue Liste reste disponible.


- Les actions de création et de mise à jour des tâches sont maintenant désactivées dans l'interface lorsque le membre n'a pas `sites.manage`. Le test SQL vérifie aussi qu'une date de début postérieure à l'échéance est rejetée.
\n\n## 4 décembre 2026 — lancement du périmètre directeur\n\n- Ajout de `docs/RENOVA_MASTER_EXECUTION_PLAN.md` comme référence globale des exigences et des phases.\n- Audit initial du dépôt : les modules existants comprennent notamment authentification, projets, calculatrices, documents, achats, ventes, comptabilité, stocks, main-d'œuvre, portail propriétaire, bibliothèque technique, notifications et appels d'offres.\n- Premier incrément ARCHITECT commité : moteur géométrique local de génération schématique, page de saisie/visualisation et tests unitaires.\n- La page ARCHITECT est reliée à la navigation mobile et latérale.\n- Cet incrément est volontairement qualifié de prototype schématique et ne doit pas être utilisé comme plan professionnel d'exécution.\n- CI déclenchée ; résultats Android/iOS à confirmer.\n- Le reste du périmètre du cahier des charges demeure à auditer et à implémenter phase par phase.\n\n\n- RENOVA LAB : premier laboratoire pédagogique local ajouté pour une poutre simplement appuyée sous charge uniformément répartie. Le moteur calcule les réactions, l'effort tranchant maximal, le moment maximal, l'inertie et la flèche élastique ; hypothèses et limites sont affichées dans l'écran. Tests unitaires ajoutés sur un cas numérique de référence et sur les entrées invalides.\n- Les espaces ARCHITECT et LAB sont maintenant accessibles depuis la navigation principale. Ces incréments restent des prototypes fonctionnels limités ; ils ne constituent pas encore les modules complets prévus au cahier des charges.\n

## Contrôle complémentaire — 4 décembre 2026

- Le laboratoire RENOVA LAB et le prototype RENOVA ARCHITECT sont ajoutés, mais leur périmètre reste limité et est documenté comme tel.
- Un défaut de navigation mobile a été identifié : les index des pages ARCHITECT/LAB ne correspondaient pas aux destinations réellement affichées sur téléphone.
- Correction : nouvel espace « Outils » accessible sur mobile et desktop, qui ouvre ARCHITECT et LAB.
- CI Android et iOS relancée sur le commit de correction ; ne déclarer la correction validée qu'après réussite des nouveaux workflows.
- Les modules de la feuille de route non encore implémentés restent à développer par phases ; ce dépôt ne doit pas être présenté comme ayant déjà livré tout le cahier des charges.
