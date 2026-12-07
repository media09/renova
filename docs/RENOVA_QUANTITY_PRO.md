# RENOVA QUANTITÉ PRO

## Périmètre livré

RENOVA QUANTITÉ PRO est un espace mobile de métré rattaché à une organisation, avec rattachement facultatif à un projet et à un plan PDF stocké dans la GED privée.

### Parcours

1. Créer un dossier de métré depuis l'espace **Outils techniques**.
2. Associer éventuellement un projet et un plan PDF déjà importé dans Documents et plans.
3. Ajouter des ouvrages à partir de dimensions et de paramètres de calcul.
4. Consulter le bordereau des ouvrages et le bilan consolidé des matériaux.
5. Ouvrir le plan PDF et utiliser le lecteur intégré pour calibrer l'échelle, tracer des longueurs, relever des surfaces polygonales ou compter des symboles.
6. Exporter un rapport PDF ou transmettre les ouvrages à RENOVA Sales pour créer un devis.

## Moteur de calcul

Les catégories initiales sont :
- Béton / dalle : volume géométrique, sacs de ciment (dosage kg/m³), sable, gravier et eau indicative.
- Maçonnerie : surface brute, blocs/m², mortier indicatif.
- Excavation : volume prismatique.
- Carrelage : surface, marge de coupe, colle et joints indicatifs.
- Peinture : surface et rendement indicatif pour deux couches.
- Ouvrage personnalisé : surface géométrique de base, sans composition de matériaux automatique.

Les paramètres de dosage, de rendement et de pertes sont visibles et modifiables. Les hypothèses sont conservées avec chaque ouvrage.

## Mesures de plans

Le lecteur PDF charge le document depuis le bucket privé existant, permet la navigation entre pages et le zoom, puis conserve les points normalisés utilisés pour les relevés.

- Calibration : l'utilisateur indique une distance réelle connue et marque ses deux extrémités sur le plan.
- Longueur : deux points et conversion avec l'échelle calibrée.
- Surface : polygone de trois points ou plus et calcul par formule du lacet.
- Comptage : un point par symbole.
- Les mesures tracées deviennent des ouvrages du bordereau et restent liées à la page du plan.

L'extraction automatique OCR/IA des cotes, murs et pièces n'est pas incluse dans cette première livraison. Les plans scannés et les dessins complexes nécessitent encore une interprétation humaine.

## Données et sécurité

Tables créées :
- `takeoff_sessions`
- `takeoff_items`
- `takeoff_measurements`
- `takeoff_material_requirements`

Toutes ont RLS activé. Les mutations nécessitent `projects.manage`; la lecture utilise `projects.read` ou `projects.manage`. Les références vers projets, documents, matériaux, sessions et ouvrages sont contraintes à la même organisation par des clés étrangères composites. Les prix matériaux sont conservés comme instantanés XAF au moment du calcul.

## Précautions métier

Les rendements et dosages initiaux sont des hypothèses de quantification, pas des formulations certifiées ni des prescriptions réglementaires. Les ouvertures, pertes spécifiques, humidité des granulats, granulométrie, compactage, recouvrements et conditions d'exécution doivent être intégrés selon le projet. Aucun dimensionnement de fondation, poutre, poteau ou ferraillage ne doit être validé uniquement à partir de ces estimations : un ingénieur compétent doit vérifier les calculs structurels.

## Vérifications

Les tests unitaires couvrent le volume de béton, les matériaux indicatifs, la maçonnerie, la consolidation des matériaux et le rejet des valeurs invalides. Les workflows Android et iOS compilent la branche mobile.
