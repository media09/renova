import 'dart:math' as math;

/// Analyse pédagogique d'une poutre simplement appuyée sous charge uniformément répartie.
/// Unités d'entrée : L (m), q (kN/m), E (GPa), b et h (mm).
class SimplySupportedBeamResult {
  const SimplySupportedBeamResult({
    required this.leftReactionKn,
    required this.rightReactionKn,
    required this.maxShearKn,
    required this.maxMomentKnm,
    required this.maxDeflectionMm,
    required this.secondMomentOfAreaM4,
  });

  final double leftReactionKn;
  final double rightReactionKn;
  final double maxShearKn;
  final double maxMomentKnm;
  final double maxDeflectionMm;
  final double secondMomentOfAreaM4;
}

class BeamLaboratory {
  const BeamLaboratory();

  SimplySupportedBeamResult analyse({
    required double spanM,
    required double uniformLoadKnPerM,
    required double elasticModulusGpa,
    required double widthMm,
    required double heightMm,
  }) {
    final values = [spanM, uniformLoadKnPerM, elasticModulusGpa, widthMm, heightMm];
    if (values.any((value) => !value.isFinite)) {
      throw ArgumentError('Toutes les valeurs doivent être numériques et finies.');
    }
    if (spanM <= 0 || elasticModulusGpa <= 0 || widthMm <= 0 || heightMm <= 0) {
      throw ArgumentError('La portée, le module E et les dimensions de section doivent être positifs.');
    }
    if (uniformLoadKnPerM < 0) {
      throw ArgumentError('La charge répartie ne peut pas être négative dans ce modèle.');
    }

    final widthM = widthMm / 1000;
    final heightM = heightMm / 1000;
    final inertia = (widthM * math.pow(heightM, 3) / 12).toDouble();
    final elasticModulusKnPerM2 = elasticModulusGpa * 1000000;
    final reaction = uniformLoadKnPerM * spanM / 2;
    final maxMoment = (uniformLoadKnPerM * math.pow(spanM, 2) / 8).toDouble();
    final maxDeflectionM = 5 * uniformLoadKnPerM * math.pow(spanM, 4) /
        (384 * elasticModulusKnPerM2 * inertia);

    return SimplySupportedBeamResult(
      leftReactionKn: reaction,
      rightReactionKn: reaction,
      maxShearKn: reaction,
      maxMomentKnm: maxMoment,
      maxDeflectionMm: maxDeflectionM * 1000,
      secondMomentOfAreaM4: inertia,
    );
  }
}
