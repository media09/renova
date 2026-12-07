/// Moteur de métré RENOVA : calculs déterministes exécutés localement.
class TakeoffCalculation {
  const TakeoffCalculation({
    required this.quantity, required this.unit, required this.formula,
    required this.assumptions, required this.materials,
  });
  final double quantity;
  final String unit;
  final String formula;
  final String assumptions;
  final List<TakeoffMaterial> materials;
}

class TakeoffMaterial {
  const TakeoffMaterial({
    required this.name, required this.quantity, required this.unit,
    required this.wastePercent, this.unitPrice = 0, this.materialId,
    required this.basis,
  });
  final String name;
  final double quantity;
  final String unit;
  final double wastePercent;
  final double unitPrice;
  final String? materialId;
  final String basis;
  double get quantityWithWaste => quantity * (1 + wastePercent / 100);
  double get estimatedTotal => quantityWithWaste * unitPrice;
}

class TakeoffEngine {
  static const categories = <String, String>{
    'concrete': 'Béton (poteau, poutre, semelle)',
    'slab': 'Dalle en béton',
    'masonry': 'Maçonnerie en blocs',
    'excavation': 'Fouille / excavation',
    'backfill': 'Remblai',
    'tiling': 'Carrelage / faïence',
    'painting': 'Peinture',
    'plaster': 'Enduit / crépissage',
    'screed': 'Chape',
    'roofing': 'Couverture de toiture',
    'formwork': 'Coffrage',
    'steel': 'Estimation indicative d’acier',
    'waterproofing': 'Étanchéité',
    'paving': 'Pavage / dallage extérieur',
    'staircase': 'Escalier en béton (estimation géométrique)',
    'fence': 'Mur de clôture',
    'doors_windows': 'Portes et fenêtres (surfaces)',
    'electrical': 'Électricité (câbles et gaines)',
    'plumbing': 'Plomberie (canalisations)',
    'drainage': 'Drainage / tranchée technique',
    'gutters': 'Gouttières / chéneaux',
    'septic_tank': 'Volume utile de fosse / réservoir',
    'pool': 'Volume de piscine / bassin',
    'reinforcement': 'Poids de barres d’acier (diamètre connu)',
    'custom': 'Ouvrage personnalisé',
  };

  /// Toutes les dimensions sont en mètres. Les rendements et dosages sont
  /// des hypothèses modifiables et non des prescriptions structurelles.
  static TakeoffCalculation calculate({
    required String category,
    required double length,
    required double width,
    required double height,
    required double count,
    required double wastePercent,
    double cementKgPerM3 = 350,
    double sandM3PerM3 = 0.45,
    double gravelM3PerM3 = 0.80,
    double blockPerM2 = 12.5,
    double openingAreaM2 = 0,
    double bagWeightKg = 50,
    double paintYieldM2PerL = 10,
    double paintCoats = 2,
    double plasterThicknessM = 0.015,
    double roofSlopeFactor = 1.10,
    double steelKgPerM3 = 100,
    double backfillCompactionFactor = 1.15,
    double barDiameterMm = 12,
  }) {
    final values = [
      length, width, height, count, wastePercent, cementKgPerM3,
      sandM3PerM3, gravelM3PerM3, blockPerM2, openingAreaM2,
      bagWeightKg, paintYieldM2PerL, paintCoats, plasterThicknessM,
      roofSlopeFactor, steelKgPerM3, backfillCompactionFactor, barDiameterMm,
    ];
    if (values.any((v) => !v.isFinite || v < 0)) {
      throw ArgumentError('Les paramètres doivent être des nombres finis positifs ou nuls.');
    }
    if (length == 0 || width == 0 || count == 0) {
      throw ArgumentError('La longueur, la largeur et le nombre doivent être supérieurs à zéro.');
    }
    if (wastePercent > 100 || openingAreaM2 > length * (category == 'masonry' || category == 'painting' || category == 'plaster' || category == 'fence' ? height : width) * count) {
      throw ArgumentError('La marge ou la surface des ouvertures est invalide.');
    }
    if (bagWeightKg == 0 || paintYieldM2PerL == 0 || backfillCompactionFactor == 0 || (category == 'reinforcement' && barDiameterMm == 0)) {
      throw ArgumentError('Le poids du sac, le rendement et le coefficient doivent être supérieurs à zéro.');
    }

    double quantity;
    String unit;
    String formula;
    String assumptions;
    final materials = <TakeoffMaterial>[];
    final area = length * width * count;
    final wallArea = length * height * count - openingAreaM2;
    final volume = length * width * height * count;

    void add(String name, double amount, String materialUnit, String basis,
        {double? loss}) {
      if (amount > 0) {
        materials.add(TakeoffMaterial(
          name: name, quantity: amount, unit: materialUnit,
          wastePercent: loss ?? wastePercent, basis: basis,
        ));
      }
    }

    switch (category) {
      case 'concrete':
      case 'slab':
        quantity = volume;
        unit = 'm³';
        formula = 'Longueur × largeur × épaisseur/hauteur × nombre';
        assumptions = 'Volume géométrique. Dosage et granulats indicatifs, à confirmer selon formulation, humidité et granulométrie.';
        final cementKg = quantity * cementKgPerM3;
        add('Ciment (sac de ${bagWeightKg.toStringAsFixed(0)} kg)', cementKg / bagWeightKg, 'sac', '${cementKgPerM3.toStringAsFixed(0)} kg/m³ ÷ ${bagWeightKg.toStringAsFixed(0)} kg/sac');
        add('Sable', quantity * sandM3PerM3, 'm³', '${sandM3PerM3.toStringAsFixed(3)} m³/m³');
        add('Gravier', quantity * gravelM3PerM3, 'm³', '${gravelM3PerM3.toStringAsFixed(3)} m³/m³');
        add('Eau de gâchage (indicatif)', quantity * 175, 'L', '175 L/m³ indicatifs; ajuster à la formulation et à l’humidité', loss: 0);
        break;
      case 'masonry':
        quantity = wallArea;
        unit = 'm²';
        formula = '(Longueur × hauteur × nombre) − ouvertures';
        assumptions = 'Surface nette. Le nombre de blocs dépend du format réel et de l’épaisseur des joints.';
        add('Blocs de maçonnerie', quantity * blockPerM2, 'unité', '${blockPerM2.toStringAsFixed(2)} blocs/m²');
        add('Ciment pour mortier (indicatif)', quantity * 0.20, 'sac', '0,20 sac/m², à recalculer selon joints et dosage');
        add('Sable pour mortier (indicatif)', quantity * 0.025, 'm³', '0,025 m³/m², hypothèse de métré');
        break;
      case 'excavation':
        quantity = volume;
        unit = 'm³';
        formula = 'Longueur × largeur × profondeur × nombre';
        assumptions = 'Volume en place à parois verticales. Talus, blindage, foisonnement et transport non inclus.';
        break;
      case 'backfill':
        quantity = volume;
        unit = 'm³';
        formula = 'Longueur × largeur × épaisseur × nombre';
        assumptions = 'Volume compacté estimé. Le volume à approvisionner applique un coefficient de ${backfillCompactionFactor.toStringAsFixed(2)}; à ajuster au sol et au compactage.';
        add('Matériau de remblai à approvisionner', quantity * backfillCompactionFactor, 'm³', 'Volume compacté × coefficient de foisonnement/compactage');
        break;
      case 'tiling':
        quantity = area - openingAreaM2;
        unit = 'm²';
        formula = 'Longueur × largeur × nombre − réservations';
        assumptions = 'Surface nette. Vérifier calepinage, format, largeur des joints et support.';
        add('Carrelage', quantity, 'm²', 'Surface nette avant marge de coupe');
        add('Colle à carrelage', quantity * 4, 'kg', '4 kg/m² indicatifs; consulter la fiche fabricant');
        add('Joint de carrelage', quantity * 0.25, 'kg', '0,25 kg/m² indicatifs; dépend des carreaux et joints');
        break;
      case 'painting':
        quantity = wallArea;
        unit = 'm²';
        formula = '(Longueur × hauteur × nombre) − ouvertures';
        assumptions = 'Surface nette. La consommation dépend du support, de la peinture, du rendement fabricant et du nombre de couches.';
        add('Peinture', quantity * paintCoats / paintYieldM2PerL, 'L', '${paintCoats.toStringAsFixed(0)} couche(s) ÷ ${paintYieldM2PerL.toStringAsFixed(1)} m²/L');
        break;
      case 'plaster':
        quantity = wallArea;
        unit = 'm²';
        formula = '(Longueur × hauteur × nombre) − ouvertures';
        assumptions = 'Surface nette. Épaisseur indicative de ${(plasterThicknessM * 1000).toStringAsFixed(0)} mm; adapter à la planéité et au système d’enduit.';
        final plasterVolume = quantity * plasterThicknessM;
        add('Ciment pour enduit (indicatif)', plasterVolume * 300 / bagWeightKg, 'sac', '300 kg/m³ d’enduit × épaisseur');
        add('Sable fin pour enduit', plasterVolume, 'm³', 'Volume d’enduit géométrique; foisonnement non inclus');
        break;
      case 'screed':
        quantity = volume;
        unit = 'm³';
        formula = 'Longueur × largeur × épaisseur × nombre';
        assumptions = 'Volume géométrique de chape. Dosage indicatif; ne remplace pas la prescription du système de sol.';
        add('Ciment pour chape', quantity * cementKgPerM3 / bagWeightKg, 'sac', '${cementKgPerM3.toStringAsFixed(0)} kg/m³ ÷ sac de ${bagWeightKg.toStringAsFixed(0)} kg');
        add('Sable pour chape', quantity * 0.90, 'm³', '0,90 m³/m³ indicatif');
        break;
      case 'roofing':
        quantity = area * roofSlopeFactor;
        unit = 'm²';
        formula = 'Projection au sol × coefficient de pente';
        assumptions = 'Surface inclinée estimée par coefficient ${roofSlopeFactor.toStringAsFixed(2)}. Débordements, recouvrements et découpes doivent être précisés.';
        add('Couverture (surface)', quantity, 'm²', 'Surface inclinée avant recouvrements');
        break;
      case 'formwork':
        quantity = 2 * (length + width) * height * count + area;
        unit = 'm²';
        formula = '2 × (longueur + largeur) × hauteur + surface supérieure';
        assumptions = 'Estimation simplifiée des faces latérales et du fond; adapter aux faces réellement coffrées et aux réemplois.';
        add('Surface de coffrage', quantity, 'm²', 'Surface géométrique de contact');
        break;
      case 'steel':
        quantity = volume * steelKgPerM3;
        unit = 'kg';
        formula = 'Volume de béton × ratio indicatif kg d’acier/m³';
        assumptions = 'Ordre de grandeur budgétaire uniquement. Ne constitue jamais un plan de ferraillage, un calcul de section ou une prescription structurelle.';
        add('Acier (estimation non structurelle)', quantity, 'kg', '${steelKgPerM3.toStringAsFixed(0)} kg/m³ indicatifs', loss: wastePercent);
        break;
      case 'waterproofing':
        quantity = area;
        unit = 'm²';
        formula = 'Longueur × largeur × nombre de surfaces';
        assumptions = 'Surface à traiter avant relevés, recouvrements et remontées. Respecter le système et les consommations du fabricant.';
        add('Système d’étanchéité', quantity, 'm²', 'Surface nette avant relevés et recouvrements');
        break;
      case 'paving':
        quantity = area;
        unit = 'm²';
        formula = 'Longueur × largeur × nombre de surfaces';
        assumptions = 'Surface de pavage. L’épaisseur saisie sert à estimer le lit de fondation; vérifier la structure de chaussée et le compactage.';
        add('Pavés / dalles extérieures', quantity, 'm²', 'Surface nette avant découpes');
        add('Lit de sable', quantity * 0.03, 'm³', 'Épaisseur indicative de 3 cm');
        add('Grave de fondation', quantity * height, 'm³', 'Surface × épaisseur de fondation saisie');
        break;
      case 'staircase':
        quantity = width * length * height / 2 * count;
        unit = 'm³';
        formula = 'Largeur de volée × développement horizontal × hauteur totale ÷ 2';
        assumptions = 'Approximation du volume du prisme triangulaire des marches. La paillasse, les paliers, les limons et les armatures doivent être ajoutés séparément.';
        add('Béton d’escalier (volume géométrique)', quantity, 'm³', 'Prisme triangulaire simplifié');
        break;
      case 'fence':
        quantity = wallArea;
        unit = 'm²';
        formula = '(Longueur × hauteur × nombre) − ouvertures';
        assumptions = 'Surface nette du mur de clôture; poteaux, chaînages, semelles et portails non inclus.';
        add('Blocs de clôture', quantity * blockPerM2, 'unité', '${blockPerM2.toStringAsFixed(2)} blocs/m²');
        add('Ciment pour mortier (indicatif)', quantity * 0.20, 'sac', '0,20 sac/m² indicatif');
        add('Sable pour mortier (indicatif)', quantity * 0.025, 'm³', '0,025 m³/m² indicatif');
        break;
      case 'doors_windows':
        quantity = area;
        unit = 'm²';
        formula = 'Largeur × hauteur de baie × nombre';
        assumptions = 'Surface géométrique des baies. Les dimensions de fabrication, jeux de pose, dormants et accessoires sont à vérifier séparément.';
        break;
      case 'electrical':
        quantity = length * count;
        unit = 'm';
        formula = 'Longueur de parcours × nombre de circuits / lignes';
        assumptions = 'Longueur de parcours saisie manuellement. Prévoir les remontées, réserves, tableaux, sections et protections selon le schéma électrique.';
        add('Câble électrique (longueur estimée)', quantity, 'm', 'Longueur des parcours avant marge');
        add('Gaine / conduit (longueur estimée)', quantity, 'm', 'Un parcours de gaine par longueur saisie');
        break;
      case 'plumbing':
        quantity = length * count;
        unit = 'm';
        formula = 'Longueur de canalisation × nombre de lignes';
        assumptions = 'Longueur saisie manuellement. Diamètres, pression, pente, raccords, vannes et pertes de charge ne sont pas dimensionnés.';
        add('Canalisation (longueur)', quantity, 'm', 'Longueur de parcours avant marge');
        break;
      case 'drainage':
        quantity = volume;
        unit = 'm³';
        formula = 'Longueur × largeur de tranchée × profondeur × nombre';
        assumptions = 'Volume de fouille prismatique. Pente, lit de pose, diamètre, regards et évacuation sont à calculer séparément.';
        add('Canalisation de drainage', length * count, 'm', 'Longueur de tranchée');
        add('Lit de pose en sable (indicatif)', length * width * 0.10 * count, 'm³', 'Lit de pose de 10 cm indicatif');
        break;
      case 'gutters':
        quantity = length * count;
        unit = 'm';
        formula = 'Longueur développée × nombre de lignes';
        assumptions = 'Longueur de gouttières ou chéneaux. Descentes, crochets, raccords et pentes sont à compter séparément.';
        add('Gouttière / chéneau', quantity, 'm', 'Longueur développée avant marge');
        break;
      case 'septic_tank':
        quantity = volume;
        unit = 'm³';
        formula = 'Longueur intérieure × largeur intérieure × hauteur utile × nombre';
        assumptions = 'Volume géométrique utile brut. Cloisons, volume mort, garde libre, ventilation, étanchéité et règles sanitaires non inclus.';
        break;
      case 'pool':
        quantity = volume;
        unit = 'm³';
        formula = 'Longueur × largeur × profondeur moyenne × nombre';
        assumptions = 'Volume géométrique d’eau avec profondeur moyenne saisie. Fond incliné, marches, débordement et équipements non déduits.';
        break;
      case 'reinforcement':
        quantity = length * count * (barDiameterMm * barDiameterMm / 162);
        unit = 'kg';
        formula = 'Longueur d’une barre × nombre de barres × diamètre² ÷ 162';
        assumptions = 'Poids théorique de barres droites à partir du diamètre et des longueurs saisis. Le diamètre, le nombre, les longueurs, ancrages, recouvrements et façonnages doivent provenir du plan de ferraillage validé; aucun dimensionnement n’est effectué.';
        add('Acier à béton HA Ø${barDiameterMm.toStringAsFixed(0)} mm', quantity, 'kg', 'Masse linéique théorique Ø²/162 kg/m');
        break;
      case 'custom':
        quantity = area;
        unit = 'm²';
        formula = 'Longueur × largeur × nombre';
        assumptions = 'Ouvrage personnalisé : quantité géométrique. Ajouter manuellement les compositions et prix spécifiques.';
        break;
      default:
        throw ArgumentError('Catégorie de calcul inconnue : $category');
    }
    if (!quantity.isFinite || quantity < 0 || materials.any((m) => !m.quantity.isFinite)) {
      throw ArgumentError('Le résultat du calcul est invalide.');
    }
    return TakeoffCalculation(
      quantity: quantity, unit: unit, formula: formula,
      assumptions: assumptions, materials: materials,
    );
  }

  static Map<String, double> consolidate(Iterable<TakeoffMaterial> materials) {
    final totals = <String, double>{};
    for (final material in materials) {
      final key = '${material.name}|||${material.unit}';
      totals.update(key, (value) => value + material.quantityWithWaste,
          ifAbsent: () => material.quantityWithWaste);
    }
    return totals;
  }
}
