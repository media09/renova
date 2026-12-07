import 'package:flutter_test/flutter_test.dart';
import 'package:renova/features/takeoff/takeoff_engine.dart';

void main() {
  group('TakeoffEngine', () {
    test('calculates concrete volume and indicative materials', () {
      final result = TakeoffEngine.calculate(
        category: 'concrete',
        length: 2,
        width: 3,
        height: 0.15,
        count: 1,
        wastePercent: 5,
      );
      expect(result.quantity, closeTo(0.9, 0.00001));
      expect(result.unit, 'm³');
      expect(result.materials.first.name, contains('Ciment'));
      expect(result.materials.first.quantity, closeTo(6.3, 0.00001));
      expect(result.materials.first.quantityWithWaste, closeTo(6.615, 0.00001));
    });

    test('calculates masonry wall surface and block estimate', () {
      final result = TakeoffEngine.calculate(
        category: 'masonry',
        length: 10,
        width: 0.15,
        height: 3,
        count: 2,
        wastePercent: 5,
      );
      expect(result.quantity, 60);
      expect(result.unit, 'm²');
      expect(result.materials.first.name, 'Blocs de maçonnerie');
      expect(result.materials.first.quantity, 750);
    });

    test('consolidates identical material lines including waste', () {
      const rows = [
        TakeoffMaterial(name: 'Sable', quantity: 0.4, unit: 'm³', wastePercent: 5, basis: 'test'),
        TakeoffMaterial(name: 'Sable', quantity: 0.6, unit: 'm³', wastePercent: 10, basis: 'test'),
      ];
      final result = TakeoffEngine.consolidate(rows);
      expect(result['Sable|||m³'], closeTo(1.08, 0.00001));
    });

    test('rejects negative dimensions and invalid waste', () {
      expect(
        () => TakeoffEngine.calculate(
          category: 'concrete',
          length: -1,
          width: 2,
          height: 0.2,
          count: 1,
          wastePercent: 5,
        ),
        throwsArgumentError,
      );
      expect(
        () => TakeoffEngine.calculate(
          category: 'concrete',
          length: 1,
          width: 2,
          height: 0.2,
          count: 1,
          wastePercent: 120,
        ),
        throwsArgumentError,
      );
    });
  });
}
