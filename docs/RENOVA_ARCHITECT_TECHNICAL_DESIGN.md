# RENOVA ARCHITECT — Conception technique

**Statut :** spécification technique proposée  
**Cible :** Flutter Android/iOS en priorité, Web ensuite  
**Backend existant :** Supabase/PostgreSQL/Storage  
**Principe de coût :** aucun service de génération, API IA ou moteur cloud payant requis pour les fonctions cœur

## 1. Vision et périmètre

RENOVA ARCHITECT est un environnement de conception de bâtiments comprenant :
1. un assistant de programmation architecturale (terrain, usage, espaces et contraintes) ;
2. un générateur automatique de plusieurs propositions de plans 2D ;
3. un éditeur 2D interactif complet ;
4. un modèle de données architectural structuré et versionné ;
5. des exports de plans et des passerelles vers les devis, métrés, documents et projets RENOVA.

Le périmètre fonctionnel cible couvre les bâtiments résidentiels, commerciaux, bureaux, établissements scolaires, bâtiments publics et petits équipements. Cette couverture est progressive : le moteur ne doit pas prétendre générer dès sa première version tous les systèmes complexes de tous ces bâtiments.

Le module produit des **études de distribution et avant-projets**. Il ne certifie pas automatiquement la conformité réglementaire, la stabilité, les fondations, les installations techniques, l'accessibilité ou la sécurité incendie. Les dossiers d'exécution doivent être vérifiés et signés par les professionnels habilités selon les règles applicables.

## 2. Principes non négociables

- Mobile-first : utilisable sur téléphone, avec gestes tactiles, panneaux adaptés et commandes accessibles.
- Local-first : génération, édition, calcul des surfaces et sauvegarde locale fonctionnent sans réseau.
- Unités explicites : dimensions internes en mètres (valeurs numériques décimales), affichage configurable en m, cm ou mm ; aucune conversion implicite.
- Géométrie fiable : calculs en coordonnées réelles, rendu écran uniquement par transformation de caméra.
- Modèle sémantique : murs, ouvertures, pièces, escaliers et niveaux sont des objets, pas seulement des traits dessinés.
- Non-destructif : historique undo/redo, versions et opérations réversibles.
- Traçabilité : paramètres d'origine, hypothèses, avertissements, version du générateur et modifications manuelles conservés.
- Sécurité multi-tenant : accès Supabase gouverné par RLS et permissions de l'organisation/projet.
- Pas de clé secrète ni de service_role dans l'application cliente.

## 3. Expérience utilisateur

### 3.1 Création guidée

Étape A — Contexte :
- nom du projet, type de bâtiment, usage, localisation et description ;
- terrain : polygone ou rectangle, dimensions, orientation nord, accès/route, limites et zones interdites ;
- retraits/reculs et emprise constructible saisis par l'utilisateur ou selon une règle locale vérifiée.

Étape B — Programme :
- catégories de locaux selon le type de bâtiment ;
- quantité de chaque local ;
- surface minimale/cible/maximale, largeur minimale et exigences de forme ;
- relations obligatoires : adjacent, proche, séparé, accès direct, accès depuis circulation ;
- zones publiques, privées, techniques et de service ;
- nombre de niveaux, escalier, ascenseur, sanitaires et locaux techniques.

Étape C — Préférences :
- orientation et lumière souhaitées ;
- ventilation naturelle recherchée ;
- intimité, circulation, accessibilité et évolutivité ;
- budget ou niveau de finition comme information indicative, pas comme contrainte géométrique absolue.

Étape D — Génération :
- validation des données ;
- génération de plusieurs candidats ;
- rapport des contraintes satisfaites, non satisfaites et hypothèses ;
- comparaison des propositions avant ouverture dans l'éditeur.

### 3.2 Éditeur 2D

Outils de base :
- sélection, déplacement, duplication, suppression ;
- murs par segments et chaînes, épaisseur et type ;
- accrochage aux extrémités, intersections, axes, grille et objets ;
- pièces rectangulaires et polygonales ;
- portes et fenêtres insérées dans un mur, avec largeur, hauteur, allège, sens et type d'ouverture ;
- escaliers et trémies, colonnes, cloisons et mobilier indicatif ;
- cotes linéaires, surfaces, textes, repères, hachures et légendes ;
- calques : structure indicative, murs, ouvertures, mobilier, cotations, annotations ;
- zoom, panoramique, ajuster à l'écran, verrouillage et visibilité des calques ;
- annuler/rétablir, copier/coller, aligner, distribuer, grouper ;
- propriétés numériques accessibles pour saisir des dimensions exactes ;
- contrôles de collisions et avertissements de topologie.

Sur téléphone, l'édition se fait avec gestes tactiles et poignées visibles. Les actions de précision doivent aussi être accessibles via un panneau de propriétés numérique, car déplacer un mur au doigt ne suffit pas pour un travail coté.

### 3.3 Niveaux et vues

Le modèle prévoit plusieurs niveaux dès le départ, même si la première version ne génère qu'un niveau à la fois. Chaque niveau possède son altitude, sa hauteur et sa géométrie. Les escaliers et trémies établissent les connexions verticales.

La première livraison est un éditeur 2D robuste. La vue 3D est une étape ultérieure construite à partir du même modèle, et non une source de vérité distincte.

## 4. Architecture logicielle Flutter

Créer un domaine isolé :

`lib/features/architect/`

Structure proposée :

- `domain/models/` : BuildingProject, SiteBoundary, BuildingLevel, Room, Wall, Opening, Stair, Dimension, Annotation, FurnitureItem.
- `domain/geometry/` : points, vecteurs, segments, polygones, intersections, offsets, surfaces, distances et tolérances.
- `domain/generation/` : brief parser déterministe, adjacency graph, grid partitioner, constraint solver, candidate scorer et diagnostics.
- `domain/validation/` : validations géométriques, circulation, accessibilité indicative et complétude.
- `data/repositories/` : stockage local, synchronisation Supabase, versioning.
- `data/serialization/` : JSON schema versionné, migrations de format.
- `presentation/wizard/` : assistant de création.
- `presentation/editor/` : canvas, toolbar, inspector, layers, history.
- `presentation/generator/` : résultats, comparaison et explications.
- `presentation/export/` : feuilles et export.

### Moteur de dessin

Utiliser Flutter `CustomPainter` pour le rendu vectoriel 2D, `InteractiveViewer` ou une caméra personnalisée pour le zoom/pan, et une couche de gestes dédiée pour la sélection et les poignées. Le dessin est recalculé à partir du modèle ; le canvas ne stocke pas directement les objets métier.

Séparer :
- coordonnées monde en mètres ;
- transformation caméra (échelle et translation) ;
- coordonnées écran en pixels logiques.

Le rendu doit être adaptatif : simplifier les détails à petite échelle et afficher les cotes/labels à partir de seuils de zoom.

### Command pattern

Chaque modification est une commande (AddWall, MoveWall, SplitWall, AddOpening, ResizeRoom, DeleteElement, etc.) avec validation, application et inverse. Le même journal de commandes alimente undo/redo, autosave, audit et synchronisation.

## 5. Génération automatique sans API

La génération est un algorithme local déterministe, piloté par contraintes. Pas besoin d'un modèle d'IA externe.

### 5.1 Étape 1 — Programme et graphe de relations

Transformer le brief en liste de locaux et en graphe :
- nœud = local avec type, surface cible, largeur minimale, ratio de forme et zone fonctionnelle ;
- arête = relation requise ou souhaitée (adjacent, proche, séparé, accès) ;
- entrée, circulation verticale et zones de service sont des éléments explicites.

Les contraintes obligatoires doivent être distinguées des préférences. Une demande impossible doit produire une explication, pas un plan trompeur.

### 5.2 Étape 2 — Enveloppe constructible

Construire le polygone intérieur à partir de la limite du terrain, des reculs et des zones interdites. Calculer l'emprise autorisée. Vérifier les dimensions, l'aire disponible et la faisabilité grossière avant de lancer le placement des pièces.

### 5.3 Étape 3 — Décomposition et attribution

Pour la première version :
- générer une grille adaptative dans l'enveloppe ;
- réserver l'accès, la circulation et les zones techniques ;
- affecter les cellules aux pièces avec un solveur de contraintes/retour arrière borné ;
- produire des rectangles ou polygones contigus ;
- fusionner les cellules voisines d'une même pièce ;
- reconstruire les murs partagés afin d'éviter les doubles cloisons.

Les terrains non rectangulaires peuvent être représentés par un polygone, mais le premier générateur peut refuser proprement les géométries trop complexes tout en laissant l'éditeur manuel disponible.

### 5.4 Étape 4 — Évaluation des candidats

Générer plusieurs variantes en utilisant des graines déterministes différentes. Classer les résultats selon une fonction de coût pondérée :
- respect des contraintes obligatoires ;
- surfaces proches des cibles ;
- largeurs et ratios de pièces ;
- longueur et lisibilité des circulations ;
- relations de voisinage ;
- accès à la lumière/aux façades extérieures ;
- compacité et longueur des murs ;
- limitation des espaces résiduels.

Une contrainte obligatoire violée invalide le candidat. Les préférences influencent le score mais ne sont jamais présentées comme des normes.

### 5.5 Étape 5 — Ouvertures et vérification

Placer portes, fenêtres et passages selon le type de local et les relations. Vérifier ensuite :
- continuité des murs et absence d'auto-intersections ;
- aucune superposition de pièces ;
- accès depuis l'entrée et connectivité des espaces ;
- ouvertures rattachées à un mur ;
- largeur libre indicative des portes et circulations ;
- cohérence des surfaces et dimensions ;
- présence de locaux non desservis.

Afficher un rapport de validation avec trois niveaux : bloquant, avertissement, information.

### 5.6 Résultats explicables

Chaque candidat doit fournir :
- score global et sous-scores ;
- contraintes satisfaites/violées ;
- surfaces demandées/réalisées ;
- hypothèses utilisées ;
- éléments nécessitant une décision humaine.

Le score n'est pas une note de conformité réglementaire.

## 6. Modèle de données canonique

Le document de plan est stocké en JSON versionné, indépendant du rendu :

- `schemaVersion`, `generatorVersion`, `units`, `projectMetadata`;
- `site`: boundary polygon, north angle, access edges, setbacks, excluded zones;
- `levels[]`: level index, elevation, floor-to-floor height, entities;
- `rooms[]`: id, name, category, polygon, targetArea, actualArea, constraints, zone;
- `walls[]`: id, start/end coordinates, thickness, height, type, material reference, level;
- `openings[]`: id, hostWallId, offset, width, height, sill, kind, swing;
- `stairs[]`: geometry, type, rise/run, connected levels;
- `dimensions[]`, `annotations[]`, `furniture[]`, `layers[]`;
- `generationReport`, `manualOverrides`, `revision`.

Les identifiants sont stables. Les références aux murs hôtes des ouvertures sont obligatoires. Les coordonnées et calculs sont conservés avec une précision suffisante ; l'affichage arrondit séparément.

## 7. Supabase et stockage

Le plan doit pouvoir être créé et édité hors ligne. La sauvegarde locale est immédiate ; la synchronisation distante intervient ensuite.

Tables proposées, à adapter après audit des tables existantes :
- `architectural_designs`: organisation, auteur, projet RENOVA éventuel, titre, type de bâtiment, statut, version courante, métadonnées ;
- `architectural_design_revisions`: design_id, numéro de révision, document JSON, générateur, rapport de validation, auteur, date ;
- `architectural_design_members` si les permissions existantes de projet ne suffisent pas ;
- éventuellement `architectural_exports` pour indexer les fichiers produits.

Ne pas créer ces tables avant d'avoir vérifié les relations existantes avec organizations/projects/documents. Réutiliser les permissions et la multi-tenancy déjà en place.

Sécurité :
- RLS activé sur toutes les nouvelles tables exposées ;
- chaque lecture/écriture vérifie l'appartenance à l'organisation ou les permissions explicites du projet ;
- ne pas faire confiance à user_metadata pour les rôles ;
- aucun accès public aux plans privés ;
- exports dans un bucket privé, téléchargement par URL signée ;
- journal des révisions et attribution de l'auteur ;
- les fonctions privilégiées ne sont ajoutées que si nécessaires et avec contrôle auth explicite.

Les révisions doivent être immuables : une modification crée une nouvelle révision plutôt que d'écraser l'historique.

## 8. Connexion aux autres modules RENOVA

Après validation par l'utilisateur :
- créer/associer un projet RENOVA ;
- envoyer surfaces, longueurs de murs, ouvertures et pièces au module de métré ;
- alimenter un devis avec des postes proposés, jamais automatiquement approuvés ;
- produire une liste préliminaire de matériaux à partir d'hypothèses configurables ;
- joindre les plans PDF/PNG/SVG au dossier Documents du projet ;
- associer les versions du plan aux rapports et étapes du chantier.

Les quantités doivent afficher leur méthode de calcul et leurs hypothèses (épaisseur de mur, hauteur, déduction des ouvertures, pertes). Les estimations ne sont pas des quantités d'exécution tant que le professionnel ne les a pas vérifiées.

## 9. Exports

Première version :
- PDF à l'échelle sélectionnable, cartouche, titre, échelle graphique, nord, légende, cotations, surfaces et avertissements ;
- PNG haute résolution pour partage ;
- SVG vectoriel pour conservation des traits et textes.

Étape ultérieure :
- DXF pour échanges CAD, après validation des unités et calques ;
- IFC seulement après mise en place d'un mapping BIM fiable des éléments et propriétés. Ne pas annoncer une compatibilité IFC avant tests d'import/export dans plusieurs logiciels.

Le PDF doit inclure le statut « Avant-projet / proposition générée — vérification professionnelle requise » tant que le dossier n'a pas été formellement validé.

## 10. Périmètre de livraison par phases

### Phase 0 — Audit et preuve de concept
- vérifier architecture de navigation, permissions, tables, documents et style UI ;
- créer tests du noyau géométrique ;
- afficher un plan exemple à l'échelle dans le canvas ;
- confirmer les performances sur un téléphone Android modeste.

### Phase 1 — Éditeur 2D et modèle canonique
- murs, pièces, ouvertures, dimensions, mobilier indicatif ;
- sélection tactile, propriétés numériques, calques ;
- undo/redo, autosave local et format JSON versionné ;
- tests géométriques et de sérialisation.

### Phase 2 — Assistant et générateur V1
- bâtiments résidentiels simples ;
- terrains rectangulaires et polygones simples ;
- contraintes de pièces et relations ;
- plusieurs propositions, diagnostics et édition manuelle ;
- tests de faisabilité et cas impossibles.

### Phase 3 — Bâtiments non résidentiels et multi-niveaux
- bibliothèques de locaux pour bureaux, commerces, écoles et équipements ;
- zonage fonctionnel, circulations, sanitaires, escaliers ;
- génération par niveau et coordination verticale ;
- règles configurables par typologie et juridiction, avec sources et dates.

### Phase 4 — Exports et intégration RENOVA
- PDF/PNG/SVG ;
- métrés préliminaires, devis et documents ;
- synchronisation Supabase, partage contrôlé, historique collaboratif.

### Phase 5 — 3D et échanges avancés
- extrusion 3D des murs, dalles et ouvertures ;
- visualisation orbitale et coupes simples ;
- DXF, puis IFC après validation.

## 11. Stratégie de tests et critères d'acceptation

Géométrie :
- intersections, offsets, surfaces, polygones concaves et tolérances ;
- murs partagés et ouvertures liées ;
- pièces contiguës sans chevauchement ;
- unités et conversions.

Génération :
- brief réalisable produit au moins une proposition valide ;
- brief impossible explique les contraintes contradictoires ;
- mêmes entrées + même graine = même résultat ;
- chaque candidat est validé avant affichage ;
- aucune contrainte bloquante n'est masquée par le score.

Éditeur :
- zoom/pan et sélection tactiles ;
- déplacement et saisie dimensionnelle exacte ;
- undo/redo sans perte de références ;
- fermeture/réouverture sans altération du document ;
- fonctionnement sans réseau.

Données :
- RLS interdit la lecture inter-organisation ;
- utilisateur invité limité au projet autorisé ;
- révisions non écrasées ;
- synchronisation idempotente et conflits explicitement résolus.

Exports :
- échelle imprimée vérifiée avec règle de contrôle ;
- textes et cotes lisibles ;
- dimensions exportées identiques au modèle.

Performance :
- mesurer sur appareil Android d'entrée/milieu de gamme ;
- génération bornée en temps et en mémoire ;
- tâches lourdes isolées du thread UI via isolates lorsque nécessaire.

## 12. Bibliothèques et licences — décision

- Le cœur géométrique et le moteur de génération seront des composants Dart internes testés.
- Flutter CustomPainter fournit le rendu 2D sans API distante.
- Le package `pdf` et `printing` déjà présents dans RENOVA servent à la sortie PDF.
- OpenCalque est une référence open source MIT intéressante pour étudier les interactions murs/ouvertures, la structure JSON et les exports ; son application n'est pas un widget Flutter prêt à intégrer.
- Le package Flutter `floor_plan_editor` annonce une licence MIT et peut être évalué comme prototype, mais son adéquation fonctionnelle, sa maintenance et ses tests doivent être audités avant toute dépendance de production.
- Écarter `floorplan_cad` dans sa licence actuellement publiée, qui indique un usage propriétaire et interdit la redistribution sans autorisation écrite.

Aucune bibliothèque ne doit être ajoutée avant examen de sa licence, de son activité, de sa compatibilité Flutter/Dart et de sa couverture de tests. Les licences et versions seront vérifiées à la date d'intégration.

## 13. Risques et garde-fous

- Génération séduisante mais inutilisable : imposer validation géométrique et explication des limites.
- Normes locales non disponibles : ne jamais inventer les règles ; afficher les hypothèses et exiger validation par juridiction.
- Surpromesse structurelle : aucun dimensionnement structurel automatique dans le générateur architectural initial.
- Mauvais métrés : séparer surface brute/nette, murs/cloisons, ouvertures et conventions de quantification.
- Éditeur mobile trop complexe : commandes contextuelles, propriétés numériques et outils simples par défaut.
- Synchronisation conflictuelle : révisions immuables et résolution explicite des conflits.
- Performances : génération bornée, calculs hors UI, limites de complexité du polygone.

## 14. Références de conception

- OpenCalque, éditeur architectural 2D open source MIT : https://opencalque.com/about/
- OpenCalque source : https://github.com/laurent512/opencalque
- Flutter floor_plan_editor, licence MIT annoncée : https://pub.dev/packages/floor_plan_editor
- Floorplan CAD, licence propriétaire publiée : https://pub.dev/packages/floorplan_cad
- Wang & Zhang, génération de plans depuis des spécifications de haut niveau : https://doi.org/10.1016/j.autcon.2020.103288
- Laignel et al., optimisation par contraintes et algorithme génétique : https://doi.org/10.1016/j.autcon.2020.103491
- Recherche sur les relations d'adjacence et la génération de plans cotés : https://doi.org/10.1017/S0890060421000275

---

**Décision d'architecture proposée :** moteur Dart local + éditeur Flutter vectoriel + document JSON canonique + synchronisation Supabase sécurisée. Démarrer par le modèle, le canvas et les outils 2D, puis ajouter le générateur résidentiel. Étendre aux bâtiments non résidentiels seulement après validation des fondations géométriques.
