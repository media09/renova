# RENOVA QUANTITÉ PRO

## Architecture hors ligne

Le moteur `TakeoffEngine` est du Dart pur : les résultats sont calculés localement sur le téléphone. La calculatrice autonome ne fait aucun appel HTTP, Supabase, Firebase, IA ou API tierce pour calculer. Elle fonctionne sans connexion une fois l'application installée.

L'utilisateur peut :
- effectuer un calcul ponctuel sans créer de chantier ni de dossier ;
- consulter les formules, hypothèses et quantités de matériaux ;
- enregistrer facultativement le résultat dans l'historique local de l'appareil (SharedPreferences, limite de 100 calculs) ;
- supprimer les calculs sauvegardés ;
- ne rien enregistrer et lancer un autre calcul.

L'espace de métré rattaché à l'organisation reste disponible pour les dossiers partagés, les plans PDF, le bordereau et la création de devis. Ces opérations de synchronisation et de collaboration nécessitent une connexion, mais pas les calculs.

## Familles de calculs intégrées

| Famille | Calculs et résultats |
|---|---|
| Béton / dalle | Volume géométrique, sacs de ciment selon dosage et poids du sac, sable, gravier, eau indicative |
| Maçonnerie | Surface nette après ouvertures, blocs selon rendement, mortier indicatif |
| Terrassement | Fouilles et excavations prismatiques |
| Remblai | Volume compacté et volume d'approvisionnement selon coefficient |
| Carrelage / faïence | Surface nette, carreaux, colle et joints indicatifs |
| Peinture | Surface nette, rendement fabricant et nombre de couches |
| Enduit / crépissage | Surface, volume d'enduit selon épaisseur, ciment et sable indicatifs |
| Chape | Volume, ciment et sable indicatifs |
| Toiture | Surface inclinée estimée par coefficient de pente |
| Coffrage | Surface géométrique estimative des faces |
| Acier | Ratio budgétaire indicatif kg/m³, jamais un plan de ferraillage |
| Étanchéité | Surface de traitement avant relevés et recouvrements |
| Pavage / dallage extérieur | Surface, lit de sable et grave de fondation selon épaisseur |
| Escalier | Volume triangulaire simplifié de la volée |
| Clôture | Surface nette, blocs et mortier indicatifs |
| Portes / fenêtres | Surfaces géométriques des baies |
| Électricité | Longueurs de câbles et gaines par parcours |
| Plomberie | Longueurs de canalisations |
| Drainage | Volume de tranchée, longueur de conduite et lit de pose indicatif |
| Gouttières | Longueur développée de gouttières / chéneaux |
| Fosse / réservoir / piscine | Volume géométrique utile ou capacité brute |
| Ferraillage (poids) | Masse théorique des barres à partir du diamètre, des longueurs et du nombre saisis |
| Ouvrage personnalisé | Quantité géométrique de base |

Les unités de saisie de dimensions sont le mètre, les surfaces en m², les volumes en m³ et les masses en kg. Les nombres décimaux peuvent être saisis avec un point ou une virgule.

## Paramètres

Dosage ciment, volumes de sable et gravier, format/poids des sacs, rendement des blocs, ouvertures, marge de pertes, rendement de peinture, couches, épaisseur d'enduit, coefficient de pente, ratio acier indicatif et coefficient de remblai sont configurables dans les formulaires pertinents.

Les quantités de matériaux affichées tiennent compte de la marge de pertes choisie, sauf indication contraire. Les formules et hypothèses sont visibles avec les résultats.

## Mesures de plans

Le lecteur PDF charge un document de la GED privée dans le dossier de métré, permet la navigation entre pages et le zoom, puis conserve les points normalisés utilisés pour les relevés.

- Calibration : l'utilisateur indique une distance réelle connue et marque ses deux extrémités sur le plan.
- Longueur : deux points et conversion avec l'échelle calibrée.
- Surface : polygone de trois points ou plus et calcul par formule du lacet.
- Comptage : un point par symbole.

Aucune extraction automatique OCR/IA des cotes, murs ou pièces n'est prévue ni requise. Le plan sert de support visuel aux mesures manuelles.

## Données et synchronisation

Les dossiers partagés utilisent les tables `takeoff_sessions`, `takeoff_items`, `takeoff_measurements` et `takeoff_material_requirements`. Elles sont protégées par RLS et les références liées sont contraintes à la même organisation.

L'historique de la calculatrice autonome est distinct des dossiers partagés et reste sur l'appareil. Il n'est pas automatiquement synchronisé avec Supabase. La synchronisation de dossiers, les documents et les devis restent des fonctions connectées.

## Limites et validation métier

Les dosages et rendements sont des hypothèses de quantification modifiables, pas des formulations certifiées ni des prescriptions réglementaires. Les ouvertures, pertes spécifiques, humidité des granulats, granulométrie, compactage, recouvrements, débords, supports et conditions d'exécution doivent être vérifiés sur le projet réel.

Le ratio acier kg/m³ est une estimation budgétaire très sommaire. Le calcul de masse des barres utilise uniquement la formule théorique Ø²/162 kg/m à partir du diamètre, du nombre et des longueurs fournis par l'utilisateur. Aucun de ces outils ne dimensionne une poutre, dalle, poteau, semelle ou fondation et ne remplace un plan de ferraillage validé. Les dimensionnements structurels, stabilité, sécurité incendie et conformité réglementaire doivent être établis ou validés par un professionnel compétent.

## Tests

Les tests unitaires couvrent les calculs de dalle, maçonnerie avec ouvertures, excavation, remblai, carrelage, peinture, enduit, chape, toiture, coffrage, estimation indicative d'acier, consolidation et validation des entrées.
