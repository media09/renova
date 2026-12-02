enum LengthUnit {
  meters(label: 'Mètres (m)', metersPerUnit: 1),
  centimeters(label: 'Centimètres (cm)', metersPerUnit: 0.01),
  millimeters(label: 'Millimètres (mm)', metersPerUnit: 0.001);

  const LengthUnit({required this.label, required this.metersPerUnit});
  final String label;
  final double metersPerUnit;

  String get symbol => switch (this) {
    LengthUnit.meters => 'm',
    LengthUnit.centimeters => 'cm',
    LengthUnit.millimeters => 'mm',
  };
}

class ConcreteVolume {
  const ConcreteVolume._(this.cubicMeters);

  final double cubicMeters;
  double get cubicMetersInLiters => cubicMeters * 1000;

  static ConcreteVolume calculate({
    required double length,
    required double width,
    required double thickness,
    required LengthUnit unit,
  }) {
    if (![
      length,
      width,
      thickness,
    ].every((value) => value.isFinite && value > 0)) {
      throw ArgumentError(
        'Les dimensions doivent être des nombres finis supérieurs à zéro.',
      );
    }
    final cubicMeters =
        length *
        width *
        thickness *
        unit.metersPerUnit *
        unit.metersPerUnit *
        unit.metersPerUnit;
    if (!cubicMeters.isFinite) {
      throw ArgumentError(
        'Le volume calculé dépasse la plage prise en charge.',
      );
    }
    return ConcreteVolume._(cubicMeters);
  }
}
