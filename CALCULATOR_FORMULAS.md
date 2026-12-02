# Calculatrices BTP et hypothèses

Le catalogue comprend 25 outils, dont 24 formules de quantité et un convertisseur. Les calculs sont indicatifs; chaque écran expose ses hypothèses avant usage.

1. **Volume béton** : `L × l × h`, dimensions converties en mètres; `1 m³ = 1 000 L`.
2. **Dosage béton** : `Vsec = Vbéton × coefficient sec`; répartir le volume selon les parts réglées. Ciment : volume × masse volumique / masse du sac; sacs arrondis vers le haut.
3. **Ciment** : volume sec multiplié par la part ciment; masse divisée par la masse configurable du sac.
4. **Sable** et 5. **gravier** : volume sec × part du constituant / total des parts.
6. **Blocs** : surface murale / surface de face du bloc × (1 + marge). Les baies doivent être déduites de la surface saisie.
7. **Mortier** : longueur × hauteur × épaisseur équivalente × coefficient de préparation.
8. **Fondations**, 9. **semelles**, 10. **longrines/poutres** : nombre × longueur × largeur × hauteur/épaisseur.
11. **Excavation** : longueur × largeur × profondeur, sans foisonnement ni talus.
12. **Dalle/chape** : longueur × largeur × épaisseur.
13. **Acier** : longueur × (1 + recouvrement) × diamètre²/162 kg/m.
14. **Carrelage** : surface / format de carreau × (1 + marge de coupe).
15. **Peinture** : surface × couches / rendement × (1 + marge).
16. **Enduit** : surface × épaisseur en mètres × coefficient.
17. **Toiture** : projection × coefficient de pente; panneaux selon leur surface utile et marge.
18. **Escalier** : largeur × giron × hauteur × `n(n+1)/2` pour les marches prismatiques; la paillasse et les paliers sont exclus.
19. **Terrassement** : volume en place × coefficient de foisonnement.
20. **Déblai/remblai** : comparer les deux volumes géométriques; compactage et aptitude des sols exclus.
21. **Électricité** : points par pièce puis longueur indicative de gaine par point.
22. **Plomberie** : appareils × longueur moyenne de conduite × (1 + marge).
23. **Conversions** : conversion par facteur vers l’unité SI, pour longueurs, surfaces, volumes et masses.
24. **Pertes** : quantité × (1 + taux saisi).
25. **Coût** : quantité × prix unitaire × (1 + provision pour aléas), en FCFA.

Les valeurs par défaut de densité, rendements, formats, pertes, coefficients, proportions et prix ne sont pas des règles de chantier universelles. L’utilisateur peut les modifier; valider les dosages, ferraillages, sections, plans électriques et prescriptions techniques avec un professionnel compétent. Les formules restent couvertes par des tests unitaires.
