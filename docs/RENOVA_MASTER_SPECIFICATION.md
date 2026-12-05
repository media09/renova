# RENOVA — Cahier des charges général des nouvelles fonctionnalités

**Version :** 1.0  
**Date :** 4 décembre 2026  
**Référence produit :** RENOVA mobile-first  
**Dépôt :** `media09/renova`  
**Branche de référence :** `renova/mobile-finalization`  
**Statut :** cahier des charges fonctionnel et technique — base de planification, non preuve d'implémentation

---

## 1. Vision du produit

RENOVA ambitionne de devenir une plateforme panafricaine de référence pour le bâtiment et les travaux publics (BTP), réunissant dans un même écosystème :

- les professionnels : ingénieurs, architectes, métreurs, conducteurs de travaux, chefs de chantier, artisans et entreprises ;
- les étudiants et apprenants des filières génie civil, bâtiment, travaux publics, architecture et disciplines connexes ;
- les enseignants, formateurs, établissements et centres de formation ;
- les maîtres d'ouvrage et clients qui suivent et valident leurs projets.

RENOVA ne doit pas être une simple collection de calculateurs ou une application de suivi de chantier. Elle doit accompagner le cycle complet : **apprendre → concevoir → calculer → chiffrer → planifier → construire → contrôler → documenter → progresser professionnellement**.

### 1.1 Promesse centrale

Une personne doit pouvoir utiliser RENOVA pour apprendre une notion technique, s'exercer, produire un livrable, collaborer avec d'autres métiers, puis réutiliser ses acquis dans un projet réel.

### 1.2 Principes directeurs

1. Mobile-first : Android et iOS sont prioritaires ; le Web vient après stabilisation du mobile.
2. Français comme langue complète de lancement ; architecture prête pour d'autres langues.
3. Réalité camerounaise et africaine : FCFA, unités métriques, fournisseurs et prix locaux configurables, connectivité parfois limitée.
4. Offline-first pour les opérations compatibles, avec synchronisation fiable.
5. Données partagées entre modules, sans ressaisie inutile.
6. Sécurité par organisation, projet, classe et rôle.
7. Aucune dépendance obligatoire à une API payante pour les fonctions cœur.
8. Transparence des calculs, hypothèses, sources, limites et versions.
9. Aucune présentation d'un résultat pédagogique ou automatique comme une validation professionnelle officielle.

---

## 2. Situation de référence et périmètre existant

L'inventaire du dépôt sur la branche de référence montre déjà les domaines suivants dans `lib/features` :

- authentication ;
- business ;
- calculators ;
- projects ;
- accounting ;
- documents ;
- inventory ;
- marketplace ;
- notifications ;
- owner_portal ;
- procurement ;
- sales ;
- technical_library ;
- tenders ;
- workforce.

Le projet dispose également d'un module d'appels d'offres/soumissions en cours d'intégration, de rapports de chantier avec médias et d'une conception technique dédiée à RENOVA ARCHITECT.

**Règle de réalisation :** les nouveaux modules doivent réutiliser ces fonctionnalités lorsque cela est pertinent. Il faut auditer les écrans, services, tables, politiques RLS, permissions et tests avant de déclarer une fonction existante complète. La présence d'un dossier ou d'un écran ne prouve pas que tout le parcours est terminé.

### 2.1 Fonctions existantes à préserver et connecter

- comptes, authentification et organisations ;
- projets et chantiers ;
- calculatrices ;
- documents et bibliothèque technique ;
- comptabilité, ventes, achats et stocks ;
- main-d'œuvre et affectations ;
- portail propriétaire/client ;
- notifications ;
- appels d'offres et soumissions ;
- rapports, photos et historique de chantier.

Les nouvelles fonctionnalités ne doivent pas casser les parcours actuels, les permissions, les données ni le design mobile existant.

---

## 3. Utilisateurs, rôles et droits

### 3.1 Profils principaux

| Profil | Besoins dominants |
|---|---|
| Étudiant | Apprendre, s'exercer, rendre des devoirs, bâtir un portfolio |
| Enseignant / formateur | Créer des classes, préparer des cours, donner et corriger des exercices |
| Établissement | Gérer enseignants, classes, inscriptions, résultats et activités |
| Ingénieur | Calculs, vérifications, conception, rapports et suivi technique |
| Architecte | Programme, plans, variantes, annotations et coordination |
| Métreur / économiste | Métrés, quantités, DQE, estimations et comparaison |
| Conducteur / chef de chantier | Planning, équipes, journal, qualité, sécurité et avancement |
| Entreprise | Projets, offres, ressources, coûts, stocks, clients et performance |
| Maître d'ouvrage / client | Suivre les étapes, consulter les documents et valider les décisions autorisées |
| Administrateur RENOVA | Modération, support, configuration et gouvernance de la plateforme |

### 3.2 Règles d'accès

- Un utilisateur peut avoir plusieurs rôles dans des contextes différents.
- Les droits sont attribués au niveau pertinent : plateforme, organisation, projet, classe ou défi.
- Un étudiant ne peut pas accéder aux réponses ou notes privées avant publication.
- Un enseignant ne voit que les classes et travaux auxquels il est affecté.
- Un client ne voit que les informations qui lui sont explicitement partagées.
- Un collaborateur d'entreprise n'accède qu'aux projets autorisés.
- Les opérations sensibles sont journalisées.
- Les rôles ne doivent jamais être déterminés à partir de simples métadonnées client non fiables.

---

## 4. Architecture fonctionnelle globale

RENOVA est organisée en trois espaces complémentaires, reposant sur un même compte et un socle de données partagé.

### 4.1 RENOVA PRO

Espace de travail des ingénieurs, architectes, entreprises, métreurs et équipes de chantier.

Modules :
- RENOVA ARCHITECT ;
- RENOVA PLAN INTELLIGENCE ;
- RENOVA SITE INTELLIGENCE ;
- RENOVA MATERIALS LAB ;
- calculs et outils de conception ;
- gestion des projets, devis, soumissions, achats, stocks, comptabilité et documents ;
- RENOVA KNOWLEDGE.

### 4.2 RENOVA ACADEMY

Espace pédagogique des étudiants, enseignants, écoles et centres de formation.

Modules :
- classes et cours ;
- exercices, devoirs et examens ;
- travaux pratiques et laboratoires ;
- projets collaboratifs ;
- progression et résultats ;
- portfolio de compétences ;
- RENOVA CHALLENGE ;
- bibliothèque pédagogique RENOVA KNOWLEDGE.

### 4.3 RENOVA LAB

Environnement de pratique et d'expérimentation.

Modules :
- simulations de structures à vocation pédagogique ;
- simulateur de chantier ;
- laboratoire de matériaux ;
- exercices guidés ;
- scénarios et défis ;
- visualisations techniques.

Les espaces partagent les projets, les documents, les compétences, les identités et les notifications selon les droits de chaque utilisateur.

---

# 5. Spécifications des nouveaux modules

## 5.1 RENOVA ARCHITECT — Générateur et éditeur de plans

**Objectif :** permettre de préparer un programme architectural, générer plusieurs propositions de distribution, modifier les plans et produire des documents préliminaires.

### Fonctionnalités attendues

**A. Assistant de création**
- Choix de la typologie : maison, villa, duplex, immeuble résidentiel, commerce, bureaux, école, établissement de santé simple, équipement public et autres typologies configurables.
- Définition du terrain : longueur, largeur ou polygone, orientation, accès, limites, zones interdites et reculs saisis.
- Nombre de niveaux et informations générales du projet.
- Programme des locaux : type, nombre, surface cible/minimale/maximale, largeur indicative et relations.
- Préférences : proximité, séparation, intimité, circulation, lumière et ventilation souhaitées.
- Bibliothèques de programmes modifiables selon le type de bâtiment.

**B. Génération automatique**
- Vérification préalable de la faisabilité géométrique.
- Génération de plusieurs variantes.
- Attribution des locaux dans l'enveloppe constructible.
- Création des murs, pièces, ouvertures et circulations indicatives.
- Comparaison des variantes par critères expliqués.
- Rapport des contraintes satisfaites, avertissements et hypothèses.
- Explication des demandes impossibles ou contradictoires.

**C. Éditeur 2D**
- Murs, cloisons, pièces, portes, fenêtres, escaliers, trémies et mobilier indicatif.
- Sélection, déplacement, duplication, suppression, alignement et accrochage.
- Saisie numérique exacte des dimensions.
- Cotations, surfaces, annotations, légendes et hachures.
- Calques, verrouillage et visibilité.
- Zoom, panoramique, sélection tactile et panneau de propriétés.
- Annuler/rétablir, autosauvegarde et historique de versions.

**D. Niveaux et visualisation**
- Modèle multi-niveaux.
- Coordination indicative des escaliers et trémies.
- Aperçu 3D dérivé du même modèle après stabilisation de la 2D.
- Coupes et élévations simplifiées dans une phase ultérieure.

**E. Exports et intégrations**
- PDF coté et imprimable, PNG et SVG.
- DXF après validation des unités et calques.
- IFC seulement après implémentation et tests BIM sérieux.
- Envoi des surfaces, longueurs et ouvertures vers les métrés.
- Proposition de postes de devis et quantités préliminaires.
- Association aux documents et projets RENOVA.

### Limites et sécurité
Le résultat est un avant-projet ou une proposition de distribution. Le module ne certifie pas automatiquement les normes, la stabilité, les fondations, les installations, l'accessibilité ni la sécurité incendie. Les règles applicables doivent être sourcées, datées et validées localement. Une validation par les professionnels habilités est requise avant exécution.

### Critères d'acceptation
- Les pièces ne se chevauchent pas et leurs surfaces correspondent au modèle.
- Les ouvertures sont rattachées à des murs.
- Les espaces sont accessibles selon les relations définies ou le système explique l'anomalie.
- Les contraintes bloquantes ne sont pas masquées par un score.
- Même entrée et même graine produisent un résultat reproductible.
- Le plan peut être modifié, sauvegardé hors ligne, rouvert et exporté sans altération.

Référence technique détaillée : `docs/RENOVA_ARCHITECT_TECHNICAL_DESIGN.md`.

---

## 5.2 RENOVA PLAN INTELLIGENCE — Lecture, annotation et exploitation des plans

**Objectif :** transformer les plans importés en supports de travail exploitables par les professionnels et les étudiants.

### Fonctionnalités attendues
- Import de PDF et images de plans.
- Calibration d'échelle à partir d'une cote connue.
- Mesures de longueurs, surfaces et périmètres.
- Annotations, repères, commentaires et calques.
- Comparaison de deux versions et mise en évidence des changements.
- Repérage manuel des pièces, ouvertures, murs et zones.
- Extraction assistée de textes/cotes lorsque la qualité du document le permet.
- Contrôle de cohérence entre dimensions extraites et dimensions mesurées.
- Préparation de quantités préliminaires et transfert vers le métré.
- Export annoté et historique.

### Exigences
- Toute extraction automatique doit être vérifiable et corrigible.
- Le système doit afficher le niveau de confiance ou signaler les éléments non détectés.
- Une mesure issue d'une image non calibrée ne doit pas être présentée comme exacte.
- Aucun service OCR ou IA payant ne doit être obligatoire ; utiliser des bibliothèques locales ou un traitement manuel assisté.

### Critères d'acceptation
- L'utilisateur calibre le plan avec une dimension connue.
- Les mesures sont cohérentes avec l'échelle.
- Les annotations restent attachées à la bonne version.
- La comparaison de versions identifie les changements sans modifier les originaux.

---

## 5.3 RENOVA LAB — Laboratoire de génie civil et simulations techniques

**Objectif :** fournir un environnement interactif pour comprendre, tester et comparer des phénomènes de génie civil.

### Domaines pédagogiques
- Résistance des matériaux.
- Statique et mécanique.
- Poutres, poteaux et portiques simples.
- Réactions d'appuis.
- Efforts normaux, tranchants et moments fléchissants.
- Déformées et diagrammes.
- Notions de charges et combinaisons pédagogiques.
- Initiation aux fondations et éléments en béton armé, dans les limites d'un modèle validé.
- Comparaison qualitative de matériaux et sections.

### Expérience
- Choix d'un modèle de structure.
- Saisie des dimensions, appuis, charges et propriétés de matériaux.
- Visualisation du modèle et des résultats.
- Modification d'un paramètre avec mise à jour des résultats.
- Affichage des équations, unités et étapes de calcul.
- Exercices guidés et scénarios de difficulté progressive.
- Export d'une fiche de résultat.

### Exigences scientifiques
- Chaque solveur possède une documentation de ses hypothèses et de son domaine de validité.
- Les unités sont explicites et cohérentes.
- Les résultats sont vérifiés par des cas de référence indépendants.
- Les limites et simplifications sont visibles.
- Aucun résultat pédagogique ne constitue une note de calcul d'exécution sans validation professionnelle et normative.

### Critères d'acceptation
- Cas de référence avec résultats attendus documentés.
- Tests automatisés sur les cas simples et limites.
- Résultats reproductibles et traçables.
- Aucun affichage de résultat si les données sont invalides ou hors domaine.

---

## 5.4 RENOVA SIMULATOR — Simulateur de gestion de chantier

**Objectif :** apprendre et entraîner la prise de décision dans un chantier virtuel, sans engager de fonds réels.

### Fonctionnalités
- Scénarios de construction par typologie et niveau de difficulté.
- Terrain, plans simplifiés, tâches et calendrier initial.
- Affectation des équipes, matériels et ressources.
- Approvisionnement et consommation des matériaux.
- Budget prévisionnel et dépenses simulées.
- Événements : retard de livraison, météo, panne, absence, variation de prix et imprévu.
- Décisions de l'apprenant et conséquences simulées.
- Suivi du délai, coût, qualité, sécurité et productivité.
- Comparaison du résultat avec le scénario optimal ou les objectifs.
- Débriefing expliquant les décisions et leurs conséquences.
- Mode enseignant pour créer un scénario et comparer les groupes.

### Règles
- Environnement totalement séparé des comptes, stocks et finances réels.
- Données de simulation clairement marquées comme fictives.
- Scénarios paramétrables et versionnés.
- Possibilité de rejouer et comparer les décisions.

### Critères d'acceptation
- Une session peut être commencée, sauvegardée, reprise et terminée.
- Les décisions modifient les indicateurs de manière cohérente.
- Les données simulées ne créent jamais de transactions réelles.
- Un enseignant peut consulter les résultats des participants autorisés.

---

## 5.5 RENOVA ACADEMY — Plateforme d'apprentissage du BTP

**Objectif :** faire de RENOVA un outil régulier d'apprentissage, d'enseignement et d'évaluation.

### Gestion des établissements et classes
- Création d'un espace établissement ou centre de formation.
- Gestion des enseignants, étudiants, filières, niveaux, classes et groupes.
- Invitations par code, lien ou validation administrative.
- Affectation des enseignants aux classes.
- Calendrier et annonces.

### Cours et ressources
- Cours structurés par matière, niveau et chapitre.
- Texte, images, documents PDF et vidéos hébergées ou liens externes.
- Supports téléchargeables pour consultation hors ligne.
- Glossaire et fiches de révision.
- Références et bibliographie.
- Suivi de lecture et progression.

### Devoirs, travaux pratiques et examens
- Création de devoirs avec consignes, échéances et pièces jointes.
- Questions à choix multiples, réponses numériques, réponses rédigées et dépôts de fichiers.
- Exercices de calcul avec unités et tolérances définies par l'enseignant.
- Examens chronométrés avec règles annoncées.
- Remise individuelle ou en groupe.
- Correction automatique des questions objectives.
- Correction manuelle, commentaires et barème pour les productions complexes.
- Publication différée des notes et corrigés.

### Suivi pédagogique
- Notes, moyennes selon règles paramétrées et progression.
- Rapports individuels et de classe.
- Identification des notions à retravailler.
- Historique des tentatives.
- Attestations de participation ou de réussite selon critères définis.

### Projets collaboratifs
- Projet pédagogique commun à plusieurs métiers.
- Rôles attribués aux étudiants.
- Livrables : plan, métré, devis, planning, rapport et présentation.
- Journal des contributions et versions.
- Évaluation par l'enseignant et éventuellement évaluation croisée.

### Critères d'acceptation
- Un enseignant crée une classe, invite des étudiants, publie un cours et un devoir.
- L'étudiant consulte, télécharge, remet son travail et reçoit un retour.
- Les permissions empêchent l'accès aux travaux privés des autres étudiants.
- L'enseignant peut exporter les résultats.
- Les cours téléchargés restent accessibles hors connexion selon les droits de licence.

---

## 5.6 RENOVA MATERIALS LAB — Laboratoire des matériaux

**Objectif :** accompagner les travaux pratiques, le contrôle qualité et la traçabilité des matériaux.

### Fonctionnalités
- Fiches de matériaux : ciment, granulats, sable, acier, bois, blocs, briques et autres matériaux configurables.
- Enregistrement des fournisseurs, lots, provenance et dates.
- Formulations et dosages indicatifs de béton.
- Enregistrement des essais et échantillons.
- Essais de granulométrie, consistance/ouvrabilité et résistance à la compression selon protocoles documentés.
- Gestion des éprouvettes, dates de confection et d'essai.
- Calculs et graphiques de résultats.
- Comparaison entre lots, formulations et âges.
- Photos, documents, signatures et commentaires.
- Rapports PDF et export des résultats.
- Mode travaux pratiques pour une classe.

### Exigences
- Protocoles, normes et éditions doivent être explicitement indiqués.
- Les valeurs limites doivent provenir d'une source validée et datée.
- L'application ne doit pas inventer de seuils réglementaires.
- Les résultats de laboratoire doivent conserver l'auteur, l'appareil, la méthode et les conditions d'essai.

### Critères d'acceptation
- Création et suivi complet d'un échantillon.
- Calculs vérifiés sur des jeux de données de référence.
- Rapport exporté avec protocole et unités.
- Historique inaltérable des résultats publiés.

---

## 5.7 RENOVA SITE INTELLIGENCE — Carnet et intelligence de chantier

**Objectif :** devenir l'espace de travail quotidien du conducteur de travaux et du chef de chantier.

### Journal quotidien
- Date, chantier, météo saisie ou relevée si disponible.
- Équipes présentes et heures travaillées.
- Tâches exécutées et quantités.
- Matériels utilisés et incidents.
- Livraisons et matériaux consommés.
- Photos et commentaires.
- Observations, décisions et signatures.

### Planification et avancement
- Planning des tâches, dépendances et responsables.
- Avancement prévu/réel.
- Jalons, retards et tâches bloquées.
- Affectation des ressources.
- Alertes et notifications paramétrables.
- Historique des modifications.

### Qualité et sécurité
- Inspections et checklists.
- Non-conformités, réserves et actions correctives.
- Incidents et presque-accidents.
- Contrôles avant travaux et points d'arrêt.
- Photos, responsables, échéances et clôture.
- Registre des risques et mesures préventives.

### Collaboration et rapports
- Demandes d'information (RFI) et réponses.
- Comptes rendus de réunion.
- Instructions et décisions.
- Rapports périodiques PDF.
- Partage contrôlé avec le client.
- Fonctionnement hors ligne et synchronisation différée.

### Intelligence opérationnelle
- Indicateurs de retard, consommation, avancement et budget.
- Détection de données manquantes ou d'écarts simples.
- Alertes explicables, jamais décisions automatiques non vérifiées.
- Comparaison entre chantiers selon les droits.

### Critères d'acceptation
- Un rapport peut être créé hors ligne avec photos et tâches.
- La synchronisation ne crée pas de doublons.
- Les modifications et auteurs sont historisés.
- Les clients ne voient que les données autorisées.
- Les alertes sont déclenchées par des événements vérifiables.

---

## 5.8 RENOVA KNOWLEDGE — Bibliothèque technique et référentiel

**Objectif :** fournir un point d'accès fiable aux connaissances techniques utilisées au quotidien.

### Contenu
- Formules de génie civil avec unités, variables et exemples.
- Fiches de matériaux et équipements.
- Guides de métré et de devis.
- Glossaire français-anglais du BTP.
- Modèles de rapports, procès-verbaux, fiches de contrôle et documents de chantier.
- Guides pédagogiques et exercices.
- Références réglementaires, normes et guides techniques.

### Organisation et recherche
- Catégories, mots-clés, niveau, métier et discipline.
- Recherche plein texte et filtres.
- Favoris, historique et collections personnelles.
- Téléchargement hors ligne.
- Liens entre une formule, un calculateur, un cours et un projet.

### Gouvernance du contenu
- Source, auteur, date de publication et date de révision.
- Édition/version des normes.
- Statut : brouillon, vérifié, obsolète ou archivé.
- Relecture par un responsable technique.
- Signalement d'erreur et suivi de correction.
- Respect des droits d'auteur : ne pas republier des normes protégées sans licence.

### Critères d'acceptation
- Chaque contenu technique affiche provenance et date.
- Les contenus obsolètes sont signalés.
- La recherche renvoie des résultats pertinents.
- Les contenus favoris restent disponibles hors ligne si téléchargés.

---

## 5.9 RENOVA CHALLENGE — Défis et compétitions

**Objectif :** développer une communauté active et encourager la pratique, la progression et l'émulation.

### Fonctionnalités
- Défis hebdomadaires ou mensuels par discipline.
- Exercices de calcul, métré, lecture de plan, matériaux et gestion de chantier.
- Concours individuels ou par équipe/établissement.
- Soumission de réponses, documents et projets.
- Barèmes et critères de jugement publiés avant participation.
- Classements par défi, discipline, établissement et période.
- Badges et historique des réalisations.
- Portfolio des projets et résultats.
- Défis sponsorisés par des entreprises, avec règles de transparence.
- Modération, signalement et prévention de la triche.

### Évaluation
- Correction automatique pour les réponses objectivement vérifiables.
- Jury ou enseignants pour les plans, projets et réponses ouvertes.
- Critères, pondérations et commentaires visibles.
- Gestion des contestations et corrections.

### Critères d'acceptation
- Création, inscription, soumission, évaluation et publication des résultats.
- Aucun classement ne change sans trace d'audit.
- Les règles et dates limites sont affichées.
- Les données personnelles des mineurs ou étudiants sont protégées selon les règles applicables.

---

## 5.10 RENOVA INTELLIGENCE — Couche transversale d'assistance

**Objectif :** relier les modules et aider l'utilisateur à trouver les prochaines actions utiles.

RENOVA INTELLIGENCE n'est pas un chatbot obligatoire ni une dépendance à une API d'IA payante. C'est d'abord une couche de navigation, de règles métier, de recherche et d'alertes explicables.

### Fonctions
- Recherche transversale dans les projets, documents, cours, formules et connaissances accessibles.
- Suggestions d'actions fondées sur les données réelles : tâche en retard, rapport manquant, devoir à rendre, révision de document.
- Liens contextuels entre calculateur, plan, métré, devis, chantier et cours.
- Rappels et notifications selon préférences.
- Tableaux de bord adaptés au rôle.
- Explication de la provenance des indicateurs.

### Garde-fous
- Une suggestion n'effectue pas une action sensible sans confirmation.
- Aucune donnée d'une organisation n'est révélée à une autre.
- Les recommandations sont justifiables et désactivables.
- L'IA générative, si elle est envisagée plus tard, est facultative, soumise à consentement, budget, sécurité et évaluation ; aucune fonction essentielle ne doit en dépendre.

---

## 6. Parcours transversaux à réaliser

### 6.1 De l'école au chantier
Un enseignant crée un projet pédagogique. Les étudiants conçoivent un plan dans ARCHITECT, exploitent les plans dans PLAN INTELLIGENCE, réalisent les calculs dans LAB, établissent un métré et un devis, puis organisent les travaux dans SIMULATOR. Les livrables sont évalués dans ACADEMY et peuvent alimenter leur portfolio.

### 6.2 De l'avant-projet au devis
Un professionnel crée un plan, valide ses dimensions, extrait des quantités préliminaires, les vérifie, puis les transfère vers le module de devis. Les hypothèses de calcul restent visibles.

### 6.3 Du devis au chantier
Une soumission acceptée peut être reliée à un projet et à un chantier. Les tâches, achats, équipes, rapports, photos, validations client et documents partagent un même identifiant de projet.

### 6.4 Du chantier au contrôle qualité
Les matériaux reçus sont associés à des lots. Les essais sont enregistrés dans MATERIALS LAB. Les non-conformités peuvent créer des actions correctives dans SITE INTELLIGENCE.

### 6.5 De l'étudiant à l'employabilité
Les cours, défis, travaux pratiques et projets évalués alimentent un portfolio contrôlé par l'étudiant. Le partage avec un employeur requiert son autorisation.

---

## 7. Exigences communes de conception et d'expérience utilisateur

- Interface premium, claire, moderne et cohérente avec l'identité visuelle actuelle de RENOVA.
- Navigation mobile adaptée aux usages réels, sans réduire les fonctions importantes à des écrans Web miniaturisés.
- Parcours simples pour les utilisateurs novices et outils avancés pour les professionnels.
- Messages de succès, erreur, avertissement et progression en français, explicites et visuellement soignés.
- États de chargement, vide, hors ligne, erreur et synchronisation conçus pour chaque écran.
- Accessibilité : tailles de texte adaptables, contrastes, labels et zones tactiles suffisantes.
- Formats, dates, nombres, unités et devises configurables ; FCFA disponible par défaut pour le contexte camerounais.
- Images compressées, chargement différé et cache local.
- Pas de contenu fictif présenté comme une donnée réelle.
- Les tableaux et graphiques doivent permettre de retrouver les valeurs sources.

---

## 8. Exigences techniques transversales

### 8.1 Architecture
- Flutter Android/iOS prioritaire.
- Réutilisation de l'architecture de fonctionnalités existante.
- Modules isolés avec contrats d'intégration explicites.
- Logique métier testable indépendamment des widgets.
- Calculs lourds exécutés hors du thread UI lorsque nécessaire.
- Web seulement après stabilisation et validation mobile.

### 8.2 Backend et données
- Supabase/PostgreSQL comme backend existant.
- Réutiliser les tables et permissions déjà présentes.
- Modéliser classes, cours, soumissions, défis, plans et simulations sans duplication inutile.
- RLS sur toutes les tables exposées.
- Stockage privé pour les documents confidentiels et URL signées.
- Révisions et journaux pour les objets importants.
- Migrations idempotentes et réversibles lorsque possible.
- Aucune clé service_role dans l'application mobile.

### 8.3 Offline-first
Les opérations suivantes doivent être étudiées pour fonctionnement hors ligne :
- consultation des cours et contenus téléchargés ;
- calculs locaux ;
- édition de plans ;
- brouillons de rapports et formulaires ;
- notes de chantier et photos en attente de transfert ;
- sessions de simulation ;
- consultation de projets récemment synchronisés.

La synchronisation doit être idempotente, gérer les conflits explicitement et ne jamais écraser silencieusement une modification utilisateur.

### 8.4 Notifications
- Notifications internes et push selon préférences.
- Événements métier identifiés et documentés.
- Prévention des doublons.
- Historique, statut lu/non lu et deep link sécurisé.
- Les notifications ne doivent pas divulguer de données privées sur l'écran verrouillé.

### 8.5 Observabilité
- Journaux structurés sans secrets ni données personnelles inutiles.
- Suivi des erreurs et performances.
- Indicateurs de synchronisation.
- Traçabilité des opérations sensibles.
- Outils de diagnostic sans exposer les données d'autres organisations.

### 8.6 Coût
- Aucun abonnement/API payante nécessaire au cœur des nouveaux modules.
- Calculs, génération géométrique, validations, recherche locale et simulations déterministes réalisés sur l'appareil ou le backend existant.
- Utiliser les services gratuits/open source seulement après audit des licences et des limites.
- Les services payants optionnels doivent être isolés, désactivables et approuvés avant adoption.

---

## 9. Sécurité, confidentialité et conformité

- Authentification et autorisations vérifiées côté serveur.
- RLS testée avec utilisateurs de plusieurs organisations et rôles.
- Documents et plans privés par défaut.
- Partage explicite et révocable.
- Protection des données des étudiants et mineurs, selon les lois applicables.
- Consentement avant publication d'un portfolio ou partage externe.
- Journal d'audit pour notes, évaluations, décisions de chantier, soumissions et validations.
- Sauvegarde, restauration et conservation définies.
- Contenus pédagogiques et normes soumis au respect des licences.
- Pas de certification professionnelle automatique par RENOVA.

---

## 10. Indicateurs de réussite

Les indicateurs doivent mesurer l'utilité, pas seulement les téléchargements.

### Adoption
- Utilisateurs actifs hebdomadaires et mensuels par profil.
- Étudiants actifs par classe et établissement.
- Enseignants ayant publié au moins un cours ou devoir.
- Entreprises et professionnels actifs sur leurs projets.

### Usage et rétention
- Calculs effectués et réutilisés dans des projets.
- Plans créés, modifiés et exportés.
- Rapports de chantier créés par semaine.
- Exercices rendus et corrigés.
- Simulations terminées.
- Défis auxquels les utilisateurs participent.
- Taux de retour après 7 et 30 jours.

### Qualité
- Taux d'échec de synchronisation.
- Erreurs bloquantes par module.
- Temps de génération et de rendu des plans.
- Taux de rapports incomplets.
- Satisfaction des enseignants et professionnels.
- Incidents de confidentialité ou d'autorisation.

Aucun objectif chiffré ne sera fixé sans établir une mesure de référence et des essais pilotes.

---

## 11. Plan de livraison recommandé

Les phases ci-dessous représentent une proposition d'ordre de réalisation. Elles ne signifient pas que les modules sont déjà développés.

### Phase 0 — Audit et fondations
- Audit complet des fonctionnalités existantes et des parcours mobiles.
- Cartographie des tables, RLS, rôles et permissions.
- Définition des contrats de données partagés.
- Tests de non-régression et stratégie offline.
- Design system et navigation par profil.

### Phase 1 — Utilité quotidienne professionnelle
- Renforcer SITE INTELLIGENCE : journal, tâches, qualité, sécurité, rapports et offline.
- Relier documents, projets, équipes, achats et notifications.
- Connecter les soumissions existantes au cycle de projet.

### Phase 2 — ARCHITECT et PLAN INTELLIGENCE
- Modèle architectural et éditeur 2D.
- Générateur résidentiel initial.
- Import, calibration, annotation et comparaison de plans.
- Métrés préliminaires et intégration devis après vérification.

### Phase 3 — ACADEMY
- Établissements, classes, cours, devoirs, examens et correction.
- Gestion des projets de groupe et portfolio.
- Permissions pédagogiques et rapports.

### Phase 4 — LAB, MATERIALS LAB et SIMULATOR
- Solveurs pédagogiques validés.
- Enregistrement des essais de matériaux.
- Scénarios de gestion de chantier isolés des données réelles.

### Phase 5 — KNOWLEDGE, CHALLENGE et INTELLIGENCE
- Bibliothèque vérifiée et versionnée.
- Défis et classements.
- Recherche et suggestions transversales.

### Phase 6 — Extension et interopérabilité
- Bâtiments complexes et multi-niveaux dans ARCHITECT.
- Vue 3D, DXF/IFC après validation.
- Partenariats écoles/entreprises.
- Web et outils d'administration avancés.

### Règle de priorité
Chaque phase doit être testée, documentée et stable sur mobile avant de passer à la suivante. Le périmètre complet est ambitieux : il doit être livré progressivement, sans sacrifier la fiabilité.

---

## 12. Tests et critères de sortie communs

Un module n'est considéré comme terminé que si :
1. les parcours principaux sont implémentés de bout en bout ;
2. les permissions et politiques RLS sont testées ;
3. les états vide, erreur, chargement et hors ligne sont gérés ;
4. les données sont validées côté client et serveur ;
5. les tests unitaires et d'intégration passent ;
6. les tests Flutter/analyzer passent sans erreur ;
7. les builds Android et iOS ciblés sont vérifiés selon l'environnement disponible ;
8. les migrations et procédures de retour arrière sont documentées ;
9. les exports sont vérifiés ;
10. les parcours réels sur appareils sont validés avant déclaration de mise en production.

Un build réussi ne suffit pas à déclarer une fonctionnalité complète.

---

## 13. Risques majeurs et réponses

| Risque | Réponse |
|---|---|
| Périmètre trop vaste | Livrer par phases et protéger les fondations |
| Modules redondants | Contrats et données partagés, audit préalable |
| Plans ou calculs erronés | Solveurs vérifiés, hypothèses visibles, validation humaine |
| Normes locales mal interprétées | Références datées et validation professionnelle |
| Connexion instable | Offline-first, compression et synchronisation |
| Coûts de services externes | Moteurs locaux et dépendances open source auditées |
| Fuite de données | RLS, tests multi-rôles et stockage privé |
| Mauvaise adoption scolaire | Pilotes avec enseignants et étudiants |
| Interface trop complexe | Parcours par profil et progressive disclosure |
| Dépendances abandonnées | Audit de licence, maintenance et alternatives internes |

---

## 14. Décisions à maintenir comme référence

- RENOVA reste d'abord une application mobile.
- La langue de lancement est le français.
- Le marché initial inclut le Cameroun, avec une architecture extensible à l'Afrique.
- Aucun service API payant n'est requis pour les fonctionnalités cœur envisagées.
- RENOVA ARCHITECT doit fournir génération automatique et éditeur complet, avec tous les types de bâtiments à terme.
- RENOVA ACADEMY doit servir étudiants, enseignants et établissements.
- Les fonctions de simulation sont séparées des opérations financières et chantiers réels.
- Les résultats techniques automatiques restent explicables et soumis aux validations appropriées.
- Les modules doivent réutiliser les données et services existants.
- GitHub demeure la source officielle du code et de la documentation.

---

## 15. Références et documents associés

- `docs/RENOVA_ARCHITECT_TECHNICAL_DESIGN.md` — conception détaillée d'ARCHITECT.
- `docs/DEPLOYMENT.md` — procédures de déploiement existantes.
- `docs/PUSH_NOTIFICATIONS_SETUP.md` — configuration des notifications.
- Autodesk Construction Cloud : https://construction.autodesk.com/
- Trimble Construction One : https://construction.trimble.com/
- OpenCalque : https://github.com/laurent512/opencalque
- Flutter floor_plan_editor : https://pub.dev/packages/floor_plan_editor

Les références externes servent d'inspiration et de comparaison ; elles ne remplacent pas les exigences définies dans ce document ni les vérifications de licence et de disponibilité.

---

**Fin du cahier des charges général RENOVA — Version 1.0**
