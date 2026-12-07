class TakeoffCalculation {
  const TakeoffCalculation({required this.quantity, required this.unit, required this.formula, required this.assumptions, required this.materials});
  final double quantity;
  final String unit;
  final String formula;
  final String assumptions;
  final List<TakeoffMaterial> materials;
}
class TakeoffMaterial {
  const TakeoffMaterial({required this.name, required this.quantity, required this.unit, required this.wastePercent, this.unitPrice = 0, this.materialId, required this.basis});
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
    'concrete': 'Béton armé / béton non armé',
    'masonry': 'Maçonnerie en blocs',
    'slab': 'Dalle ou chape',
    'excavation': 'Fouille / excavation',
    'tiling': 'Carrelage',
    'painting': 'Peinture',
    'custom': 'Ouvrage personnalisé',
  };
  static TakeoffCalculation calculate({
    required String category, required double length, required double width,
    required double height, required double count, required double wastePercent,
    double cementKgPerM3 = 350, double sandM3PerM3 = 0.45,
    double gravelM3PerM3 = 0.80, double blockPerM2 = 12.5,
  }) {
    if ([length, width, height, count, wastePercent].any((v) => !v.isFinite || v < 0)) {
      throw ArgumentError('Les dimensions doivent être des nombres positifs ou nuls.');
    }
    if (wastePercent > 100) throw ArgumentError('La marge de perte ne peut pas dépasser 100 %.');
    final double quantity;
    final String unit;
    final String formula;
    final String assumptions;
    final List<TakeoffMaterial> materials = [];
    switch (category) {
      case 'concrete':
      case 'slab':
        quantity = length * width * height * count;
        unit = 'm³';
        formula = 'Longueur × largeur × épaisseur/hauteur × nombre';
        assumptions = 'Volume géométrique. Le dosage est une hypothèse de métré modifiable, pas une formulation certifiée.';
        if (quantity > 0) {
          materials.addAll([
            TakeoffMaterial(name: 'Ciment (sac de 50 kg)', quantity: quantity * cementKgPerM3 / 50, unit: 'sac', wastePercent: wastePercent, basis: '$cementKgPerM3 kg de ciment par m³'),
            TakeoffMaterial(name: 'Sable', quantity: quantity * sandM3PerM3, unit: 'm³', wastePercent: wastePercent, basis: '$sandM3PerM3 m³ par m³ de béton'),
            TakeoffMaterial(name: 'Gravier', quantity: quantity * gravelM3PerM3, unit: 'm³', wastePercent: wastePercent, basis: '$gravelM3PerM3 m³ par m³ de béton'),
            TakeoffMaterial(name: 'Eau de gâchage (indicatif)', quantity: quantity * 175, unit: 'L', wastePercent: 0, basis: '175 L par m³ indicatif; à adapter à l’humidité et à la formulation'),
          ]);
        }
        break;
      case 'masonry':
        quantity = length * height * count;
        unit = 'm²';
        formula = 'Longueur × hauteur × nombre de murs';
        assumptions = 'Surface brute. Déduire portes et fenêtres avant validation. Le format des blocs et les joints influencent le rendement.';
        if (quantity > 0) {
          materials.addAll([
            TakeoffMaterial(name: 'Blocs de maçonnerie', quantity: quantity * blockPerM2, unit: 'unité', wastePercent: wastePercent, basis: '$blockPerM2 blocs par m², à adapter au format'),
            TakeoffMaterial(name: 'Ciment pour mortier (indicatif)', quantity: quantity * 0.20, unit: 'sac', wastePercent: wastePercent, basis: '0,20 sac par m², hypothèse à ajuster au dosage et aux joints'),
            TakeoffMaterial(name: 'Sable pour mortier (indicatif)', quantity: quantity * 0.025, unit: 'm³', wastePercent: wastePercent, basis: '0,025 m³ par m², hypothèse à ajuster'),
          ]);
        }
        break;
      case 'excavation':
        quantity = length * width * height * count;
        unit = 'm³';
        formula = 'Longueur × largeur × profondeur × nombre';
        assumptions = 'Fouille prismatique à parois verticales. Talus, foisonnement, blindage et évacuation non inclus.';
        break;
      case 'tiling':
        quantity = length * width * count;
        unit = 'm²';
        formula = 'Longueur × largeur × nombre de surfaces';
        assumptions = 'Surface nette à carreler; les motifs complexes et réserves spéciales nécessitent une marge distincte.';
        if (quantity > 0) {
          materials.addAll([
            TakeoffMaterial(name: 'Carrelage', quantity: quantity, unit: 'm²', wastePercent: wastePercent, basis: 'Surface mesurée + marge de coupe'),
            TakeoffMaterial(name: 'Colle à carrelage', quantity: quantity * 4, unit: 'kg', wastePercent: wastePercent, basis: '4 kg/m² indicatif; vérifier la fiche fabricant et le peigne'),
            TakeoffMaterial(name: 'Joint de carrelage', quantity: quantity * 0.25, unit: 'kg', wastePercent: wastePercent, basis: '0,25 kg/m² indicatif; dépend du format et de la largeur des joints'),
          ]);
        }
        break;
      case 'painting':
        quantity = length * height * count;
        unit = 'm²';
        formula = 'Longueur × hauteur × nombre de surfaces';
        assumptions = 'Surface brute avant déduction des ouvertures. Quantité de peinture à calculer selon le rendement fabricant et le nombre de couches.';
        if (quantity > 0) {
          materials.add(TakeoffMaterial(name: 'Peinture', quantity: quantity * 2 / 10, unit: 'L', wastePercent: wastePercent, basis: '2 couches et rendement indicatif de 10 m²/L; remplacer par la fiche fabricant'));
        }
        break;
      default:
        quantity = length * width * count;
        unit = 'm²';
        formula = 'Longueur × largeur × nombre';
        assumptions = 'Ouvrage personnalisé : la quantité est calculée géométriquement. Ajouter les matériaux et hypothèses adaptés avant validation.';
    }
    if (!quantity.isFinite || quantity < 0) throw ArgumentError('Le résultat du calcul est invalide.');
    return TakeoffCalculation(quantity: quantity, unit: unit, formula: formula, assumptions: assumptions, materials: materials);
  }
  static Map<String, double> consolidate(Iterable<TakeoffMaterial> materials) {
    final totals = <String, double>{};
    for (final material in materials) {
      final key = material.name + '|||' + material.unit;
      totals.update(key, (value) => value + material.quantityWithWaste, ifAbsent: () => material.quantityWithWaste);
    }
    return totals;
  }
}
