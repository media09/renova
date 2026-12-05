# RENOVA — Cahier des charges directeur et plan d'exécution détaillé

**Version :** 1.0  
**Date :** 4 décembre 2026  
**Référence :** RENOVA-MASTER-SCOPE-001  
**Branche de référence :** `renova/mobile-finalization`  
**Plateforme prioritaire :** Flutter Android/iOS ; Web uniquement après stabilisation mobile  
**Backend existant :** Supabase (PostgreSQL, Auth, RLS, Storage, Realtime, Edge Functions)  
**Langue initiale :** français  
**Marché de lancement :** Cameroun, avec architecture extensible à l'Afrique francophone et à l'international  
**Principe économique :** aucune API payante obligatoire pour les fonctions cœur ; privilégier le calcul local, les bibliothèques open source auditées et les services déjà exploités par RENOVA.

---

## 1. Vision et objectifs

RENOVA doit évoluer d'une application de gestion BTP vers une plateforme intégrée qui accompagne l'ensemble du cycle de vie d'un projet de construction et le développement des compétences : apprendre, concevoir, calculer, estimer, planifier, construire, contrôler, documenter et collaborer.

La plateforme s'adresse à quatre grands publics :

1. **Professionnels indépendants :** ingénieurs, architectes, métreurs, techniciens, artisans, maçons, chefs de chantier et entrepreneurs.
2. **Entreprises :** bureaux d'études, entreprises de construction, cabinets d'architecture, fournisseurs et promoteurs.
3. **Enseignement :** professeurs, formateurs, écoles, universités et centres de formation.
4. **Apprenants :** étudiants et personnes en formation initiale ou continue.

### 1.1 Proposition de valeur

- Une application quotidienne pour organiser les opérations professionnelles.
- Un environnement d'apprentissage et d'évaluation utilisable en classe et à domicile.
- Des laboratoires de calcul et de simulation permettant de comprendre les phénomènes du BTP.
- Un outil de conception architecturale capable de générer et modifier des avant-projets.
- Une chaîne de données cohérente : plan → métrés → estimation → devis → projet → chantier → contrôle et réception.
- Un fonctionnement adapté aux réalités de connectivité, d'équipement et de coûts du Cameroun.

### 1.2 Résultats attendus

À terme, un utilisateur doit pouvoir :
- créer ou rejoindre une organisation, une école ou une classe ;
- créer un projet professionnel ou pédagogique ;
- produire un plan architectural préliminaire et l'éditer ;
- effectuer des calculs, exercices et simulations ;
- transformer les quantités vérifiées en postes de devis ;
- planifier les ressources et suivre les travaux ;
- documenter la qualité, la sécurité et les résultats ;
- partager les informations avec les personnes autorisées ;
- constituer un portfolio de compétences et de réalisations.

### 1.3 Ce que RENOVA ne prétend pas faire automatiquement

RENOVA ne doit jamais présenter un résultat automatisé comme une validation réglementaire ou une certification professionnelle. Les plans générés sont des propositions ou avant-projets tant qu'ils n'ont pas été vérifiés par les professionnels habilités. Les calculs structurels, fondations, installations électriques, plomberie, incendie, accessibilité et conformité locale doivent être couverts par des référentiels validés, des hypothèses explicites et une revue humaine appropriée.

---

## 2. Principes directeurs et exigences transversales

### 2.1 Mobile-first

- Android est la cible prioritaire de recette terrain ; iOS partage la base Flutter.
- Toutes les fonctions essentielles doivent être utilisables sur un écran de téléphone.
- Les interactions complexes disposent d'un mode tablette lorsque l'espace le permet.
- Le Web ne doit pas retarder la stabilisation et la qualité mobile.

### 2.2 Offline-first et faible consommation de données

- Les calculateurs, le laboratoire local, l'éditeur de plans et les brouillons doivent fonctionner sans réseau.
- Les formulaires de chantier et de travaux pratiques doivent accepter les enregistrements locaux.
- Synchronisation différée, reprise après interruption, compression d'images et chargement progressif.
- Les utilisateurs doivent distinguer clairement les données locales, synchronisées et en conflit.
- Les fonctions dépendant d'une donnée distante doivent afficher un état explicite plutôt qu'une erreur réseau générique.

### 2.3 Sécurité et confidentialité

- Toutes les tables exposées doivent être protégées par RLS.
- Les accès sont déterminés par rôle, organisation, classe, projet et chantier ; le rôle affiché dans le client ne constitue jamais une autorisation.
- Les données financières, RH, évaluations, documents confidentiels et portfolios privés ont des permissions distinctes.
- Les fichiers sensibles résident dans des buckets privés avec URL signées.
- Aucun secret `service_role`, clé privée ou identifiant de compte de service ne doit être embarqué dans Flutter.
- Les opérations comptables, validations, notes finales et changements de droits importants sont contrôlés côté serveur.
- Journal d'audit pour les actions sensibles.

### 2.4 Expérience et accessibilité

- Interface française cohérente, moderne, lisible et adaptée à des téléphones de capacités variées.
- États vides utiles, messages d'erreur actionnables, confirmations explicites et notifications soignées.
- Unités métriques, FCFA et formats configurables.
- Terminologie expliquée pour les étudiants et précise pour les professionnels.
- Les formulaires avancés utilisent des valeurs par défaut raisonnables sans masquer les hypothèses.

### 2.5 Architecture et qualité

- Domaines métier séparés, composants réutilisables, modèles versionnés.
- Calculs critiques isolés de l'interface et couverts par tests unitaires.
- Traitements lourds exécutés hors du thread UI lorsque nécessaire.
- Aucun nouveau package sans audit de licence, maintenance, compatibilité Flutter/Dart et sécurité.
- Chaque module dispose d'une définition « terminé » et de tests d'acceptation.

---

## 3. Cartographie fonctionnelle cible

RENOVA sera organisée autour de trois espaces principaux et d'un socle commun.

### 3.1 RENOVA PRO

Pour les ingénieurs, architectes, entreprises, métreurs, techniciens et chefs de chantier.

- Organisations, clients, fournisseurs, projets et chantiers.
- Gestion commerciale : appels d'offres, soumissions, devis, révisions, factures et paiements.
- Comptabilité, dépenses, achats, stocks et ressources humaines.
- RENOVA ARCHITECT et RENOVA PLAN INTELLIGENCE.
- RENOVA SITE INTELLIGENCE.
- Documents, rapports, qualité, sécurité et portail propriétaire.
- Bibliothèque technique et marché BTP.

### 3.2 RENOVA ACADEMY

Pour les écoles, professeurs, formateurs et étudiants.

- Établissements, départements, programmes, matières, classes et cohortes.
- Cours, leçons, ressources, travaux pratiques et devoirs.
- Exercices, quiz, examens chronométrés, corrections et notes.
- Gestion des groupes et projets interdisciplinaires.
- Suivi de progression, rapports pédagogiques et certificats internes.
- Portfolios de projets et compétences.
- Connexion contrôlée aux outils de calcul, ARCHITECT, LAB et SIMULATOR.

### 3.3 RENOVA LAB

Pour l'expérimentation, la compréhension et la simulation.

- Laboratoire de résistance des matériaux et structures.
- Laboratoire des matériaux et essais.
- Simulateur de chantier et scénarios de décision.
- Exercices guidés, hypothèses, résultats, graphiques et rapports.
- Mode enseignant pour préparer et projeter des démonstrations.
- Mode étudiant avec consignes, essais et soumission de résultats.

### 3.4 Socle partagé

- Authentification, profils et onboarding.
- Organisations, écoles, classes, équipes et invitations.
- Projets, fichiers, notifications, discussions et commentaires.
- Permissions et audit.
- Calculatrices BTP existantes.
- Devis, achats, stock, comptabilité et gestion.
- Synchronisation hors ligne.
- Bibliothèque technique.
- Portfolios, badges et certificats.

---

## 4. Cahier des charges détaillé par module

## 4.1 RENOVA ARCHITECT — Générateur et éditeur de plans

**Objectif :** permettre à un professionnel ou un étudiant de programmer un bâtiment, générer plusieurs propositions de distribution, les éditer précisément et exporter un dossier de présentation.

### Fonctionnalités

1. Assistant de création : type de bâtiment, usage, terrain, dimensions, forme, orientation, accès, limites, reculs et zones interdites.
2. Programme architectural : pièces, quantités, surfaces min/max/cibles, largeur minimale, relations de proximité ou séparation, zones publiques/privées/techniques.
3. Typologies : maisons, duplex, immeubles résidentiels, bureaux, commerces, établissements scolaires et bâtiments publics.
4. Génération locale de plusieurs variantes avec score explicable et liste des contraintes respectées/non respectées.
5. Éditeur 2D : murs, cloisons, pièces, portes, fenêtres, escaliers, colonnes, cotes, annotations, mobilier indicatif, calques et légendes.
6. Précision : saisie numérique des dimensions, grille, accrochage, alignement, déplacement, duplication, découpe et fusion.
7. Historique : undo/redo, autosave, versions, duplication de variantes et comparaison.
8. Niveaux : altitude, hauteur, liaison par escaliers et trémies ; génération multi-niveaux progressive.
9. Vérifications : chevauchements, accessibilité des pièces, murs non connectés, ouvertures orphelines, dimensions incohérentes et surfaces.
10. Exports : PDF coté et imprimable, PNG haute résolution, SVG ; DXF et IFC après validation technique.
11. Intégrations : transfert des surfaces et longueurs vers les métrés, quantités préliminaires vers devis et plans vers documents du projet.
12. Mode étudiant/enseignant : consigne de conception, remise d'une variante, commentaires et évaluation.

### Règles et limites

- Le noyau géométrique fonctionne localement, sans API externe.
- Les dimensions internes sont conservées dans une unité canonique (mètres) avec conversions d'affichage explicites.
- Le modèle est sémantique : murs, pièces et ouvertures sont des objets liés, pas une simple image.
- Les propositions sont qualifiées d'avant-projets ; le PDF comporte un avertissement de vérification professionnelle.
- Les normes ne sont jamais inventées. Les règles par juridiction sont documentées, sourcées, datées et configurables.
- Le moteur architectural initial ne dimensionne pas automatiquement la structure.

### Livrables

- Modèle JSON versionné.
- Bibliothèque géométrique Dart testée.
- Canvas 2D et éditeur tactile.
- Générateur V1 résidentiel.
- Bibliothèques de programmes pour bâtiments non résidentiels.
- Exports et connecteurs métrés/devis.

### Critères d'acceptation

- Une saisie identique avec la même graine produit le même résultat.
- Aucun candidat affiché ne viole une contrainte géométrique bloquante.
- Un programme impossible génère un diagnostic compréhensible.
- Les dimensions du PDF correspondent au modèle.
- Un plan sauvegardé hors ligne est restauré sans perte.
- Les modifications sont annulables et rétablissables.
- Les permissions empêchent l'accès aux plans d'une autre organisation.

## 4.2 RENOVA PLAN INTELLIGENCE — Lecture et exploitation des plans existants

**Objectif :** aider à consulter, annoter, mesurer et comparer les plans fournis par les clients ou bureaux d'études.

### Fonctionnalités

- Import PDF, PNG, JPG et formats vectoriels compatibles.
- Calibrage d'échelle à partir d'une cote connue.
- Mesures de longueurs, surfaces et périmètres.
- Annotations, repères, commentaires et zones.
- Calques d'annotations et export d'une copie annotée.
- Comparaison visuelle de deux versions.
- Extraction assistée de texte/dimensions lorsque faisable localement, toujours soumise à confirmation.
- Création de postes de métré à partir des mesures validées.
- Historique des versions et lien vers le projet.

### Limites

La reconnaissance automatique d'un plan raster peut se tromper. Toute mesure extraite doit être confirmée par l'utilisateur ; la source, l'échelle et les corrections sont conservées. Le module ne doit pas prétendre reconnaître parfaitement les symboles ou produire un métré certifié à partir d'une image.

## 4.3 RENOVA LAB — Laboratoire de génie civil

**Objectif :** rendre les notions techniques compréhensibles par l'expérimentation et fournir des outils de vérification pédagogique.

### Sous-modules

**A. Résistance des matériaux et structures**
- Poutres simples : appuis, charges ponctuelles et réparties.
- Réactions, effort tranchant, moment fléchissant et déformée.
- Comparaison de sections et matériaux.
- Poteaux et notions de stabilité dans les limites du modèle.
- Dalles et systèmes simples à introduire après validation des modèles.
- Graphiques, étapes de calcul, unités, formules et hypothèses.
- Scénarios modifiables et exercices.

**B. Géotechnique et fondations — pédagogique**
- Notions de portance, contraintes et profils de sol.
- Cas simplifiés d'étude et comparaison de paramètres.
- Avertissements sur les données géotechniques nécessaires et les limites du modèle.
- Pas de recommandation de fondation réelle sans étude de sol et validation professionnelle.

**C. Hydraulique et topographie — extensions**
- Débits et sections simples.
- Pentes, niveaux, profils et calculs topographiques usuels.
- Import/export de résultats vers les rapports de projet.

### Exigences pédagogiques

Chaque expérience affiche : données d'entrée, unités, hypothèses, formules, étapes, résultat, interprétation et limites. L'étudiant peut modifier une variable et voir son effet. Le professeur peut verrouiller les paramètres et projeter le scénario.

### Critères d'acceptation

- Les résultats sont comparés à des cas analytiques de référence.
- Tests sur unités, cas limites et erreurs de saisie.
- Les modèles simplifiés sont identifiés comme tels.
- Aucun résultat de simulation pédagogique n'est étiqueté « dimensionnement approuvé ».

## 4.4 RENOVA MATERIALS LAB — Laboratoire des matériaux

**Objectif :** enregistrer, analyser et enseigner les essais des matériaux de construction.

### Fonctionnalités

- Fiches matériaux : ciment, granulats, sable, acier, bois, blocs et produits.
- Formulations et dosages indicatifs du béton.
- Registre des éprouvettes : identifiant, date de confection, âge, dimensions, masse et observations.
- Enregistrement des essais de compression et calcul des contraintes.
- Granulométrie et courbes lorsque les données nécessaires sont saisies.
- Contrôles de consistance et autres essais à intégrer selon les équipements et normes disponibles.
- Comparaison des séries, graphiques et rapports PDF.
- Gestion des laboratoires, équipements, opérateurs et pièces jointes.
- Travaux pratiques distribués par un professeur et soumis par les étudiants.
- Traçabilité des méthodes, unités, équipements, dates et références normatives.

### Garde-fous

Les procédures et critères d'acceptation doivent référencer des normes précises et leurs éditions. Une fiche indicative ne remplace pas un protocole de laboratoire homologué. Les résultats bruts ne sont jamais modifiés sans trace.

## 4.5 RENOVA SIMULATOR — Simulateur de gestion de chantier

**Objectif :** enseigner et entraîner à la prise de décision dans un chantier virtuel sans engager de ressources réelles.

### Fonctionnalités

- Scénarios de chantier : maison, bâtiment collectif, école, petit ouvrage.
- Phasage et dépendances entre tâches.
- Budget initial, devis, achats, main-d'œuvre et équipements.
- Calendrier simulé jour par jour ou semaine par semaine.
- Événements : pluie, retard fournisseur, panne, variation de prix, absence, erreur de quantité et reprise qualité.
- Décisions de l'apprenant et conséquences simulées.
- Indicateurs : coût final, délai, qualité, sécurité, gaspillage et productivité.
- Débriefing expliquant les conséquences et les décisions alternatives.
- Mode professeur : créer scénario, paramètres, événements et grille de notation.
- Mode équipe : rôles répartis et décisions collectives.
- Classement privé ou défi de classe.

### Critères d'acceptation

- Un scénario est reproductible avec les mêmes paramètres et graine.
- Les règles de simulation sont visibles et documentées.
- Le score est explicable ; aucune note ne repose sur une formule opaque.
- Les scénarios et résultats sont conservés pour correction.

## 4.6 RENOVA ACADEMY — Plateforme d'apprentissage

**Objectif :** permettre aux enseignants de gérer des cours et aux étudiants d'apprendre, pratiquer et démontrer leurs compétences dans RENOVA.

### Gestion académique

- Établissements, départements, formations, niveaux, matières et périodes.
- Classes, groupes, enseignants, étudiants et invitations.
- Inscription par code ou invitation avec validation.
- Rôles : administrateur d'établissement, directeur, professeur, assistant, étudiant et observateur.
- Années académiques et archivage des cohortes.

### Contenus et cours

- Modules, chapitres, leçons, objectifs pédagogiques et prérequis.
- Texte, images, PDF, liens et vidéos référencées.
- Téléchargement hors ligne des ressources autorisées.
- Glossaire technique et fiches de révision.
- Bibliothèque de ressources partagées avec droits et attribution.

### Évaluations

- QCM, questions numériques, réponses courtes et devoirs documentaires.
- Exercices calculatoires avec tolérances et unités.
- Examens chronométrés, tentatives et règles de disponibilité.
- Correction automatique des questions déterministes.
- Correction manuelle et commentaires pour les travaux ouverts.
- Barèmes, notes, statistiques et export de résultats.
- Journal des changements de notes et publication contrôlée.

### Travaux pratiques et projets

- Consignes, échéances, fichiers et critères de notation.
- Remise individuelle ou en groupe.
- Intégration aux calculateurs, ARCHITECT, LAB et SIMULATOR.
- Commentaires privés professeur/étudiant.
- Historique des soumissions et révisions.
- Détection de retard et rappels.

### Critères d'acceptation

- Un étudiant ne consulte que ses classes et contenus autorisés.
- Un professeur ne modifie que les classes qui lui sont attribuées.
- Les notes non publiées restent privées.
- Une évaluation terminée conserve une trace des questions, réponses, barème et version.
- Les exports de notes sont réservés aux personnes autorisées.

## 4.7 RENOVA SITE INTELLIGENCE — Carnet et pilotage quotidien du chantier

**Objectif :** faire de RENOVA un outil ouvert chaque jour par les équipes terrain.

### Fonctionnalités

- Journal quotidien : météo saisie ou sélectionnée, équipes, tâches, matériel, quantités et événements.
- Photos et pièces jointes horodatées, avec légendes.
- Avancement par tâche, jalon et lot.
- Inspections qualité, non-conformités, réserves et actions correctives.
- Inspections sécurité, observations de risques et suivi des mesures.
- Demandes d'information, instructions et comptes rendus.
- Présences, temps de travail et affectations.
- Suivi des livraisons, consommations et mouvements de stock.
- Alertes de retard, dépassement, tâche bloquée ou contrôle manquant.
- Portail propriétaire avec informations explicitement partagées.
- Mode hors connexion et synchronisation différée.

### Critères d'acceptation

- Les rapports hors ligne ne sont pas perdus à la fermeture de l'application.
- Les photos restent associées à la bonne version du rapport.
- Les modifications sont attribuées à leur auteur.
- Les propriétaires n'accèdent qu'aux informations partagées et aux finances expressément autorisées.
- Les conflits de synchronisation sont présentés et résolus sans écrasement silencieux.

## 4.8 RENOVA KNOWLEDGE — Bibliothèque technique

**Objectif :** fournir une référence technique organisée et consultable.

### Fonctionnalités

- Formules avec définition des variables, unités, domaine d'application et exemple.
- Fiches pratiques par métier et spécialité.
- Guides de métré, devis, chantier, qualité et sécurité.
- Fiches matériaux et équipements.
- Glossaire français/anglais du BTP.
- Modèles de rapports, procès-verbaux, fiches de contrôle et documents.
- Références normatives avec organisme, numéro, édition, date, domaine et statut.
- Recherche, filtres, favoris et historique.
- Ressources téléchargeables hors ligne lorsque les droits le permettent.
- Contributions proposées par des professionnels, avec modération et validation éditoriale.

### Gouvernance

Ne pas publier de texte normatif protégé sans droits. Afficher les références et métadonnées ; les extraits reproduits doivent respecter les licences et droits d'auteur. Les contenus techniques doivent avoir un auteur, une date de révision et un statut de validation.

## 4.9 RENOVA CHALLENGE — Défis, concours et communauté

**Objectif :** encourager l'utilisation régulière et valoriser les compétences.

### Fonctionnalités

- Défis hebdomadaires ou mensuels : calcul, métré, conception, matériaux et gestion de chantier.
- Compétitions par étudiant, groupe, classe ou établissement.
- Soumission de résultats, plans, rapports ou fichiers.
- Barèmes publics et critères d'évaluation.
- Classements privés par classe et classements publics facultatifs.
- Badges et attestations de participation ou de réussite.
- Défis proposés par des entreprises et partenaires.
- Portfolio des réalisations sélectionnées.
- Modération, signalement et règles anti-triche.

### Garde-fous

Les badges attestent une activité ou une réussite à une évaluation interne, pas un diplôme d'État ni une habilitation professionnelle. Les classements publics nécessitent consentement et paramètres de confidentialité.

## 4.10 RENOVA MATERIALS & MARKETPLACE — Connexion aux fournisseurs et au marché

**Objectif :** rapprocher les projets des matériaux, fournisseurs et opportunités réelles.

- Catalogue de matériaux avec unités, spécifications, fournisseurs et prix indicatifs.
- Prix saisis par les fournisseurs ou organisations, date de mise à jour et zone géographique.
- Demandes de prix et comparaison d'offres.
- Disponibilité déclarée, délais et conditions de livraison.
- Historique des prix par organisation.
- Annonces de services, sous-traitance et opportunités professionnelles.
- Signalement, modération et réputation fondée sur des transactions vérifiables.

Les prix ne doivent jamais être présentés comme universels ou garantis. Leur origine, date, zone et devise sont visibles.

## 4.11 RENOVA CAREER & PORTFOLIO — Compétences et insertion professionnelle

**Objectif :** faire le lien entre formation et emploi.

- Profil professionnel ou étudiant avec consentement.
- Portfolio de projets, plans, rapports, simulations et travaux.
- Compétences déclarées et compétences évaluées dans RENOVA.
- Attestations de cours et badges internes vérifiables.
- CV technique exportable.
- Offres de stage, emploi et missions publiées par des organisations.
- Candidatures et suivi de statut.
- Partage du portfolio par lien contrôlé et révocable.

Aucune note ou donnée académique privée n'est communiquée à un recruteur sans autorisation explicite.

---

## 5. Parcours utilisateurs de référence

### 5.1 Ingénieur ou architecte indépendant

1. Crée son organisation et son projet.
2. Saisit le terrain et le programme architectural.
3. Génère des variantes avec ARCHITECT.
4. Vérifie et ajuste le plan.
5. Extrait les quantités préliminaires.
6. Contrôle les quantités et prépare un devis.
7. Soumet son offre au client.
8. Après acceptation, convertit le devis en projet et chantier.
9. Suit les travaux avec SITE INTELLIGENCE.
10. Archive les plans, rapports, validations et réception.

### 5.2 Chef de chantier

1. Ouvre le chantier affecté.
2. Consulte tâches, plans et consignes.
3. Enregistre équipes, matériel et travaux réalisés.
4. Ajoute photos, observations et incidents hors ligne.
5. Suit les livraisons et consommations.
6. Soumet le rapport quotidien.
7. Suit les actions correctives et validations.

### 5.3 Professeur

1. Crée ou rejoint un établissement.
2. Crée une classe et invite les étudiants.
3. Publie un cours et un exercice.
4. Lance une expérience LAB ou un scénario SIMULATOR.
5. Distribue un projet ARCHITECT par équipes.
6. Reçoit les soumissions et corrige.
7. Suit la progression et exporte les résultats.
8. Organise un défi intergroupes.

### 5.4 Étudiant

1. Rejoint sa classe.
2. Consulte les cours hors ligne.
3. Réalise les exercices et expériences.
4. Conçoit un plan dans ARCHITECT.
5. Travaille en groupe sur un projet.
6. Soumet son travail et reçoit des corrections.
7. Constitue son portfolio et participe aux challenges.

### 5.5 Entreprise

1. Configure organisation, métiers et permissions.
2. Gère clients, fournisseurs, matériaux et équipes.
3. Reçoit ou prépare des appels d'offres.
4. Produit les devis et suit les révisions.
5. Planifie les projets et chantiers.
6. Suit les coûts, stocks, achats, qualité et sécurité.
7. Partage les informations avec le client selon ses droits.
8. Produit les rapports et clôture le chantier.

---

## 6. Architecture technique cible

### 6.1 Application Flutter

Conserver une architecture par fonctionnalité et isoler les domaines :

- `lib/features/architect/`
- `lib/features/plan_intelligence/`
- `lib/features/lab/`
- `lib/features/materials_lab/`
- `lib/features/simulator/`
- `lib/features/academy/`
- `lib/features/site_intelligence/`
- `lib/features/knowledge/`
- `lib/features/challenge/`
- `lib/features/career/`

Chaque domaine comprend selon son besoin :
- `domain/models`, `domain/services`, `domain/validation`
- `data/repositories`, `data/local`, `data/remote`, `data/serialization`
- `presentation/pages`, `presentation/widgets`, `presentation/state`

Les noms sont indicatifs et seront adaptés à l'organisation réelle du dépôt avant création.

### 6.2 Backend Supabase

Réutiliser autant que possible les entités existantes : profils, organisations, membres, clients, projets, sites, tâches, documents, notifications, devis, factures, achats, matériaux, stocks et rapports.

N'ajouter des tables qu'après audit du schéma réel. Modèles logiques à prévoir :

- Académie : établissements, départements, programmes, matières, classes, inscriptions, cours, leçons, devoirs, évaluations, tentatives, réponses, notes, rubriques et soumissions.
- Architecture : designs, révisions, membres/partages si les permissions projet existantes ne suffisent pas, exports.
- LAB : scénarios, expériences, sessions, données d'essais, résultats et références de méthode.
- Simulateur : modèles de scénarios, événements, sessions, décisions et résultats.
- Chantier : journaux quotidiens, inspections, non-conformités, observations sécurité, actions correctives et médias.
- Knowledge : articles, catégories, sources, versions, favoris et validations éditoriales.
- Challenge : concours, défis, inscriptions, soumissions, évaluations, badges et classements.
- Career : portfolios, éléments de portfolio, compétences, attestations, offres et candidatures.

### 6.3 Stockage local et synchronisation

- Base locale adaptée à Flutter, à choisir après audit des dépendances et des besoins transactionnels.
- File d'opérations en attente avec identifiants idempotents.
- Révisions immuables pour plans, documents et travaux.
- Stratégie de conflit par domaine : fusion des champs simples lorsque sûr ; révision parallèle et résolution humaine pour plans, notes et documents.
- Upload reprenable des médias.
- Statuts explicites : local, en attente, synchronisé, conflit, échec réessayable.

### 6.4 Notifications

- Notifications in-app comme source fonctionnelle.
- Push FCM comme canal de livraison complémentaire, jamais comme unique stockage de l'événement.
- Préférences par utilisateur, classe, projet et type d'événement.
- Déduplication et journal d'envoi.
- Tests de permission, token, foreground, background et appareil réel.
- Notifications silencieuses ou regroupées pour éviter le bruit.

### 6.5 Pas d'API payante obligatoire

- Calculs et génération architecturale en Dart local.
- Canvas 2D avec outils Flutter natifs.
- PDF avec packages déjà présents si leurs versions et licences restent compatibles.
- 3D via solution Flutter/open source évaluée et validée ; pas de service cloud requis.
- Recherche locale dans les contenus téléchargés.
- Reconnaissance automatique de plans, IA, géocodage, cartographie ou stockage tiers payants : facultatifs seulement, avec solution de repli et consentement explicite.
- Aucun coût de service externe ne doit être requis pour créer, éditer, calculer ou consulter les données essentielles.

---

## 7. Modèle de permissions cible

Les rôles sont des profils de permission, pas des privilèges implicites. Une même personne peut être professeur dans une école et ingénieur dans une organisation.

| Profil | Accès typique |
|---|---|
| Administrateur RENOVA | Administration de plateforme strictement séparée des données privées |
| Administrateur établissement | Configuration de l'école, classes et membres |
| Professeur | Cours, classes assignées, devoirs, corrections et notes |
| Étudiant | Cours et travaux auxquels il est inscrit, ses notes publiées |
| Direction entreprise | Gestion selon permissions organisationnelles |
| Ingénieur / architecte | Projets, plans, calculs et chantiers autorisés |
| Chef de chantier | Opérations et rapports des chantiers affectés |
| Comptable | Finance selon permission dédiée |
| Approvisionneur | Achats, fournisseurs et stock selon permission |
| Client / propriétaire | Informations explicitement partagées sur son projet |
| Invité / sous-traitant | Accès limité au projet ou chantier affecté |

Exigences :
- RLS sur toutes les tables exposées.
- Tests négatifs inter-organisation, inter-classe et inter-projet.
- Séparation des permissions lecture, création, modification, publication, correction et administration.
- Contrôle serveur pour les notes, paiements, décisions et changements de rôle.
- Accès public uniquement aux ressources explicitement publiées.

---

## 8. Plan d'exécution détaillé et ordre de livraison

Le développement suit des portes de validation. Une phase ne passe pas en « terminée » parce que l'écran existe ou que le code compile : les tests, permissions, sauvegardes, cas d'erreur et parcours mobiles doivent réussir.

### Phase 0 — Audit et cadrage technique

**Travaux**
1. Relever l'état exact de la branche et le dernier commit.
2. Inventorier les fonctionnalités réellement implémentées, partielles, absentes et non testées.
3. Cartographier tables, RPC, Edge Functions, buckets, RLS et permissions.
4. Examiner navigation, design system, dépendances Flutter et architecture des repositories.
5. Définir les contrats de données partagés entre modules.
6. Identifier les migrations et tests manquants.
7. Établir un registre des risques, décisions et dépendances.

**Livrables**
- Matrice « existant / à compléter / nouveau ».
- Diagramme de dépendances.
- Plan de migration sans doublons.
- Baseline CI Android et tests backend.

**Porte de sortie**
- Aucun nouveau module ne duplique une table ou un parcours déjà présent sans justification.
- Build, analyse, tests et migrations de référence sont documentés.

### Phase 1 — Socle commun et fiabilité mobile

**Travaux**
1. Harmoniser navigation, états de chargement, erreurs et états vides.
2. Vérifier permissions par rôle et par ressource.
3. Mettre en place la couche locale et le mécanisme de synchronisation générique.
4. Ajouter gestion des conflits, reprise d'upload et journal de synchronisation.
5. Ajouter gestion des paramètres régionaux, unités et devises.
6. Renforcer accessibilité, performances et comportement sur appareils modestes.

**Livrables**
- Socle offline-first réutilisable.
- Composants communs et conventions de données.
- Tests de synchronisation et de sécurité.

**Porte de sortie**
- Un formulaire de référence peut être utilisé hors ligne, fermé, rouvert et synchronisé sans perte.
- Les tests RLS multi-tenant passent.

### Phase 2 — RENOVA ARCHITECT V1 : modèle, éditeur et génération résidentielle

**Ordre de réalisation**
1. Modèles géométriques et JSON versionné.
2. Tests de points, segments, polygones, surfaces, offsets et intersections.
3. Rendu 2D avec zoom, panoramique et grille.
4. Création/édition des murs et pièces.
5. Portes, fenêtres et liens aux murs hôtes.
6. Cotes, annotations, calques et propriétés numériques.
7. Sélection tactile, accrochage, alignement, déplacement et duplication.
8. Undo/redo, autosave, versions et restauration.
9. Assistant de programmation du terrain et du bâtiment.
10. Algorithme résidentiel : grille adaptative, graphe d'adjacence, solveur borné et classement des variantes.
11. Diagnostic de faisabilité et rapport des contraintes.
12. Export PDF/PNG/SVG.
13. Sauvegarde et partage contrôlé Supabase.

**Livrable de démonstration**
- Saisir un terrain rectangulaire.
- Choisir une maison et ses pièces.
- Générer plusieurs propositions.
- Ouvrir une proposition dans l'éditeur.
- Modifier une dimension avec précision.
- Annuler/rétablir.
- Sauvegarder hors ligne puis synchroniser.
- Exporter un plan PDF coté.

**Porte de sortie**
- Tests géométriques et génération réussis.
- Aucun chevauchement ou pièce inaccessible dans les candidats validés.
- Export conforme au modèle.
- Test sur appareil Android réel.

### Phase 3 — RENOVA ARCHITECT V2 et PLAN INTELLIGENCE

**Travaux**
1. Bibliothèques de programmes bureaux, commerces, écoles et bâtiments publics.
2. Génération par zones fonctionnelles.
3. Terrain polygonal et contraintes supplémentaires.
4. Multi-niveaux, escaliers et trémies.
5. Import PDF/image et calibrage d'échelle.
6. Mesures et annotations de plans existants.
7. Comparaison de révisions.
8. Extraction assistée avec confirmation manuelle.
9. Liaison des métrés validés au devis.

**Porte de sortie**
- Scénarios de chaque typologie couverts par jeux de tests.
- Les limites de génération sont affichées.
- Les mesures importées restent vérifiables et traçables.

### Phase 4 — RENOVA LAB et MATERIALS LAB

**Travaux**
1. Définir les modèles analytiques de référence et leurs sources.
2. Implémenter poutres simplement appuyées et cas pédagogiques de base.
3. Afficher formules, unités, diagrammes et interprétations.
4. Ajouter scénarios interactifs et exercices.
5. Ajouter fiches de matériaux et enregistrement des éprouvettes.
6. Calculer les contraintes d'essai et tracer les séries.
7. Ajouter les références normatives et méthodes de laboratoire.
8. Produire les rapports PDF.
9. Créer les modes enseignant et étudiant.

**Porte de sortie**
- Chaque formule est testée sur cas de référence.
- Un enseignant peut distribuer une expérience et recevoir les résultats.
- Les avertissements et hypothèses sont visibles.

### Phase 5 — RENOVA ACADEMY

**Travaux**
1. Établissements, départements, formations et classes.
2. Invitations, inscriptions et rôles.
3. Matières, cours, leçons et ressources.
4. Devoirs, échéances et soumissions.
5. Banque de questions et évaluations.
6. Tentatives, correction automatique et correction manuelle.
7. Notes, barèmes, publication et historique.
8. Groupes et projets interdisciplinaires.
9. Rapports de progression et exports.
10. Téléchargement hors ligne des cours autorisés.

**Porte de sortie**
- Parcours complet professeur → classe → exercice → soumission → correction → publication de note.
- Tests de confidentialité des notes et des classes réussis.

### Phase 6 — RENOVA SIMULATOR

**Travaux**
1. Définir le moteur de simulation à événements discrets et ses règles.
2. Créer scénarios, ressources, calendrier, budget et dépendances.
3. Implémenter événements et conséquences.
4. Ajouter décisions de l'apprenant et calcul des indicateurs.
5. Ajouter débriefing, score explicable et rejouabilité.
6. Ajouter éditeur de scénarios enseignant et sessions de groupe.

**Porte de sortie**
- Scénario déterministe, rejouable et vérifiable.
- Un professeur peut créer et corriger une simulation de classe.

### Phase 7 — RENOVA SITE INTELLIGENCE

**Travaux**
1. Journal quotidien et modèle de rapport.
2. Photos, pièces jointes, horodatage et versions.
3. Avancement tâches/jalons et ressources.
4. Inspections qualité, non-conformités et actions correctives.
5. Inspections sécurité et suivi des risques.
6. Demandes d'information et comptes rendus.
7. Synchronisation hors ligne et reprise des médias.
8. Alertes et notifications configurables.
9. Connexion aux portails propriétaire et entreprise.

**Porte de sortie**
- Rapport terrain complet sans réseau, puis synchronisé.
- Accès du client strictement limité aux éléments partagés.
- Tests de doublons, conflits et médias réussis.

### Phase 8 — KNOWLEDGE, CHALLENGE et CAREER

**Travaux**
1. Taxonomie et moteur de recherche de la bibliothèque.
2. Sources, versions, validation éditoriale et favoris.
3. Création des défis et barèmes.
4. Soumissions, corrections et classements.
5. Badges internes et attestations.
6. Portfolio et partage contrôlé.
7. Offres de stage/emploi et candidatures.
8. Modération, signalement et anti-abus.

**Porte de sortie**
- Un défi peut être publié, soumis, corrigé et archivé.
- Un portfolio est partageable sans exposer les données privées.

### Phase 9 — Intégration transversale, 3D et BIM

**Travaux**
1. Liaison ARCHITECT → métrés → devis → projet.
2. Liaison ACADEMY → LAB/SIMULATOR/ARCHITECT → soumissions.
3. Liaison SITE INTELLIGENCE → rapports, jalons, documents et notifications.
4. Visualisation 3D dérivée du modèle architectural 2D.
5. Coupes et vues simples.
6. Évaluation DXF.
7. Mapping IFC seulement après essais d'interopérabilité.
8. Exports de dossiers consolidés.

**Porte de sortie**
- Les données ne sont pas ressaisies inutilement entre modules.
- Les quantités transférées affichent méthodes, hypothèses et statut de vérification.
- Les imports/exports sont testés avec des outils tiers.

### Phase 10 — Recette générale et publication mobile

**Travaux**
1. Tests unitaires, widget, intégration, SQL/RLS et Edge Functions.
2. Tests de parcours complet par rôle.
3. Tests hors ligne, reprise, conflits et faible connectivité.
4. Tests sur plusieurs tailles d'écran et appareils Android.
5. Recette iOS avec configuration de signature appropriée.
6. Audit sécurité, permissions, stockage et dépendances.
7. Vérification des performances et consommation mémoire.
8. Vérification des sauvegardes, restauration et migrations.
9. Production des notes de version et guide utilisateur.
10. Build release signé et procédure de retour arrière.

**Porte de sortie**
- Aucun défaut bloquant ou critique connu.
- Analyse Flutter et tests automatisés réussis.
- RLS et tests de permissions réussis.
- APK installé et parcours critiques validés sur appareil réel.
- Les fonctions non encore livrées sont clairement identifiées ; aucune promesse de disponibilité anticipée.

---

## 9. Stratégie de tests et définition de « terminé »

Un module est terminé uniquement si toutes les conditions applicables sont satisfaites :

1. Parcours utilisateur complet, y compris erreurs et états vides.
2. Validation des entrées côté client et côté serveur.
3. Tests unitaires des règles métier et calculs.
4. Tests d'intégration avec Supabase.
5. Tests RLS positifs et négatifs.
6. Tests offline/reconnexion si le module doit fonctionner hors ligne.
7. Tests de fichiers, taille, format, permissions et reprise si pièces jointes.
8. Tests d'accessibilité et de performance mobile.
9. Tests de migration aller/retour ou procédure de restauration documentée.
10. Documentation et état réel du module mis à jour.
11. Build Android release réussi.
12. Recette sur appareil réel pour les parcours critiques.

### Niveaux de sévérité

- **Bloquant :** perte/corruption de données, fuite inter-tenant, calcul dangereux, impossibilité d'utiliser un parcours central.
- **Critique :** fonctionnalité majeure inutilisable ou résultat trompeur.
- **Majeur :** défaut avec contournement limité.
- **Mineur :** défaut visuel ou confort sans impact métier.

Aucun défaut bloquant ou critique ne peut être accepté pour la livraison.

---

## 10. Ordre de priorité produit

### Priorité P0 — Fondations indispensables
- Audit de l'existant et fiabilité mobile.
- Permissions, RLS et stockage.
- Offline-first et synchronisation.
- Contrats de données communs.

### Priorité P1 — Différenciation immédiate
- ARCHITECT : éditeur 2D et génération résidentielle.
- LAB : premiers exercices de structure.
- ACADEMY : classes, cours et devoirs.
- SITE INTELLIGENCE : journal quotidien et médias.

### Priorité P2 — Valeur métier et pédagogique élargie
- Materials Lab.
- Simulator.
- Plan Intelligence.
- Typologies architecturales non résidentielles.
- Intégrations devis/métrés.

### Priorité P3 — Écosystème et croissance
- Knowledge enrichi.
- Challenge.
- Career & Portfolio.
- 3D, DXF et IFC.
- Marketplace enrichie.

Les priorités ne signifient pas que les modules P2/P3 sont abandonnés ; elles définissent l'ordre de livraison afin de limiter les risques et de fournir des versions utilisables.

---

## 11. Indicateurs de réussite

Les indicateurs seront mesurés sans exposer les données privées :

- Utilisateurs actifs hebdomadaires par profil.
- Professeurs ayant créé une classe et distribué une activité.
- Étudiants ayant terminé un exercice ou un projet.
- Plans générés, modifiés et exportés.
- Taux de propositions architecturales validées par les contrôles automatiques.
- Rapports de chantier créés par semaine.
- Projets reliant métrés, devis et chantier.
- Taux de synchronisation réussie et conflits non résolus.
- Temps moyen d'ouverture des écrans essentiels.
- Taux de crash et erreurs de synchronisation.
- Participation aux défis et complétion des formations.

Les métriques doivent être agrégées et soumises aux paramètres de confidentialité. Elles ne doivent pas devenir un mécanisme de surveillance individuelle non annoncé.

---

## 12. Risques majeurs et mesures de réduction

| Risque | Mesure |
|---|---|
| Périmètre trop vaste | Livraisons par portes de validation, sans développer tout simultanément |
| Plans générés incorrects | Contraintes explicites, diagnostics, tests et revue professionnelle |
| Normes locales incomplètes | Sources datées, validation locale, aucune règle inventée |
| Calculs pédagogiques confondus avec dimensionnement | Étiquetage des modèles et limites visibles |
| Perte de données hors ligne | Autosave, journal d'opérations, versions et tests de reprise |
| Fuite entre écoles/entreprises | RLS, permissions séparées et tests négatifs |
| Dépendances open source non adaptées | Audit de licence, maintenance et compatibilité avant adoption |
| Performances sur téléphones modestes | Profilage, limites de complexité et calcul hors UI |
| Surcharge de notifications | Préférences, regroupement et déduplication |
| Contenus techniques erronés | Référent éditorial, sources, version et date de révision |

---

## 13. Gestion de projet et gouvernance du développement

### Règles de travail

- GitHub reste la source officielle du code et de la documentation.
- Toute évolution se fait sur la branche de travail convenue ; aucune modification directe non tracée.
- Chaque phase est découpée en tâches vérifiables et commits cohérents.
- Les migrations Supabase sont versionnées et appliquées après audit du schéma.
- Les tests sont ajoutés avec la fonctionnalité, pas reportés à la fin.
- Les secrets restent dans les paramètres sécurisés et Supabase Vault/Secrets.
- Les artefacts de build sont associés au commit exact.
- Les fonctionnalités non testées en conditions réelles sont marquées « recette utilisateur en attente ».

### Documents à maintenir

- Ce cahier des charges directeur.
- Matrice de traçabilité exigences → code → tests.
- Architecture et décisions techniques (ADR).
- Registre des migrations et permissions.
- Registre des risques.
- Journal de progression par phase.
- Guide utilisateur et notes de version.

### Traçabilité minimale

Chaque exigence doit avoir :
- un identifiant unique ;
- une description et un profil utilisateur ;
- une priorité ;
- ses dépendances ;
- un statut (à faire, en cours, implémenté, testé, accepté) ;
- les fichiers ou migrations associés ;
- les tests d'acceptation ;
- les limites connues.

---

## 14. Décisions techniques à confirmer pendant la Phase 0

Ces décisions ne doivent pas être prises à l'aveugle :

1. Base locale Flutter : choisir après vérification des dépendances et contraintes de migration.
2. Modèle d'établissement : décider si une organisation existante peut représenter une école ou si un type d'organisation spécifique est requis.
3. Moteur de rendu 3D : sélectionner après prototype sur Android réel.
4. Formats CAD : tester les bibliothèques et la compatibilité avant de promettre DXF/IFC.
5. Normes : établir un inventaire des références camerounaises applicables et des références internationales utilisées à titre complémentaire.
6. Reconnaissance de plans : définir les fonctions réalisables localement sans modèle payant et mesurer leur fiabilité.
7. Notifications : vérifier l'enregistrement réel des tokens et la livraison sur appareils Android/iOS.
8. Synchronisation : définir les règles de conflit propres aux plans, notes, documents et rapports.

---

## 15. Hors périmètre initial et options futures

À ne pas intégrer dans le premier cycle sans étude séparée :

- Génération d'un dossier d'exécution certifié sans validation humaine.
- Dimensionnement structurel complet multi-normes.
- Reconnaissance parfaite de tout plan scanné.
- Modélisation BIM complète équivalente à un logiciel de bureau professionnel.
- Calcul réglementaire automatique pour toutes les juridictions.
- IA générative distante payante comme dépendance obligatoire.
- Paiement, marketplace ou signature juridique dans les pays sans cadre et prestataires validés.

Ces éléments pourront faire l'objet de projets dédiés après preuve de valeur et validation technique.

---

## 16. Première feuille de route opérationnelle

Le premier cycle concret doit être exécuté dans cet ordre :

1. **Geler le périmètre et auditer l'existant** : produire la matrice complète des fonctionnalités présentes et de leur état réel.
2. **Stabiliser le socle mobile** : analyser les parcours, permissions, navigation, sauvegarde, offline et synchronisation.
3. **Livrer ARCHITECT éditeur 2D** : modèle, murs, pièces, ouvertures, cotes, historique, sauvegarde et PDF.
4. **Livrer ARCHITECT générateur résidentiel** : terrain, programme, variantes, contraintes et diagnostics.
5. **Connecter ARCHITECT aux métrés et devis** : uniquement après vérification humaine des quantités.
6. **Livrer le premier parcours ACADEMY** : établissement, classe, cours, devoir, soumission, correction et note.
7. **Livrer le premier parcours LAB** : poutre pédagogique interactive, formules, graphiques et exercice.
8. **Livrer le journal quotidien SITE INTELLIGENCE** : saisie hors ligne, photos, rapports et synchronisation.
9. **Étendre MATERIALS LAB et SIMULATOR**.
10. **Ajouter KNOWLEDGE, CHALLENGE et CAREER**.
11. **Étendre typologies architecturales, 3D et interopérabilité**.
12. **Effectuer la recette générale Android puis iOS**, corriger les défauts et publier les versions mobiles.

### Critère de réussite du premier cycle

Un étudiant doit pouvoir rejoindre une classe, apprendre une notion, effectuer un exercice LAB, générer un plan résidentiel simple et remettre son travail. Un professionnel doit pouvoir générer et modifier un avant-projet, vérifier les métrés, préparer un devis et relier le tout à un projet. Un chef de chantier doit pouvoir enregistrer une journée de travaux hors ligne puis synchroniser son rapport.

---

## 17. Conclusion

RENOVA doit être construite comme un écosystème cohérent et non comme une juxtaposition de mini-applications. Sa force doit venir de la circulation contrôlée des données entre apprentissage, conception, calcul, estimation, exécution et contrôle.

Le développement doit rester mobile-first, utilisable hors ligne, adapté au Cameroun, sécurisé par rôle et organisation, et indépendant de toute API payante pour ses fonctions fondamentales.

**Statut de ce document : cahier des charges et plan d'exécution approuvés comme référence de conception.** Cela ne signifie pas que les modules décrits sont déjà développés. Leur disponibilité sera déclarée uniquement après implémentation, tests automatisés, validation des permissions et recette mobile.
