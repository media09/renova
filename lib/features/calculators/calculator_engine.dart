enum CalculatorCategory { concrete, structure, finishing, networks, estimation }

extension CalculatorCategoryLabel on CalculatorCategory {
  String get label => switch (this) {
        CalculatorCategory.concrete => 'Béton et maçonnerie',
        CalculatorCategory.structure => 'Structure et terrassement',
        CalculatorCategory.finishing => 'Finitions',
        CalculatorCategory.networks => 'Réseaux',
        CalculatorCategory.estimation => 'Estimations',
      };
}

enum CalculatorKind {
  concreteMaterials,
  cement,
  sand,
  gravel,
  masonryBlocks,
  mortar,
  foundations,
  footing,
  groundBeam,
  excavation,
  slab,
  reinforcement,
  tiling,
  painting,
  plaster,
  roofing,
  stairs,
  earthworks,
  cutFill,
  electrical,
  plumbing,
  wastage,
  cost,
}

class CalculatorInput {
  const CalculatorInput(this.key, this.label, this.unit, {this.initialValue = 1});
  final String key;
  final String label;
  final String unit;
  final double initialValue;
}

class CalculatorDefinition {
  const CalculatorDefinition({required this.kind, required this.title, required this.description, required this.category, required this.icon, required this.inputs, required this.assumption});
  final CalculatorKind kind;
  final String title;
  final String description;
  final CalculatorCategory category;
  final String assumption;
  final String icon;
  final List<CalculatorInput> inputs;

  CalculationResult calculate(Map<String, double> values) => CalculatorEngine.calculate(kind, values);
}

class CalculationMetric {
  const CalculationMetric(this.label, this.value, this.unit);
  final String label;
  final double value;
  final String unit;
}

class CalculationResult {
  const CalculationResult({required this.metrics, required this.formula});
  final List<CalculationMetric> metrics;
  final String formula;
}

abstract final class CalculatorCatalog {
  static const definitions = <CalculatorDefinition>[
    CalculatorDefinition(kind: CalculatorKind.concreteMaterials, title: 'Dosage du béton', description: 'Estimez ciment, sable et gravier à partir du volume et d’une formulation réglable.', category: CalculatorCategory.concrete, icon: 'mix', assumption: 'Le coefficient de volume sec et les proportions sont des hypothèses modifiables. Le résultat n’est pas une formulation certifiée.', inputs: [CalculatorInput('volume', 'Volume de béton', 'm³'), CalculatorInput('cementParts', 'Parts de ciment', 'parts', initialValue: 1), CalculatorInput('sandParts', 'Parts de sable', 'parts', initialValue: 2), CalculatorInput('gravelParts', 'Parts de gravier', 'parts', initialValue: 3), CalculatorInput('dryFactor', 'Coefficient de volume sec', '×', initialValue: 1.54), CalculatorInput('cementDensity', 'Masse volumique du ciment', 'kg/m³', initialValue: 1440), CalculatorInput('bagWeight', 'Masse d’un sac', 'kg', initialValue: 50)]),
    CalculatorDefinition(kind: CalculatorKind.cement, title: 'Quantité de ciment', description: 'Estimez le nombre de sacs selon le volume et la part de ciment.', category: CalculatorCategory.concrete, icon: 'cement', assumption: 'Le dosage volumique, coefficient sec, masse volumique et poids du sac sont modifiables.', inputs: [CalculatorInput('volume', 'Volume à produire', 'm³'), CalculatorInput('cementParts', 'Parts de ciment', 'parts', initialValue: 1), CalculatorInput('otherParts', 'Parts des autres constituants', 'parts', initialValue: 5), CalculatorInput('dryFactor', 'Coefficient de volume sec', '×', initialValue: 1.54), CalculatorInput('cementDensity', 'Masse volumique du ciment', 'kg/m³', initialValue: 1440), CalculatorInput('bagWeight', 'Masse d’un sac', 'kg', initialValue: 50)]),
    CalculatorDefinition(kind: CalculatorKind.sand, title: 'Quantité de sable', description: 'Évaluez le volume de sable pour un mélange de béton.', category: CalculatorCategory.concrete, icon: 'sand', assumption: 'Estimation volumétrique à partir d’une proportion de mélange et d’un coefficient sec réglables.', inputs: [CalculatorInput('volume', 'Volume de béton', 'm³'), CalculatorInput('sandParts', 'Parts de sable', 'parts', initialValue: 2), CalculatorInput('otherParts', 'Parts des autres constituants', 'parts', initialValue: 4), CalculatorInput('dryFactor', 'Coefficient de volume sec', '×', initialValue: 1.54)]),
    CalculatorDefinition(kind: CalculatorKind.gravel, title: 'Quantité de gravier', description: 'Évaluez le volume de granulats pour un mélange de béton.', category: CalculatorCategory.concrete, icon: 'gravel', assumption: 'Estimation volumétrique à partir d’une proportion de mélange et d’un coefficient sec réglables.', inputs: [CalculatorInput('volume', 'Volume de béton', 'm³'), CalculatorInput('gravelParts', 'Parts de gravier', 'parts', initialValue: 3), CalculatorInput('otherParts', 'Parts des autres constituants', 'parts', initialValue: 3), CalculatorInput('dryFactor', 'Coefficient de volume sec', '×', initialValue: 1.54)]),
    CalculatorDefinition(kind: CalculatorKind.masonryBlocks, title: 'Blocs de maçonnerie', description: 'Estimez le nombre de blocs nécessaires pour un mur.', category: CalculatorCategory.concrete, icon: 'blocks', assumption: 'La surface de baie n’est pas déduite; incluez-la en réduisant la surface du mur. La marge est configurable.', inputs: [CalculatorInput('length', 'Longueur du mur', 'm'), CalculatorInput('height', 'Hauteur du mur', 'm'), CalculatorInput('blockLength', 'Longueur du bloc', 'm', initialValue: 0.4), CalculatorInput('blockHeight', 'Hauteur du bloc', 'm', initialValue: 0.2), CalculatorInput('wastePercent', 'Marge de casse', '%', initialValue: 5)]),
    CalculatorDefinition(kind: CalculatorKind.mortar, title: 'Mortier de maçonnerie', description: 'Estimez le volume de mortier pour une surface de maçonnerie.', category: CalculatorCategory.concrete, icon: 'mortar', assumption: 'Le volume correspond à la surface × épaisseur moyenne des joints, corrigé par un coefficient de pertes modifiable.', inputs: [CalculatorInput('length', 'Longueur du mur', 'm'), CalculatorInput('height', 'Hauteur du mur', 'm'), CalculatorInput('jointThickness', 'Épaisseur moyenne équivalente', 'm', initialValue: 0.015), CalculatorInput('dryFactor', 'Coefficient de préparation', '×', initialValue: 1.33)]),
    CalculatorDefinition(kind: CalculatorKind.foundations, title: 'Fondations', description: 'Calculez le volume total de plusieurs semelles rectangulaires.', category: CalculatorCategory.structure, icon: 'foundation', assumption: 'Forme rectangulaire; le béton de propreté et les pertes ne sont pas inclus.', inputs: [CalculatorInput('count', 'Nombre de semelles', 'unités'), CalculatorInput('length', 'Longueur', 'm'), CalculatorInput('width', 'Largeur', 'm'), CalculatorInput('depth', 'Épaisseur', 'm')]),
    CalculatorDefinition(kind: CalculatorKind.footing, title: 'Semelles isolées', description: 'Calculez le béton pour des semelles identiques.', category: CalculatorCategory.structure, icon: 'footing', assumption: 'Les semelles sont modélisées comme des pavés droits; les redans ne sont pas pris en compte.', inputs: [CalculatorInput('count', 'Nombre de semelles', 'unités'), CalculatorInput('length', 'Longueur', 'm'), CalculatorInput('width', 'Largeur', 'm'), CalculatorInput('thickness', 'Hauteur', 'm')]),
    CalculatorDefinition(kind: CalculatorKind.groundBeam, title: 'Longrines et poutres', description: 'Calculez le volume de longrines ou de poutres rectangulaires.', category: CalculatorCategory.structure, icon: 'beam', assumption: 'Section constante; les recouvrements, nœuds et pertes de coulage sont exclus.', inputs: [CalculatorInput('count', 'Nombre de poutres', 'unités'), CalculatorInput('length', 'Longueur unitaire', 'm'), CalculatorInput('width', 'Largeur', 'm'), CalculatorInput('height', 'Hauteur', 'm')]),
    CalculatorDefinition(kind: CalculatorKind.excavation, title: 'Excavation', description: 'Estimez le volume de fouille à partir de ses dimensions.', category: CalculatorCategory.structure, icon: 'dig', assumption: 'Fouille prismatique à parois verticales; talus, foisonnement et déblais ne sont pas inclus.', inputs: [CalculatorInput('length', 'Longueur', 'm'), CalculatorInput('width', 'Largeur', 'm'), CalculatorInput('depth', 'Profondeur', 'm')]),
    CalculatorDefinition(kind: CalculatorKind.slab, title: 'Dalle et chape', description: 'Calculez le volume de béton ou de mortier de sol.', category: CalculatorCategory.structure, icon: 'slab', assumption: 'Épaisseur uniforme sur une surface rectangulaire; les pertes ne sont pas incluses.', inputs: [CalculatorInput('length', 'Longueur', 'm'), CalculatorInput('width', 'Largeur', 'm'), CalculatorInput('thickness', 'Épaisseur', 'm')]),
    CalculatorDefinition(kind: CalculatorKind.reinforcement, title: 'Acier d’armature', description: 'Estimez la masse d’acier à partir du nombre et de la longueur des barres.', category: CalculatorCategory.structure, icon: 'steel', assumption: 'Masse linéique théorique d = diamètre en mm : d²/162 kg/m; les ancrages et chutes sont exclus.', inputs: [CalculatorInput('barCount', 'Nombre de barres', 'unités'), CalculatorInput('barLength', 'Longueur unitaire', 'm'), CalculatorInput('diameter', 'Diamètre nominal', 'mm', initialValue: 12), CalculatorInput('overlapPercent', 'Recouvrements estimés', '%', initialValue: 10)]),
    CalculatorDefinition(kind: CalculatorKind.tiling, title: 'Carrelage', description: 'Estimez le nombre de carreaux avec une marge de coupe.', category: CalculatorCategory.finishing, icon: 'tile', assumption: 'Pose orthogonale; chutes liées aux motifs complexes et carreaux de réserve sont couvertes par la marge.', inputs: [CalculatorInput('area', 'Surface à carreler', 'm²'), CalculatorInput('tileLength', 'Longueur du carreau', 'm', initialValue: 0.6), CalculatorInput('tileWidth', 'Largeur du carreau', 'm', initialValue: 0.6), CalculatorInput('wastePercent', 'Marge de coupe', '%', initialValue: 10)]),
    CalculatorDefinition(kind: CalculatorKind.painting, title: 'Peinture', description: 'Estimez le volume de peinture en fonction du rendement et des couches.', category: CalculatorCategory.finishing, icon: 'paint', assumption: 'Le rendement est celui indiqué par le fabricant. L’absorption du support doit être prise en compte dans ce rendement.', inputs: [CalculatorInput('area', 'Surface à peindre', 'm²'), CalculatorInput('coverage', 'Rendement de la peinture', 'm²/L', initialValue: 10), CalculatorInput('coats', 'Nombre de couches', 'couches', initialValue: 2), CalculatorInput('wastePercent', 'Marge', '%', initialValue: 5)]),
    CalculatorDefinition(kind: CalculatorKind.plaster, title: 'Enduit et crépissage', description: 'Estimez le volume d’enduit selon la surface et l’épaisseur.', category: CalculatorCategory.finishing, icon: 'plaster', assumption: 'Épaisseur moyenne uniforme; les défauts de planéité et la formulation du produit doivent être évalués sur chantier.', inputs: [CalculatorInput('area', 'Surface à enduire', 'm²'), CalculatorInput('thicknessMm', 'Épaisseur moyenne', 'mm', initialValue: 15), CalculatorInput('dryFactor', 'Coefficient de préparation', '×', initialValue: 1.15)]),
    CalculatorDefinition(kind: CalculatorKind.roofing, title: 'Couverture de toiture', description: 'Estimez la surface développée et le nombre de panneaux.', category: CalculatorCategory.finishing, icon: 'roof', assumption: 'Le coefficient de pente multiplie la projection horizontale. Le recouvrement utile du panneau est à saisir.', inputs: [CalculatorInput('length', 'Longueur projetée', 'm'), CalculatorInput('width', 'Largeur projetée', 'm'), CalculatorInput('slopeFactor', 'Coefficient de pente', '×', initialValue: 1.12), CalculatorInput('panelCoverage', 'Surface utile d’un panneau', 'm²', initialValue: 2), CalculatorInput('wastePercent', 'Marge de recouvrement/chute', '%', initialValue: 10)]),
    CalculatorDefinition(kind: CalculatorKind.stairs, title: 'Escalier', description: 'Estimez le volume des marches d’un escalier droit.', category: CalculatorCategory.structure, icon: 'stairs', assumption: 'Somme géométrique des marches prismatiques; paillasse inclinée, paliers et armatures sont exclus.', inputs: [CalculatorInput('stepCount', 'Nombre de marches', 'marches'), CalculatorInput('width', 'Largeur de l’escalier', 'm'), CalculatorInput('tread', 'Giron', 'm', initialValue: 0.28), CalculatorInput('rise', 'Hauteur de marche', 'm', initialValue: 0.17)]),
    CalculatorDefinition(kind: CalculatorKind.earthworks, title: 'Terrassement', description: 'Calculez le volume en place et le volume foisonné estimé.', category: CalculatorCategory.structure, icon: 'earth', assumption: 'Le coefficient de foisonnement dépend du sol et doit être ajusté selon l’étude géotechnique.', inputs: [CalculatorInput('length', 'Longueur', 'm'), CalculatorInput('width', 'Largeur', 'm'), CalculatorInput('depth', 'Profondeur moyenne', 'm'), CalculatorInput('swellFactor', 'Coefficient de foisonnement', '×', initialValue: 1.2)]),
    CalculatorDefinition(kind: CalculatorKind.cutFill, title: 'Déblai et remblai', description: 'Comparez le volume de déblai au volume nécessaire au remblai.', category: CalculatorCategory.structure, icon: 'cutfill', assumption: 'Comparaison de volumes géométriques; aptitude du sol, compactage et foisonnement sont exclus.', inputs: [CalculatorInput('cutVolume', 'Volume de déblai', 'm³'), CalculatorInput('fillVolume', 'Volume de remblai nécessaire', 'm³')]),
    CalculatorDefinition(kind: CalculatorKind.electrical, title: 'Estimation électrique', description: 'Estimez les points électriques et une longueur de gaine indicative.', category: CalculatorCategory.networks, icon: 'electric', assumption: 'Le nombre de points par pièce et la longueur moyenne de gaine sont configurables; ce calcul ne remplace pas un plan électrique.', inputs: [CalculatorInput('roomCount', 'Nombre de pièces', 'pièces'), CalculatorInput('lightsPerRoom', 'Points lumineux par pièce', 'points', initialValue: 1), CalculatorInput('outletsPerRoom', 'Prises par pièce', 'points', initialValue: 4), CalculatorInput('conduitPerPoint', 'Gaine moyenne par point', 'm', initialValue: 8), CalculatorInput('wastePercent', 'Marge de coupe', '%', initialValue: 10)]),
    CalculatorDefinition(kind: CalculatorKind.plumbing, title: 'Estimation plomberie', description: 'Estimez les conduites et raccords à partir du nombre d’appareils.', category: CalculatorCategory.networks, icon: 'plumbing', assumption: 'Longueur moyenne par appareil à ajuster au tracé réel; les diamètres et pertes de charge ne sont pas calculés.', inputs: [CalculatorInput('fixtureCount', 'Nombre d’appareils', 'unités'), CalculatorInput('pipePerFixture', 'Longueur moyenne de conduite', 'm', initialValue: 6), CalculatorInput('wastePercent', 'Marge de coupe', '%', initialValue: 10)]),
    CalculatorDefinition(kind: CalculatorKind.wastage, title: 'Marge de pertes', description: 'Ajoutez une marge de coupe ou de perte à une quantité de base.', category: CalculatorCategory.estimation, icon: 'waste', assumption: 'Le taux est saisi par l’utilisateur et n’est pas présumé identique pour tous les matériaux.', inputs: [CalculatorInput('quantity', 'Quantité de base', 'unités'), CalculatorInput('wastePercent', 'Marge de pertes', '%')]),
    CalculatorDefinition(kind: CalculatorKind.cost, title: 'Estimation de coût', description: 'Calculez un montant indicatif à partir d’une quantité et d’un prix unitaire.', category: CalculatorCategory.estimation, icon: 'cost', assumption: 'Le prix et la devise sont fournis par l’utilisateur. Taxes, transport et variations de marché ne sont pas inclus.', inputs: [CalculatorInput('quantity', 'Quantité', 'unités'), CalculatorInput('unitPrice', 'Prix unitaire', 'FCFA'), CalculatorInput('contingencyPercent', 'Provision pour aléas', '%', initialValue: 0)]),
  ];

  static List<CalculatorDefinition> forCategory(CalculatorCategory category) => definitions.where((item) => item.category == category).toList();
}

abstract final class CalculatorEngine {
  static CalculationResult calculate(CalculatorKind kind, Map<String, double> v) {
    for (final value in v.values) {
      if (!value.isFinite || value < 0) throw ArgumentError('Les valeurs doivent être finies et positives ou nulles.');
    }
    double positive(String key) {
      final value = v[key];
      if (value == null || value <= 0) throw ArgumentError('La valeur $key doit être supérieure à zéro.');
      return value;
    }
    double nonNegative(String key) {
      final value = v[key];
      if (value == null || value < 0) throw ArgumentError('La valeur $key ne peut pas être négative.');
      return value;
    }
    double percent(String key) {
      final value = nonNegative(key);
      if (value > 100) throw ArgumentError('Le taux $key doit être compris entre 0 et 100 %.');
      return value / 100;
    }
    CalculationResult result(List<CalculationMetric> metrics, String formula) => CalculationResult(metrics: metrics, formula: formula);
    CalculationMetric metric(String label, double value, String unit) => CalculationMetric(label, value, unit);
    double volume() => positive('volume');
    double dryVolume() => volume() * positive('dryFactor');
    double parts(List<String> keys) => keys.fold<double>(0, (sum, key) => sum + positive(key));

    switch (kind) {
      case CalculatorKind.concreteMaterials:
        final dry = dryVolume();
        final total = parts(['cementParts','sandParts','gravelParts']);
        final cementKg = dry * positive('cementParts') / total * positive('cementDensity');
        final bags = cementKg / positive('bagWeight');
        return result([metric('Volume de béton', volume(), 'm³'), metric('Ciment', bags.ceilToDouble(), 'sacs'), metric('Masse de ciment', cementKg, 'kg'), metric('Sable', dry * positive('sandParts') / total, 'm³'), metric('Gravier', dry * positive('gravelParts') / total, 'm³')], 'V sec = V béton × coefficient; chaque constituant suit sa part du mélange.');
      case CalculatorKind.cement:
        final dry = dryVolume(); final total = positive('cementParts') + positive('otherParts');
        final kg = dry * positive('cementParts') / total * positive('cementDensity');
        return result([metric('Ciment', (kg / positive('bagWeight')).ceilToDouble(), 'sacs'), metric('Masse de ciment', kg, 'kg')], 'Sacs = V × coefficient sec × part ciment × masse volumique / masse du sac.');
      case CalculatorKind.sand:
      case CalculatorKind.gravel:
        final sand = kind == CalculatorKind.sand; final key = sand ? 'sandParts' : 'gravelParts';
        final amount = dryVolume() * positive(key) / (positive(key) + positive('otherParts'));
        return result([metric(sand ? 'Sable estimé' : 'Gravier estimé', amount, 'm³'), metric(sand ? 'Sable' : 'Gravier', amount * 1000, 'L')], 'V constituant = V béton × coefficient sec × part / total des parts.');
      case CalculatorKind.masonryBlocks:
        final area = positive('length') * positive('height'); final tile = positive('blockLength') * positive('blockHeight');
        final count = area / tile * (1 + percent('wastePercent'));
        return result([metric('Surface du mur', area, 'm²'), metric('Blocs nécessaires', count.ceilToDouble(), 'blocs')], 'Blocs = surface / surface utile d’un bloc × (1 + marge).');
      case CalculatorKind.mortar:
        final amount = positive('length') * positive('height') * positive('jointThickness') * positive('dryFactor');
        return result([metric('Mortier préparé', amount, 'm³'), metric('Mortier préparé', amount * 1000, 'L')], 'V = longueur × hauteur × épaisseur équivalente × coefficient.');
      case CalculatorKind.foundations:
      case CalculatorKind.footing:
      case CalculatorKind.groundBeam:
        final third = kind == CalculatorKind.groundBeam ? positive('height') : kind == CalculatorKind.footing ? positive('thickness') : positive('depth');
        final amount = positive('count') * positive('length') * positive('width') * third;
        return result([metric('Volume total', amount, 'm³'), metric('Volume total', amount * 1000, 'L')], 'V = nombre × longueur × largeur × hauteur.');
      case CalculatorKind.excavation:
        final amount = positive('length') * positive('width') * positive('depth');
        return result([metric('Volume excavé en place', amount, 'm³')], 'V = longueur × largeur × profondeur.');
      case CalculatorKind.slab:
        final amount = positive('length') * positive('width') * positive('thickness');
        return result([metric('Volume de dalle/chape', amount, 'm³'), metric('Surface', positive('length') * positive('width'), 'm²')], 'V = longueur × largeur × épaisseur.');
      case CalculatorKind.reinforcement:
        final length = positive('barCount') * positive('barLength') * (1 + percent('overlapPercent'));
        final diameter = positive('diameter'); final mass = length * diameter * diameter / 162;
        return result([metric('Longueur avec recouvrements', length, 'm'), metric('Acier estimé', mass, 'kg')], 'Masse linéique théorique = diamètre² / 162 kg/m.');
      case CalculatorKind.tiling:
        final tileArea = positive('tileLength') * positive('tileWidth');
        final count = positive('area') / tileArea * (1 + percent('wastePercent'));
        return result([metric('Carreaux nécessaires', count.ceilToDouble(), 'carreaux'), metric('Surface à couvrir', positive('area') * (1 + percent('wastePercent')), 'm²')], 'Nombre = surface / surface d’un carreau × (1 + marge).');
      case CalculatorKind.painting:
        final liters = positive('area') / positive('coverage') * positive('coats') * (1 + percent('wastePercent'));
        return result([metric('Peinture nécessaire', liters, 'L'), metric('Surface totale des couches', positive('area') * positive('coats'), 'm²')], 'Litres = surface × couches / rendement × (1 + marge).');
      case CalculatorKind.plaster:
        final amount = positive('area') * positive('thicknessMm') / 1000 * positive('dryFactor');
        return result([metric('Volume d’enduit', amount, 'm³'), metric('Volume d’enduit', amount * 1000, 'L')], 'V = surface × épaisseur en mètres × coefficient.');
      case CalculatorKind.roofing:
        final area = positive('length') * positive('width') * positive('slopeFactor');
        final panels = area / positive('panelCoverage') * (1 + percent('wastePercent'));
        return result([metric('Surface développée', area, 'm²'), metric('Panneaux nécessaires', panels.ceilToDouble(), 'panneaux')], 'Surface = projection × pente; panneaux = surface / couverture utile × marge.');
      case CalculatorKind.stairs:
        final steps = positive('stepCount');
        final amount = positive('width') * positive('tread') * positive('rise') * steps * (steps + 1) / 2;
        return result([metric('Volume des marches', amount, 'm³')], 'V = largeur × giron × hauteur × n(n+1)/2.');
      case CalculatorKind.earthworks:
        final inPlace = positive('length') * positive('width') * positive('depth');
        return result([metric('Volume en place', inPlace, 'm³'), metric('Volume foisonné estimé', inPlace * positive('swellFactor'), 'm³')], 'V foisonné = volume en place × coefficient de foisonnement.');
      case CalculatorKind.cutFill:
        final cut = nonNegative('cutVolume'); final fill = nonNegative('fillVolume'); final difference = cut - fill;
        return result([metric('Déblai', cut, 'm³'), metric('Remblai nécessaire', fill, 'm³'), metric(difference >= 0 ? 'Excédent géométrique' : 'Besoin géométrique', difference.abs(), 'm³')], 'Solde = volume de déblai − volume de remblai.');
      case CalculatorKind.electrical:
        final rooms = positive('roomCount');
        final points = rooms * (nonNegative('lightsPerRoom') + nonNegative('outletsPerRoom'));
        return result([metric('Points électriques estimés', points, 'points'), metric('Longueur de gaine indicative', points * positive('conduitPerPoint') * (1 + percent('wastePercent')), 'm')], 'Points = pièces × points configurés par pièce.');
      case CalculatorKind.plumbing:
        final fixtures = positive('fixtureCount');
        return result([metric('Appareils', fixtures, 'unités'), metric('Conduite indicative', fixtures * positive('pipePerFixture') * (1 + percent('wastePercent')), 'm')], 'Longueur = appareils × longueur moyenne × (1 + marge).');
      case CalculatorKind.wastage:
        final quantity = positive('quantity'); final extra = quantity * percent('wastePercent');
        return result([metric('Quantité de base', quantity, 'unités'), metric('Marge ajoutée', extra, 'unités'), metric('Quantité totale', quantity + extra, 'unités')], 'Total = quantité de base × (1 + taux de marge).');
      case CalculatorKind.cost:
        final subtotal = positive('quantity') * nonNegative('unitPrice'); final total = subtotal * (1 + percent('contingencyPercent'));
        return result([metric('Sous-total', subtotal, 'FCFA'), metric('Montant avec provision', total, 'FCFA')], 'Montant = quantité × prix unitaire × (1 + provision).');
    }
  }
}
